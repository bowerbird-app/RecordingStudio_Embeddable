# frozen_string_literal: true

RecordingStudioEmbeddable.configure do |config|
  # nil uses RecordingStudio.configuration.layout, then recording_studio/default_layout.
  # false renders no layout. A String names a layout. A callable is call(controller:).
  config.layout = nil
  config.public_embeds_enabled = true
  # Host-wide Artifacts/CDN usage switch (default off). The Artifacts gem is
  # always installed with Embeddable; this only controls whether Embeddable
  # enqueues publish/purge jobs and returns CDN URLs. When false, partner URLs
  # stay on the Rails mount. See docs/CDN.md.
  config.artifacts_enabled = false
  # :dedicated serves App Platform Rails. :cdn publishes iframe HTML via
  # RecordingStudioArtifacts (Cloudflare R2) — partner snippets then use the
  # Artifacts public URL only (never the Rails mount). Only used when
  # artifacts_enabled is true.
  config.embed_url_strategy = :dedicated
  # Origin for Rails-mount embed_code when the caller does not pass host:.
  # A host or a full origin works. Blank falls through to
  # Rails.application.routes.default_url_options, then
  # action_mailer.default_url_options.
  config.public_url_host = nil
  # From address for Send to developer. A callable must return a string.
  # Blank uses ActionMailer::Base.default[:from], and a callable there is called too.
  config.mail_from = nil
  # Sends per signed-in actor per window. The gem does not store recipients.
  # Production needs a real Rails.cache. NullStore allows every send.
  config.send_to_developer_rate_limit = 10
  config.send_to_developer_rate_limit_window = 3600
  config.allowed_embed_modes = %i[iframe oembed]
  config.default_embed_mode = :iframe
  config.allowed_embedder_domains = []
  config.blocked_embedder_domains = []
  config.require_domain_allowlist = true
  config.allow_any_domain = false
  config.require_publishable = true
  config.fallback_to_publishable_renderer = false
  config.rate_limiting_enabled = true
  config.rate_limiter = :rails_cache
  config.rate_limit = 120
  config.rate_limit_window = 60
  # Every public embed request from one IP, before the token lookup.
  config.per_ip_rate_limit = 600
  config.per_ip_rate_limit_window = 60
  # Unknown, disabled, and denied tokens. The next request is 429 with no lookup.
  config.invalid_token_rate_limit = 30
  config.invalid_token_rate_limit_window = 60
  # Sampled logger line for those rejections. 0 logs nothing. Never includes the token.
  config.invalid_token_log_sample_rate = 0.01
  config.rate_limit_fail_closed = false
  config.cache_mode = :http_validation
  config.cache_policy = { public: true, max_age: 300, stale_while_revalidate: 60 }
  # Embed styling inherits your host app's FlatPack theme by default.
  # Declare per-recordable customizable styles with
  # `customizable_embed_styles:` on RecordingStudio::Capabilities::Embeddable.
  config.view_logging_enabled = true
  config.async_view_logging = true
  # 0 writes nothing. 1 writes every public view. 0.1 writes about one in ten.
  # Checked before the row or LogViewJob. Stats scale totals by the stored rate.
  config.view_log_success_sample_rate = 1.0
  config.view_log_raw_ip = false
  config.view_log_raw_user_agent = false
  config.view_log_raw_referer = false
  # Launcher icon URLs must be Attachable direct URLs, or http(s) on these hosts.
  config.floating_icon_hosts = []
  # App-wide launcher spacing, panel size, icon, and management label.
  # A type overrides these with floating_options: on Embeddable.to.
  # People do not edit them per embed. label is the word on that screen.
  # Optional sandbox and allow set the popup iframe. Leave them out to keep
  # sandbox="allow-scripts allow-forms allow-same-origin" and no allow attribute.
  # ChatKit in the popup: sandbox %w[allow-scripts allow-same-origin allow-forms allow-popups],
  # allow "clipboard-write".
  config.floating_defaults = {
    "edge_spacing" => 20,
    "popup_width" => 380,
    "popup_height" => 560,
    "icon_url" => nil,
    "label" => "Floating button"
  }

  # CDN via RecordingStudioArtifacts (only when artifacts_enabled). Host owns
  # ARTIFACT_CDN_* / R2 / DNS. Install Artifacts before enabling.
  config.cdn_withhold_snippet_until_published = false
  config.cdn_publish_queue = :default

  # True only when the actor may edit this parent recording. False, or a
  # raised error, is a 404 on every management action.
  config.management_authorizer = lambda do |controller:, recording:|
    next false unless controller.respond_to?(:current_user, true)

    actor = controller.send(:current_user)
    next false if actor.blank? || recording.blank?
    next false unless defined?(RecordingStudioAccessible)

    RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :edit)
  end

  # call(screen:, controller:, recording:) for :stats and :styling.
  # true or nil opens the tab. false locks it with the default copy.
  # A hash { message:, upgrade_url:, upgrade_label: } locks it with your copy
  # and an Upgrade button. The gem does not know what a plan is.
  # Stats also consults RecordingStudio.check_gate("embeddable.stats").
  # Register a check on that gate to refuse Stats. Leave it unset and Stats stays open.
  config.tab_gate = ->(**) { true }
end
