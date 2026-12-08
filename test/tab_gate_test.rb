# frozen_string_literal: true

require "test_helper"

class TabGateTest < Minitest::Test
  def setup
    @configuration = RecordingStudioEmbeddable.configuration
    @previous = @configuration.tab_gate
  end

  def teardown
    @configuration.tab_gate = @previous
  end

  def test_default_gate_opens_every_screen
    gate = RecordingStudioEmbeddable::Configuration.new.tab_gate

    assert gate.call(screen: :stats, controller: Object.new, recording: Object.new)
    assert gate.call(screen: :styling, controller: nil, recording: nil)

    decision = RecordingStudioEmbeddable::TabGate.call(screen: :stats, controller: Object.new, recording: nil)

    refute decision.locked?
  end

  def test_true_and_nil_open_the_tab
    [true, nil].each do |returned|
      @configuration.tab_gate = ->(**) { returned }
      decision = decide(:stats)

      refute decision.locked?, "expected #{returned.inspect} to open the tab"
      assert_nil decision.message
      assert_nil decision.upgrade_url
    end
  end

  def test_false_locks_with_no_host_copy
    @configuration.tab_gate = ->(**) { false }
    decision = decide(:styling)

    assert decision.locked?
    assert_equal :styling, decision.screen
    assert_nil decision.message
    assert_nil decision.upgrade_url
    assert_nil decision.upgrade_label
  end

  def test_hash_locks_with_host_copy
    @configuration.tab_gate = lambda do |**|
      {
        "message" => "  Pro plans include view stats. ",
        "upgrade_url" => "/billing",
        "upgrade_label" => " See plans "
      }
    end

    decision = decide(:stats)

    assert decision.locked?
    assert_equal "Pro plans include view stats.", decision.message
    assert_equal "/billing", decision.upgrade_url
    assert_equal "See plans", decision.upgrade_label
  end

  def test_https_upgrade_url_is_kept
    @configuration.tab_gate = ->(**) { { upgrade_url: "https://billing.example/upgrade" } }

    decision = decide(:stats)

    assert decision.locked?
    assert_nil decision.message
    assert_equal "https://billing.example/upgrade", decision.upgrade_url
  end

  def test_other_screens_do_not_call_the_gate
    calls = 0
    @configuration.tab_gate = lambda do |**|
      calls += 1
      false
    end

    decision = RecordingStudioEmbeddable::TabGate.call(screen: :settings, controller: Object.new, recording: Object.new)

    refute decision.locked?
    assert_equal 0, calls
  end

  def test_invalid_returns_raise
    invalid = [
      "nope",
      0,
      [],
      { "plan" => "pro" },
      { message: 1 },
      { upgrade_url: "javascript:alert(1)" },
      { upgrade_url: "//evil.test" }
    ]

    invalid.each do |returned|
      @configuration.tab_gate = ->(**) { returned }

      assert_raises(ArgumentError) { decide(:stats) }
    end
  end

  def test_missing_callable_raises
    @configuration.tab_gate = nil

    assert_raises(ArgumentError) { decide(:stats) }
  end

  private

  def decide(screen)
    RecordingStudioEmbeddable::TabGate.call(screen: screen, controller: Object.new, recording: Object.new)
  end
end
