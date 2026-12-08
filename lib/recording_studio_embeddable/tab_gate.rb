# frozen_string_literal: true

module RecordingStudioEmbeddable
  class TabGate
    SCREENS = %i[stats styling].freeze
    COPY_KEYS = %i[message upgrade_url upgrade_label].freeze

    Decision = Data.define(:screen, :allowed, :message, :upgrade_url, :upgrade_label) do
      def locked?
        !allowed
      end
    end

    def self.call(screen:, controller:, recording:)
      screen = screen.to_sym
      return open_decision(screen) unless SCREENS.include?(screen)

      gate = RecordingStudioEmbeddable.configuration.tab_gate
      raise ArgumentError, "tab_gate must respond to call" unless gate.respond_to?(:call)

      parse(screen, gate.call(screen: screen, controller: controller, recording: recording))
    end

    def self.open_decision(screen)
      Decision.new(screen: screen, allowed: true, message: nil, upgrade_url: nil, upgrade_label: nil)
    end
    private_class_method :open_decision

    def self.parse(screen, raw)
      case raw
      when nil, true
        open_decision(screen)
      when false
        locked_decision(screen)
      when Hash
        parse_hash(screen, raw)
      else
        raise ArgumentError, "tab_gate must return true, nil, false, or a hash"
      end
    end
    private_class_method :parse

    def self.parse_hash(screen, raw)
      normalized = {}
      raw.each do |key, value|
        name = key.to_sym
        raise ArgumentError, "unknown tab_gate key: #{key}" unless COPY_KEYS.include?(name)

        normalized[name] = value
      end

      COPY_KEYS.each do |name|
        value = normalized[name]
        next if value.nil?

        raise ArgumentError, "tab_gate #{name} must be a string" unless value.is_a?(String)
      end

      upgrade_url = normalized[:upgrade_url].to_s.strip.presence
      validate_upgrade_url!(upgrade_url) if upgrade_url

      Decision.new(
        screen: screen,
        allowed: false,
        message: normalized[:message].to_s.strip.presence,
        upgrade_url: upgrade_url,
        upgrade_label: normalized[:upgrade_label].to_s.strip.presence
      )
    end
    private_class_method :parse_hash

    def self.locked_decision(screen)
      Decision.new(screen: screen, allowed: false, message: nil, upgrade_url: nil, upgrade_label: nil)
    end
    private_class_method :locked_decision

    def self.validate_upgrade_url!(value)
      stripped = value.to_s.strip
      raise ArgumentError, "tab_gate upgrade_url must be a path or http(s) URL" if stripped.start_with?("//")

      uri = URI.parse(stripped)
      return if uri.relative?
      return if %w[http https].include?(uri.scheme)

      raise ArgumentError, "tab_gate upgrade_url must be a path or http(s) URL"
    rescue URI::InvalidURIError
      raise ArgumentError, "tab_gate upgrade_url must be a path or http(s) URL"
    end
    private_class_method :validate_upgrade_url!
  end
end
