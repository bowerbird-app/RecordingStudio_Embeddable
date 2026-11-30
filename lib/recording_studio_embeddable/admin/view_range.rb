# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # The Admin date-range filter (the same one page views uses). Default is
    # the last 30 days. Custom spans longer than a year are pulled in to match
    # the per-embed stats page.
    module ViewRange
      DEFAULT_PRESET = :last_30_days
      MAX_SPAN_DAYS = 365
      MARKER = :range_marker

      Window = Data.define(:start_date, :end_date, :preset_key) do
        def time_range
          start_date.beginning_of_day..end_date.end_of_day
        end

        def token
          match = preset_key.to_s.match(/\Alast_(\d+)_(day|week|month|year)s?\z/)
          return "#{match[1]}#{UNIT_TOKENS.fetch(match[2])}" if match

          days = (end_date - start_date).to_i + 1
          "#{days}d"
        end

        def column_label
          "Views (#{token})"
        end

        def period_label
          RecordingStudioAdmin::Period.from_date_range(
            start_date: start_date,
            end_date: end_date,
            preset_key: preset_key
          )&.label
        end

        def to_params
          query = { start_date: start_date.iso8601, end_date: end_date.iso8601 }
          query[:date_range_preset] = preset_key if preset_key.present?
          query
        end

        def marker_sql
          stamp = end_date.in_time_zone.change(hour: 12)
          "#{Embed.connection.quote(stamp)}::timestamptz AS #{MARKER}"
        end

        def viewed_at_sql(table = nil)
          column = table.present? ? "#{table}.viewed_at" : "viewed_at"
          start_sql = Embed.connection.quote(start_date.beginning_of_day)
          finish_sql = Embed.connection.quote(end_date.end_of_day)
          "#{column} >= #{start_sql} AND #{column} <= #{finish_sql}"
        end
      end

      UNIT_TOKENS = { "day" => "d", "week" => "w", "month" => "mo", "year" => "y" }.freeze

      # A String so table headers keep the label. Capture only keeps String
      # block results, and the label is read when the header renders.
      class ColumnTitle < String
        def initialize
          super(ViewRange.current.column_label)
        end

        def to_s
          label = ViewRange.current.column_label
          replace(label) unless self == label
          self
        end
        alias to_str to_s
      end

      module_function

      def install(screen)
        screen.filter :date_range, field: MARKER, default: DEFAULT_PRESET
      end

      def parse(context)
        value = definition.normalize(params_from(context))
        period = RecordingStudioAdmin::Period.from_preset_key(DEFAULT_PRESET)
        start_date = value&.start_date || period.start_date
        end_date = value&.end_date || period.end_date
        start_date, end_date = end_date, start_date if start_date > end_date
        start_date = end_date - MAX_SPAN_DAYS if (end_date - start_date).to_i > MAX_SPAN_DAYS
        Window.new(start_date: start_date, end_date: end_date, preset_key: value&.preset_key)
      end

      def remember(context)
        Thread.current[:embeddable_admin_view_range] = parse(context)
      end

      def current
        Thread.current[:embeddable_admin_view_range] || parse(nil)
      end

      def definition
        RecordingStudioAdmin::Definitions::FilterDefinition.new(
          :date_range,
          :date_range,
          default: DEFAULT_PRESET
        )
      end

      def params_from(context)
        raw = context.respond_to?(:params) ? context.params : {}
        raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
        raw.respond_to?(:to_h) ? raw.to_h : {}
      end
    end
  end
end
