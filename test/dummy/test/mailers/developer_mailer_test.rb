# frozen_string_literal: true

require "cgi"
require "test_helper"

class DeveloperMailerTest < ActionMailer::TestCase
  setup do
    @previous_host = RecordingStudioEmbeddable.configuration.public_url_host
    @previous_from = RecordingStudioEmbeddable.configuration.mail_from
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
  end

  teardown do
    RecordingStudioEmbeddable.configuration.public_url_host = @previous_host
    RecordingStudioEmbeddable.configuration.mail_from = @previous_from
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
    html = CGI.unescapeHTML(mail.html_part.body.to_s)

    [text, html].each do |part|
      assert_includes part, "Ada asked you to add this to your site."
      assert_includes part, "Press kit"
      assert_includes part, "Paste it into the page's HTML, or ask your web developer to add it."
      assert_includes part, iframe
      assert_includes part, "https://embeds.example.com/"
    end

    assert_includes html, "<pre"
    refute_match(%r{https?://www\.example\.com/}, text)
    refute_match(%r{https?://www\.example\.com/}, html)
  end

  test "mail_from overrides the host default" do
    RecordingStudioEmbeddable.configuration.mail_from = "embeds@host.example"
    mail = RecordingStudioEmbeddable::DeveloperMailer.embed_code(
      to: "dev@example.com",
      title: "Press kit",
      instructions: "Paste it.",
      embed_code: "<iframe src=\"https://embeds.example.com/x\"></iframe>",
      sender_name: "Ada"
    )

    assert_equal ["embeds@host.example"], mail.from
  end
end
