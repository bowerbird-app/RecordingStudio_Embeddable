# frozen_string_literal: true

module RecordingStudioEmbeddable
  class Configuration
    attr_accessor(
      :allowed_embedder_domains,
      :blocked_embedder_domains,
      :public_embeds_enabled,
      :renderer_resolver,
      :embed_renderer_resolver,
      :theme_resolver,
      :require_publishable,
      :embed_url_strategy,
      :artifacts_enabled,
      :allowed_embed_modes,
      :default_embed_mode,
      :fallback_to_publishable_renderer,
      :require_domain_allowlist,
      :allow_any_domain,
      :default_sizing,
      :rate_limiter,
      :redis,
      :rate_limit,
      :rate_limit_window,
      :per_ip_rate_limit,
      :per_ip_rate_limit_window,
      :invalid_token_rate_limit,
      :invalid_token_rate_limit_window,
      :invalid_token_log_sample_rate,
      :rate_limit_fail_closed,
      :rate_limiting_enabled,
      :cache_policy,
      :cache_mode,
      :public_embed_cache_control,
      :allow_custom_styling,
      :view_logging_enabled,
      :async_view_logging,
      :view_logging_mode,
      :view_logging_queue,
      :view_log_success_sample_rate,
      :view_log_blocked_sample_rate,
      :view_log_error_sample_rate,
      :view_log_raw_ip,
      :view_log_raw_user_agent,
      :view_log_raw_referer,
      :view_log_salt,
      :view_summary_enabled,
      :bot_detector,
      :management_authorizer,
      :tab_gate,
      :token_bytes,
      :prune_views_after,
      :cdn_publish_queue,
      :cdn_withhold_snippet_until_published,
      :cdn_variant_retry_wait,
      :cdn_storage,
      :cdn_purger,
      :floating_icon_hosts,
      :public_url_host,
      :mail_from,
      :send_to_developer_rate_limit,
      :send_to_developer_rate_limit_window
    )
    attr_reader :layout, :floating_defaults

    def initialize
      @allowed_embedder_domains = []
      @blocked_embedder_domains = []
      @public_embeds_enabled = true
      @renderer_resolver = nil
      @embed_renderer_resolver = nil
      # Callable as call(recording:, embed:). Returns style tokens for the
      # declared embed-style keys, plus an optional source label and URL:
      # { tokens:, label:, url: }. Nil, or a blank return, leaves recordable
      # defaults in place.
      @theme_resolver = nil
      @require_publishable = true
      @embed_url_strategy = :dedicated
      # Host-wide Artifacts/CDN usage switch. The Artifacts gem stays installed;
      # when off, partner URLs stay on the Rails mount and no publish/purge jobs
      # are enqueued (R2 objects are left alone).
      @artifacts_enabled = false
      @allowed_embed_modes = %i[iframe oembed]
      @default_embed_mode = :iframe
      @fallback_to_publishable_renderer = false
      @require_domain_allowlist = true
      @allow_any_domain = false
      @default_sizing = {
        "mode" => "responsive",
        "aspect_ratio" => "16:9",
        "width" => "100%",
        "height" => "auto",
        "max_width" => 1200,
        "min_height" => 320
      }
      @rate_limiter = :null
      @redis = nil
      @rate_limit = 120
      @rate_limit_window = 60
      # All public embed requests from one IP, checked before the token lookup.
      @per_ip_rate_limit = 600
      @per_ip_rate_limit_window = 60
      # Unknown, disabled, and denied tokens. Stricter than the per-IP budget.
      @invalid_token_rate_limit = 30
      @invalid_token_rate_limit_window = 60
      # Sampled logger line for rejected public embeds. 0 logs nothing.
      @invalid_token_log_sample_rate = 0.01
      @rate_limit_fail_closed = false
      @rate_limiting_enabled = true
      @cache_policy = { public: true, max_age: 300, stale_while_revalidate: 60 }
      @cache_mode = :http_validation
      @public_embed_cache_control = "public, max-age=300, stale-while-revalidate=60"
      @allow_custom_styling = true
      @view_logging_enabled = true
      @async_view_logging = true
      @view_logging_mode = :async
      @view_logging_queue = :low_priority
      @view_log_success_sample_rate = 1.0
      @view_log_blocked_sample_rate = 1.0
      @view_log_error_sample_rate = 1.0
      @view_log_raw_ip = false
      @view_log_raw_user_agent = false
      @view_log_raw_referer = false
      @view_log_salt = nil
      @view_summary_enabled = true
      @bot_detector = nil
      # Called as call(controller:, recording:) for every management action.
      # True only when the actor may edit that parent recording. False, or a
      # raised error, is a 404. Hosts that resolve a different actor should
      # read that actor here and still check :edit.
      @management_authorizer = lambda { |controller:, recording:|
        next false unless controller.respond_to?(:current_user, true)

        actor = controller.send(:current_user)
        next false if actor.blank? || recording.blank?
        next false unless defined?(RecordingStudioAccessible)

        RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :edit)
      }
      # Called as call(screen:, controller:, recording:) for :stats and :styling.
      # true or nil leaves the tab open. false locks it with the default copy.
      # A hash { message:, upgrade_url:, upgrade_label: } locks it with host copy
      # and an Upgrade button. The gem does not know what a plan is.
      @tab_gate = ->(**) { true }
      @token_bytes = 24
      @prune_views_after = 90.respond_to?(:days) ? 90.days : 90 * 24 * 60 * 60
      @cdn_publish_queue = :default
      @cdn_withhold_snippet_until_published = false
      @cdn_variant_retry_wait = 15.respond_to?(:seconds) ? 15.seconds : 15
      @cdn_storage = nil
      @cdn_purger = nil
      # Hosts that may supply a launcher icon. Attachable direct URLs on the
      # parent recording are allowed as well. Anything else is rejected.
      @floating_icon_hosts = []
      # Protocol + host for Rails-mount embed_code / embed_public_url when the
      # caller does not pass host:. Blank falls through to Rails URL options.
      @public_url_host = nil
      # From address for Send to developer. A callable is called and must return
      # a string. Blank uses the host ActionMailer default, including a callable.
      @mail_from = nil
      @send_to_developer_rate_limit = 10
      @send_to_developer_rate_limit_window = 3600
      # App-wide launcher spacing, panel size, icon, and management label.
      # A type can override these with floating_options: on Embeddable.to.
      # Optional sandbox and allow on either hash set the popup iframe.
      # Those two keys are checked here, when the hash is assigned.
      # Omit both and widget.js keeps its built-in sandbox and no allow attribute.
      # Not editable per embed. +label+ is the word on the management screen.
      self.floating_defaults = {
        "edge_spacing" => 20,
        "popup_width" => 380,
        "popup_height" => 560,
        "icon_url" => nil,
        "label" => "Floating button"
      }
      # nil falls through to RecordingStudio.configuration.layout, then the core default.
      @layout = nil
    end

    def layout=(value)
      @layout = RecordingStudio::Layout.accept(value)
    end

    def floating_defaults=(value)
      @floating_defaults = Floating::PopupFrame.normalize_layer(value, name: "floating_defaults")
    end

    def merge!(hash)
      return unless hash.respond_to?(:each)

      hash.each do |key, value|
        setter = "#{key}="
        public_send(setter, value) if respond_to?(setter)
      end
    end

    def to_h
      {
        allowed_embedder_domains: allowed_embedder_domains,
        blocked_embedder_domains: blocked_embedder_domains,
        public_embeds_enabled: public_embeds_enabled,
        require_publishable: require_publishable,
        embed_url_strategy: embed_url_strategy,
        artifacts_enabled: artifacts_enabled,
        allowed_embed_modes: allowed_embed_modes,
        default_embed_mode: default_embed_mode,
        require_domain_allowlist: require_domain_allowlist,
        allow_any_domain: allow_any_domain,
        rate_limiter: rate_limiter,
        redis: redis,
        rate_limit: rate_limit,
        rate_limit_window: rate_limit_window,
        per_ip_rate_limit: per_ip_rate_limit,
        per_ip_rate_limit_window: per_ip_rate_limit_window,
        invalid_token_rate_limit: invalid_token_rate_limit,
        invalid_token_rate_limit_window: invalid_token_rate_limit_window,
        invalid_token_log_sample_rate: invalid_token_log_sample_rate,
        rate_limit_fail_closed: rate_limit_fail_closed,
        rate_limiting_enabled: rate_limiting_enabled,
        cache_mode: cache_mode,
        cache_policy: cache_policy,
        allow_custom_styling: allow_custom_styling,
        view_logging_enabled: view_logging_enabled,
        async_view_logging: async_view_logging,
        token_bytes: token_bytes,
        prune_views_after: prune_views_after,
        cdn_withhold_snippet_until_published: cdn_withhold_snippet_until_published,
        floating_icon_hosts: floating_icon_hosts,
        floating_defaults: floating_defaults,
        public_url_host: public_url_host,
        mail_from: mail_from,
        send_to_developer_rate_limit: send_to_developer_rate_limit,
        send_to_developer_rate_limit_window: send_to_developer_rate_limit_window
      }
    end
  end
end
