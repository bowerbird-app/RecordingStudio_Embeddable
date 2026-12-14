# frozen_string_literal: true

module RecordingStudioEmbeddable
  class DeveloperMailer < ActionMailer::Base
    default from: -> { RecordingStudioEmbeddable::DeveloperMailer.from_address }

    def embed_code(to:, title:, instructions:, embed_code:, sender_name:)
      assign_embed_code_body(title:, instructions:, embed_code:, sender_name:)
      mail(to: to, subject: embed_code_subject(title))
    end

    def self.from_address
      RecordingStudioEmbeddable.configuration.mail_from.presence ||
        host_mailer_from ||
        ActionMailer::Base.default[:from]
    end

    def self.host_mailer_from
      return unless defined?(::ApplicationMailer)
      return unless ::ApplicationMailer.respond_to?(:default)

      value = ::ApplicationMailer.default[:from]
      called = value.respond_to?(:call) ? value.call : value
      called.presence
    end
    private_class_method :host_mailer_from

    private

    def assign_embed_code_body(title:, instructions:, embed_code:, sender_name:)
      @title = title
      @instructions = instructions
      @embed_code = embed_code
      @sender_name = sender_name
      @intro = I18n.t("recording_studio.embeddable.mail.send_to_developer.intro", sender: sender_name)
    end

    def embed_code_subject(title)
      I18n.t("recording_studio.embeddable.mail.send_to_developer.subject", title: title)
    end
  end
end
