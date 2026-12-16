# frozen_string_literal: true

require "test_helper"

class DeveloperMailerTest < ActionMailer::TestCase
  setup do
    @previous_host = RecordingStudioEmbeddable.configuration.public_url_host
    @previous_from = RecordingStudioEmbeddable.configuration.mail_from
    @previous_base_from = ActionMailer::Base.default[:from]
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
    ActionMailer::Base.default from: "from@example.com"
  end

  teardown do
    RecordingStudioEmbeddable.configuration.public_url_host = @previous_host
    RecordingStudioEmbeddable.configuration.mail_from = @previous_from
    ActionMailer::Base.default from: @previous_base_from
  end

  test "html and text parts include title instructions sender and absolute iframe" do
    iframe = %(<iframe src="https://embeds.example.com/recording_studio_embeddable/embeds/tok"></iframe>)
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it into the page's HTML, or ask your web developer to add it.",
      embed_code: iframe,
      sender_name: "Ada"
    )

    assert_equal ["dev@example.com"], mail.to
    assert_equal "Add Press kit to your site", mail.subject
    assert_equal ["from@example.com"], mail.from
    assert mail.multipart?

    text = mail.text_part.body.to_s
    html = mail.html_part.body.to_s

    assert_includes text, "Ada asked you to add this to your site."
    assert_includes text, "Press kit"
    assert_includes text, "Paste it into the page's HTML, or ask your web developer to add it."
    assert_includes text, iframe
    assert_includes text, "https://embeds.example.com/"

    assert_includes html, "Ada asked you to add this to your site."
    assert_includes html, "Press kit"
    assert_includes html, "Paste it into the page"
    assert_includes html, "https://embeds.example.com/"
    assert_includes html, "&lt;iframe"
    assert_includes html, "<pre"
    refute_match(%r{https?://www\.example\.com/}, text)
    refute_match(%r{https?://www\.example\.com/}, html)
  end

  test "html part uses a borderless table frame not EmailCard" do
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it into the page's HTML, or ask your web developer to add it.",
      embed_code: %(<iframe src="https://embeds.example.com/x"></iframe>),
      sender_name: "Ada"
    )

    html = mail.html_part.body.to_s
    assert_includes html, 'align="center"'
    assert_includes html, "max-width:600px"
    assert_includes html, "Ada asked you to add this to your site."
    assert_includes html, "<pre"
    refute_includes html, "border:1px solid"
    refute_includes html, "border-radius:8px"
    refute_includes html, "EmailCard"
  end

  test "html part escapes title embed code and intro" do
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "<script>alert(1)</script>",
      instructions: "Paste it.",
      embed_code: %(<iframe src="https://embeds.example.com/x"></iframe>),
      sender_name: "<script>Ada</script>"
    )

    html = mail.html_part.body.to_s
    assert_includes html, "&lt;script&gt;"
    assert_includes html, "&lt;iframe"
    refute_includes html, "<script>"
    refute_includes html, "<iframe"
  end

  test "mail_from overrides ActionMailer::Base default and ignores ApplicationMailer" do
    RecordingStudioEmbeddable.configuration.mail_from = "embeds@host.example"
    ApplicationMailer.default from: "app@example.com"
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    )

    assert_equal ["embeds@host.example"], mail.from
  ensure
    ApplicationMailer.default from: "from@example.com"
  end

  test "blank mail_from calls a callable ActionMailer default from" do
    previous_from = ActionMailer::Base.default[:from]
    RecordingStudioEmbeddable.configuration.mail_from = nil
    ActionMailer::Base.default from: -> { "Host <no-reply@example.com>" }

    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    )

    assert_equal ["no-reply@example.com"], mail.from
  ensure
    ActionMailer::Base.default from: previous_from
  end

  test "callable mail_from is evaluated and receives the mailer" do
    previous_from = ActionMailer::Base.default[:from]
    ActionMailer::Base.default from: -> { "Host <no-reply@example.com>" }
    RecordingStudioEmbeddable.configuration.mail_from = lambda { |mailer|
      raise "expected the mailer" unless mailer.is_a?(RecordingStudioEmbeddable::DeveloperMailer)

      "Embeds <embeds@host.example>"
    }

    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    )

    assert_equal ["embeds@host.example"], mail.from
  ensure
    ActionMailer::Base.default from: previous_from
  end

  test "blank mail_from uses ActionMailer::Base default not ApplicationMailer" do
    RecordingStudioEmbeddable.configuration.mail_from = nil
    ActionMailer::Base.default from: "base@example.com"
    ApplicationMailer.default from: "app@example.com"
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    )

    assert_equal ["base@example.com"], mail.from
  ensure
    ApplicationMailer.default from: "from@example.com"
  end

  test "strips CR LF from title and sender before send" do
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press\r\nBcc: evil@example.com",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada\r\nTo: evil@example.com"
    )

    refute_includes mail.subject, "\r"
    refute_includes mail.subject, "\n"
    refute_includes mail.text_part.body.to_s, "\r"
    assert_nil mail.bcc
    assert_equal ["dev@example.com"], mail.to
  end

  test "deliver_later job does not log the recipient" do
    refute RecordingStudioEmbeddable::DeveloperMailDeliveryJob.log_arguments?

    io = StringIO.new
    previous_logger = ActiveJob::Base.logger
    ActiveJob::Base.logger = Logger.new(io)

    RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "secret-dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    ).deliver_later

    refute_includes io.string, "secret-dev@example.com"
  ensure
    ActiveJob::Base.logger = previous_logger
  end
end
