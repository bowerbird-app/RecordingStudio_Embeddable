# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Management
    class StatsQuery
      RANGE_PRESETS = {
        "7d" => :last_7_days,
        "30d" => :last_30_days,
        "90d" => :last_90_days
      }.freeze
      PRESET_RANGES = RANGE_PRESETS.invert.freeze
      VIEWERS = %w[all unique humans bots].freeze
      GRANULARITIES = %w[day week month].freeze
      MAX_SPAN_DAYS = 365
      CountryRow = Struct.new(:country, :views, :unique_views, :human_views, :bot_views, keyword_init: true)
      ParamsContext = Struct.new(:params)

      Window = Data.define(:start_date, :end_date, :range_picker) do
        def time_range
          start_date.beginning_of_day..end_date.end_of_day
        end

        def custom?
          range_picker == "custom"
        end
      end

      def self.from(embed:, params:)
        new(embed: embed, params: params)
      end

      def self.from_context(context)
        embed = embed_from(context)
        new(embed: embed, params: params_from(context), context: context)
      end

      def self.embed_from(context)
        controller = context.controller if context.respond_to?(:controller)
        embed = controller.instance_variable_get(:@embed) if controller
        return embed if embed

        id = param(context, :id).presence || param(context, :embed_id).presence
        return if id.blank?

        Embed.find_by(id: id)
      rescue ArgumentError
        nil
      end

      def self.param(context, key)
        params = params_from(context)
        params[key] || params[key.to_s]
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
        @window ||= build_window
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
        EmbeddableViewLog.country_totals(relation).map { |row| CountryRow.new(**row) }
      end

      def geo_hashes
        country_rows.map(&:to_h)
      end

      def series(name:)
        counts = EmbeddableViewLog.counts_by_period(
          relation,
          granularity: granularity,
          unique_viewers: viewer == "unique"
        )
        periods = periods_for(window.start_date, window.end_date, granularity)
        [{ name: name, data: periods.map { |period| { x: period, y: counts.fetch(period, 0) } } }]
      end

      def chart_categories
        periods_for(window.start_date, window.end_date, granularity).map do |period|
          bucket_label(period)
        end
      end

      def chart_points
        counts = EmbeddableViewLog.counts_by_period(
          relation,
          granularity: granularity,
          unique_viewers: viewer == "unique"
        )
        periods_for(window.start_date, window.end_date, granularity).map { |period| counts.fetch(period, 0) }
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

      def build_window
        from_date, to_date = custom_dates
        if from_date && to_date
          from_date, to_date = to_date, from_date if from_date > to_date
          from_date = to_date - MAX_SPAN_DAYS if (to_date - from_date).to_i > MAX_SPAN_DAYS
          return Window.new(start_date: from_date, end_date: to_date, range_picker: "custom")
        end

        picker = range_picker_token
        if RANGE_PRESETS.key?(picker)
          finish = Time.current.to_date
          start = preset_start_date(picker, finish)
          return Window.new(start_date: start, end_date: finish, range_picker: picker)
        end

        admin_window = admin_date_range_window
        return admin_window if admin_window

        finish = Time.current.to_date
        Window.new(start_date: preset_start_date("30d", finish), end_date: finish, range_picker: "30d")
      end

      def range_picker_token
        value = @params["range"].to_s
        return value if %w[7d 30d 90d custom].include?(value)

        preset = @params["date_range_preset"].to_s
        PRESET_RANGES[preset.to_sym] || "30d"
      end

      def custom_dates
        from_date = parse_date(@params["from"]) || parse_date(@params["start_date"])
        to_date = parse_date(@params["to"]) || parse_date(@params["end_date"])
        [from_date, to_date]
      end

      def preset_start_date(picker, finish)
        case picker
        when "7d" then finish - 6
        when "90d" then finish - 89
        else finish - 29
        end
      end

      def admin_date_range_window
        return unless defined?(::RecordingStudioEmbeddable::Admin::ViewRange)

        parsed = Admin::ViewRange.parse(@context || ParamsContext.new(@params))
        picker = PRESET_RANGES[parsed.preset_key&.to_sym] || "custom"
        Window.new(start_date: parsed.start_date, end_date: parsed.end_date, range_picker: picker)
      rescue StandardError
        nil
      end

      def parse_date(raw_value)
        return raw_value if raw_value.is_a?(Date)
        return nil if raw_value.blank?

        Date.iso8601(raw_value.to_s)
      rescue ArgumentError
        nil
      end

      def periods_for(start_date, end_date, granularity)
        case granularity
        when "week"
          periods = []
          cursor = start_date.beginning_of_week
          while cursor <= end_date
            periods << cursor
            cursor += 7
          end
          periods
        when "month"
          periods = []
          cursor = start_date.beginning_of_month
          while cursor <= end_date
            periods << cursor
            cursor = cursor.next_month.beginning_of_month
          end
          periods
        else
          (start_date..end_date).to_a
        end
      end

      def bucket_label(bucket)
        case granularity
        when "week"
          I18n.t(
            "recording_studio.embeddable.management.stats.week_of",
            date: bucket.strftime("%b %-d"),
            default: "Week of %{date}" # rubocop:disable Style/FormatStringToken -- I18n interpolation
          )
        when "month"
          bucket.strftime("%b %Y")
        else
          bucket.strftime("%b %-d")
        end
      end
    end
  end
end
