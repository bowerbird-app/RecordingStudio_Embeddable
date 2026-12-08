# frozen_string_literal: true

require "test_helper"

class StyleSourceTest < Minitest::Test
  STYLES = {
    text_color: {
      label: "Text color",
      css_variable: "--surface-content-color",
      input: :color,
      default: "#111827"
    },
    background_color: {
      label: "Background",
      css_variable: "--surface-background-color",
      input: :color,
      default: "#ffffff"
    }
  }.freeze

  def setup
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_custom_declaration_keeps_todays_order_and_skips_the_resolver
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |**|
      raise "resolver should not run for a custom type"
    end

    result = resolve(source: :custom, appearance: { "text_color" => "#ff0000" })

    assert_equal :custom, result.mode
    refute result.choosable
    refute result.locked
    assert_equal "#ff0000", result.tokens[:text_color]
    assert_equal "#ffffff", result.tokens[:background_color]
    assert_equal "embed", result.sources[:text_color]
    assert_equal "recordable", result.sources[:background_color]
  end

  def test_choice_defaults_to_inherit_and_ignores_saved_colours_until_custom
    seen = nil
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |recording:, embed:|
      seen = { recording: recording, embed: embed }
      {
        tokens: { text_color: "#123456", unknown_color: "#000000" },
        label: "Journal",
        url: "/journal/style"
      }
    end

    result = resolve(source: :choice, appearance: { "background_color" => "#abcdef" })

    assert_same @recording, seen[:recording]
    assert_same @embed, seen[:embed]
    assert_equal :inherit, result.mode
    assert result.choosable
    assert_equal "#123456", result.tokens[:text_color]
    assert_equal "#ffffff", result.tokens[:background_color]
    assert_equal "inherited", result.sources[:text_color]
    assert_equal "recordable", result.sources[:background_color]
    assert_equal "#123456", result.inherited[:text_color]
    refute result.inherited.key?(:unknown_color)
    assert_equal "Journal", result.label
    assert_equal "/journal/style", result.url
  end

  def test_choice_inherit_uses_resolver_tokens_and_ignores_saved_colours
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |**|
      { tokens: { text_color: "#123456" }, label: "Journal", url: "https://example.com/style" }
    end

    result = resolve(
      source: :choice,
      appearance: { "style_source" => "inherit", "text_color" => "#ff0000" }
    )

    assert_equal :inherit, result.mode
    assert_equal "#123456", result.tokens[:text_color]
    assert_equal "inherited", result.sources[:text_color]
    assert_equal "#ffffff", result.tokens[:background_color]
    assert_equal "recordable", result.sources[:background_color]
    assert_equal "https://example.com/style", result.url
  end

  def test_locked_inherit_ignores_saved_colours_and_a_stored_custom_choice
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |**|
      { tokens: { text_color: "#0f766e", background_color: "#042f2e" }, label: "Press center" }
    end

    result = resolve(
      source: :inherit,
      appearance: { "style_source" => "custom", "text_color" => "#ff0000" }
    )

    assert_equal :inherit, result.mode
    assert result.locked
    refute result.choosable
    assert_equal "#0f766e", result.tokens[:text_color]
    assert_equal "#042f2e", result.tokens[:background_color]
    assert_equal "inherited", result.sources[:text_color]
  end

  def test_missing_or_empty_resolver_falls_back_to_recordable_defaults
    resolvers = [
      nil,
      ->(**) {},
      ->(**) { {} },
      ->(**) { { tokens: nil, label: "  ", url: "javascript:alert(1)" } }
    ]

    resolvers.each do |resolver|
      RecordingStudioEmbeddable.configuration.theme_resolver = resolver
      result = resolve(source: :inherit, appearance: { "text_color" => "#ff0000" })

      assert_equal "#111827", result.tokens[:text_color]
      assert_equal "recordable", result.sources[:text_color]
      assert_nil result.label
      assert_nil result.url
    end
  end

  def test_switching_back_to_custom_reads_the_saved_colours
    appearance = { "style_source" => "inherit", "text_color" => "#ff00aa" }
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |**|
      { tokens: { text_color: "#123456" }, label: "Journal" }
    end

    inherited = resolve(source: :choice, appearance: appearance)
    appearance["style_source"] = "custom"
    custom = resolve(source: :choice, appearance: appearance)

    assert_equal "#123456", inherited.tokens[:text_color]
    assert_equal "#ff00aa", appearance["text_color"]
    assert_equal "#ff00aa", custom.tokens[:text_color]
    assert_equal "embed", custom.sources[:text_color]
  end

  def test_resolved_embed_theme_uses_the_recordings_embed
    recordable = build_recordable(:inherit)
    embed = Struct.new(:appearance).new({ "text_color" => "#ff0000" })
    recording = Struct.new(:recordable).new(recordable)
    recording.extend(RecordingStudioEmbeddable::RecordingMethods)
    recording.define_singleton_method(:embed) { embed }
    RecordingStudioEmbeddable.configuration.theme_resolver = lambda do |recording:, embed:|
      assert_same recordable, recording.recordable
      assert_equal "#ff0000", embed.appearance["text_color"]
      { tokens: { text_color: "#0f766e" }, label: "Press center" }
    end

    assert_equal "#0f766e", recording.resolved_embed_theme[:text_color]
  end

  def test_resolved_embed_theme_without_an_embed_still_resolves
    recording = Struct.new(:recordable).new(build_recordable(:custom))
    recording.extend(RecordingStudioEmbeddable::RecordingMethods)
    recording.define_singleton_method(:embed) { nil }

    assert_equal "#111827", recording.resolved_embed_theme[:text_color]
  end

  def test_validate_overrides_accepts_the_style_source_choice
    result = RecordingStudioEmbeddable::Styling::ValidateOverrides.call(
      values: { "style_source" => "Inherit", "text_color" => "#abc", "unknown_token" => "oops" },
      definitions: { text_color: { type: :color } }
    )

    refute result.valid?
    assert_equal "inherit", result.cleaned["style_source"]
    assert_equal "#aabbcc", result.cleaned["text_color"]
    assert_equal "is not an editable style option", result.errors["unknown_token"]
    refute result.errors.key?("style_source")
  end

  def test_validate_overrides_rejects_an_unknown_style_source
    result = RecordingStudioEmbeddable::Styling::ValidateOverrides.call(
      values: { "style_source" => "locked" },
      definitions: {}
    )

    refute result.valid?
    assert_equal "must be inherit or custom", result.errors["style_source"]
  end

  def test_width_override_applies_only_while_custom
    embed = Struct.new(:appearance, :sizing).new(
      { "style_source" => "inherit" },
      { "width" => "40rem", "height" => "auto" }
    )
    choice = Struct.new(:recordable).new(build_recordable(:choice))
    locked = Struct.new(:recordable).new(build_recordable(:inherit))
    custom = Struct.new(:recordable).new(build_recordable(:custom))

    assert_equal "100%", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: choice, embed: embed)
    embed.appearance["style_source"] = "custom"
    assert_equal "40rem", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: choice, embed: embed)
    assert_equal "100%", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: locked, embed: embed)
    assert_equal "40rem", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: custom, embed: embed)
  end

  def test_unknown_declaration_stays_custom
    result = resolve(source: :locked, appearance: {})

    assert_equal :custom, result.mode
  end

  private

  def resolve(source:, appearance:)
    @recording = Struct.new(:recordable).new(build_recordable(source))
    @embed = Struct.new(:appearance).new(appearance)
    RecordingStudioEmbeddable::Styling::ResolveTheme.call(recording: @recording, embed: @embed)
  end

  def build_recordable(source)
    styles = STYLES
    Class.new do
      define_singleton_method(:model_name) { ActiveModel::Name.new(self, nil, "FakePage") }
      define_singleton_method(:recording_studio_embeddable_options) do
        { customizable_embed_styles: styles, embed_style_source: source }
      end
    end.new
  end
end
