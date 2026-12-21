# frozen_string_literal: true

require_relative "stats_window"
require_relative "stats_country_rows"

module RecordingStudioEmbeddable
  module Management
    class StatsQuery
      VIEWERS = %w[all unique humans bots].freeze
      GRANULARITIES = %w[day week month].freeze
      CountryRow = StatsCountryRows::Row

      def self.from(embed:, params:)
        new(embed: embed, params: params)
      end

      def self.from_context(context)
        new(embed: embed_from(context), params: params_from(context), context: context)
      end

      def self.embed_from(context)
        controller = context.controller if context.respond_to?(:controller)
        if controller.respond_to?(:inline_stats_embed)
          embed = controller.inline_stats_embed
          return embed if embed
        end

        recording = context.access_recording if context.respond_to?(:access_recording)
        recording.embed if recording.respond_to?(:embed)
      end

      def self.params_from(context)
        raw = context.respond_to?(:params) ? context.params : {}
        raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
        raw.respond_to?(:to_h) ? raw.to_h : {}
      end

      def initialize(embed:, params:, context: nil)
        @embed = embed
        @params = stringify_params(params)
        @context = context
      end

      def window
        @window ||= StatsWindow.parse(@params, context: @context)
      end

      def viewer
        value = @params["viewer"].to_s
        VIEWERS.include?(value) ? value : "all"
      end

      def granularity
        value = @params["granularity"].to_s
        GRANULARITIES.include?(value) ? value : "day"
      end

      def range_picker
        window.range_picker
      end

      def relation
        return EmbeddableViewLog.none if @embed.nil?

        scope = EmbeddableViewLog.where(embed: @embed).where(viewed_at: window.time_range)
        scope = scope.humans if viewer == "humans"
        scope = scope.bots if viewer == "bots"
        scope
      end

      def country_rows
        StatsCountryRows.from(relation)
      end

      def geo_hashes
        country_rows.map(&:to_h)
      end

      def series(name:)
        periods = StatsWindow.periods(window, granularity)
        [{ name: name, data: periods.map { |period| { x: period, y: period_counts.fetch(period, 0) } } }]
      end

      def chart_categories
        StatsWindow.periods(window, granularity).map { |period| StatsWindow.bucket_label(period, granularity) }
      end

      def chart_points
        StatsWindow.periods(window, granularity).map { |period| period_counts.fetch(period, 0) }
      end

      def chart_series(name:)
        [{ name: name, data: chart_points }]
      end

      private

      def stringify_params(params)
        raw = params
        raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
        (raw.respond_to?(:to_h) ? raw.to_h : {}).stringify_keys
      end

      def period_counts
        @period_counts ||= EmbeddableViewLog.counts_by_period(
          relation,
          granularity: granularity,
          unique_viewers: viewer == "unique"
        )
      end
    end
  end
end
