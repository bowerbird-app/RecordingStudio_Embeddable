# frozen_string_literal: true

require "application_system_test_case"

class SendToDeveloperSystemTest < ApplicationSystemTestCase
  include ActiveJob::TestHelper

  setup do
    Rails.application.load_seed
    @previous_host = RecordingStudioEmbeddable.configuration.public_url_host
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
    ActionMailer::Base.default from: "from@example.com"
    @widget = Widget.find_by!(title: "Hello")
    @recording = RecordingStudio::Recording.unscoped.find_by!(recordable: @widget)
    @embed = @recording.ensure_embed!(
      actor: User.find_by!(email: "admin@admin.com"),
      enabled: true
    )
  end

  teardown do
    RecordingStudioEmbeddable.configuration.public_url_host = @previous_host
  end

  test "manager sends embed code from the embed tab" do
    visit new_user_session_path
    click_button "Sign In"
    assert_selector "h1", exact_text: "Dummy embeddables"
    visit recording_studio_embeddable.edit_management_embed_path(@embed)

    assert_text "Embed code"
    assert_text "Send to developer"
    click_button "Send to developer"

    within "##{RecordingStudioEmbeddable::SEND_TO_DEVELOPER_MODAL_ID}" do
      fill_in "Their email", with: "not-an-email"
      click_button "Send"
    end
    assert_text "That doesn't look like an email."

    perform_enqueued_jobs do
      within "##{RecordingStudioEmbeddable::SEND_TO_DEVELOPER_MODAL_ID}" do
        fill_in "Their email", with: "dev@example.com"
        click_button "Send"
      end
      assert_text "Sent to dev@example.com"
    end

    page.save_screenshot("/opt/cursor/artifacts/send-to-developer-flash.png")
  end
end
