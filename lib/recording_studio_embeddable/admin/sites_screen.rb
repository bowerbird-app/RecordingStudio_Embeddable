# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class SitesScreen < RecordingStudioAdmin::Screen
      key "embeds_sites"
      icon :clipboard_document_list
      title "Sites"
      subtitle "One row per hostname that has loaded an embed."
      blast_radius :site

      query { |context| Queries.sites(context) }

      filter_presentation :inline
      ViewRange.install(self)

      table do
        title "Sites"
        column :referer_host,
               title: "Site",
               value: lambda { |row, context|
                 host = row.referer_host.to_s
                 next host unless context.view_context

                 Queries.page_link(context, host, Queries.ranged_screen_url(context, "embeds_site", host: host))
               }
        column :embed_count, title: "Embeds", value: ->(row, _context) { row.embed_count.to_i }
        column :item_count, title: "Items", value: ->(row, _context) { row.item_count.to_i }
        column :views, title: ViewRange::ColumnTitle.new, value: ->(row, _context) { row.views.to_i }
        column :last_seen, title: "Last seen"
        default_sort :views, direction: :desc
        paginate per_page: 25
      end
    end
  end
end
