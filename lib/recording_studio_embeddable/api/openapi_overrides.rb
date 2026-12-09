# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    module OpenapiOverrides
      OVERRIDE_FIELDS = %i[title description tag_suffix].freeze
      SUCCESS_PROPERTIES = {
        enabled: {
          type: "boolean",
          description: "True when embedding is on, false when it is off."
        }.freeze,
        embed_code: {
          type: "string",
          description: "The short iframe tag to paste. Empty until the CDN document is published."
        }.freeze
      }.freeze
      EMBED_CODE_EXAMPLE = [
        %(<iframe src="https://example.com/recording_studio_embeddable/embeds/example-token"),
        %(title="Embedded recording" loading="lazy"),
        %(referrerpolicy="strict-origin-when-cross-origin" sandbox="allow-scripts allow-same-origin"),
        %(style="border:0;width:100%;height:auto;max-width:100%"></iframe>)
      ].join(" ").freeze
      ENABLED_EXAMPLE = { "enabled" => true, "embed_code" => EMBED_CODE_EXAMPLE }.freeze
      DISABLED_EXAMPLE = { "enabled" => false, "embed_code" => EMBED_CODE_EXAMPLE }.freeze
      SUCCESS_EXAMPLES = {
        embed: ENABLED_EXAMPLE, enable_embed: ENABLED_EXAMPLE, disable_embed: DISABLED_EXAMPLE
      }.freeze

      class << self
        def write(type:, action:, **overrides)
          type_name = type_name!(type)
          action_name = action_name!(action)
          entries[[type_name, action_name]] = overlay!(overrides)
          nil
        end

        def document(type:, action:)
          action_name = action_name!(action)
          base = default_openapi(action: action_name, type: type)
          entry = entries[[type.to_s, action_name]]
          entry ? base.merge(entry) : base
        end

        def default_openapi(action: :embed, type: nil)
          action_name = action_name!(action)
          document = {
            summary: Api.summary_for(action_name),
            description: Api.description_for(action_name),
            responses: documented_responses(action_name)
          }
          document[:request_body] = EmbedConfiguration.request_body(type: type) if action_name == :enable_embed
          document
        end

        def reset!
          @entries = {}
        end

        private

        def documented_responses(action_name)
          responses = Api.response_descriptions_for(action_name).transform_values { |text| { description: text } }
          example = SUCCESS_EXAMPLES.fetch(action_name)
          responses.fetch("200")[:content] = {
            "application/json" => {
              schema: success_schema(example),
              example: example
            }
          }
          responses
        end

        def success_schema(example)
          {
            type: "object",
            properties: SUCCESS_PROPERTIES,
            required: %w[enabled embed_code],
            additionalProperties: false,
            example: example
          }.freeze
        end

        def entries
          @entries ||= {}
        end

        def overlay!(overrides)
          fields = overrides.transform_keys(&:to_sym)
          unknown = fields.keys - OVERRIDE_FIELDS
          raise ArgumentError, "Unknown OpenAPI override #{unknown.first.inspect}" if unknown.any?

          raise ArgumentError, "title is required" if fields.key?(:title) && blank?(fields[:title])
          raise ArgumentError, "tag_suffix is required" if fields.key?(:tag_suffix) && fields[:tag_suffix].nil?

          entry = {}
          entry[:title] = fields[:title] if fields.key?(:title)
          entry[:description] = fields[:description] unless fields[:description].nil?
          entry[:tag_suffix] = fields[:tag_suffix] if fields.key?(:tag_suffix) && !fields[:tag_suffix].nil?
          raise ArgumentError, "pass title, description, or tag_suffix" if entry.empty?

          entry.freeze
        end

        def type_name!(type)
          type_name = type.to_s
          raise ArgumentError, "type is required" if type_name.strip.empty?

          type_name
        end

        def action_name!(action)
          raise ArgumentError, "Unknown Embeddable action #{action.inspect}" unless action.respond_to?(:to_sym)

          name = action.to_sym
          return name if Api.known_action?(name)

          raise ArgumentError, "Unknown Embeddable action #{action.inspect}"
        end

        def blank?(title)
          title.nil? || title.to_s.strip.empty?
        end
      end
    end
  end
end
