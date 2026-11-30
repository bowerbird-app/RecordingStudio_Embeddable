# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class EmbedsScreen < RecordingStudioAdmin::Screen
      key "embeds_list"
      icon :table_cells
      title "Embeds"
      subtitle "Every embed, and where it has been seen."
      blast_radius :site

      query { |context| Queries.embeds(context) }

      filter_presentation :modal, inline_count: 3
      ViewRange.install(self)
      filter :group_by, values: %i[day week month], default: :day
      filter :enabled,
             options: [{ value: "on", label: "On" }, { value: "off", label: "Off" }],
             apply: ->(relation, value, _context) { Queries.apply_enabled(relation, value) }
      filter :kind,
             options: [
               { value: "iframe", label: "Iframe" },
               { value: "floating", label: "Floating" },
               { value: "cdn", label: "CDN" }
             ],
             apply: ->(relation, value, _context) { Queries.apply_kind(relation, value) }

      summary do
        hide_change
      end

      chart do
        title "Views over time"
        type :line
        series do |context|
          next [{ name: "Views", data: [] }] unless Access.allowed?(context)

          granularity = context.filter_value(:group_by).presence || "day"
          Queries.views_over_time(context, granularity: granularity)
        end
      end

      def self.install_table(table)
        table.title "Embeds"
        table.filter :search, apply: ->(relation, value, _context) { Queries.apply_search(relation, value) }
        table.column :item, title: "Item", sortable: false, value: lambda { |row, context|
          labels = ParentNames.for_rows(context, context.table_result&.rows || [row])
          Queries.item_link(context, row.id, labels[row.id])
        }
        table.column :enabled, title: "Enabled", display: :badge, display_options: lambda { |_row, _context, value|
          on = value == true || value.to_s == "true"
          { text: on ? "On" : "Off", style: on ? :success : :default, size: :sm }
        }
        table.column :kind, title: "Type", sortable: false, value: ->(row, _context) { Queries.kind_for(row) }
        table.column :host_site_count, title: "Sites", value: ->(row, _context) { row.host_site_count.to_i }
        table.column :scaled_views, title: ViewRange::ColumnTitle.new,
                                    value: ->(row, _context) { row.scaled_views.to_i }
        table.column :created_at, title: "Created"
        table.action :toggle_enabled,
                     text: ->(row) { row.enabled? ? "Disable" : "Enable" },
                     method: :post,
                     icon: :power,
                     url: ->(row, context) { Queries.toggle_url(context, row) },
                     visible_if: ->(_row, context) { Access.writer?(context) }
        table.default_sort :scaled_views, direction: :desc
        table.paginate per_page: 25
      end

      table do
        EmbedsScreen.install_table(self)
      end
    end
  end
end
