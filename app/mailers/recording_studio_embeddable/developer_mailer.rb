# frozen_string_literal: true

module RecordingStudioEmbeddable
  class DeveloperMailer < ActionMailer::Base
    self.delivery_job = RecordingStudioEmbeddable::DeveloperMailDeliveryJob
    default from: -> { RecordingStudioEmbeddable::DeveloperMailer.from_address }

    def embed_code(to:, title:, instructions:, embed_code:, sender_name:)
      assign_embed_code_body(
        title: SendToDeveloper.one_line(title),
        instructions: instructions,
        embed_code: embed_code,
        sender_name: SendToDeveloper.one_line(sender_name)
      )
      mail(to: to, subject: embed_code_subject(@title))
    end

    def self.from_address
      RecordingStudioEmbeddable.configuration.mail_from.presence ||
        ActionMailer::Base.default[:from]
    end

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
