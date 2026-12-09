# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EnableEmbedProperties
      def self.for(type)
        new(type).to_h
      end

      def initialize(type)
        @options = declared_options(type)
        @known = !@options.nil?
      end

      def to_h
        {
          type: "object",
          additionalProperties: false,
          properties: {
            style_source: (include_style_source? ? style_source_property : nil),
            font: (include_font? ? font_property : nil),
            colours: colours_property,
            width: width_property,
            allowed_embedder_domains: domain_property("Domains that may embed this recording."),
            blocked_embedder_domains: domain_property("Domains that may not embed this recording.")
          }.compact
        }
      end

      private

      attr_reader :options, :known

      def include_style_source?
        !known || choice_type?
      end

      def include_font?
        !known || font_declared?
      end

      def declared_options(type)
        return nil if type.nil? || type.to_s.strip.empty?

        klass = type.is_a?(Class) ? type : safe_class(type)
        return nil unless klass.respond_to?(:recording_studio_embeddable_options)

        klass.recording_studio_embeddable_options || {}
      end

      def safe_class(type)
        type.to_s.safe_constantize
      rescue NameError
        nil
      end

      def choice_type?
        source = options[:embed_style_source] || options["embed_style_source"]
        source.to_s == "choice"
      end

      def font_declared?
        style_hash.key?(:font_family) || style_hash.key?("font_family")
      end

      def style_hash
        options[:customizable_embed_styles] || options["customizable_embed_styles"] || {}
      end

      def style_source_property
        {
          type: "string",
          enum: Styling::StyleSource::CHOICES,
          description: "custom or inherit. Accepted only when the type declares embed_style_source choice."
        }
      end

      def font_property
        {
          type: "string",
          description: "Font for the declared font_family. A font swatch value, or sans, serif, or mono."
        }
      end

      def width_property
        {
          type: "string",
          description: "auto, a percent such as 80%, or pixels such as 640px. Height stays auto."
        }
      end

      def domain_property(sentence)
        {
          type: "array",
          items: { type: "string" },
          description: "#{sentence} One host per entry. * is rejected."
        }
      end

      def colours_property
        return open_colours_property unless known

        colours = Styling::Definitions.normalize(style_hash).select { |_key, definition| definition[:type] == :color }
        {
          type: "object",
          additionalProperties: false,
          description: "Colour overrides. Only declared colour keys are accepted.",
          properties: colours.transform_values { |definition| colour_property(definition) }
        }
      end

      def open_colours_property
        {
          type: "object",
          additionalProperties: { type: "string" },
          description: "Colour overrides for keys in customizable_embed_styles. Undeclared keys are rejected."
        }
      end

      def colour_property(definition)
        label = definition[:label].to_s.strip
        { type: "string", description: label.empty? ? "Hex colour." : "#{label}. Hex colour." }
      end
    end
  end
end
