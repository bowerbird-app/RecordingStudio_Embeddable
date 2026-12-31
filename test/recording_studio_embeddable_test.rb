# frozen_string_literal: true

require "test_helper"
require "active_record"
require_relative "../app/helpers/recording_studio_embeddable/embed_layout_helper"
require_relative "../app/helpers/recording_studio_embeddable/management_modal_helper"
require_relative "../app/models/recording_studio_embeddable/application_record"
require_relative "../app/models/recording_studio_embeddable/embeddable_view_log"
require_relative "../app/models/recording_studio_embeddable/embed"

class RecordingStudioEmbeddableTest < Minitest::Test
  FakeClass = Struct.new(:recording_studio_embeddable_options) do
    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")
  end

  FakeRecordable = Struct.new(:published) do
    def self.recording_studio_embeddable_options
      { enabled: true, renderer: "macro/renderer", require_publishable: true }
    end

    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

    def published?
      published
    end
  end

  FakeRecording = Struct.new(:recordable, :updated_at)

  class FakePublishableRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakeArticle")

    def self.recording_studio_publishable_options
      { public_controller: "articles", public_action: :show }
    end
  end

  class FakeExplicitPublicRouteRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakeArticle")

    def self.recording_studio_embeddable_options
      { embed_controller: "articles", embed_action: :show }
    end
  end

  class FakeCachedRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

    def self.recording_studio_embeddable_options
      { cache: { max_age: 1800, stale_while_revalidate: 120 } }
    end
  end

  class FakeNonCachedRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

    def self.recording_studio_embeddable_options
      { cache: false }
    end
  end

  class FakeThemeRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

    def self.recording_studio_embeddable_options
      {
        customizable_embed_styles: {
          font_family: {
            label: "Font",
            css_property: "font-family",
            input: :font_select,
            default: "serif"
          },
          text_color: {
            label: "Text color",
            css_variable: "--surface-content-color",
            input: :color,
            default: "#111827"
          },
          padding_scale: {
            label: "Padding",
            css_property: "padding",
            input: :select,
            choices: [%w[Small sm], ["Extra large", "xl"]]
          },
          radius_scale: {
            label: "Corner radius",
            css_property: "border-radius",
            input: :select,
            choices: [%w[Small sm], %w[Large lg]],
            default: "lg"
          }
        }
      }
    end
  end

  class FakeCustomizableRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

    def self.recording_studio_embeddable_options
      {
        customizable_embed_styles: {
          background_color: {
            label: "Background",
            css_variable: "--surface-background-color",
            input: :color,
            default: "#fafafa"
          },
          max_width: {
            label: "Max width",
            css_property: "max-width",
            input: :select,
            choices: [%w[Small 640px], { label: "Large", value: "960px" }],
            default: "960px"
          },
          font_family: {
            label: "Font",
            css_property: "font-family",
            input: :font_select
          }
        }
      }
    end
  end

  def setup
    RecordingStudioEmbeddable.reset_configuration!
  end

  def test_version_and_engine_are_renamed
    assert_equal "1.18.0", RecordingStudioEmbeddable::VERSION
    assert_equal RecordingStudioEmbeddable, RecordingStudioEmbeddable::Engine.railtie_namespace
  end

  def test_development_pins_keep_the_accessible_gemspec_floor
    assert_equal "7.17.0", Gem.loaded_specs.fetch("recording_studio").version.to_s
    assert_equal "0.5.42", Gem.loaded_specs.fetch("flat_pack").version.to_s
    assert_equal "0.71.0", Gem.loaded_specs.fetch("recording_studio_accessible").version.to_s
    assert_equal "0.12.0", Gem.loaded_specs.fetch("recording_studio_metrics").version.to_s
    assert_equal "0.7.0", Gem.loaded_specs.fetch("recording_studio_artifacts").version.to_s
    assert_equal "0.50.0", Gem.loaded_specs.fetch("recording_studio_attachable").version.to_s
    assert_equal "0.11.0", Gem.loaded_specs.fetch("recording_studio_cache").version.to_s
    assert_equal "0.10.0", Gem.loaded_specs.fetch("recording_studio_logs").version.to_s
    assert_equal "1.19.0", Gem.loaded_specs.fetch("recording_studio_publishable").version.to_s
    assert_equal "1.4.0", Gem.loaded_specs.fetch("recording_studio_trashable").version.to_s
    assert_equal "1.34.0", Gem.loaded_specs.fetch("recording_studio_api").version.to_s
    assert_equal "6.2.0", Gem.loaded_specs.fetch("recording_studio_moveable").version.to_s
    assert_equal "0.6.0", Gem.loaded_specs.fetch("recording_studio_icons").version.to_s
    refute File.exist?(File.expand_path("support/widen_recording_studio_requirement.rb", __dir__))

    spec = Gem.loaded_specs.fetch("recording_studio_embeddable")
    accessible = spec.dependencies.find { |item| item.name == "recording_studio_accessible" }
    studio = spec.dependencies.find { |item| item.name == "recording_studio" }

    assert_equal ">= 0.44.0", accessible.requirement.to_s
    assert_equal ">= 7.12, < 8.0", studio.requirement.to_s
  end

  def test_embed_services_inherit_core_base_service
    services = [
      RecordingStudioEmbeddable::RenderPayload,
      RecordingStudioEmbeddable::Services::EnsureEmbedImageVariants,
      RecordingStudioEmbeddable::Services::RenderEmbedDocument,
      RecordingStudioEmbeddable::Services::PublishEmbedToCdn
    ]

    services.each do |service|
      assert_equal RecordingStudio::Services::BaseService, service.superclass, service.name
    end

    refute RecordingStudioEmbeddable.const_defined?(:Hooks, false)
    refute RecordingStudioEmbeddable::Services.const_defined?(:BaseService, false)
    refute RecordingStudioEmbeddable::Services.const_defined?(:ExampleService, false)
    refute_respond_to RecordingStudioEmbeddable.configuration, :hooks
    refute_includes RecordingStudioEmbeddable.configuration.to_h.keys, :hooks_registered
  end

  def test_configuration_defaults_fail_closed_for_publishable_and_domains
    config = RecordingStudioEmbeddable.configuration

    assert_equal [], config.allowed_embedder_domains
    assert_equal [], config.blocked_embedder_domains
    assert_equal true, config.require_publishable
    assert_equal :null, config.rate_limiter
    assert_equal 600, config.per_ip_rate_limit
    assert_equal 60, config.per_ip_rate_limit_window
    assert_equal 30, config.invalid_token_rate_limit
    assert_equal 60, config.invalid_token_rate_limit_window
    assert_in_delta 0.01, config.invalid_token_log_sample_rate
    assert_equal 600, config.to_h[:per_ip_rate_limit]
    assert_in_delta 0.01, config.to_h[:invalid_token_log_sample_rate]
  end

  def test_capability_key_and_options
    capability = RecordingStudio::Capabilities::Embeddable.to(embed_controller: "pages", embed_action: :show)

    assert_equal :embeddable, capability.key
    assert_equal true, capability.options[:enabled]
    assert_equal "pages", capability.options[:embed_controller]
    assert_equal :show, capability.options[:embed_action]
  end

  def test_recording_studio_embeddable_enables_embeddable_capability
    klass = Class.new do
      def self.name = "CapabilityProbePage"

      include RecordingStudioEmbeddable::Recordable
    end

    enabled = []
    fake_studio = Module.new do
      define_singleton_method(:enable_capability) do |capability, on:|
        enabled << [capability, on]
      end

      define_singleton_method(:set_capability_options) do |_capability, on:, **_opts|
        on
      end
    end

    original = Object.const_get(:RecordingStudio) if Object.const_defined?(:RecordingStudio)
    Object.send(:remove_const, :RecordingStudio) if Object.const_defined?(:RecordingStudio)
    Object.const_set(:RecordingStudio, fake_studio)

    begin
      klass.recording_studio_embeddable(embed_controller: "pages", embed_action: :embed)
    ensure
      Object.send(:remove_const, :RecordingStudio)
      Object.const_set(:RecordingStudio, original) if original
    end

    assert_includes enabled, [:embeddable, klass]
    assert_equal true, klass.recording_studio_embeddable_options[:enabled]
    assert_equal "pages", klass.recording_studio_embeddable_options[:embed_controller]
    assert_equal :embed, klass.recording_studio_embeddable_options[:embed_action]
  end

  def test_token_generation_is_url_safe_and_stable_length
    token = RecordingStudioEmbeddable::Embed.generate_token

    assert_match(/\A[A-Za-z0-9]{32}\z/, token)
  end

  def test_embed_code_uses_embed_max_width_for_iframe_width
    recording = Object.new
    recording.extend(RecordingStudioEmbeddable::RecordingMethods)
    recording.define_singleton_method(:embed_public_url) { |**| "https://example.com/embed" }
    recording.define_singleton_method(:embed) do
      Struct.new(:appearance, :sizing).new({}, { "width" => "100px", "height" => "480px" })
    end

    html = recording.embed_code(title: "Embedded recording")

    assert_includes html, "width:100px"
    assert_includes html, "height:480px"
    assert_includes html, "max-width:100%"
  end

  def test_embed_code_auto_width_is_100_percent_with_auto_height
    recording = Object.new
    recording.extend(RecordingStudioEmbeddable::RecordingMethods)
    recording.define_singleton_method(:embed_public_url) { |**| "https://example.com/embed" }
    recording.define_singleton_method(:embed) do
      Struct.new(:appearance, :sizing).new({}, { "width" => "100%", "height" => "auto" })
    end

    html = recording.embed_code(title: "Embedded recording")

    assert_includes html, 'style="border:0;width:100%;height:auto;max-width:100%"'
  end

  def test_embed_code_custom_width_writes_style_width_with_max_width
    recording = Object.new
    recording.extend(RecordingStudioEmbeddable::RecordingMethods)
    recording.define_singleton_method(:embed_public_url) { |**| "https://example.com/embed" }
    recording.define_singleton_method(:embed) do
      Struct.new(:appearance, :sizing).new({}, { "width" => "720px", "height" => "auto" })
    end

    html = recording.embed_code(title: "Embedded recording")

    assert_includes html, "width:720px"
    assert_includes html, "height:auto"
    assert_includes html, "max-width:100%"
  end

  def test_renderer_prefers_capability_over_macro
    recordable = FakeRecordable.new(true)
    def recordable.recording_studio_capabilities
      [RecordingStudio::Capabilities::Embeddable.to(renderer: "capability/renderer")]
    end

    assert_equal "capability/renderer",
                 RecordingStudioEmbeddable::Renderer.resolve(FakeRecording.new(recordable, Time.now), nil)
  end

  def test_renderer_uses_safe_fallback_not_publishable_renderer
    recordable = Object.new
    recording = FakeRecording.new(recordable, Time.now)

    assert_equal "recording_studio_embeddable/embeds/default",
                 RecordingStudioEmbeddable::Renderer.resolve(recording, nil)
  end

  def test_renderer_convention_prefers_show_for_publishable_recordables
    recording = FakeRecording.new(FakePublishableRecordable.new, Time.now)

    details = RecordingStudioEmbeddable::Renderer.convention_for(recording)

    assert_equal :show, details[:action]
    assert_equal "fake_articles/show", details[:template]
    assert_equal "fake_articles/embed", details[:fallback_template]
    assert_equal "recording_studio_embeddable/embed", details[:layout]
  end

  def test_renderer_convention_uses_embed_for_non_publishable_recordables
    recording = FakeRecording.new(FakeRecordable.new(true), Time.now)

    details = RecordingStudioEmbeddable::Renderer.convention_for(recording)

    assert_equal :embed, details[:action]
    assert_equal "fake_pages/embed", details[:template]
    assert_nil details[:fallback_template]
    assert_equal "recording_studio_embeddable/embed", details[:layout]
  end

  def test_renderer_convention_prefers_explicit_public_route_options
    recording = FakeRecording.new(FakeExplicitPublicRouteRecordable.new, Time.now)

    details = RecordingStudioEmbeddable::Renderer.convention_for(recording)

    assert_equal :show, details[:action]
    assert_equal "articles/show", details[:template]
    assert_equal "articles/embed", details[:fallback_template]
    assert_equal "recording_studio_embeddable/embed", details[:layout]
  end

  def test_renderer_layout_for_uses_embed_layout_by_default
    recording = FakeRecording.new(FakeRecordable.new(true), Time.now)

    assert_equal "recording_studio_embeddable/embed",
                 RecordingStudioEmbeddable::Renderer.layout_for(recording, nil)
  end

  def test_renderer_embed_theme_merges_recordable_defaults_and_embed_overrides
    recording = FakeRecording.new(FakeThemeRecordable.new, Time.now)
    embed = Struct.new(:appearance).new({ "text_color" => "#ff0000", "padding_scale" => "xl" })

    theme = RecordingStudioEmbeddable::Renderer.embed_theme_for(recording, embed: embed)

    assert_equal "serif", theme[:font_family]
    assert_equal "#ff0000", theme[:text_color]
    assert_equal "lg", theme[:radius_scale]
    assert_equal "xl", theme[:padding_scale]
  end

  def test_renderer_embed_theme_ignores_undeclared_overrides
    recording = FakeRecording.new(FakeRecordable.new(true), Time.now)
    embed = Struct.new(:appearance).new({ "text_color" => "#ff0000" })

    theme = RecordingStudioEmbeddable::Renderer.embed_theme_for(recording, embed: embed)

    assert_equal({}, theme)
  end

  def test_styling_validator_rejects_unknown_keys_and_normalizes_values
    definitions = {
      text_color: { type: :color },
      max_width: { type: :length }
    }

    result = RecordingStudioEmbeddable::Styling::ValidateOverrides.call(
      values: {
        "text_color" => "#ABC",
        "max_width" => "900px",
        "unknown_token" => "oops"
      },
      definitions: definitions
    )

    refute result.valid?
    assert_equal "#aabbcc", result.cleaned["text_color"]
    assert_equal "900px", result.cleaned["max_width"]
    assert_equal "is not an editable style option", result.errors["unknown_token"]
  end

  def test_styling_validator_treats_default_css_variable_tokens_as_unset
    definitions = {
      background_color: { type: :color, css_variable: "--surface-background-color" },
      text_color: { type: :color, css_variable: "--surface-content-color" },
      muted_text_color: { type: :color, css_variable: "--surface-muted-content-color" },
      accent_color: { type: :color, css_variable: "--color-primary" },
      border_color: { type: :color, css_variable: "--surface-border-color" },
      font_family: { type: :enum, options: %w[sans serif] }
    }

    result = RecordingStudioEmbeddable::Styling::ValidateOverrides.call(
      values: {
        "background_color" => "var(--surface-background-color)",
        "text_color" => "var(--surface-content-color)",
        "muted_text_color" => "var(--surface-muted-content-color)",
        "accent_color" => "var(--color-primary)",
        "border_color" => "var(--surface-border-color)",
        "font_family" => "serif"
      },
      definitions: definitions
    )

    assert result.valid?
    assert_nil result.cleaned["background_color"]
    assert_nil result.cleaned["text_color"]
    assert_nil result.cleaned["muted_text_color"]
    assert_nil result.cleaned["accent_color"]
    assert_nil result.cleaned["border_color"]
    assert_equal "serif", result.cleaned["font_family"]

    merged = RecordingStudioEmbeddable::Styling::ValidateOverrides.merge(
      { "background_color" => "#ffffff", "font_family" => "sans" },
      result.cleaned
    )
    refute merged.key?("background_color")
    refute merged.key?("text_color")
    assert_equal "serif", merged["font_family"]
  end

  def test_styling_validator_rejects_invalid_and_mismatched_color_tokens
    definitions = {
      text_color: { type: :color, css_variable: "--surface-content-color" },
      accent_color: { type: :color, css_variable: "--color-primary" }
    }

    result = RecordingStudioEmbeddable::Styling::ValidateOverrides.call(
      values: {
        "text_color" => "not-a-color",
        "accent_color" => "var(--surface-content-color)"
      },
      definitions: definitions
    )

    refute result.valid?
    assert_equal "must be a valid hex color", result.errors["text_color"]
    assert_equal "must be a valid hex color", result.errors["accent_color"]
  end

  def test_styling_resolver_tracks_precedence_sources
    recordable = FakeThemeRecordable.new
    recording = FakeRecording.new(recordable, Time.now)
    embed = Struct.new(:appearance).new({ "padding_scale" => "xl" })

    result = RecordingStudioEmbeddable::Styling::ResolveTheme.call(recording: recording, embed: embed)

    assert_equal "#111827", result.tokens[:text_color]
    assert_equal "xl", result.tokens[:padding_scale]
    assert_equal "recordable", result.sources[:font_family]
    assert_equal "embed", result.sources[:padding_scale]
  end

  def test_recordable_defaults_service_falls_back_to_recordable_options
    recordable = FakeThemeRecordable.new
    recording = FakeRecording.new(recordable, Time.now)

    result = RecordingStudioEmbeddable::Styling::RecordableDefaults.call(recording: recording)

    assert_equal "RecordingStudioEmbeddableTest::FakeThemeRecordable", result[:recordable_type]
    assert_equal "serif", result[:defaults]["font_family"]
    assert_equal "lg", result[:defaults]["radius_scale"]
    assert_equal "#111827", result[:defaults]["text_color"]
    assert_equal true, result[:allow_custom_styling]
  end

  def test_styling_definitions_use_recordable_declared_customizable_schema
    recording = FakeRecording.new(FakeCustomizableRecordable.new, Time.now)

    definitions = RecordingStudioEmbeddable::Styling::Definitions.call(recording: recording)

    assert_equal "Background", definitions[:background_color][:label]
    assert_equal :color, definitions[:background_color][:type]
    assert_equal "--surface-background-color", definitions[:background_color][:css_variable]

    assert_equal :enum, definitions[:max_width][:type]
    assert_equal %w[640px 960px], definitions[:max_width][:options]
    assert_equal "max-width", definitions[:max_width][:css_property]

    assert_equal :enum, definitions[:font_family][:type]
  end

  def test_recordable_defaults_service_uses_customizable_style_defaults
    recording = FakeRecording.new(FakeCustomizableRecordable.new, Time.now)

    result = RecordingStudioEmbeddable::Styling::RecordableDefaults.call(recording: recording)

    assert_equal "#fafafa", result[:defaults]["background_color"]
    assert_equal "960px", result[:defaults]["max_width"]
  end

  def test_embed_layout_helper_emits_only_declared_body_styles
    helper_host = Object.new
    helper_host.extend(RecordingStudioEmbeddable::EmbedLayoutHelper)
    helper_host.instance_variable_set(:@recording, FakeRecording.new(FakeCustomizableRecordable.new, Time.now))
    helper_host.instance_variable_set(
      :@embed_theme,
      { background_color: "#fafafa", max_width: "960px", font_family: "serif" }
    )

    style = helper_host.embed_layout_body_attributes[:style]

    assert_includes style, "--surface-background-color: #fafafa"
    assert_includes style, "font-family: ui-serif, Georgia, Cambria, Times New Roman, serif"
    refute_includes style, "max-width"
  end

  def test_resolver_uses_recordable_defaults_service_layer
    stubbed = lambda do |recording:|
      {
        recordable_type: recording.recordable.class.name,
        defaults: { "font_family" => "mono", "text_color" => "#222222" },
        allow_custom_styling: true
      }
    end

    original = RecordingStudioEmbeddable::Styling::RecordableDefaults.method(:call)
    RecordingStudioEmbeddable::Styling::RecordableDefaults.define_singleton_method(:call, stubbed)

    begin
      recording = FakeRecording.new(FakeThemeRecordable.new, Time.now)
      embed = Struct.new(:appearance).new({ "text_color" => "#ff0000" })

      result = RecordingStudioEmbeddable::Styling::ResolveTheme.call(recording: recording, embed: embed)

      assert_equal "mono", result.tokens[:font_family]
      assert_equal "#ff0000", result.tokens[:text_color]
      assert_equal "recordable", result.sources[:font_family]
      assert_equal "embed", result.sources[:text_color]
    ensure
      RecordingStudioEmbeddable::Styling::RecordableDefaults.define_singleton_method(:call, original)
    end
  end

  def test_domain_policy_validates_and_matches_wildcards
    embed = Struct.new(:allowed_domains, :blocked_domains).new(["*.example.com"], ["blocked.example.com"])

    assert RecordingStudioEmbeddable::Security::DomainPolicy.valid_domain?("*.example.com")
    assert RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed, origin: "https://docs.example.com").allowed?
    refute RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed, origin: "https://blocked.example.com").allowed?
  end

  def test_preview_tab_opens_the_screen_and_the_embed_document_reloads
    nav = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/_section_nav.html.erb", __dir__)
    )
    helper = File.read(
      File.expand_path("../app/helpers/recording_studio_embeddable/management_modal_helper.rb", __dir__)
    )
    layout = File.read(
      File.expand_path("../app/views/layouts/recording_studio_embeddable/embed.html.erb", __dir__)
    )
    controller = File.read(
      File.expand_path("../app/controllers/recording_studio_embeddable/management/embeds_controller.rb", __dir__)
    )

    assert_includes nav, "register_page_nav("
    refute_includes nav, "FlatPack::Button::Pill::Component.new"
    assert_includes nav, "screen: :edit"
    assert_includes nav, "screen: :preview"
    assert_includes nav, "screen: :styling"
    assert_includes nav, "screen: :floating"
    assert_includes nav, "screen: :settings"
    assert_includes nav, "screen: :stats"
    assert_includes nav, 'default: "Style"'
    assert_includes nav, "recording_studio_embeddable_management_section_button"
    assert_includes helper, "recording_studio_embeddable_management_tab_data"
    assert_includes helper, "MANAGEMENT_SCREEN_FRAME_ID"
    assert_includes helper, "current: recording_studio_embeddable_management_tab_active?(screen)"
    assert_includes helper, "href: (disabled ? nil :"
    assert_includes helper, "disabled: disabled"
    refute_includes helper, "pointer-events-none opacity-50"
    refute_includes helper, 'tabindex] = "-1"'
    refute_includes helper, "aria-disabled"
    modal_layout = File.read(
      File.expand_path("../app/views/layouts/recording_studio_embeddable/management_modal.html.erb", __dir__)
    )
    assert_includes modal_layout, "flat_pack_modal_screen("
    assert_includes modal_layout, "page_nav: true"
    assert_includes modal_layout, "primary: { style: :ghost, size: :md }"
    assert_includes modal_layout, "secondary: { style: :ghost, size: :md }"
    assert_includes modal_layout, "destructive: { style: :ghost, size: :md }"
    refute_includes modal_layout, "flex w-full justify-end"
    refute_includes modal_layout, "size: :sm"
    refute_includes helper, "size: :sm"
    refute_includes helper, "Ghost sm"
    refute_includes nav, "recording_studio_embeddable_management_tab_style"
    refute_includes nav, "recording_studio_embeddable_management_preview_data"
    refute_includes nav, "style: :primary"
    refute_includes nav, "style: :secondary"
    refute_includes helper, "{ turbo: false }"
    assert_includes helper, "document: 1"
    assert_includes controller, "params[:document]"
    assert_includes controller, "render_embed_document"
    assert_includes layout, 'name="turbo-visit-control"'
    assert_includes layout, 'content="reload"'
  end

  def test_current_management_tab_is_the_active_pill
    helper = Object.new.extend(RecordingStudioEmbeddable::ManagementModalHelper)
    helper.define_singleton_method(:action_name) { @action_name }
    helper.define_singleton_method(:params) { @params || {} }
    helper.define_singleton_method(:use_screen) do |action, form_context: nil|
      @action_name = action
      @params = form_context ? { form_context: form_context } : {}
    end

    helper.use_screen("styling")
    assert helper.recording_studio_embeddable_management_tab_active?(:styling)
    refute helper.recording_studio_embeddable_management_tab_active?(:settings)
    assert_equal({ current: "page" }, helper.recording_studio_embeddable_management_tab_aria(:styling))

    helper.use_screen("update_styling")
    assert_equal :styling, helper.recording_studio_embeddable_management_current_tab
    assert helper.recording_studio_embeddable_management_tab_active?(:styling)

    helper.use_screen("update", form_context: "settings")
    assert_equal :settings, helper.recording_studio_embeddable_management_current_tab
    assert helper.recording_studio_embeddable_management_tab_active?(:settings)

    helper.use_screen("update_floating")
    assert_equal :floating, helper.recording_studio_embeddable_management_current_tab
    assert helper.recording_studio_embeddable_management_tab_active?(:floating)

    helper.use_screen("edit")
    assert helper.recording_studio_embeddable_management_tab_active?(:edit)
    %i[preview styling floating settings stats].each do |screen|
      refute helper.recording_studio_embeddable_management_tab_active?(screen)
    end

    helper.use_screen("preview")
    assert helper.recording_studio_embeddable_management_tab_active?(:preview)
    refute helper.recording_studio_embeddable_management_tab_active?(:edit)
  end

  def test_publishable_gate_fails_closed_without_helper
    embed = Struct.new(:enabled?, :allowed_domains, :blocked_domains).new(true, ["example.com"], [])
    request = Struct.new(:referer, :remote_ip, :user_agent) do
      def get_header(_) = "https://example.com"
    end.new("https://example.com", "127.0.0.1", "test")
    recording = FakeRecording.new(Object.new, Time.now)

    result = RecordingStudioEmbeddable::Security::PublicAccess.call(embed: embed, request: request,
                                                                    recording: recording)

    refute result.allowed?
    assert_equal :not_found, result.status
  end

  def test_public_embed_allowed_false_or_nil_is_refused
    [false, nil].each do |answer|
      recordable = Object.new
      recordable.define_singleton_method(:public_embed_allowed?) { |viewer:| viewer.nil? ? answer : true }
      result = public_access_result(FakeRecording.new(recordable, Time.now))

      refute result.allowed?, "expected #{answer.inspect} to refuse"
      assert_equal :not_found, result.status
      assert_equal :unpublished, result.reason
    end
  end

  def test_public_embed_allowed_raise_refuses_without_the_error_text
    recordable = Object.new
    recordable.define_singleton_method(:public_embed_allowed?) do |viewer:|
      raise "secret boom" if viewer.nil?

      true
    end
    io = StringIO.new
    previous_logger = Rails.logger
    Rails.logger = Logger.new(io)

    result = public_access_result(FakeRecording.new(recordable, Time.now))

    refute result.allowed?
    assert_equal :not_found, result.status
    assert_equal :unpublished, result.reason
    assert_includes io.string, "RuntimeError"
    refute_includes io.string, "secret boom"
  ensure
    Rails.logger = previous_logger
  end

  def test_recordable_without_public_embed_allowed_stays_allowed
    result = public_access_result(FakeRecording.new(Object.new, Time.now))

    assert result.allowed?
  end

  def test_public_embed_allowed_truthy_object_is_refused
    decision = Struct.new(:allowed?).new(false)
    recordable = Object.new
    recordable.define_singleton_method(:public_embed_allowed?) { |viewer:| viewer.nil? ? decision : true }
    result = public_access_result(FakeRecording.new(recordable, Time.now))

    refute result.allowed?
    assert_equal :not_found, result.status
    assert_equal :unpublished, result.reason
  end

  def test_private_public_embed_allowed_is_refused
    recordable = Class.new do
      def public_embed_allowed?(viewer:)
        @called = true
        viewer.nil?
      end
      private :public_embed_allowed?
    end.new

    result = public_access_result(FakeRecording.new(recordable, Time.now))

    refute result.allowed?
    assert_equal :not_found, result.status
    assert_equal :unpublished, result.reason
    refute recordable.instance_variable_get(:@called)
  end

  def test_public_embed_allowed_true_receives_a_nil_viewer
    seen = :missing
    recordable = Object.new
    recordable.define_singleton_method(:public_embed_allowed?) do |viewer:|
      seen = viewer
      true
    end

    result = public_access_result(FakeRecording.new(recordable, Time.now))

    assert result.allowed?
    assert_nil seen
  end

  def test_unpublished_recording_does_not_call_public_embed_allowed
    called = false
    recordable = Object.new
    recordable.define_singleton_method(:public_embed_allowed?) do |viewer:|
      called = true
      viewer.nil?
    end
    recording = FakeRecording.new(recordable, Time.now)
    recording.define_singleton_method(:currently_published?) { false }

    result = public_access_result(recording, require_publishable: true)

    refute result.allowed?
    assert_equal :unpublished, result.reason
    refute called
  end

  def public_access_result(recording, require_publishable: false)
    embed = Struct.new(:enabled?, :allowed_domains, :blocked_domains).new(true, ["example.com"], [])
    request = Struct.new(:referer, :remote_ip, :user_agent) do
      def get_header(_) = "https://example.com"
    end.new("https://example.com", "127.0.0.1", "test")

    RecordingStudioEmbeddable::Security::PublicAccess.call(
      embed: embed,
      request: request,
      recording: recording,
      options: { enabled: true, require_publishable: require_publishable }
    )
  end

  def test_domain_policy_csp_includes_apex_for_wildcards
    embed = Struct.new(:allowed_domains, :blocked_domains).new(["*.example.com"], [])

    sources = RecordingStudioEmbeddable::Security::DomainPolicy.new(embed: embed).frame_ancestors

    assert_includes sources, "https://example.com"
    assert_includes sources, "https://*.example.com"
  end

  def test_normalize_payload_redacts_embed_token_and_query
    request = Struct.new(:remote_ip, :user_agent, :referer, :host, :path, :fullpath, :request_method) do
      def get_header(_) = ""
    end.new("127.0.0.1", "test", "", "example.test", "/recording_studio_embeddable/embeds/raw-token",
            "/recording_studio_embeddable/embeds/raw-token?secret=1", "GET")

    payload = RecordingStudioEmbeddable::Services::NormalizePayload.call(request)

    assert_equal "/recording_studio_embeddable/embeds/[token]", payload[:request_path]
    refute_includes payload[:request_path], "raw-token"
    refute_includes payload[:request_path], "secret"
  end

  def test_cache_policy_merges_defaults
    RecordingStudioEmbeddable.configuration.cache_policy = { max_age: 60 }

    assert_equal({ enabled: false, public: true, max_age: 60, stale_while_revalidate: 60 },
                 RecordingStudioEmbeddable::CachePolicy.resolve(embed: nil, recording: nil))
  end

  def test_cache_policy_enables_cache_with_boolean_flag
    klass = Class.new do
      def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")

      def self.recording_studio_embeddable_options
        { cache: true }
      end
    end
    recording = FakeRecording.new(klass.new, Time.now)

    assert_equal true, RecordingStudioEmbeddable::CachePolicy.resolve(embed: nil, recording: recording)[:enabled]
  end

  def test_cache_policy_allows_per_recordable_cache_overrides
    recording = FakeRecording.new(FakeCachedRecordable.new, Time.now)

    assert_equal(
      { enabled: true, public: true, max_age: 1800, stale_while_revalidate: 120 },
      RecordingStudioEmbeddable::CachePolicy.resolve(embed: nil, recording: recording)
    )
  end

  def test_cache_policy_can_disable_caching_for_recordable
    recording = FakeRecording.new(FakeNonCachedRecordable.new, Time.now)

    assert_equal false, RecordingStudioEmbeddable::CachePolicy.resolve(embed: nil, recording: recording)[:enabled]
  end

  def test_view_logging_uses_digests_not_raw_ip
    digest = RecordingStudioEmbeddable::Services::LogView.digest("127.0.0.1")

    refute_equal "127.0.0.1", digest
    assert_match(/\A[0-9a-f]{64}\z/, digest)
  end

  def test_dummy_app_surface_is_wired
    routes = File.read(File.expand_path("dummy/config/routes.rb", __dir__))
    engine_routes = File.read(File.expand_path("../config/routes.rb", __dir__))
    page = File.read(File.expand_path("dummy/app/models/page.rb", __dir__))

    assert_includes routes, "mount RecordingStudioEmbeddable::Engine"
    assert_includes engine_routes, "get :preview"
    assert_includes page, "RecordingStudio::Capabilities::Embeddable.to"
    assert File.exist?(File.expand_path("dummy/app/views/pages/embed.html.erb", __dir__))
  end

  def test_generators_are_renamed
    assert File.exist?(File.expand_path("../lib/generators/recording_studio_embeddable/install/install_generator.rb",
                                        __dir__))
    assert File.exist?(File.expand_path(
                         "../lib/generators/recording_studio_embeddable/migrations/migrations_generator.rb", __dir__
                       ))
  end

  def test_migration_enforces_one_active_embed_child_per_parent
    migration = File.read(File.expand_path("../db/migrate/20250101000001_create_recording_studio_embeddable_embeds.rb",
                                           __dir__))

    assert_includes migration, "index_rs_unique_active_embed_per_parent"
    assert_includes migration, "AND trashed_at IS NULL"
    refute_includes migration, "column_exists?(:recording_studio_recordings, :trashed_at)"
  end

  def test_view_log_migration_uses_postgresql_safe_index_names
    migration = File.read(
      File.expand_path("../db/migrate/20250101000002_create_recording_studio_embeddable_view_logs.rb", __dir__)
    )

    assert_includes migration, "idx_rse_view_logs_embed_viewed_at"
    refute_includes migration, "index_recording_studio_embeddable_view_logs_on_embed_id_and_viewed_at"
  end

  def test_embeddable_view_log_uses_canonical_table_name
    assert_equal "recording_studio_embeddable_view_logs", RecordingStudioEmbeddable::EmbeddableViewLog.table_name
  end

  def test_public_embed_layout_stays_chrome_free_with_rounded_theme
    source = File.read(File.expand_path("../app/views/layouts/recording_studio_embeddable/embed.html.erb", __dir__))

    assert_includes source, '<html data-theme="rounded">'
    refute_includes source, "recording_studio/default_layout"
    assert_includes source, "background: var(--surface-page-background-color, transparent);"
    refute_includes source, "background: var(--surface-background-color, transparent);"
  end

  def test_dummy_home_uses_flatpack_dropdown_actions
    source = File.read(File.expand_path("dummy/app/views/home/index.html.erb", __dir__))

    assert_includes source, "FlatPack::Button::Dropdown::Component"
    assert_includes source, "show_chevron: false"
    assert_includes source, 'icon: "ellipsis-vertical"'
    refute_includes source, "No embed"
    refute_includes source, "app_nav"
  end

  def test_dummy_embed_cards_drop_placeholder_copy
    %w[
      dummy/app/views/pages/_embed.html.erb
      dummy/app/views/articles/embed.html.erb
      dummy/app/views/documents/show.html.erb
    ].each do |relative_path|
      source = File.read(File.expand_path(relative_path, __dir__))

      refute_includes source, "This text uses the main text color."
    end
  end

  def test_dummy_tailwind_sources_resolve_loaded_gems
    require_relative "dummy/lib/dummy/tailwind_gem_sources"

    directories = Dummy::TailwindGemSources.source_directories
    css = Dummy::TailwindGemSources.css

    assert(directories.any? { |path| path.include?("flatpack") || path.include?("flat_pack") })
    assert(directories.any? { |path| path.include?("RecordingStudio") || path.include?("recording_studio") })
    assert_includes css, "@source"
    assert_includes css, "app/components"
    assert_includes css, "app/views"
  end

  def test_dummy_tailwind_entry_imports_generated_gem_sources
    source = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))

    assert_includes source, '@import "./gem_sources.css"'
    refute_includes source, "/usr/local/bundle"
    refute_includes source, "vendor/bundle/**/flatpack"
  end

  def test_embed_code_screen_caps_form_width_and_shortens_help
    source = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/edit.html.erb", __dir__)
    )

    assert_includes source, "FlatPack::Grid::Component.new(cols: 2)"
    assert_includes source, "FlatPack::TextArea::Component.new("
    assert_includes source, "embed_code_help"
    assert_includes source, "for example inside a page or blog post"
    refute_includes source, "embed_code_platforms"
    refute_includes source, "Squarespace"
    refute_includes source, 'default: "Paste this into your page."'
    refute_includes source, "Copy the code below"
    refute_includes source, "FlatPack::TextInput::Component"
    assert_includes source, 'default: "Embed"'
    assert_includes source, "content_for :subtitle, recordable_title"
    refute_includes source, "large_subtitle"
    assert_includes source, "section_nav"
    assert_includes source, "FlatPack::Heading::Component.new("
    assert_includes source, "level: 2"
    assert_includes source, "size: :base"
    assert_includes source, "FlatPack::Text::Component.new("
    assert_includes source, "style: :muted"
    refute_includes source, '<h2 class="text-base font-semibold">'
    refute_includes source, "embed-enabled-switch"
    refute_includes source, "!important"
    refute_includes source, "anchor_href"
    refute_includes source, "anchor_tooltip"
  end

  def test_full_page_management_screens_omit_hardcoded_close_anchor
    screens = %w[edit preview styling floating settings stats]
    child_screens = %w[preview styling floating settings stats]

    screens.each do |action|
      source = File.read(
        File.expand_path("../app/views/recording_studio_embeddable/management/embeds/#{action}.html.erb", __dir__)
      )

      assert_includes source, "flat_pack_page_nav("
      assert_includes source, "round: true"
      assert_includes source, "style: :default"
      refute_includes source, "anchor_href"
      refute_includes source, "anchor_tooltip"
      refute_includes source, "main_app.root_path"
      refute_includes source, "recording_studio.embeddable.common.close"
    end

    child_screens.each do |action|
      source = File.read(
        File.expand_path("../app/views/recording_studio_embeddable/management/embeds/#{action}.html.erb", __dir__)
      )

      assert_includes source, "back_href: edit_management_embed_path(@embed)"
      assert_includes source, "back_tooltip:"
    end
  end

  def test_linking_embed_screens_drop_repeated_chrome
    %w[styling stats].each do |action|
      source = File.read(
        File.expand_path("../app/views/recording_studio_embeddable/management/embeds/#{action}.html.erb", __dir__)
      )

      refute_includes source, "recording_studio_embeddable_management_modal_tabs?"
      assert_includes source, 'render "section_nav"'
      refute_includes source, "large_subtitle"
      refute_includes source, "Getting Started"
      assert_includes source, "content_for :subtitle, recordable_title"
    end

    settings = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/settings.html.erb", __dir__)
    )
    styling = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/styling.html.erb", __dir__)
    )
    stats = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/stats.html.erb", __dir__)
    )
    stats_fallback = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/_stats_fallback.html.erb", __dir__)
    )

    refute_includes settings, "recording_studio_embeddable_management_modal_tabs?"
    assert_includes settings, 'render "section_nav"'
    assert_includes settings, 'default: "Embed settings"'
    assert_includes settings, "content_for :subtitle, recordable_title"
    refute_includes settings, "large_subtitle"
    assert_includes settings, "FlatPack::Grid::Component.new(cols: 2)"
    refute_includes settings, 'label: "Width"'
    refute_includes settings, 'label: "Height"'
    refute_includes settings, "embed[sizing][width]"
    refute_includes settings, "embed[sizing][height]"
    assert_includes settings, "Allowed domains"
    assert_includes settings, "Blocked domains"
    refute_includes settings, "Iframe sizing"
    refute_includes settings, "These values control the copied iframe element itself."
    refute_includes settings, "Iframe width"
    refute_includes settings, "Iframe height"

    assert_includes styling, 'default: "Style"'
    assert_includes styling, "FlatPack::Grid::Component.new(cols: 2)"
    assert_includes styling, "FlatPack::ColorSwatch::Component"
    assert_includes styling, "FlatPack::FontSwatch::Component"
    assert_includes styling, "flex flex-wrap items-start gap-[var(--stack-gap-md)]"
    refute_includes styling, "FlatPack::OverflowRow::Component"
    assert_includes styling, "FlatPack::Popover::Component.new(trigger_id: \"embed-width-trigger\""
    assert_includes styling, "FlatPack::Tooltip::Component.new(text: width_label"
    assert_includes styling, 'id: "embed-width-trigger"'
    assert_includes styling, 'icon: "arrows-right-left"'
    assert_includes styling, "icon_only: true"
    assert_includes styling, "round: true"
    assert_includes styling, "size: :lg"
    assert_equal 3, styling.scan("size: :lg").size
    refute_includes styling, 'class: "rounded-full"'
    refute_includes styling, "rounded-full"
    assert_includes styling, 'default: "Width"'
    assert_includes styling, "FlatPack::Notice::Component.new("
    assert_includes styling, "style: :info"
    assert_includes styling, "FlatPack::Alert::Component.new("
    assert_includes styling, "style: :danger"
    assert_includes styling, "human_attribute_name"
    assert_includes styling, "FlatPack::Heading::Component.new("
    assert_includes styling, "level: 3"
    refute_includes styling, "border-amber"
    refute_includes styling, ".humanize"
    refute_includes styling, '<h3 class="text-sm font-semibold">'
    assert_includes styling, "FlatPack::Tabs::Component.new("
    assert_includes styling, "variant: :underline"
    assert_includes styling, 'default: "Auto"'
    assert_includes styling, 'default: "Custom"'
    assert_includes styling, 'id: "style-width-auto"'
    assert_includes styling, 'id: "style-width-custom"'
    assert_includes styling, 'default: "% or px"'
    assert_includes styling, 'name="embed[sizing][width]"'
    assert_includes styling, 'name="embed[sizing][height]"'
    assert_includes styling, 'value="auto"'
    assert_includes styling, "default_color: reset_color"
    assert_includes styling, "default_font: reset_font_css"
    assert_includes styling, 'data-controller~="flat-pack--color-swatch"'
    assert_includes styling, 'data-controller~="flat-pack--font-swatch"'
    assert_includes styling, 'new CustomEvent("color-swatch:reset"'
    assert_includes styling, "{value: defaultColor}"
    assert_includes styling, 'colorValue.startsWith("var(")'
    assert_includes styling, "root.style.removeProperty(cssTarget)"
    refute_includes styling, '"#000000"'
    assert_includes styling, 'theme_color = css_variable.present? ? "var(#{css_variable})" : nil'
    assert_includes styling, "starting_color.presence || resolved_value.presence || theme_color"
    assert_includes styling, "resolved_value.presence || default_value.presence || theme_color"
    refute_includes styling, '|| "#000000"'
    assert_includes styling, 'new CustomEvent("font-swatch:reset"'
    assert_includes styling, "detail: {value: defaultFont}"
    refute_includes styling, "querySelector('input[type=\"color\"]')"
    refute_includes styling, "picker.value"
    refute_includes styling, 'data-flat-pack--font-swatch-target="input"'
    refute_includes styling, 'data-flat-pack--font-swatch-target="swatch"'
    refute_includes styling, 'data-flat-pack--font-swatch-target="option"'
    refute_includes styling, 'data-flat-pack--font-swatch-target="trigger"'
    refute_includes styling, 'new CustomEvent("font-swatch:change"'
    assert_includes styling, 'id: "embed_appearance_font_family"'
    assert_includes styling, 'id="embed-styling-preview"'
    assert_includes styling, "recording_studio_embeddable_management_embed_document_path(@embed)"
    assert_includes styling, 'style="width: <%= @preview_width %>; height: auto; min-height: 20rem; max-width: 100%;"'
    assert_includes styling, "selectStyleWidthMode"
    refute_includes styling, "data-style-width-controls"
    refute_includes styling, "data-style-custom-width="
    refute_includes styling, "variant: :pills"
    refute_includes styling, "ChipGroup"
    refute_includes styling, "ButtonGroup"
    refute_includes styling, "SegmentedButtons"
    refute_includes styling, "style_width_mode"
    refute_includes styling, "FlatPack::Chip::"
    refute_includes styling, 'text: "Full"'
    refute_includes styling, 'text: "Readable"'
    refute_includes styling, 'text: "Compact"'
    refute_includes styling, "WidthPresets"
    refute_includes styling, "width_preset"
    refute_includes styling, 'title: "Styling"'
    assert_includes styling, "FlatPack::Select::Component"
    assert_includes styling, "recording-studio-embeddable--style-source"
    refute_includes styling, "RadioGroup"
    refute_includes styling, "SegmentedButtons"
    refute_includes styling, "overflow-x-auto"
    refute_includes styling, "data-styling-color-swatch"
    refute_includes styling, "data-color-picker-trigger-name"
    refute_includes styling, "padding_scale"
    refute_includes styling, "radius_scale"
    refute_includes styling, "Embed overrides"
    refute_includes styling, 'text: "Preview"'
    refute_includes styling, 'value="320px"'
    refute_includes styling, 'label: "Height"'
    refute_includes styling, "iframe width"
    refute_includes styling, "Iframe"

    font_swatch_index = styling.index("FlatPack::FontSwatch::Component")
    color_swatch_index = styling.index("FlatPack::ColorSwatch::Component")
    width_trigger_index = styling.index('id: "embed-width-trigger"')
    popover_index = styling.index("data-style-width-popover")
    auto_tab_index = styling.index('id: "style-width-auto"')
    custom_tab_index = styling.index('id: "style-width-custom"')
    field_index = styling.index("style_custom_width_input")
    preview_index = styling.index('id="embed-styling-preview"')
    assert font_swatch_index, "expected FontSwatch on Style screen"
    assert color_swatch_index, "expected ColorSwatch on Style screen"
    assert width_trigger_index, "expected width Button on Style screen"
    assert popover_index, "expected width popover on Style screen"
    assert auto_tab_index, "expected Auto tab on Style screen"
    assert custom_tab_index, "expected Custom tab on Style screen"
    assert field_index, "expected CSS width field on Style screen"
    assert preview_index, "expected live preview on Style screen"
    assert_operator font_swatch_index, :<, width_trigger_index
    assert_operator width_trigger_index, :<, color_swatch_index
    assert_operator popover_index, :<, auto_tab_index
    assert_operator auto_tab_index, :<, custom_tab_index
    assert_operator custom_tab_index, :<, field_index
    save_index = styling.index('default: "Save"')
    assert save_index, "expected Save on Style screen"
    assert_operator color_swatch_index, :<, save_index
    assert_operator save_index, :<, preview_index
    assert_operator field_index, :<, preview_index
    auto_panel = styling[auto_tab_index...custom_tab_index]
    refute_includes auto_panel, "TextInput"
    refute_includes auto_panel, "help_text"

    assert_includes stats, 'default: "Stats"'
    assert_includes stats, "render_recording_studio_admin_screen(@screen)"
    assert_includes stats, 'render "stats_fallback"'
    assert_includes stats, "inline_embed_stats_screen_available?"
    assert_includes stats_fallback, 'default: "Apply"), style: :primary'
    assert_includes stats_fallback, "FlatPack::Card::Component.new(padding: :none)"
    assert_includes stats_fallback, "card.header"
    assert_includes stats_fallback, "FlatPack::Text::Component.new("
    assert_includes stats_fallback, "style: :muted"
    assert_includes stats_fallback, "FlatPack::Heading::Component.new("
    assert_includes stats_fallback, "level: 2,"
    assert_includes stats_fallback, "size: :sm"
    refute_includes stats_fallback, "overflow-hidden rounded-lg border"
    refute_includes stats_fallback, '<h2 class="text-sm font-semibold'
    refute_includes stats_fallback, "Embed Stats"
    assert_includes stats_fallback, "FlatPack::Table::Component.new("
    assert_includes stats_fallback, "data: @stats_geo_rows"
    assert_includes stats_fallback, "dividers: true"
    assert_includes stats_fallback, "style: :plain"
    assert_includes stats_fallback, 'default: "Country"'
    assert_includes stats_fallback, 'default: "Unique views"'
    assert_includes stats_fallback, 'default: "Human views"'
    assert_includes stats_fallback, 'default: "Bot views"'
    assert_includes stats_fallback, 'default: "Unknown"'
    assert_includes stats_fallback, 'default: "No geo access data for this filter and date range."'
    refute_includes stats_fallback, "<table class="
    refute_includes stats_fallback, "<thead>"
    refute_includes stats_fallback, "<tbody>"
  end

  def test_styling_actions_are_one_row_of_separate_buttons
    source = File.read(
      File.expand_path("../app/views/recording_studio_embeddable/management/embeds/styling.html.erb", __dir__)
    )

    assert_includes source, 'class="flex flex-wrap items-center gap-3"'
    assert_includes source, 'default: "Save"'
    assert_includes source, "style: :primary"
    assert_includes source, 'default: "Reset"'
    refute_includes source, 'text: "Preview"'
    refute_includes source, "ButtonGroup"
    refute_includes source, "flex-col items-start"
    refute_includes source, "styling-save-button"
  end

  def test_default_management_authorizer_requires_edit_on_the_recording
    stub = nil
    authorizer = RecordingStudioEmbeddable::Configuration.new.management_authorizer

    assert_includes authorizer.parameters, %i[keyreq controller]
    assert_includes authorizer.parameters, %i[keyreq recording]

    recording = Object.new
    actor = Object.new
    controller = Object.new
    controller.define_singleton_method(:current_user) { actor }
    calls = []
    stub = Module.new do
      define_singleton_method(:authorized?) do |actor:, recording:, role:|
        calls << { actor: actor, recording: recording, role: role }
        role == :edit
      end
    end

    Object.const_set(:RecordingStudioAccessible, stub)
    assert authorizer.call(controller: controller, recording: recording)
    assert_equal [{ actor: actor, recording: recording, role: :edit }], calls
    refute authorizer.call(controller: controller, recording: nil)

    controller.define_singleton_method(:current_user) { nil }
    refute authorizer.call(controller: controller, recording: recording)
  ensure
    if defined?(RecordingStudioAccessible) && RecordingStudioAccessible.equal?(stub)
      Object.send(:remove_const, :RecordingStudioAccessible)
    end
  end

  def test_management_path_delegates_to_the_mounted_route_helper
    helper_source = File.read(
      File.expand_path("../app/helpers/recording_studio_embeddable/management_modal_helper.rb", __dir__)
    )
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_embeddable/install/templates/recording_studio_embeddable_initializer.rb",
        __dir__
      )
    )

    refute_includes helper_source, "script_name"
    refute_includes helper_source, 'return "".html_safe if embed.blank?'
    assert_includes helper_source, "recording_studio_embeddable_management_path"
    assert_includes helper_source, 'turbo_prefetch: "false"'
    assert_includes template, "|controller:, recording:|"
    assert_includes template, "role: :edit"

    recording = Struct.new(:id).new("rec-1")
    helper = Object.new.extend(RecordingStudioEmbeddable::ManagementModalHelper)
    helper.define_singleton_method(:management_recording_embed_path) do |record, **options|
      "path:#{record.id}:#{options[:tab]}:#{options[:variant]}"
    end
    helper.define_singleton_method(:management_recording_embed_url) do |record, **options|
      "url:#{record.id}:#{options[:tab]}"
    end

    assert_equal "path:rec-1:settings:modal",
                 helper.recording_studio_embeddable_management_path(recording, tab: :settings, variant: "modal")
    assert_equal "url:rec-1:edit",
                 helper.recording_studio_embeddable_management_url(recording, tab: :edit)
    assert_equal "path:rec-1::",
                 helper.recording_studio_embeddable_management_path(recording)
  end

  def test_font_family_token_passes_through_css_stacks
    stack = "ui-serif, Georgia, serif"

    assert_equal stack, RecordingStudioEmbeddable::Styling::Tokens.resolve_font_family_css(stack)
    assert_equal stack, RecordingStudioEmbeddable::Styling::Tokens.font_swatch_css_for("serif")
    assert_equal "Sans", RecordingStudioEmbeddable::Styling::Tokens.font_swatch_label_for("sans")
    assert_equal "Serif", RecordingStudioEmbeddable::Styling::Tokens.font_swatch_label_for(stack)
  end
end
