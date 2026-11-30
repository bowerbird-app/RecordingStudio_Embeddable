# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # Site-wide embed totals. Every view total is one SQL aggregate scaled by
    # sample_rate. Unique viewers stay a distinct count. No walk of view-log rows.
    module Queries
      BLOCKED_STATUSES = %w[forbidden oembed_blocked].freeze
      LOGS = "recording_studio_embeddable_view_logs"
      EMBEDS = "recording_studio_embeddable_embeds"

      module_function

      def embeds(context)
        return Embed.none unless Access.allowed?(context)

        embed_list
      end

      def sites(context)
        return EmbeddableViewLog.none unless Access.allowed?(context)

        site_rows
      end

      def site_embeds(context)
        return EmbeddableViewLog.none unless Access.allowed?(context)

        host = param(context, :host).to_s
        return EmbeddableViewLog.none if host.blank?

        site_embed_rows(host)
      end

      def embed_hosts(context)
        embed = embed_for(context)
        return EmbeddableViewLog.none if embed.nil? || !Access.allowed?(context)

        embed_host_rows(embed.id)
      end

      def embed_for(context)
        id = param(context, :embed_id).to_s
        return if id.blank?

        Embed.find_by(id: id)
      rescue ArgumentError
        nil
      end

      def embed_title(context)
        embed = embed_for(context)
        return "Embed" if embed.nil?

        ParentNames.by_embed_id([embed.id]).fetch(embed.id, "Embed")
      end

      def site_title(context)
        host = param(context, :host).to_s
        host.presence || "Site"
      end

      def param(context, key)
        params = context.respond_to?(:params) ? context.params : {}
        params[key] || params[key.to_s]
      end
    end
  end
end

require_relative "queries/overview"
require_relative "queries/lists"
require_relative "queries/paths"
