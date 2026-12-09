# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Styling
    module WidthMode
      AUTO = "auto"
      CUSTOM = "custom"
      AUTO_VALUE = "100%"

      module_function

      def mode_for(width)
        normalized = width.to_s.strip
        return AUTO if normalized.blank? || normalized == AUTO_VALUE

        CUSTOM
      end

      def value_for(mode, custom_width: nil)
        return AUTO_VALUE unless mode.to_s == CUSTOM

        custom_width.to_s.strip.presence || AUTO_VALUE
      end

      def auto?(width)
        mode_for(width) == AUTO
      end

      def custom?(width)
        mode_for(width) == CUSTOM
      end

      def stored_width(value)
        raw = value.to_s.strip
        return [AUTO_VALUE, nil] if raw.blank? || raw.casecmp("auto").zero? || raw == AUTO_VALUE

        match = raw.match(/\A(\d+(?:\.\d+)?)(px|%)\z/i)
        return [nil, "must be auto, a percent, or pixels"] unless match

        ["#{match[1]}#{match[2].downcase}", nil]
      end

      def applied_width(recording:, embed:)
        source = StyleSource.for(recording: recording, appearance: appearance_for(embed))
        return default_width unless source.custom?

        sizing = sizing_hash(embed)
        width = sizing["width"] || sizing[:width]
        return width if width.present?

        max_width = sizing["max_width"] || sizing[:max_width]
        return max_width if max_width.present?

        default_width
      end

      def default_width
        RecordingStudioEmbeddable.configuration.default_sizing["width"].presence || AUTO_VALUE
      end

      def appearance_for(embed)
        return unless embed.respond_to?(:appearance)

        embed.appearance
      end

      def sizing_hash(embed)
        return {} unless embed.respond_to?(:sizing)

        sizing = embed.sizing
        return {} unless sizing.respond_to?(:to_h)

        sizing.to_h
      end
    end
  end
end
