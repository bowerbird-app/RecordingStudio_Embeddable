# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    class EnableEmbedRecording < AdminEmbedWrite
      def call
        authorize_edit!
        recording = require_embeddable_recording!
        embed = enable_embed!(recording)
        payload_for(recording: recording, embed: embed)
      end

      private

      def enable_embed!(recording)
        configuration = EmbedConfiguration.parse(recording: recording, params: request_params)
        raise configuration_error(configuration) unless configuration.valid?

        embed = recording.ensure_embed!(actor: write_actor)
        if configuration.empty?
          persist_enabled!(
            embed,
            enabled: true,
            failure_message: "Embedding could not be turned on for this recording."
          )
        else
          persist_configuration!(embed, configuration)
        end
      rescue RecordingStudioEmbeddable::NotEmbeddableError
        raise not_found_error(not_embeddable_message)
      end

      def request_params
        return {} unless context.respond_to?(:params)

        context.params || {}
      end

      def configuration_error(configuration)
        unprocessable_error(configuration.errors.first, details: configuration.errors)
      end

      def persist_configuration!(embed, configuration)
        embed.enabled = true
        embed.appearance = configuration.appearance if configuration.write_appearance
        embed.sizing = configuration.sizing if configuration.write_sizing
        embed.allowed_embedder_domains = configuration.allowed_embedder_domains if configuration.write_allowed
        embed.blocked_embedder_domains = configuration.blocked_embedder_domains if configuration.write_blocked

        saved = embed.persist_changes
        raise unprocessable_error("Embedding could not be turned on for this recording.") unless saved

        saved
      end
    end
  end
end
