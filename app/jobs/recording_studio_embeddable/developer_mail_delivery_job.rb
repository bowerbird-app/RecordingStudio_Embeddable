# frozen_string_literal: true

module RecordingStudioEmbeddable
  class DeveloperMailDeliveryJob < ActionMailer::MailDeliveryJob
    self.log_arguments = false
  end
end
