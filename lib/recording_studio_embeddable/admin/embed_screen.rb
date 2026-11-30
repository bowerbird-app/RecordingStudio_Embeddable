# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class EmbedScreen < RecordingStudioAdmin::Screen
      key "embeds_embed"
      icon :table_cells
      title { |context| Queries.embed_title(context) }
      subtitle "Hostnames that have loaded this embed, plus who is allowed in."
      blast_radius :site

      query { |context| Queries.embed_hosts(context) }

      filter_presentation :inline
      ViewRange.install(self)

      button :stats,
             text: "Open stats",
             url: ->(context) { Queries.stats_url(context) },
             style: :secondary,
             visible_if: ->(context) { Queries.embed_for(context).present? }

      widget "widgets.embeds.allowed_domains", view_variant: :compact
      widget "widgets.embeds.blocked_domains", view_variant: :compact

      table do
        title "Sites"
        column :referer_host, title: "Site", value: ->(row, _context) { row.referer_host.to_s }
        column :views, title: ViewRange::ColumnTitle.new, value: ->(row, _context) { row.views.to_i }
        column :last_seen, title: "Last seen"
        default_sort :views, direction: :desc
        paginate per_page: 25
      end
    end
  end
end
