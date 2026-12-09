# frozen_string_literal: true

require "recording_studio_embeddable/api/enable_embed_schema"
require "recording_studio_embeddable/api/embed_appearance_input"
require "recording_studio_embeddable/api/embed_width_input"
require "recording_studio_embeddable/api/embed_style_input"
require "recording_studio_embeddable/api/embed_domain_input"

module RecordingStudioEmbeddable
  module Api
    class EmbedConfiguration
      FIELDS = EnableEmbedSchema::FIELDS
      CUSTOM_STYLE_ERROR = EmbedStyleInput::CUSTOM_STYLE_ERROR
      STYLE_SOURCE_ERROR = EmbedStyleInput::STYLE_SOURCE_ERROR
      STYLING_DISABLED_ERROR = EmbedStyleInput::STYLING_DISABLED_ERROR

      Result = Struct.new(
        :errors,
        :appearance,
        :sizing,
        :allowed_embedder_domains,
        :blocked_embedder_domains,
        :write_appearance,
        :write_sizing,
        :write_allowed,
        :write_blocked,
        keyword_init: true
      ) do
        def valid?
          errors.empty?
        end

        def empty?
          !write_appearance && !write_sizing && !write_allowed && !write_blocked
        end
      end

      class << self
        def contract
          EnableEmbedSchema.contract
        end

        def contract_for(type:)
          EnableEmbedSchema.contract_for(type: type)
        end

        def parse(recording:, params:)
          new(recording: recording, params: params).parse
        end

        def request_body(type: nil)
          EnableEmbedSchema.request_body(type: type)
        end
      end

      def initialize(recording:, params:)
        @recording = recording
        @params = normalize_params(params)
      end

      def parse
        errors = parameter_errors
        style = read_style(errors)
        domains = EmbedDomainInput.call(params: params, embed: current_embed)
        errors.concat(style&.errors || [])
        errors.concat(domains.errors)
        return rejected(errors) if errors.any?

        Result.new(
          errors: [],
          appearance: style&.appearance,
          sizing: style&.sizing,
          allowed_embedder_domains: domains.allowed_embedder_domains,
          blocked_embedder_domains: domains.blocked_embedder_domains,
          write_appearance: style&.write_appearance || false,
          write_sizing: style&.write_sizing || false,
          write_allowed: domains.write_allowed,
          write_blocked: domains.write_blocked
        )
      end

      private

      attr_reader :recording, :params

      def normalize_params(raw)
        return {} unless raw.respond_to?(:to_h)

        hash = raw.to_h
        hash.respond_to?(:deep_symbolize_keys) ? hash.deep_symbolize_keys : hash
      end

      def parameter_errors
        names = params.keys.map(&:to_sym) - allowed_fields
        names.empty? ? [] : ["Unknown parameters: #{names.sort.join(', ')}"]
      end

      def allowed_fields
        recordable = recording.recordable if recording.respond_to?(:recordable)
        self.class.contract_for(type: recordable&.class)&.dig(:fields)&.keys || FIELDS
      end

      def read_style(errors)
        return unless EmbedStyleInput.requested?(params)

        unless EmbedStyleInput.editable?(recording)
          errors << STYLING_DISABLED_ERROR
          return
        end

        EmbedStyleInput.call(recording: recording, params: params, embed: current_embed)
      end

      def current_embed
        return unless recording.respond_to?(:embed)

        recording.embed
      end

      def rejected(errors)
        Result.new(
          errors: errors,
          write_appearance: false,
          write_sizing: false,
          write_allowed: false,
          write_blocked: false
        )
      end
    end
  end
end
