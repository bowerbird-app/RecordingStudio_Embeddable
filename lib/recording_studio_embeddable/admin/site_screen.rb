# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class SiteScreen < RecordingStudioAdmin::Screen
      key "embeds_site"
      icon :clipboard_document_list
      title { |context| Queries.site_title(context) }
      subtitle "Items this site embeds."
      blast_radius :site

      query { |context| Queries.site_embeds(context) }

      filter_presentation :inline
      ViewRange.install(self)

      table do
        title "Items"
        column :item,
               title: "Item",
               sortable: false,
               value: lambda { |row, context|
                 labels = ParentNames.for_rows(context, context.table_result&.rows || [row])
                 Queries.item_link(context, row.embed_id, labels[row.embed_id])
               }
        column :views, title: ViewRange::ColumnTitle.new, value: ->(row, _context) { row.views.to_i }
        column :last_seen, title: "Last seen"
        default_sort :views, direction: :desc
        paginate per_page: 25
      end
    end
  end
end
