# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    module Widgets
      TOTALS = RecordingStudioAdmin::Widget.new("widgets.embeds.totals", blast_radius: :site) do
        type :number
        title "Embeds"
        info "Every embed on the site: on, off, and how many use the floating button."
        value { |context| Access.allowed?(context) ? Queries.totals[:total] : 0 }
        change do |context|
          next unless Access.allowed?(context)

          counts = Queries.totals
          "#{counts[:enabled]} on, #{counts[:disabled]} off, #{counts[:floating]} floating"
        end
        change_good_when :neutral
        link_to { |context| Queries.ranged_screen_url(context, "embeds_list") }
      end

      VIEWS_OVER_TIME = RecordingStudioAdmin::Widget.new(
        "widgets.embeds.views_over_time",
        blast_radius: :site
      ) do
        type :chart
        title "Views over time"
        info do |context|
          range = ViewRange.parse(context)
          "#{range.period_label}, per day. Sampled views are scaled up."
        end
        chart_type :line
        hide_change
        series do |context|
          next [{ name: "Views", data: [] }] unless Access.allowed?(context)

          Queries.views_over_time(context, granularity: "day")
        end
        chart_options do
          {
            chart: { width: "100%", sparkline: { enabled: true } },
            grid: { padding: { top: 6, right: 8, bottom: 6, left: 4 } },
            xaxis: { labels: { show: false } },
            tooltip: { enabled: true }
          }
        end
        link_to { |context| Queries.ranged_screen_url(context, "embeds_list") }
      end

      TOP_SITES = RecordingStudioAdmin::Widget.new("widgets.embeds.top_sites", blast_radius: :site) do
        type :list
        title "Top sites"
        info "Busiest hostnames in this range."
        items do |context|
          next [{ text: "No hostnames yet" }] unless Access.allowed?(context)

          rows = Queries.top_sites(context)
          next [{ text: "No hostnames yet" }] if rows.empty?

          rows.map do |row|
            {
              text: row[:host],
              label: "#{row[:views]} views",
              href: Queries.ranged_screen_url(context, "embeds_site", host: row[:host])
            }
          end
        end
        link_to { |context| Queries.ranged_screen_url(context, "embeds_sites") }
      end

      TOP_COUNTRIES = RecordingStudioAdmin::Widget.new("widgets.embeds.top_countries", blast_radius: :site) do
        type :list
        title "Top countries"
        info "Views by country for this range."
        items do |context|
          next [{ text: "No countries yet" }] unless Access.allowed?(context)

          rows = Queries.top_countries(context)
          next [{ text: "No countries yet" }] if rows.empty?

          rows.map { |row| { text: row[:country].to_s, label: "#{row[:views]} views" } }
        end
        link_to { |context| Queries.ranged_screen_url(context, "embeds_list") }
      end
    end
  end
end
