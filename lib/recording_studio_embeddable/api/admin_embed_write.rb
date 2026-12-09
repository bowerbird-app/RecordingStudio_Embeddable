# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class AdminEmbedWrite
      def self.call(context)
        new(context).call
      end

      def initialize(context)
        @context = context
      end

      def self.set_enabled!(embed, enabled:)
        return embed if embed.enabled? == enabled

        embed.enabled = enabled
        embed.persist_changes
      end

      def self.payload_for(recording:, embed:)
        {
          "enabled" => embed.enabled?,
          "embed_code" => recording.embed_code
        }
      end

      private

      attr_reader :context

      def authorize_edit!
        return unless context.respond_to?(:access_grant) && context.access_grant.respond_to?(:authorize!)

        context.access_grant.authorize!(recording: context.recording, role: :edit)
      end

      def require_embeddable_recording!
        recording = context.recording
        unless recording.respond_to?(:embeddable?) && recording.embeddable?
          raise not_found_error(not_embeddable_message)
        end

        recording
      end

      def persist_enabled!(embed, enabled:, failure_message:)
        saved = self.class.set_enabled!(embed, enabled: enabled)
        raise unprocessable_error(failure_message) unless saved

        saved
      end

      def payload_for(recording:, embed:)
        self.class.payload_for(recording: recording, embed: embed)
      end

      def write_actor
        grant = context.access_grant if context.respond_to?(:access_grant)
        grant.actor if grant.respond_to?(:actor)
      end

      def not_embeddable_message
        "This recording is not embeddable."
      end

      def unprocessable_error(message, details: nil)
        detail_list = Array(details.presence || message)
        if defined?(RecordingStudioApi::InvalidActionInputError)
          RecordingStudioApi::InvalidActionInputError.new(message, details: detail_list)
        else
          StandardError.new(message)
        end
      end

      def not_found_error(message)
        if defined?(RecordingStudioApi::NotFoundError)
          RecordingStudioApi::NotFoundError.new(message)
        else
          StandardError.new(message)
        end
      end
    end
  end
end
