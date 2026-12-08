# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Styling
    # Host boundary for config.theme_resolver. Callers get tokens, a label, and a URL.
    class InheritedTheme
      def self.call(recording:, embed:)
        new(recording: recording, embed: embed).call
      end

      def initialize(recording:, embed:)
        @recording = recording
        @embed = embed
      end

      def call
        resolver = RecordingStudioEmbeddable.configuration.theme_resolver
        return blank unless resolver.respond_to?(:call)

        parse(resolver.call(recording: recording, embed: embed))
      end

      private

      attr_reader :recording, :embed

      def blank
        { tokens: {}, label: nil, url: nil }
      end

      def parse(raw)
        return blank if raw.blank?
        return blank unless raw.respond_to?(:to_h)

        hash = raw.to_h.transform_keys(&:to_sym)
        tokens = hash.key?(:tokens) ? hash[:tokens] : hash.except(:label, :url)
        {
          tokens: normalize(tokens),
          label: clip_label(hash[:label]),
          url: safe_url(hash[:url])
        }
      end

      def clip_label(value)
        label = value.to_s.strip
        return nil if label.blank?

        label[0, 80]
      end

      def safe_url(value)
        raw = value.to_s.strip
        return nil if raw.blank?
        return raw if raw.start_with?("/") && !raw.start_with?("//")

        uri = URI.parse(raw)
        return raw if uri.is_a?(URI::HTTP) && uri.host.present?

        nil
      rescue URI::InvalidURIError
        nil
      end

      def normalize(theme)
        return {} unless theme.respond_to?(:to_h)

        theme.to_h.transform_keys(&:to_s)
      end
    end
  end
end
