# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EnableEmbedContract
      def self.for(type)
        new(type).to_h
      end

      def self.open_fields_for(type)
        new(type).open_fields
      end

      def initialize(type)
        @options = declared_options(type)
      end

      def to_h
        return nil if options.nil?

        { reject_unknown: true, fields: declared_fields }
      end

      def open_fields
        {
          style_source: EnableEmbedField.style_source,
          font: EnableEmbedField.font,
          colours: EnableEmbedField.open_colours
        }.merge(always_fields)
      end

      private

      attr_reader :options

      def declared_fields
        fields = {}
        fields[:style_source] = EnableEmbedField.style_source if choice_type?
        fields[:font] = EnableEmbedField.font if font_declared?
        colours = colour_definitions
        fields[:colours] = EnableEmbedField.colours(colours) if colours.any?
        fields.merge!(always_fields)
        fields
      end

      def always_fields
        EnableEmbedField.always
      end

      def declared_options(type)
        return nil if type.nil? || type.to_s.strip.empty?

        klass = type.is_a?(Class) ? type : safe_class(type)
        return nil unless klass.respond_to?(:recording_studio_embeddable_options)

        klass.recording_studio_embeddable_options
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

      def colour_definitions
        Styling::Definitions.normalize(style_hash).select { |_key, definition| definition[:type] == :color }
      end
    end

    class EnableEmbedField
      def self.style_source
        {
          type: :string,
          required: false,
          enum: Styling::StyleSource::CHOICES,
          description: "custom or inherit. Accepted only when the type declares embed_style_source choice."
        }
      end

      def self.font
        {
          type: :string,
          required: false,
          description: "Font for the declared font_family. A font swatch value, or sans, serif, or mono."
        }
      end

      def self.always
        {
          width: width,
          allowed_embedder_domains: domain("Domains that may embed this recording."),
          blocked_embedder_domains: domain("Domains that may not embed this recording.")
        }
      end

      def self.colours(colours)
        {
          type: :hash,
          required: false,
          description: "Colour overrides. Only declared colour keys are accepted.",
          properties: colours.transform_values { |definition| colour(definition) }
        }
      end

      def self.open_colours
        {
          type: :hash,
          required: false,
          description: "Colour overrides for keys in customizable_embed_styles. Undeclared keys are rejected.",
          additional_properties: { type: :string }
        }
      end

      def self.width
        {
          type: :string,
          required: false,
          description: "auto, a percent such as 80%, or pixels such as 640px. Height stays auto."
        }
      end

      def self.domain(sentence)
        {
          type: :array,
          required: false,
          items: { type: :string },
          description: "#{sentence} One host per entry. * is rejected."
        }
      end

      def self.colour(definition)
        label = definition[:label].to_s.strip
        { type: :string, description: label.empty? ? "Hex colour." : "#{label}. Hex colour." }
      end
    end

    class EnableEmbedProperties
      OPENAPI_TYPES = { string: "string", hash: "object", array: "array" }.freeze

      def self.for(type)
        new(type).to_h
      end

      def self.contract_for(type)
        EnableEmbedContract.for(type)
      end

      def initialize(type)
        @type = type
      end

      def to_h
        contract = EnableEmbedContract.for(@type)
        fields = contract ? contract.fetch(:fields) : EnableEmbedContract.open_fields_for(@type)
        {
          type: "object",
          additionalProperties: false,
          properties: fields.transform_values { |rules| property(rules) }
        }
      end

      private

      def property(rules)
        schema = { type: OPENAPI_TYPES.fetch(rules.fetch(:type).to_sym) }
        schema[:enum] = rules[:enum] if rules[:enum]
        schema[:description] = rules[:description] if rules[:description]
        if rules[:properties]
          schema[:properties] = rules[:properties].transform_values { |child| property(child) }
          schema[:additionalProperties] = false
        elsif rules[:additional_properties]
          schema[:additionalProperties] = property(rules[:additional_properties])
        end
        schema[:items] = property(rules[:items]) if rules[:items]
        schema
      end
    end
  end
end
