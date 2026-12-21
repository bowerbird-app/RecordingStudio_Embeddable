# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class EmbedStatsScreen < RecordingStudioAdmin::Screen
      module CountryTable
        COUNT_KEYS = %i[views unique_views human_views bot_views].freeze

        def self.install(table)
          table.column :country,
                       title: I18n.t("recording_studio.embeddable.management.stats.country", default: "Country"),
                       sortable: false,
                       value: ->(row, _context) { label(row) }
          COUNT_KEYS.each do |key|
            title = I18n.t("recording_studio.embeddable.management.stats.#{key}", default: key.to_s.humanize)
            table.column key, title: title, value: ->(row, _context) { row.public_send(key).to_i }
          end
        end

        def self.label(row)
          country = row.country.to_s
          if country == "Unknown"
            I18n.t("recording_studio.embeddable.management.stats.unknown_country", default: "Unknown")
          else
            country
          end
        end
      end

      key "embeds_stats"
      icon :chart_bar
      title { I18n.t("recording_studio.embeddable.management.stats.title", default: "Stats") }
      subtitle { I18n.t("recording_studio.embeddable.management.stats.views", default: "Views") }
      blast_radius :recording
      filter_presentation :inline

      visible_if lambda { |context|
        controller = context.controller
        controller.respond_to?(:recording_studio_admin_inline_screen?) &&
          controller.recording_studio_admin_inline_screen?
      }

      query { |context| Management::StatsQuery.from_context(context).country_rows }

      filter :date_range, field: :viewed_at, default: :last_30_days
      filter :viewer,
             options: lambda { |_context|
               %w[all unique humans bots].map do |key|
                 {
                   value: key,
                   label: I18n.t(
                     "recording_studio.embeddable.management.stats.viewers.#{key}",
                     default: key.humanize
                   )
                 }
               end
             },
             default: :all,
             apply: ->(relation, _value, _context) { relation }
      filter :granularity,
             options: lambda { |_context|
               %w[day week month].map do |key|
                 {
                   value: key,
                   label: I18n.t(
                     "recording_studio.embeddable.management.stats.granularities.#{key}",
                     default: key.humanize
                   )
                 }
               end
             },
             default: :day,
             apply: ->(relation, _value, _context) { relation }

      summary do
        hide_change
        label { I18n.t("recording_studio.embeddable.management.stats.views", default: "Views") }
      end

      chart do
        title { I18n.t("recording_studio.embeddable.management.stats.views", default: "Views") }
        type :line
        series do |context|
          query = Management::StatsQuery.from_context(context)
          query.series(
            name: I18n.t(
              "recording_studio.embeddable.management.stats.viewers.#{query.viewer}",
              default: "Views"
            )
          )
        end
      end

      table do
        title I18n.t("recording_studio.embeddable.management.stats.countries", default: "Countries")
        hide_columns_button
        CountryTable.install(self)
        default_sort :views, direction: :desc
        paginate per_page: 25
      end
    end
  end
end
