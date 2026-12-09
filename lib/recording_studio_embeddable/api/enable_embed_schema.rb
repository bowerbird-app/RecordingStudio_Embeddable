# frozen_string_literal: true

require "recording_studio_embeddable/api/enable_embed_properties"

module RecordingStudioEmbeddable
  module Api
    class EnableEmbedSchema
      FIELDS = %i[
        style_source
        font
        colours
        width
        allowed_embedder_domains
        blocked_embedder_domains
      ].freeze

      class << self
        def contract
          {
            reject_unknown: true,
            fields: FIELDS.to_h { |name| [name, { type: contract_type(name), required: false }] }
          }
        end

        def contract_for(type:)
          EnableEmbedProperties.contract_for(type)
        end

        def request_body(type: nil)
          {
            required: false,
            content: {
              "application/json" => {
                schema: EnableEmbedProperties.for(type)
              }
            }
          }
        end

        private

        def contract_type(name)
          case name
          when :colours then :hash
          when :allowed_embedder_domains, :blocked_embedder_domains then :array
          else :string
          end
        end
      end
    end
  end
end
