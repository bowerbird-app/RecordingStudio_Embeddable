# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    class EmbedStatsScreen < RecordingStudioAdmin::Screen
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
        column :country,
               title: I18n.t("recording_studio.embeddable.management.stats.country", default: "Country"),
               sortable: false,
               value: lambda { |row, _context|
                 country = row.country.to_s
                 if country == "Unknown"
                   I18n.t("recording_studio.embeddable.management.stats.unknown_country", default: "Unknown")
                 else
                   country
                 end
               }
        column :views,
               title: I18n.t("recording_studio.embeddable.management.stats.views", default: "Views"),
               value: ->(row, _context) { row.views.to_i }
        column :unique_views,
               title: I18n.t("recording_studio.embeddable.management.stats.unique_views", default: "Unique views"),
               value: ->(row, _context) { row.unique_views.to_i }
        column :human_views,
               title: I18n.t("recording_studio.embeddable.management.stats.human_views", default: "Human views"),
               value: ->(row, _context) { row.human_views.to_i }
        column :bot_views,
               title: I18n.t("recording_studio.embeddable.management.stats.bot_views", default: "Bot views"),
               value: ->(row, _context) { row.bot_views.to_i }
        default_sort :views, direction: :desc
        paginate per_page: 25
      end
    end
  end
end
