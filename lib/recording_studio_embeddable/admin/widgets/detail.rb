# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    module Widgets
      PROBLEMS = RecordingStudioAdmin::Widget.new("widgets.embeds.problems", blast_radius: :site) do
        type :list
        title "Needs a look"
        info "CDN embeds with no publish stamp, and embeds with forbidden or blocked hits in the log."
        items do |context|
          next [{ text: "All clear" }] unless Access.allowed?(context)

          rows = Queries.problem_embeds
          next [{ text: "All clear" }] if rows.empty?

          rows.map do |row|
            {
              text: row[:name],
              label: row[:note],
              href: Queries.screen_url(context, "embeds_embed", embed_id: row[:embed_id])
            }
          end
        end
        link_to { |context| context.admin_screen_path("embeds_list") }
      end

      ALLOWED_DOMAINS = RecordingStudioAdmin::Widget.new("widgets.embeds.allowed_domains", blast_radius: :site) do
        type :list
        title "Allowed domains"
        info "Hostnames allowed to embed this item."
        items do |context|
          embed = Queries.embed_for(context)
          next [] if embed.nil? || !Access.allowed?(context)

          domains = embed.allowed_domains
          next [{ text: "Any domain" }] if domains.empty?

          domains.map { |domain| { text: domain } }
        end
      end

      BLOCKED_DOMAINS = RecordingStudioAdmin::Widget.new("widgets.embeds.blocked_domains", blast_radius: :site) do
        type :list
        title "Blocked domains"
        info "Hostnames that are refused, even if a wider allow rule would let them in."
        items do |context|
          embed = Queries.embed_for(context)
          next [] if embed.nil? || !Access.allowed?(context)

          embed.blocked_domains.map { |domain| { text: domain } }
        end
      end
    end
  end
end
