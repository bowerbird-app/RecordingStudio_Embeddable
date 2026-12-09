# frozen_string_literal: true

require "test_helper"
require "action_controller"

class ApiTest < Minitest::Test
  ActionContext = Struct.new(:recording, :access_grant, :params, keyword_init: true)

  class AccessGrant
    attr_reader :authorized_recordings, :actor

    def initialize(actor: nil)
      @authorized_recordings = []
      @actor = actor
    end

    def authorize!(recording:, role:)
      authorized_recordings << [recording, role]
    end
  end

  FakeEmbed = Struct.new(:sizing, :appearance, :updated_at, :enabled, keyword_init: true) do
    def enabled?
      enabled.nil? || !!enabled
    end
  end

  class MutableEmbed
    attr_accessor :enabled, :sizing, :appearance, :updated_at, :persist_calls

    def initialize(enabled: false, sizing: {}, appearance: {}, updated_at: Time.at(1_700_000_000))
      @enabled = enabled
      @sizing = sizing
      @appearance = appearance
      @updated_at = updated_at
      @persist_calls = 0
    end

    def enabled?
      !!enabled
    end

    def persist_changes
      @persist_calls += 1
      self
    end
  end

  class FakeRecordable
    def self.recording_studio_embeddable_options
      { enabled: true, renderer: "recording_studio_embeddable/embeds/default" }
    end

    def self.model_name = ActiveModel::Name.new(self, nil, "FakePage")
  end

  class ChoicePage < FakeRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "ChoicePage")

    def self.recording_studio_embeddable_options
      {
        embed_style_source: :choice,
        customizable_embed_styles: {
          font_family: { label: "Font", input: :font_select },
          background_color: { label: "Background", input: :color, default: "#ffffff" },
          text_color: { label: "Text", input: :color, default: "#111827" },
          max_width: {
            label: "Max width",
            input: :select,
            choices: [%w[Wide 1200px]],
            default: "1200px"
          }
        }
      }
    end
  end

  class CustomPage < FakeRecordable
    def self.model_name = ActiveModel::Name.new(self, nil, "CustomPage")

    def self.recording_studio_embeddable_options
      {
        embed_style_source: :custom,
        customizable_embed_styles: {
          background_color: { label: "Background", input: :color, default: "#ffffff" }
        }
      }
    end
  end

  class ConfigurableEmbed < MutableEmbed
    attr_reader :allowed_embedder_domains, :blocked_embedder_domains, :popup_url, :floating_enabled

    def initialize(...)
      super
      @allowed_embedder_domains = []
      @blocked_embedder_domains = []
      @popup_url = nil
      @floating_enabled = false
    end

    def allowed_domains
      allowed_embedder_domains
    end

    def blocked_domains
      blocked_embedder_domains
    end

    def allowed_embedder_domains=(value)
      @allowed_embedder_domains = Array(value)
    end

    def blocked_embedder_domains=(value)
      @blocked_embedder_domains = Array(value)
    end
  end

  FakeRecording = Struct.new(:recordable, :updated_at, :embed, :embeddable, keyword_init: true) do
    def embeddable?
      embeddable.nil? || embeddable
    end

    def ensure_embed!(actor: nil, **)
      @ensure_embed_actors ||= []
      @ensure_embed_actors << actor
      self.embed ||= MutableEmbed.new
    end

    def ensure_embed_actors
      @ensure_embed_actors || []
    end

    def embed_code(**)
      @embed_code_calls ||= 0
      @embed_code_calls += 1
      defined?(@embed_code) ? @embed_code : "<iframe src=\"https://example.com/embed\"></iframe>"
    end

    def embed_code_calls
      @embed_code_calls || 0
    end

    attr_writer :embed_code
  end

  class FakeRenderer
    def render(**)
      "<p>payload</p>"
    end
  end

  def setup
    RecordingStudioEmbeddable.reset_configuration!
    @original_renderer = ActionController::Base.method(:renderer)
    ActionController::Base.instance_variable_set(:@payload_test_renderer, FakeRenderer.new)
    ActionController::Base.define_singleton_method(:renderer) { @payload_test_renderer }
  end

  def teardown
    ActionController::Base.define_singleton_method(:renderer, @original_renderer)
    ActionController::Base.remove_instance_variable(:@payload_test_renderer) if
      ActionController::Base.instance_variable_defined?(:@payload_test_renderer)
    Object.send(:remove_const, :RecordingStudioApi) if Object.const_defined?(:RecordingStudioApi, false)
    RecordingStudioEmbeddable::Api::OpenapiOverrides.reset!
  end

  def test_descriptor_matches_embed_capability_action
    descriptor = RecordingStudioEmbeddable::Api.descriptor

    assert_equal :embed, descriptor[:name]
    assert_equal :embeddable, descriptor[:capability]
    assert_equal :get, descriptor[:http_verb]
    assert_equal :member, descriptor[:scope]
    assert_equal :view, descriptor[:required_role]
    assert_equal "RecordingStudioEmbeddable::Api::EmbedRecording", descriptor[:handler]
  end

  def test_enable_embed_descriptor_matches_edit_member_action
    descriptor = RecordingStudioEmbeddable::Api.enable_embed_descriptor

    assert_equal :enable_embed, descriptor[:name]
    assert_equal :embeddable, descriptor[:capability]
    assert_equal :post, descriptor[:http_verb]
    assert_equal :member, descriptor[:scope]
    assert_equal :edit, descriptor[:required_role]
    assert_equal "RecordingStudioEmbeddable::Api::EnableEmbedRecording", descriptor[:handler]
  end

  def test_disable_embed_descriptor_matches_edit_member_action
    descriptor = RecordingStudioEmbeddable::Api.disable_embed_descriptor

    assert_equal :disable_embed, descriptor[:name]
    assert_equal :embeddable, descriptor[:capability]
    assert_equal :post, descriptor[:http_verb]
    assert_equal :member, descriptor[:scope]
    assert_equal :edit, descriptor[:required_role]
    assert_equal "RecordingStudioEmbeddable::Api::DisableEmbedRecording", descriptor[:handler]
  end

  def test_registration_is_a_noop_without_recording_studio_api
    refute Object.const_defined?(:RecordingStudioApi, false)

    assert_nil RecordingStudioEmbeddable::Api.register_capability_action!
  end

  def test_registration_registers_embeddable_owned_member_action
    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      registration = registration_named(api, :embed)

      assert_equal :embed, registration.fetch(:name)
      assert_equal :embeddable, registration.fetch(:capability)
      assert_equal :get, registration.fetch(:http_verb)
      assert_equal :member, registration.fetch(:scope)
      assert_equal :view, registration.fetch(:required_role)
      assert_equal RecordingStudioEmbeddable::Api::EmbedRecording, registration.fetch(:handler)
      assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, registration.fetch(:openapi).fetch(:summary)
      assert_equal RecordingStudioEmbeddable::Api::ACTION_RESPONSE_DESCRIPTIONS.fetch("403"),
                   registration.fetch(:openapi).fetch(:responses).fetch("403").fetch(:description)
    end
  end

  def test_registration_registers_enable_embed_on_legacy_api
    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      registration = registration_named(api, :enable_embed)

      assert_equal :enable_embed, registration.fetch(:name)
      assert_equal :embeddable, registration.fetch(:capability)
      assert_equal :post, registration.fetch(:http_verb)
      assert_equal :member, registration.fetch(:scope)
      assert_equal :edit, registration.fetch(:required_role)
      assert_equal RecordingStudioEmbeddable::Api::EnableEmbedRecording, registration.fetch(:handler)
      assert_equal RecordingStudioEmbeddable::Api::ENABLE_EMBED_ACTION_SUMMARY,
                   registration.fetch(:openapi).fetch(:summary)
    end
  end

  def test_registration_registers_disable_embed_on_legacy_api
    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      registration = registration_named(api, :disable_embed)

      assert_equal :disable_embed, registration.fetch(:name)
      assert_equal :embeddable, registration.fetch(:capability)
      assert_equal :post, registration.fetch(:http_verb)
      assert_equal :member, registration.fetch(:scope)
      assert_equal :edit, registration.fetch(:required_role)
      assert_equal RecordingStudioEmbeddable::Api::DisableEmbedRecording, registration.fetch(:handler)
      assert_equal RecordingStudioEmbeddable::Api::DISABLE_EMBED_ACTION_SUMMARY,
                   registration.fetch(:openapi).fetch(:summary)
    end
  end

  def test_registration_does_not_replace_an_existing_embed_action
    with_fake_recording_studio_api(existing_actions: { embed: Object.new }) do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      refute(api.registrations.any? { |registration| registration[:name] == :embed })
      assert registration_named(api, :enable_embed)
      assert registration_named(api, :disable_embed)
    end
  end

  def test_enable_embed_registers_on_public_named_api_only
    with_named_recording_studio_apis do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      embed_apis = registration_apis(api, :embed)
      enable_apis = registration_apis(api, :enable_embed)
      disable_apis = registration_apis(api, :disable_embed)

      assert_equal %i[public operations], embed_apis
      assert_equal %i[public], enable_apis
      assert_equal %i[public], disable_apis
      refute api.registries.dig(:operations, :enable_embed)
      refute api.registries.dig(:operations, :disable_embed)
    end
  end

  def test_override_openapi_applies_to_one_type
    press_center = "RecordingStudioPressCenters::PressCenter"

    RecordingStudioEmbeddable::Api.override_openapi(
      type: press_center,
      action: :embed,
      title: "Embed press center",
      description: "Place this press center on another page."
    )

    press = RecordingStudioEmbeddable::Api.openapi_for(type: press_center, action: :embed)
    page = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :embed)

    assert_equal "Embed press center", press.fetch(:title)
    assert_equal "Place this press center on another page.", press.fetch(:description)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, press.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_RESPONSE_DESCRIPTIONS.fetch("200"),
                 press.fetch(:responses).fetch("200").fetch(:description)
    refute page.key?(:title)
    refute press.key?(:tag_suffix)
    refute page.key?(:tag_suffix)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, page.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, page.fetch(:description)
    assert_equal press.fetch(:responses), page.fetch(:responses)
  end

  def test_override_openapi_stores_tag_suffix_for_openapi_for
    press_center = "RecordingStudioPressCenters::PressCenter"

    RecordingStudioEmbeddable::Api.override_openapi(
      type: press_center,
      action: :embed,
      title: "Embed press center",
      tag_suffix: "Settings"
    )

    press = RecordingStudioEmbeddable::Api.openapi_for(type: press_center, action: :embed)
    page = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :embed)

    assert_equal "Embed press center", press.fetch(:title)
    assert_equal "Settings", press.fetch(:tag_suffix)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, press.fetch(:description)
    refute page.key?(:tag_suffix)
    refute page.key?(:title)
  end

  def test_override_openapi_accepts_tag_suffix_without_title
    RecordingStudioEmbeddable::Api.override_openapi(
      type: "Page",
      action: :embed,
      tag_suffix: "Settings"
    )

    page = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :embed)

    refute page.key?(:title)
    assert_equal "Settings", page.fetch(:tag_suffix)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, page.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, page.fetch(:description)
  end

  def test_override_openapi_keeps_the_default_description_when_omitted
    press_center = Class.new

    RecordingStudioEmbeddable::Api.override_openapi(
      type: press_center,
      action: "embed",
      title: "Embed press center"
    )

    press = RecordingStudioEmbeddable::Api.openapi_for(type: press_center.to_s, action: :embed)

    assert_equal "Embed press center", press.fetch(:title)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, press.fetch(:description)
  end

  def test_override_openapi_rejects_unknown_action_and_blank_title
    RecordingStudioEmbeddable::Api.override_openapi(
      type: "Page",
      action: :enable_embed,
      title: "Enable embed page"
    )
    enabled = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :enable_embed)

    assert_equal "Enable embed page", enabled.fetch(:title)
    assert_equal RecordingStudioEmbeddable::Api::ENABLE_EMBED_ACTION_DESCRIPTION, enabled.fetch(:description)

    RecordingStudioEmbeddable::Api.override_openapi(
      type: "Page",
      action: :disable_embed,
      title: "Disable embed page"
    )
    disabled = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :disable_embed)

    assert_equal "Disable embed page", disabled.fetch(:title)
    assert_equal RecordingStudioEmbeddable::Api::DISABLE_EMBED_ACTION_DESCRIPTION, disabled.fetch(:description)

    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "Page", action: :publish, title: "Publish page")
    end
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "Page", action: 1, title: "Embed page")
    end
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "Page", action: :embed, title: "  ")
    end
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "Page", action: :embed, title: nil)
    end
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "Page", action: :embed)
    end
    error = assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(
        type: "Page",
        action: :embed,
        title: "Embed page",
        summary: "not allowed"
      )
    end
    assert_match(/Unknown OpenAPI override :summary/, error.message)
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.override_openapi(type: "  ", action: :embed, title: "Embed page")
    end
    assert_raises(ArgumentError) do
      RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :publish)
    end

    page = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: :embed)

    refute page.key?(:title)
  end

  def test_registered_openapi_for_is_what_mcp_reads
    press_center = "RecordingStudioPressCenters::PressCenter"

    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!
      RecordingStudioEmbeddable::Api.override_openapi(
        type: press_center,
        action: :embed,
        title: "Embed press center",
        tag_suffix: "Settings"
      )

      registration = registration_named(api, :embed)
      base = registration.fetch(:openapi)
      reader = registration.fetch(:openapi_for)
      press = reader.call(type: press_center, action: :embed)
      page = reader.call(type: "Page", action: :embed)
      merged = base.merge(press)

      refute base.key?(:title)
      refute base.key?(:tag_suffix)
      assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, base.fetch(:summary)
      assert_equal "Embed press center", press.fetch(:title)
      assert_equal "Settings", press.fetch(:tag_suffix)
      assert_equal "Embed press center", merged.fetch(:title)
      assert_equal "Settings", merged.fetch(:tag_suffix)
      assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, merged.fetch(:description)
      assert_equal base.fetch(:responses), merged.fetch(:responses)
      refute page.key?(:title)
      refute page.key?(:tag_suffix)
      assert_equal RecordingStudioEmbeddable::Api.openapi_for(type: press_center, action: :embed), press
    end
  end

  def test_success_response_schema_documents_enabled_and_embed_code
    expected_enabled = { embed: true, enable_embed: true, disable_embed: false }

    %i[embed enable_embed disable_embed].each do |action|
      document = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: action)
      schema = success_schema(document)
      example = schema.fetch(:example)

      assert_equal "object", schema.fetch(:type)
      assert_equal "boolean", schema.dig(:properties, :enabled, :type)
      assert_equal "string", schema.dig(:properties, :embed_code, :type)
      assert_equal %w[enabled embed_code], schema.fetch(:required)
      assert_equal false, schema.fetch(:additionalProperties)
      assert_equal expected_enabled.fetch(action), example.fetch("enabled")
      assert_match(
        %r{\A<iframe src="https://example.com/recording_studio_embeddable/embeds/example-token"},
        example.fetch("embed_code")
      )
      assert_includes example.fetch("embed_code"), 'title="Embedded recording"'
      assert_equal example, success_example(document)
      assert_equal RecordingStudioEmbeddable::Api.response_descriptions_for(action).fetch("200"),
                   document.dig(:responses, "200", :description)
      refute document.dig(:responses, "403").key?(:content)
    end
  end

  def test_override_openapi_keeps_the_success_response_schema
    press_center = "RecordingStudioPressCenters::PressCenter"

    %i[embed enable_embed disable_embed].each do |action|
      RecordingStudioEmbeddable::Api.override_openapi(
        type: press_center,
        action: action,
        title: "#{action} press center"
      )
    end

    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      %i[embed enable_embed disable_embed].each do |action|
        page = RecordingStudioEmbeddable::Api.openapi_for(type: "Page", action: action)
        press = RecordingStudioEmbeddable::Api.openapi_for(type: press_center, action: action)
        registration = registration_named(api, action)
        registered = registration.fetch(:openapi)
        typed = registration.fetch(:openapi_for).call(type: press_center, action: action)

        assert_equal "#{action} press center", press.fetch(:title)
        assert_equal "#{action} press center", typed.fetch(:title)
        refute page.key?(:title)
        refute registered.key?(:title)
        assert_equal success_schema(page), success_schema(press)
        assert_equal success_schema(page), success_schema(registered)
        assert_equal success_schema(page), success_schema(registered.merge(typed))
        assert_equal success_example(page), success_example(press)
      end
    end
  end

  def test_handler_returns_payload_hash_without_capture_view
    called = false
    original = RecordingStudioEmbeddable::Services::CaptureView.method(:call)
    RecordingStudioEmbeddable::Services::CaptureView.define_singleton_method(:call) do |**|
      called = true
    end

    access_grant = AccessGrant.new
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: FakeEmbed.new(
        sizing: { "width" => "100%", "height" => "auto" },
        appearance: {},
        updated_at: Time.at(1_700_000_000)
      )
    )

    with_fake_recording_studio_api do
      hash = RecordingStudioEmbeddable::Api::EmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: access_grant, params: {})
      )

      assert_equal true, hash.fetch("enabled")
      assert_equal "<iframe src=\"https://example.com/embed\"></iframe>", hash.fetch("embed_code")
      refute hash.key?("html")
      refute hash.key?("schema_version")
      refute hash.key?("configuration")
      refute hash.key?("sdk")
      assert_equal 1, recording.embed_code_calls
      assert_equal [[recording, :view]], access_grant.authorized_recordings
      refute called
    end
  ensure
    RecordingStudioEmbeddable::Services::CaptureView.define_singleton_method(:call, original) if original
  end

  def test_handler_returns_embed_code_when_cdn_withhold_leaves_it_empty
    rendered = false
    original = RecordingStudioEmbeddable::RenderPayload.method(:call)
    RecordingStudioEmbeddable::RenderPayload.define_singleton_method(:call) do |**kwargs|
      rendered = true
      original.call(**kwargs)
    end

    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: FakeEmbed.new(enabled: true, sizing: {}, appearance: {}, updated_at: Time.at(1_700_000_000))
    )
    recording.embed_code = ""

    with_fake_recording_studio_api do
      hash = RecordingStudioEmbeddable::Api::EmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
      )

      assert_equal true, hash.fetch("enabled")
      assert_equal "", hash.fetch("embed_code")
      refute rendered
    end
  ensure
    RecordingStudioEmbeddable::RenderPayload.define_singleton_method(:call, original) if original
  end

  def test_handler_rejects_missing_embed_without_creating_one
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: nil
    )
    created = false
    recording.define_singleton_method(:ensure_embed!) do |**|
      created = true
      FakeEmbed.new
    end

    with_fake_recording_studio_api do
      error = assert_raises(RecordingStudioApi::NotFoundError) do
        RecordingStudioEmbeddable::Api::EmbedRecording.call(
          ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
        )
      end

      assert_match(/isn't set up for this recording yet/i, error.message)
      assert_match(/enable_embed/i, error.message)
      assert_match(/open the Embed screen once/i, error.message)
      refute_match(/press center/i, error.message)
      refute created
    end
  end

  def test_enable_embed_handler_authorizes_edit_and_returns_payload
    actor = Object.new
    access_grant = AccessGrant.new(actor: actor)
    embed = MutableEmbed.new(enabled: false)
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: embed
    )

    with_fake_recording_studio_api do
      hash = RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: access_grant, params: {})
      )

      assert_equal true, embed.enabled
      assert_equal 1, embed.persist_calls
      assert_equal [actor], recording.ensure_embed_actors
      assert_equal [[recording, :edit]], access_grant.authorized_recordings
      assert_equal true, hash.fetch("enabled")
      assert_equal "<iframe src=\"https://example.com/embed\"></iframe>", hash.fetch("embed_code")
      refute hash.key?("html")
    end
  end

  def test_enable_embed_handler_is_idempotent_when_already_enabled
    embed = MutableEmbed.new(enabled: true)
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: embed
    )

    with_fake_recording_studio_api do
      RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
      )
      RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
      )
    end

    assert_equal true, embed.enabled
    assert_equal 0, embed.persist_calls
    assert_equal 2, recording.ensure_embed_actors.size
  end

  def test_disable_embed_handler_authorizes_edit_and_returns_payload
    actor = Object.new
    access_grant = AccessGrant.new(actor: actor)
    embed = MutableEmbed.new(enabled: true)
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: embed
    )
    created = false
    recording.define_singleton_method(:ensure_embed!) do |**|
      created = true
      embed
    end

    with_fake_recording_studio_api do
      hash = RecordingStudioEmbeddable::Api::DisableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: access_grant, params: {})
      )

      assert_equal false, embed.enabled
      assert_equal 1, embed.persist_calls
      refute created
      assert_equal [[recording, :edit]], access_grant.authorized_recordings
      assert_equal false, hash.fetch("enabled")
      assert_equal "<iframe src=\"https://example.com/embed\"></iframe>", hash.fetch("embed_code")
      refute hash.key?("html")
    end
  end

  def test_disable_embed_handler_is_idempotent_when_already_disabled
    embed = MutableEmbed.new(enabled: false)
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: embed
    )

    with_fake_recording_studio_api do
      RecordingStudioEmbeddable::Api::DisableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
      )
      RecordingStudioEmbeddable::Api::DisableEmbedRecording.call(
        ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
      )
    end

    assert_equal false, embed.enabled
    assert_equal 0, embed.persist_calls
  end

  def test_disable_embed_handler_rejects_missing_embed_without_creating_one
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: nil
    )
    created = false
    recording.define_singleton_method(:ensure_embed!) do |**|
      created = true
      MutableEmbed.new
    end

    with_fake_recording_studio_api do
      error = assert_raises(RecordingStudioApi::NotFoundError) do
        RecordingStudioEmbeddable::Api::DisableEmbedRecording.call(
          ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
        )
      end

      assert_match(/isn't set up for this recording yet/i, error.message)
      assert_match(/no embed to turn off/i, error.message)
      refute created
    end
  end

  def test_enable_embed_handler_rejects_a_recording_that_is_not_embeddable
    created = false
    recording = FakeRecording.new(
      recordable: FakeRecordable.new,
      updated_at: Time.at(1_700_000_000),
      embed: nil,
      embeddable: false
    )
    recording.define_singleton_method(:ensure_embed!) do |**|
      created = true
      raise "should not create"
    end

    with_fake_recording_studio_api do
      error = assert_raises(RecordingStudioApi::NotFoundError) do
        RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
          ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: {})
        )
      end

      assert_match(/not embeddable/i, error.message)
      refute created
    end
  end

  def test_enable_embed_registers_an_input_contract
    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      registration = registration_named(api, :enable_embed)
      contract = registration.fetch(:input_contract)

      assert_equal true, contract.fetch(:reject_unknown)
      assert_equal RecordingStudioEmbeddable::Api::EmbedConfiguration::FIELDS.sort, contract.fetch(:fields).keys.sort
      refute_includes contract.fetch(:fields).keys, :height
      refute registration_named(api, :embed).key?(:input_contract)
      refute registration_named(api, :disable_embed).key?(:input_contract)
      refute registration_named(api, :embed).key?(:input_contract_for)
      refute registration_named(api, :disable_embed).key?(:input_contract_for)

      assert registration.fetch(:input_contract_for).respond_to?(:call)
    end
  end

  def test_enable_embed_input_contract_follows_the_recordable
    with_fake_recording_studio_api do |api|
      RecordingStudioEmbeddable::Api.register_capability_action!

      resolver = registration_named(api, :enable_embed).fetch(:input_contract_for)
      plain = resolver.call(type: FakeRecordable)
      choice = resolver.call(type: ChoicePage)

      assert_equal %i[width allowed_embedder_domains blocked_embedder_domains], plain.fetch(:fields).keys
      assert_equal true, plain.fetch(:reject_unknown)
      refute plain.fetch(:fields).key?(:colours)
      assert_equal %w[custom inherit], choice.dig(:fields, :style_source, :enum)
      assert_equal %i[background_color text_color], choice.dig(:fields, :colours, :properties).keys
      assert_equal choice.fetch(:fields).keys, resolver.call(type: "ApiTest::ChoicePage").fetch(:fields).keys
      assert_nil resolver.call(type: "Missing::Recordable")
      assert_nil resolver.call(type: String)
    end
  end

  def test_enable_embed_omits_the_per_type_contract_on_an_older_api
    with_fake_recording_studio_api do |api|
      api.const_set(:ActionRegistration, Class.new)
      RecordingStudioEmbeddable::Api.register_capability_action!

      registration = registration_named(api, :enable_embed)

      assert registration.key?(:input_contract)
      refute registration.key?(:input_contract_for)
    end
  end

  def test_enable_embed_request_schema_follows_the_recordable_and_keeps_the_success_schema
    RecordingStudioEmbeddable::Api.override_openapi(
      type: ChoicePage,
      action: :enable_embed,
      title: "Update embedded page"
    )

    document = RecordingStudioEmbeddable::Api.openapi_for(type: ChoicePage, action: :enable_embed)
    schema = document.dig(:request_body, :content, "application/json", :schema)
    properties = schema.fetch(:properties)
    success = success_schema(document)

    assert_equal "Update embedded page", document.fetch(:title)
    assert_equal false, schema.fetch(:additionalProperties)
    assert_equal %w[custom inherit], properties.dig(:style_source, :enum)
    assert_equal "string", properties.dig(:colours, :properties, :background_color, :type)
    refute properties.dig(:colours, :properties).key?(:max_width)
    assert_equal false, properties.dig(:colours, :additionalProperties)
    refute properties.key?(:height)
    assert_equal "boolean", success.dig(:properties, :enabled, :type)
    assert_equal %w[enabled embed_code], success.fetch(:required)
    assert_equal(
      RecordingStudioEmbeddable::Api::EmbedConfiguration.contract_for(type: ChoicePage).fetch(:fields).keys,
      properties.keys
    )

    custom = RecordingStudioEmbeddable::Api.openapi_for(type: CustomPage, action: :enable_embed)
    custom_properties = custom.dig(:request_body, :content, "application/json", :schema, :properties)

    refute custom_properties.key?(:style_source)
    refute custom_properties.key?(:font)
    assert custom_properties.key?(:colours)
    assert_equal %i[background_color], custom_properties.dig(:colours, :properties).keys

    plain = RecordingStudioEmbeddable::Api.openapi_for(type: FakeRecordable, action: :enable_embed)
    plain_properties = plain.dig(:request_body, :content, "application/json", :schema, :properties)

    assert_equal %i[width allowed_embedder_domains blocked_embedder_domains], plain_properties.keys
    assert_equal %w[enabled embed_code], success_schema(plain).fetch(:required)

    generic = RecordingStudioEmbeddable::Api.openapi_for(type: "Missing::Recordable", action: :enable_embed)
    generic_properties = generic.dig(:request_body, :content, "application/json", :schema, :properties)
    generic_colours = generic_properties.fetch(:colours)

    assert generic_properties.key?(:style_source)
    assert generic_properties.key?(:font)
    assert_equal "string", generic_colours.dig(:additionalProperties, :type)
  end

  def test_enable_embed_saves_style_width_and_domains_in_one_write
    embed = ConfigurableEmbed.new(enabled: false, sizing: { "max_width" => "720px" }, appearance: {})
    recording = styled_recording(embed: embed)

    hash = enable_configured_embed(
      recording,
      style_source: "custom",
      font: "sans",
      colours: { background_color: "#abc", text_color: "#111111" },
      width: "80%",
      allowed_embedder_domains: ["https://News.Example.com/path", "*.partner.example"],
      blocked_embedder_domains: ["spam.example"]
    )

    assert_equal true, hash.fetch("enabled")
    assert_equal true, embed.enabled
    assert_equal 1, embed.persist_calls
    assert_equal "custom", embed.appearance["style_source"]
    assert_equal "sans", embed.appearance["font_family"]
    assert_equal "#aabbcc", embed.appearance["background_color"]
    assert_equal "#111111", embed.appearance["text_color"]
    assert_equal "80%", embed.sizing["width"]
    assert_equal "auto", embed.sizing["height"]
    assert_equal "720px", embed.sizing["max_width"]
    assert_equal ["news.example.com", "*.partner.example"], embed.allowed_embedder_domains
    assert_equal ["spam.example"], embed.blocked_embedder_domains
    assert_nil embed.popup_url
    refute embed.floating_enabled
  end

  def test_enable_embed_with_no_inputs_leaves_style_and_domains_unchanged
    embed = ConfigurableEmbed.new(
      enabled: true,
      appearance: { "background_color" => "#112233", "style_source" => "custom" },
      sizing: { "width" => "50%", "height" => "auto" }
    )
    embed.allowed_embedder_domains = ["kept.example"]
    recording = styled_recording(embed: embed)

    enable_configured_embed(recording)

    assert_equal "#112233", embed.appearance["background_color"]
    assert_equal "50%", embed.sizing["width"]
    assert_equal ["kept.example"], embed.allowed_embedder_domains
    assert_equal 0, embed.persist_calls
  end

  def test_enable_embed_rejects_wildcard_all_and_invalid_domains_without_saving
    embed = ConfigurableEmbed.new(enabled: false, appearance: { "text_color" => "#111111" })
    recording = styled_recording(embed: embed)

    error = rejected_enable(recording, allowed_embedder_domains: ["*", "not a domain"])

    assert_includes error.details, "Invalid embedder domain: *"
    assert_includes error.details, "Invalid embedder domain: not a domain"
    assert_equal false, embed.enabled
    assert_equal "#111111", embed.appearance["text_color"]
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_rejects_an_unauthorized_caller_without_saving
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(embed: embed)

    with_fake_recording_studio_api do
      grant = AccessGrant.new
      grant.define_singleton_method(:authorize!) { |**| raise RecordingStudioApi::InvalidActionInputError, "nope" }

      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
          ActionContext.new(
            recording: recording,
            access_grant: grant,
            params: { allowed_embedder_domains: ["news.example.com"] }
          )
        )
      end
    end

    assert_equal false, embed.enabled
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_rejects_an_undeclared_colour_without_saving
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(embed: embed)

    error = rejected_enable(recording, style_source: "custom", colours: { not_a_colour: "#fff" })

    assert_includes error.details, "not_a_colour is not an editable style option"
    assert_equal false, embed.enabled
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_rejects_a_bad_width_and_height_without_saving
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(embed: embed)

    width_error = rejected_enable(recording, style_source: "custom", width: "40rem")
    height_error = rejected_enable(recording, height: "20px", popup_url: "https://example.com")

    assert_includes width_error.details, "width must be auto, a percent, or pixels"
    assert_includes height_error.details, "Unknown parameters: height, popup_url"
    assert_equal false, embed.enabled
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_rejects_undeclared_style_fields_for_a_type_with_no_style_declarations
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(recordable: FakeRecordable.new, embed: embed)

    error = rejected_enable(
      recording,
      style_source: "custom",
      font: "sans",
      colours: { background_color: "#ffffff" }
    )

    assert_includes error.details, "Unknown parameters: colours, font, style_source"
    assert_includes error.details, RecordingStudioEmbeddable::Api::EmbedConfiguration::STYLE_SOURCE_ERROR
    assert_equal false, embed.enabled
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_saves_width_and_domains_for_a_type_with_no_style_declarations
    embed = ConfigurableEmbed.new(enabled: false, sizing: { "height" => "auto" })
    recording = styled_recording(recordable: FakeRecordable.new, embed: embed)

    hash = enable_configured_embed(
      recording,
      width: "640px",
      allowed_embedder_domains: ["press.example"],
      blocked_embedder_domains: ["spam.example"]
    )

    assert_equal true, hash.fetch("enabled")
    assert_equal "640px", embed.sizing["width"]
    assert_equal "auto", embed.sizing["height"]
    assert_equal ["press.example"], embed.allowed_embedder_domains
    assert_equal ["spam.example"], embed.blocked_embedder_domains
    assert_equal 1, embed.persist_calls
    assert_nil embed.popup_url
    refute embed.floating_enabled
  end

  def test_enable_embed_rejects_style_source_unless_the_type_offers_a_choice
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(recordable: CustomPage.new, embed: embed)

    error = rejected_enable(recording, style_source: "inherit", colours: { background_color: "#ffffff" })

    assert_includes error.details, RecordingStudioEmbeddable::Api::EmbedConfiguration::STYLE_SOURCE_ERROR
    assert_equal 0, embed.persist_calls
    assert_empty recording.ensure_embed_actors
  end

  def test_enable_embed_rejects_colours_while_the_style_is_inherit
    embed = ConfigurableEmbed.new(
      enabled: false,
      appearance: { "style_source" => "inherit", "text_color" => "#111111" }
    )
    recording = styled_recording(embed: embed)

    error = rejected_enable(recording, colours: { text_color: "#abcdef" }, width: "80%")

    assert_includes error.details, RecordingStudioEmbeddable::Api::EmbedConfiguration::CUSTOM_STYLE_ERROR
    assert_equal "inherit", embed.appearance["style_source"]
    assert_equal "#111111", embed.appearance["text_color"]
    assert_equal 0, embed.persist_calls
  end

  def test_enable_embed_stores_auto_width_as_100_percent
    embed = ConfigurableEmbed.new(enabled: true, appearance: { "style_source" => "custom" })
    recording = styled_recording(embed: embed)

    enable_configured_embed(recording, width: "auto")

    assert_equal "100%", embed.sizing["width"]
    assert_equal "auto", embed.sizing["height"]
    assert_equal 1, embed.persist_calls
  end

  def test_enable_embed_still_saves_domains_when_custom_styling_is_disabled
    RecordingStudioEmbeddable.configuration.allow_custom_styling = false
    embed = ConfigurableEmbed.new(enabled: false)
    recording = styled_recording(embed: embed)

    style_error = rejected_enable(recording, colours: { background_color: "#ffffff" })

    assert_includes style_error.details, RecordingStudioEmbeddable::Api::EmbedConfiguration::STYLING_DISABLED_ERROR
    assert_equal 0, embed.persist_calls

    enable_configured_embed(recording, allowed_embedder_domains: ["press.example"])

    assert_equal true, embed.enabled
    assert_equal ["press.example"], embed.allowed_embedder_domains
    assert_equal 1, embed.persist_calls
  end

  private

  def styled_recording(recordable: ChoicePage.new, embed: ConfigurableEmbed.new(enabled: false), embeddable: true)
    FakeRecording.new(
      recordable: recordable,
      updated_at: Time.at(1_700_000_000),
      embed: embed,
      embeddable: embeddable
    )
  end

  def enable_configured_embed(recording, params = {})
    with_fake_recording_studio_api do
      call_enable(recording, params)
    end
  end

  def rejected_enable(recording, params = {})
    with_fake_recording_studio_api do
      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        call_enable(recording, params)
      end
    end
  end

  def call_enable(recording, params = {})
    RecordingStudioEmbeddable::Api::EnableEmbedRecording.call(
      ActionContext.new(recording: recording, access_grant: AccessGrant.new, params: params)
    )
  end

  def success_schema(document)
    document.dig(:responses, "200", :content, "application/json", :schema)
  end

  def success_example(document)
    document.dig(:responses, "200", :content, "application/json", :example)
  end

  def registration_named(api, name)
    api.registrations.find { |registration| registration[:name] == name }
  end

  def registration_apis(api, name)
    api.registrations.select { |registration| registration[:name] == name }.map { |r| r[:api] }
  end

  def with_fake_recording_studio_api(existing_actions: {})
    api = Module.new
    api.instance_variable_set(:@existing_actions, existing_actions)
    api.instance_variable_set(:@registrations, [])
    api.define_singleton_method(:capability_action) { |name| @existing_actions[name] }
    api.define_singleton_method(:register_capability_action) do |name, **options|
      @registrations << options.merge(name:)
    end
    api.define_singleton_method(:registrations) { @registrations }
    install_api_errors(api)

    Object.const_set(:RecordingStudioApi, api)
    yield api
  ensure
    Object.send(:remove_const, :RecordingStudioApi) if Object.const_defined?(:RecordingStudioApi, false)
  end

  def with_named_recording_studio_apis(names: %i[public operations])
    api = Module.new
    registries = names.to_h { |name| [name, {}] }
    registrations = []
    config = Object.new
    config.define_singleton_method(:each_api) do |&block|
      names.each do |name|
        definition = Object.new
        definition.define_singleton_method(:name) { name }
        block.call(definition)
      end
    end
    api.define_singleton_method(:configuration) { config }
    api.define_singleton_method(:capability_action) do |name, api: :public|
      registries.dig(api, name)
    end
    api.define_singleton_method(:register_capability_action) do |name, api: :public, **options|
      registrations << options.merge(name:, api:)
      registries[api] ||= {}
      registries[api][name] = options.merge(name:)
    end
    api.define_singleton_method(:registrations) { registrations }
    api.define_singleton_method(:registries) { registries }
    install_api_errors(api)

    Object.const_set(:RecordingStudioApi, api)
    yield api
  ensure
    Object.send(:remove_const, :RecordingStudioApi) if Object.const_defined?(:RecordingStudioApi, false)
  end

  def install_api_errors(api)
    api.const_set(:NotFoundError, Class.new(StandardError))
    api.const_set(:InvalidActionInputError, Class.new(StandardError) do
      attr_reader :details

      def initialize(message, details: [])
        super(message)
        @details = details
      end
    end)
  end
end
