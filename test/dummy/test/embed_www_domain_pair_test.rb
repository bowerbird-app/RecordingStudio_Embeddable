# frozen_string_literal: true

require "test_helper"

class EmbedWwwDomainPairTest < ActionDispatch::IntegrationTest
  setup do
    @previous = {
      public_embeds_enabled: RecordingStudioEmbeddable.configuration.public_embeds_enabled,
      allow_any_domain: RecordingStudioEmbeddable.configuration.allow_any_domain,
      require_domain_allowlist: RecordingStudioEmbeddable.configuration.require_domain_allowlist,
      require_publishable: RecordingStudioEmbeddable.configuration.require_publishable,
      rate_limiting_enabled: RecordingStudioEmbeddable.configuration.rate_limiting_enabled
    }
    RecordingStudioEmbeddable.configuration.public_embeds_enabled = true
    RecordingStudioEmbeddable.configuration.allow_any_domain = false
    RecordingStudioEmbeddable.configuration.require_domain_allowlist = true
    RecordingStudioEmbeddable.configuration.require_publishable = false
    RecordingStudioEmbeddable.configuration.rate_limiting_enabled = false

    @user = User.create!(
      email: "www-pair-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @user
    workspace = Workspace.create!(name: "WWW pair #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    @page = root.record(Page, actor: @user) { |record| record.title = "WWW pair page" }
    @embed = @page.ensure_embed!(actor: @user, enabled: true, allowed_embedder_domains: ["w3schools.com"])
    publish!(@page)

    @widget = root.record(Widget, actor: @user) { |record| record.title = "WWW pair widget" }
    @widget_embed = @widget.ensure_embed!(
      actor: @user,
      enabled: true,
      floating_enabled: true,
      allowed_embedder_domains: ["w3schools.com"]
    )
  end

  teardown do
    @previous.each { |key, value| RecordingStudioEmbeddable.configuration.public_send("#{key}=", value) }
    Current.actor = nil
  end

  test "iframe allows the www counterpart and sets both frame-ancestors" do
    get iframe_path, headers: { "Referer" => "https://www.w3schools.com/html/tryit.asp" }

    assert_response :success
    csp = response.headers["Content-Security-Policy"]
    assert_includes csp, "https://w3schools.com"
    assert_includes csp, "https://www.w3schools.com"
    refute_includes csp, "https://blog.w3schools.com"
    assert_equal ["w3schools.com"], @embed.reload.allowed_domains
  end

  test "iframe allows the bare host when the stored entry is www" do
    @page.update_embed!(actor: @user, allowed_embedder_domains: ["www.w3schools.com"])
    @embed.reload

    get iframe_path, headers: { "Referer" => "https://w3schools.com/html/tryit.asp" }

    assert_response :success
    csp = response.headers["Content-Security-Policy"]
    assert_includes csp, "https://w3schools.com"
    assert_includes csp, "https://www.w3schools.com"
    assert_equal ["www.w3schools.com"], @embed.reload.allowed_domains
  end

  test "iframe still refuses other subdomains" do
    get iframe_path, headers: { "Referer" => "https://blog.w3schools.com/page" }

    assert_response :forbidden
  end

  test "blocking the bare host also blocks www" do
    @page.update_embed!(actor: @user, blocked_embedder_domains: ["w3schools.com"])
    @embed.reload

    get iframe_path, headers: { "Referer" => "https://www.w3schools.com/html/tryit.asp" }

    assert_response :forbidden
  end

  test "blocking the www host also blocks the bare host" do
    @page.update_embed!(
      actor: @user,
      allowed_embedder_domains: ["www.w3schools.com"],
      blocked_embedder_domains: ["www.w3schools.com"]
    )
    @embed.reload

    get iframe_path, headers: { "Referer" => "https://w3schools.com/html/tryit.asp" }

    assert_response :forbidden
  end

  test "launcher allows the www counterpart origin" do
    get launcher_path, headers: { "Origin" => "https://www.w3schools.com" }

    assert_response :success
    assert_equal "https://www.w3schools.com", response.headers["Access-Control-Allow-Origin"]
  end

  test "popup frame-ancestors include the www pair" do
    get popup_path, headers: { "Referer" => "https://www.w3schools.com/page" }

    assert_response :success
    csp = response.headers["Content-Security-Policy"]
    assert_includes csp, "https://w3schools.com"
    assert_includes csp, "https://www.w3schools.com"
  end

  private

  def iframe_path
    "/recording_studio_embeddable/embeds/#{@embed.token}"
  end

  def launcher_path
    "/recording_studio_embeddable/embeds/#{@widget_embed.token}/launcher"
  end

  def popup_path
    "/widgets/#{@widget_embed.token}"
  end

  def publish!(recording)
    return if recording.currently_published?

    result = RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      actor: @user,
      attributes: { slug: "www-pair-#{SecureRandom.hex(3)}", status: "published" }
    )
    raise result.error unless result.success?
  end
end
