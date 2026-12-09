# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EmbedDomainInput
      Result = Struct.new(
        :errors,
        :allowed_embedder_domains,
        :blocked_embedder_domains,
        :write_allowed,
        :write_blocked,
        keyword_init: true
      )

      def self.call(params:, embed:)
        new(params: params, embed: embed).call
      end

      def initialize(params:, embed:)
        @params = params
        @embed = embed
        @errors = []
        @write_allowed = false
        @write_blocked = false
      end

      def call
        read_list(:allowed_embedder_domains, %i[allowed_domains allowed_embedder_domains]) do |entries|
          @allowed_embedder_domains = entries
          @write_allowed = true
        end
        read_list(:blocked_embedder_domains, %i[blocked_domains blocked_embedder_domains]) do |entries|
          @blocked_embedder_domains = entries
          @write_blocked = true
        end
        Result.new(
          errors: errors,
          allowed_embedder_domains: @allowed_embedder_domains,
          blocked_embedder_domains: @blocked_embedder_domains,
          write_allowed: @write_allowed && errors.empty?,
          write_blocked: @write_blocked && errors.empty?
        )
      end

      private

      attr_reader :params, :embed, :errors

      def read_list(name, readers)
        return unless params.key?(name) && !params[name].nil?

        entries = normalized_domains(name)
        return if entries.nil? || entries == current_domains(readers)

        yield entries
      end

      def normalized_domains(name)
        value = params[name]
        unless value.is_a?(Array)
          errors << "#{name} must be an array"
          return nil
        end

        entries = Security::DomainList.normalize_entries(value)
        entries.reject { |domain| Security::DomainPolicy.valid_domain?(domain) }.each do |domain|
          errors << "Invalid embedder domain: #{domain}"
        end
        entries
      end

      def current_domains(readers)
        return [] if embed.nil?

        reader = readers.find { |name| embed.respond_to?(name) }
        return [] if reader.nil?

        Array(embed.public_send(reader)).map { |domain| domain.to_s.strip }
      end
    end
  end
end
