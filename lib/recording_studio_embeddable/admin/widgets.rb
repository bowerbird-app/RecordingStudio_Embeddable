# frozen_string_literal: true

require_relative "widgets/dashboard"
require_relative "widgets/detail"

module RecordingStudioEmbeddable
  module Admin
    module Widgets
      ALL = [
        TOTALS,
        VIEWS_OVER_TIME,
        TOP_SITES,
        TOP_COUNTRIES,
        PROBLEMS,
        ALLOWED_DOMAINS,
        BLOCKED_DOMAINS
      ].freeze
    end
  end
end
