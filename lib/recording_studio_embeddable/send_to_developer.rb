# frozen_string_literal: true

module RecordingStudioEmbeddable
  module SendToDeveloper
    MAX_EMAIL_LENGTH = 254
    SENDER_NAME_METHODS = %i[full_name name display_name].freeze

    module_function

    def valid_email?(email)
      value = email.to_s
      return false if value.match?(/[\r\n]/)

      value = value.strip
      return false if value.bytesize.zero? || value.bytesize > MAX_EMAIL_LENGTH
      return false if value.match?(/[,\s<>]/)

      value.match?(URI::MailTo::EMAIL_REGEXP)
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

    def sender_name(actor)
      SENDER_NAME_METHODS.each do |method_name|
        next unless actor.respond_to?(method_name)

        value = one_line(actor.public_send(method_name))
        return value if value.present?
      end

      email = one_line(actor.email) if actor.respond_to?(:email)
      return email if email.present?

      I18n.t("recording_studio.embeddable.mail.send_to_developer.someone", default: "Someone")
    end

    def one_line(value)
      value.to_s.gsub(/[\r\n]+/, " ").squish
    end
  end
end
