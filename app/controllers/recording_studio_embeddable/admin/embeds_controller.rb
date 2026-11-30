# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class EmbedsController < RecordingStudioEmbeddable::ApplicationController
      def update
        unless writer?
          head :forbidden
          return
        end

        embed = Embed.find(params[:id])
        enabled = !embed.enabled?
        saved = Api::AdminEmbedWrite.set_enabled!(embed, enabled: enabled)
        if saved
          redirect_back fallback_location: fallback_path,
                        notice: enabled ? "Embedding is on." : "Embedding is off."
        else
          redirect_back fallback_location: fallback_path, alert: "That embed could not be updated."
        end
      rescue ActiveRecord::RecordNotFound
        head :not_found
      end

      private

      def writer?
        actor = Access.actor_from(self)
        return false if actor.blank?
        return false unless defined?(::RecordingStudioAccessible)

        root = RecordingStudioAccessible.admin_root
        return false if root.blank?

        RecordingStudioAccessible.admin?(actor: actor, role: :admin)
      end

      def fallback_path
        "/admin/screens/embeds_list"
      end
    end
  end
end
