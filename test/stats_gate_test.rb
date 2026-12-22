# frozen_string_literal: true

require "test_helper"
require "recording_studio"

class StatsGateTest < Minitest::Test
  def setup
    RecordingStudio::Gates.reset!
  end

  def teardown
    RecordingStudio::Gates.reset!
  end

  def test_stats_gate_name_and_default_allow
    assert_equal "embeddable.stats", RecordingStudioEmbeddable::STATS_GATE

    decision = RecordingStudioEmbeddable.stats_decision(recording: recording, actor: actor)

    assert_instance_of RecordingStudio::GateDecision, decision
    assert decision.allowed?
    assert RecordingStudioEmbeddable.stats_allowed?(recording: recording, actor: actor)
  end

  def test_a_denying_check_is_visible_to_both_helpers
    register_check { false }

    decision = RecordingStudioEmbeddable.stats_decision(recording: recording, actor: actor, purpose: :nav)

    refute decision.allowed?
    refute RecordingStudioEmbeddable.stats_allowed?(recording: recording, actor: actor)
    assert_equal "embeddable.stats", decision.gate
  end

  def test_a_decision_keeps_the_redirect_and_reason
    register_check do
      RecordingStudio::GateDecision.deny(redirect_to: "/plans", reason: "plan")
    end

    decision = RecordingStudioEmbeddable.stats_decision(recording: recording, actor: actor)

    refute decision.allowed?
    assert_equal "/plans", decision.redirect_to
    assert_equal "plan", decision.reason
  end

  def test_a_raised_check_denies
    register_check { raise "plan lookup failed" }

    decision = RecordingStudioEmbeddable.stats_decision(recording: recording, actor: actor)

    refute decision.allowed?
    assert_nil decision.redirect_to
  end

  def test_extra_context_reaches_the_check
    seen = nil
    register_check do |actor:, recording:, **context|
      seen = [actor, recording, context[:purpose]]
      true
    end

    assert RecordingStudioEmbeddable.stats_allowed?(recording: recording, actor: actor, purpose: :nav)
    assert_equal [actor, recording, :nav], seen
  end

  def test_reset_clears_a_denying_check
    register_check { false }
    RecordingStudio::Gates.reset!

    assert RecordingStudioEmbeddable.stats_allowed?(recording: recording, actor: actor)
  end

  def test_stats_action_uses_core_gate_deny
    controller = File.read(
      File.expand_path("../app/controllers/recording_studio_embeddable/management/embeds_controller.rb", __dir__)
    )
    nav = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/_section_nav.html.erb", __dir__)
    )

    assert_includes controller, "refuse_stats_unless_gate_allows!"
    assert_includes controller, "recording_studio_deny(location, decision: @stats_gate_decision)"
    assert_includes controller, "RecordingStudioEmbeddable.stats_decision("
    assert_includes controller, "actor: management_actor"
    assert_includes nav, "locked: stats_tab_locked?"
  end

  private

  def recording
    @recording ||= Object.new
  end

  def actor
    @actor ||= Object.new
  end

  def register_check(&)
    RecordingStudio.register_gate("embeddable.stats", "host.plan", &)
  end
end
