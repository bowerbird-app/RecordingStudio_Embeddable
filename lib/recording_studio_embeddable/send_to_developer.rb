# frozen_string_literal: true

module RecordingStudioEmbeddable
  module SendToDeveloper
    module_function

    def valid_email?(email)
      email.to_s.match?(URI::MailTo::EMAIL_REGEXP)
    end

    def allow?(actor)
      limit = RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit.to_i
      return true if limit <= 0

      key = if actor.respond_to?(:id) && actor.id.present?
              actor.id
            else
              "unknown"
            end

      RateLimiters::RailsCache.allow?(
        key: "send-to-developer:#{key}",
        limit: limit,
        window: RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window
      )
    end
  end
end
