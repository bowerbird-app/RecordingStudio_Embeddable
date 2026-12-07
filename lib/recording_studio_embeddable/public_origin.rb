# frozen_string_literal: true

require "uri"

module RecordingStudioEmbeddable
  # Protocol + host for partner iframe src on the Rails-mount strategy.
  # Lookup: config.public_url_host, then routes.default_url_options, then
  # action_mailer.default_url_options. Returns nil when none of those set a host.
  class PublicOrigin
    def self.call(app: rails_app)
      new(app: app).origin
    end

    def self.url_for(path, host: nil, protocol: nil, app: rails_app)
      return path if path.blank?

      if host.present?
        scheme = (protocol.presence || "https").to_s.delete_suffix("://")
        return "#{scheme}://#{host}#{path}"
      end

      origin = call(app: app)
      return path if origin.blank?

      "#{origin}#{path.start_with?('/') ? path : "/#{path}"}"
    end

    def self.rails_app
      return unless defined?(Rails) && Rails.respond_to?(:application)

      Rails.application
    end

    def initialize(app: self.class.rails_app)
      @app = app
    end

    def origin
      configured = origin_from(RecordingStudioEmbeddable.configuration.public_url_host)
      return configured if configured

      origin_from_options(inherited_url_options)
    end

    private

    attr_reader :app

    def inherited_url_options
      options = route_url_options
      return options if options[:host].present?

      mailer_url_options
    end

    def route_url_options
      return {} if app.nil? || !app.respond_to?(:routes)

      routes = app.routes
      return {} unless routes.respond_to?(:default_url_options)

      raw = routes.default_url_options
      raw.respond_to?(:to_h) ? raw.to_h.symbolize_keys : {}
    end

    def mailer_url_options
      return {} if app.nil? || !app.respond_to?(:config)
      return {} unless app.config.respond_to?(:action_mailer)

      mailer_config = app.config.action_mailer
      return {} unless mailer_config.respond_to?(:default_url_options)

      mailer = mailer_config.default_url_options
      return {} if mailer.blank?

      mailer.to_h.symbolize_keys
    end

    def origin_from_options(options)
      host = options.to_h.symbolize_keys[:host].presence
      return if host.blank?

      protocol = options[:protocol].presence || "https"
      protocol = protocol.to_s.delete_suffix("://")
      port = options[:port]
      standard = protocol == "http" ? 80 : 443
      suffix = port.present? && port.to_i != standard ? ":#{port}" : ""
      "#{protocol}://#{host}#{suffix}"
    end

    def origin_from(value)
      text = value.to_s.strip
      return if text.blank?

      text = "https://#{text}" unless text.include?("://")
      uri = URI.parse(text)
      return if uri.host.blank?

      "#{uri.scheme}://#{uri.host}#{port_suffix(uri)}"
    rescue URI::InvalidURIError
      nil
    end

    def port_suffix(uri)
      standard = uri.scheme == "http" ? 80 : 443
      return "" if uri.port.nil? || uri.port == standard

      ":#{uri.port}"
    end
  end
end
