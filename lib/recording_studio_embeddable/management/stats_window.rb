# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Management
    class StatsWindow
      RANGE_PRESETS = { "7d" => :last_7_days, "30d" => :last_30_days, "90d" => :last_90_days }.freeze
      PRESET_RANGES = RANGE_PRESETS.invert.freeze
      MAX_SPAN_DAYS = 365
      ParamsContext = Struct.new(:params)

      Window = Data.define(:start_date, :end_date, :range_picker) do
        def time_range
          start_date.beginning_of_day..end_date.end_of_day
        end

        def custom?
          range_picker == "custom"
        end
      end

      def self.parse(params, context: nil)
        new(params, context: context).window
      end

      def initialize(params, context: nil)
        @params = stringify(params)
        @context = context
      end

      def window
        @window ||= build_window
      end

      private

      def stringify(params)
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
          return Window.new(start_date: preset_start_date(picker, finish), end_date: finish, range_picker: picker)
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
      rescue ArgumentError, TypeError
        nil
      end

      def parse_date(raw_value)
        return raw_value if raw_value.is_a?(Date)
        return nil if raw_value.blank?

        Date.iso8601(raw_value.to_s)
      rescue ArgumentError
        nil
      end
    end

    class << StatsWindow
      def periods(window, granularity)
        start_date = window.start_date
        end_date = window.end_date
        case granularity
        when "week" then week_periods(start_date, end_date)
        when "month" then month_periods(start_date, end_date)
        else (start_date..end_date).to_a
        end
      end

      def bucket_label(bucket, granularity)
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

      private

      def week_periods(start_date, end_date)
        periods = []
        cursor = start_date.beginning_of_week
        while cursor <= end_date
          periods << cursor
          cursor += 7
        end
        periods
      end

      def month_periods(start_date, end_date)
        periods = []
        cursor = start_date.beginning_of_month
        while cursor <= end_date
          periods << cursor
          cursor = cursor.next_month.beginning_of_month
        end
        periods
      end
    end
  end
end
