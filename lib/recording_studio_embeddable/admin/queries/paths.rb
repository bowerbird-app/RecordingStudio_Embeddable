# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    module Queries
      module_function

      def stats_url(context)
        embed = embed_for(context)
        return if embed.nil?

        controller = context.controller if context.respond_to?(:controller)
        if controller.respond_to?(:main_app)
          return controller.main_app.recording_studio_embeddable.stats_management_embed_path(embed)
        end

        "/recording_studio_embeddable/management/embeds/#{embed.id}/stats"
      rescue StandardError
        "/recording_studio_embeddable/management/embeds/#{embed.id}/stats"
      end

      def toggle_url(context, embed)
        controller = context.controller if context.respond_to?(:controller)
        if controller.respond_to?(:main_app)
          return controller.main_app.recording_studio_embeddable.toggle_admin_embed_path(embed)
        end

        "/recording_studio_embeddable/admin/embeds/#{embed.id}/enabled"
      rescue StandardError
        "/recording_studio_embeddable/admin/embeds/#{embed.id}/enabled"
      end

      def screen_url(context, key, **query)
        path = context.admin_screen_path(key)
        return path if query.blank?

        "#{path}?#{query.to_query}"
      end

      def ranged_screen_url(context, key, **query)
        screen_url(context, key, **ViewRange.parse(context).to_params, **query)
      end

      def item_link(context, embed_id, label)
        text = label.presence || "Embed"
        page_link(context, text, screen_url(context, "embeds_embed", embed_id: embed_id))
      end

      def page_link(context, text, url)
        return text unless context.respond_to?(:view_context) && context.view_context

        context.view_context.link_to(text, url, data: { turbo_frame: "_top" })
      end
    end
  end
end
