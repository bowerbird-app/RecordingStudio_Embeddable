# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class EmbedSettingsEnabledTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @previous = {
      public_embeds_enabled: RecordingStudioEmbeddable.configuration.public_embeds_enabled,
      allow_any_domain: RecordingStudioEmbeddable.configuration.allow_any_domain,
      require_domain_allowlist: RecordingStudioEmbeddable.configuration.require_domain_allowlist,
      rate_limiting_enabled: RecordingStudioEmbeddable.configuration.rate_limiting_enabled
    }
    RecordingStudioEmbeddable.configuration.public_embeds_enabled = true
    RecordingStudioEmbeddable.configuration.allow_any_domain = false
    RecordingStudioEmbeddable.configuration.require_domain_allowlist = true
    RecordingStudioEmbeddable.configuration.rate_limiting_enabled = false

    @user = User.find_or_create_by!(email: "admin@admin.com") do |record|
      record.password = "Password"
      record.password_confirmation = "Password"
    end
    sign_in @user
    Current.actor = @user

    workspace = Workspace.create!(name: "Settings enabled #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: root)
    @page = root.record(Page, actor: @user) { |record| record.title = "Settings enabled page" }
    @embed = @page.ensure_embed!(actor: @user, enabled: true, allowed_embedder_domains: ["example.com"])
    publish!(@page)
  end

  teardown do
    @previous.each { |key, value| RecordingStudioEmbeddable.configuration.public_send("#{key}=", value) }
    Current.actor = nil
  end

  test "saving Settings without embed enabled leaves an enabled embed on" do
    patch recording_studio_embeddable.management_embed_path(@embed),
          params: {
            form_context: "settings",
            embed: {
              allowed_embedder_domains_text: "www.w3schools.com",
              blocked_embedder_domains_text: ""
            }
          }

    assert_response :redirect
    @embed.reload
    assert @embed.enabled?
    assert_equal ["www.w3schools.com"], @embed.allowed_domains

    get "/recording_studio_embeddable/embeds/#{@embed.token}",
        headers: { "Referer" => "https://www.w3schools.com/html/tryit.asp" }
    assert_response :success
    refute_equal "frame-ancestors 'none'", response.headers["Content-Security-Policy"]
  end

  test "saving Settings does not turn a disabled embed on" do
    @page.update_embed!(actor: @user, enabled: false)

    patch recording_studio_embeddable.management_embed_path(@embed),
          params: {
            form_context: "settings",
            embed: { allowed_embedder_domains_text: "example.com", enabled: "1" }
          }

    assert_response :redirect
    refute @embed.reload.enabled?
  end

  test "turning Embeddable off from the Embed form still works" do
    patch recording_studio_embeddable.management_embed_path(@embed),
          params: { embed: { enabled: "0" } }

    assert_response :redirect
    refute @embed.reload.enabled?

    get "/recording_studio_embeddable/embeds/#{@embed.token}",
        headers: { "Referer" => "https://example.com/page" }
    assert_response :not_found
    assert_equal "frame-ancestors 'none'", response.headers["Content-Security-Policy"]
  end

  test "Embed form still treats a missing enabled param as off" do
    patch recording_studio_embeddable.management_embed_path(@embed),
          params: { embed: { allowed_embedder_domains_text: "example.com" } }

    assert_response :redirect
    refute @embed.reload.enabled?
  end

  private

  def publish!(recording)
    return if recording.currently_published?

    result = RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      actor: @user,
      attributes: { slug: "settings-enabled-#{SecureRandom.hex(3)}", status: "published" }
    )
    raise result.error unless result.success?
  end
end
