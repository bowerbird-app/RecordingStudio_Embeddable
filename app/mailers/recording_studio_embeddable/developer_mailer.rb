# frozen_string_literal: true

module RecordingStudioEmbeddable
  class DeveloperMailer < ActionMailer::Base
    self.delivery_job = RecordingStudioEmbeddable::DeveloperMailDeliveryJob
    default from: -> { RecordingStudioEmbeddable::DeveloperMailer.from_address(self) }

    def embed_code(to:, title:, instructions:, embed_code:, sender_name:)
      assign_embed_code_body(
        title: SendToDeveloper.one_line(title),
        instructions: instructions,
        embed_code: embed_code,
        sender_name: SendToDeveloper.one_line(sender_name)
      )
      mail(to: to, subject: embed_code_subject(@title))
    end

    # Action Mailer calls only the Proc on this default. A host from address is
    # often itself a Proc, so call that here and return a String or nil.
    # A Proc that takes one argument receives the mailer, matching Action Mailer.
    def self.from_address(mailer = nil)
      configured = resolve_address(RecordingStudioEmbeddable.configuration.mail_from, mailer)
      return configured if configured.present?

      resolve_address(ActionMailer::Base.default[:from], mailer)
    end

    def self.resolve_address(address, mailer)
      return address unless address.respond_to?(:call)

      called =
        if mailer && address.respond_to?(:arity) && address.arity == 1
          mailer.instance_exec(mailer, &address)
        elsif mailer
          mailer.instance_exec(&address)
        else
          address.call
        end
      called.is_a?(String) ? called : nil
    end
    private_class_method :resolve_address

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
