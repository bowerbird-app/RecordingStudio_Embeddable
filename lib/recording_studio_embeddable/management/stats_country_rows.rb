# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Management
    module StatsCountryRows
      Row = Struct.new(:country, :views, :unique_views, :human_views, :bot_views, keyword_init: true)

      def self.from(relation)
        EmbeddableViewLog.country_totals(relation).map { |row| Row.new(**row) }
      end
    end
  end
end
