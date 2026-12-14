# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class SendToDeveloperTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  PASSWORD = "Password"

  setup do
    @previous_host = RecordingStudioEmbeddable.configuration.public_url_host
    @previous_limit = RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit
    @previous_window = RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window
    @previous_from = RecordingStudioEmbeddable.configuration.mail_from
    @previous_base_from = ActionMailer::Base.default[:from]
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ActionMailer::Base.default from: "from@example.com"
    RecordingStudioEmbeddable.configuration.public_url_host = "https://embeds.example.com"
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = 10
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window = 3600

    @owner = create_user("owner")
    @editor = create_user("editor")
    @viewer = create_user("viewer")
    Current.actor = @owner

    workspace = Workspace.create!(name: "Send #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @owner)
    grant_embed_management!(actor: @owner, recording: @root)
    grant_role!(@editor, :edit)
    grant_role!(@viewer, :view)

    @widget = @root.record(Widget, actor: @owner) { |widget| widget.title = "Press kit" }
    @embed = @widget.ensure_embed!(actor: @owner, enabled: true, allowed_embedder_domains: ["example.com"])
    @page = @root.record(Page, actor: @owner) { |page| page.title = "Unpublished page" }
    @page_embed = @page.ensure_embed!(actor: @owner, enabled: true, allowed_embedder_domains: ["example.com"])
  end

  teardown do
    RecordingStudioEmbeddable.configuration.public_url_host = @previous_host
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = @previous_limit
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window = @previous_window
    RecordingStudioEmbeddable.configuration.mail_from = @previous_from
    ActionMailer::Base.default from: @previous_base_from
    Rails.cache = @previous_cache
    Current.actor = nil
  end

  test "editor can send embed code and the flash names the address" do
    sign_in @editor

    perform_enqueued_jobs do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "dev@example.com" }
    end

    assert_redirected_to recording_studio_embeddable.edit_management_embed_path(@embed)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Sent to dev@example.com"

    mail = ActionMailer::Base.deliveries.last
    assert mail
    assert_equal ["dev@example.com"], mail.to
    iframe_src = "https://embeds.example.com/recording_studio_embeddable/embeds/#{@embed.token}"
    assert_includes mail.text_part.body.to_s, iframe_src
    html = mail.html_part.body.to_s
    assert_includes html, iframe_src
    assert_includes html, "&lt;iframe"
    assert_includes mail.text_part.body.to_s, "Press kit"
    assert_includes mail.text_part.body.to_s, "Paste it into the page's HTML"
  end

  test "viewer cannot send" do
    sign_in @viewer

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "dev@example.com" }
    end

    assert_response :not_found
  end

  test "disabled embed cannot send" do
    @widget.disable_embed!(actor: @editor)
    @embed.reload
    sign_in @editor

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "dev@example.com" }
    end

    assert_response :not_found
  end

  test "invalid email stays on the embed screen with an inline error" do
    sign_in @editor

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "not-an-email" }
    end

    assert_response :unprocessable_entity
    assert_select "*", text: /That doesn't look like an email/
    assert_select "input[name=email][aria-invalid=true]"
    assert_select "button", text: "Send to developer"
  end

  test "rate limit is per sender" do
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = 1
    sign_in @editor

    assert_enqueued_emails 1 do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "first@example.com" }
    end
    follow_redirect!

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "second@example.com" }
    end

    assert_response :too_many_requests
    assert_select "*", text: /That's enough sends for now/
  end

  test "button shows when embeddable is on and hides when it is off" do
    sign_in @editor

    get recording_studio_embeddable.edit_management_embed_path(@embed)
    assert_response :success
    assert_select "button", text: "Send to developer"
    assert_select "##{RecordingStudioEmbeddable::SEND_TO_DEVELOPER_MODAL_ID}"
    assert_select "input[type=email][name=email]"

    @widget.disable_embed!(actor: @editor)
    @embed.reload
    get recording_studio_embeddable.edit_management_embed_path(@embed)
    assert_response :success
    assert_select "button", text: "Send to developer", count: 0
    assert_select "##{RecordingStudioEmbeddable::SEND_TO_DEVELOPER_MODAL_ID}", count: 0
  end

  test "anonymous post enqueues nothing" do
    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
           params: { email: "dev@example.com" }
    end

    assert_includes [302, 401, 404], response.status
  end

  test "header injection and display-name emails are rejected" do
    sign_in @editor

    [
      "a@b.com\r\nBcc:x@y.com",
      "a@b.com,c@d.com",
      "Ada <ada@example.com>"
    ].each do |bad|
      assert_no_enqueued_emails do
        post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
             params: { email: bad }
      end
      assert_response :unprocessable_entity, bad
    end
  end

  test "rate limit window resets after it expires" do
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit = 1
    RecordingStudioEmbeddable.configuration.send_to_developer_rate_limit_window = 3600
    sign_in @editor

    travel_to Time.zone.parse("2026-12-14 12:00:00") do
      assert_enqueued_emails 1 do
        post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
             params: { email: "first@example.com" }
      end
      follow_redirect!

      assert_no_enqueued_emails do
        post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
             params: { email: "second@example.com" }
      end
      assert_response :too_many_requests
    end

    travel_to Time.zone.parse("2026-12-14 13:00:01") do
      assert_enqueued_emails 1 do
        post recording_studio_embeddable.send_to_developer_management_embed_path(@embed),
             params: { email: "third@example.com" }
      end
      assert_response :redirect
    end
  end

  test "unpublished page cannot send" do
    sign_in @editor

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(@page_embed),
           params: { email: "dev@example.com" }
    end

    assert_response :not_found
  end

  test "foreign embed cannot send" do
    Current.actor = @owner
    other_workspace = Workspace.create!(name: "Other #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(other_workspace, actor: @owner)
    grant_embed_management!(actor: @owner, recording: other_root)
    other_widget = other_root.record(Widget, actor: @owner) { |widget| widget.title = "Other kit" }
    other_embed = other_widget.ensure_embed!(actor: @owner, enabled: true, allowed_embedder_domains: ["example.com"])

    sign_in @editor
    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path(other_embed),
           params: { email: "dev@example.com" }
    end
    assert_response :not_found
  end

  test "missing embed cannot send" do
    sign_in @editor

    assert_no_enqueued_emails do
      post recording_studio_embeddable.send_to_developer_management_embed_path("00000000-0000-4000-8000-000000000000"),
           params: { email: "dev@example.com" }
    end

    assert_response :not_found
  end

  test "unpublished page hides the send button with the embed code" do
    sign_in @editor

    get recording_studio_embeddable.edit_management_embed_path(@page_embed)
    assert_response :success
    assert_includes response.body, "Ready to share it on your site?"
    assert_select "button", text: "Send to developer", count: 0
  end

  private

  def create_user(name)
    User.create!(
      email: "#{name}-#{SecureRandom.hex(4)}@example.com",
      password: PASSWORD,
      password_confirmation: PASSWORD
    )
  end

  def grant_role!(actor, role)
    result = RecordingStudioAccessible.grant_access(
      recording: @root,
      actor: actor,
      role: role,
      manager_actor: @owner
    )
    raise result.error unless result.success?
  end
end
