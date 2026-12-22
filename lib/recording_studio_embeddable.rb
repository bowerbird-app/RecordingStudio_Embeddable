# frozen_string_literal: true

require "recording_studio_embeddable/version"
require "openssl"
require "uri"
require "recording_studio_embeddable/configuration"
require "recording_studio_embeddable/tab_gate"
require "recording_studio_embeddable/management/stats_query"
require "recording_studio_embeddable/recordable"
require "recording_studio_embeddable/capabilities/embeddable"
require "recording_studio_embeddable/styling/tokens"
require "recording_studio_embeddable/styling/width_mode"
require "recording_studio_embeddable/styling/definitions"
require "recording_studio_embeddable/styling/recordable_defaults"
require "recording_studio_embeddable/styling/style_source"
require "recording_studio_embeddable/styling/inherited_theme"
require "recording_studio_embeddable/styling/resolve_theme"
require "recording_studio_embeddable/styling/validate_overrides"
require "recording_studio_embeddable/renderer"
require "recording_studio_embeddable/html_sanitizer"
require "recording_studio_embeddable/browser_payload"
require "recording_studio_embeddable/public_origin"
require "recording_studio_embeddable/recording_methods"
require "recording_studio_embeddable/cache_policy"
require "recording_studio_embeddable/security/domain_list"
require "recording_studio_embeddable/security/domain_policy"
require "recording_studio_embeddable/security/public_access"
require "recording_studio_embeddable/render_payload"
require "recording_studio_embeddable/api"
require "recording_studio_embeddable/cdn"
require "recording_studio_embeddable/services/bot_detector"
require "recording_studio_embeddable/services/normalize_payload"
require "recording_studio_logs"
require "recording_studio_embeddable/logs_registration"
require "recording_studio_embeddable/services/log_view"
require "recording_studio_embeddable/services/capture_view"
require "recording_studio_embeddable/services/google_fonts"
require "recording_studio_embeddable/direct_image_urls"
require "recording_studio_embeddable/published_html_guard"
require "recording_studio_embeddable/services/render_embed_document"
require "recording_studio_embeddable/services/ensure_embed_image_variants"
require "recording_studio_embeddable/services/publish_embed_to_cdn"
require "recording_studio_embeddable/floating/origin"
require "recording_studio_embeddable/floating/schema"
require "recording_studio_embeddable/floating/host_settings"
require "recording_studio_embeddable/floating/capability"
require "recording_studio_embeddable/floating/icon_url"
require "recording_studio_embeddable/floating/colors"
require "recording_studio_embeddable/floating/popup_url"
require "recording_studio_embeddable/floating/popup_frame_tokens"
require "recording_studio_embeddable/floating/popup_frame"
require "recording_studio_embeddable/floating/popup_frame_normalizer"
require "recording_studio_embeddable/floating/public_document"
require "recording_studio_embeddable/floating/launcher_config"
require "recording_studio_embeddable/request_rate_limit"
require "recording_studio_embeddable/send_to_developer"
require "recording_studio_embeddable/public_request_limits"
require "recording_studio_embeddable/floating_widget/csrf_cookie_store"
require "recording_studio_embeddable/floating_widget/interactive"
require "recording_studio_cache"
require "recording_studio_embeddable/rate_limiters/null"
require "recording_studio_embeddable/rate_limiters/rails_cache"
require "recording_studio_embeddable/rate_limiters/redis"
require "recording_studio_embeddable/engine"

begin
  require "recording_studio_artifacts"
rescue LoadError
  # Hard gemspec dependency; LoadError only surfaces in incomplete bundles.
end

module RecordingStudioEmbeddable
  MANAGEMENT_FRAME_ID = "recording_studio_embeddable_management"
  MANAGEMENT_MODAL_ID = "recording-studio-embeddable-management"
  MANAGEMENT_SCREEN_FRAME_ID = "#{MANAGEMENT_MODAL_ID}-screen".freeze
  MANAGEMENT_MODAL_PLACEHOLDER_SRC = "##{MANAGEMENT_MODAL_ID}".freeze
  SEND_TO_DEVELOPER_MODAL_ID = "recording-studio-embeddable-send-to-developer"
  MODAL_VARIANT = "modal"
  STATS_GATE = "embeddable.stats"

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration) if block_given?
    end

    def reset_configuration!
      @configuration = Configuration.new
    end

    def stats_decision(recording:, actor:, **context)
      RecordingStudio.check_gate(STATS_GATE, actor: actor, recording: recording, **context)
    end

    def stats_allowed?(recording:, actor:, **context)
      stats_decision(recording: recording, actor: actor, **context).allowed?
    end
  end
end
