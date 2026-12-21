# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class EmbedStatsInlineScreenTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "inline-stats-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    sign_in @user
    Current.actor = @user
    workspace = Workspace.create!(name: "Inline stats #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: @root)
    @page = @root.record(Page, actor: @user) { |record| record.title = "Inline stats page" }
    @embed = @page.ensure_embed!(actor: @user, enabled: true)
  end

  teardown { Current.actor = nil if defined?(Current) }

  test "full page stats uses the admin inline screen on the management path" do
    insert_view(country: "FR", digest: "fr-1")

    get recording_studio_embeddable.stats_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "Stats"
    assert_includes response.body, "Countries"
    assert_includes response.body, "All views"
    assert_includes response.body, "Per day"
    assert_includes response.body, "last_30_days"
    assert_includes response.body, 'id="screen-filters"'
    assert_includes response.body, %(id="screen-chart" src="#{stats_path})
    assert_includes response.body, %(id="screen-table" src="#{stats_path})
    refute_includes response.body, "/admin/screens/embeds_stats"
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "a", text: "Stats"
  end

  test "modal stats keeps the management screen frame and admin regions on the same path" do
    get recording_studio_embeddable.stats_management_embed_path(@embed, modal: "1")

    assert_response :success
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 1
    assert_includes response.body, 'id="screen-filters"'
    assert_includes response.body, %(src="#{stats_path}?modal=1)
    refute_includes response.body, "/admin/screens"
  end

  test "admin chart and table turbo frames stay on the management path" do
    insert_view(country: "DE", digest: "de-1")

    get recording_studio_embeddable.stats_management_embed_path(@embed),
        headers: { "Turbo-Frame" => "screen-chart" }

    assert_response :success
    assert_includes response.body, '<turbo-frame id="screen-chart">'
    refute_includes response.body, RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID
    refute_includes response.body, "section_nav"

    get recording_studio_embeddable.stats_management_embed_path(@embed),
        headers: { "Turbo-Frame" => "screen-table" }

    assert_response :success
    assert_includes response.body, '<turbo-frame id="screen-table">'
    assert_includes response.body, "DE"
    assert_includes response.body, "Countries"
  end

  test "viewer and granularity filters change the series and keep country columns" do
    insert_view(country: "FR", digest: "human-a", bot: false)
    insert_view(country: "FR", digest: "human-a", bot: false)
    insert_view(country: "FR", digest: "bot-a", bot: true)

    get recording_studio_embeddable.stats_management_embed_path(
      @embed, range: "custom", from: Date.current.iso8601, to: Date.current.iso8601, viewer: "unique"
    )

    assert_response :success
    get recording_studio_embeddable.stats_management_embed_path(
      @embed, range: "custom", from: Date.current.iso8601, to: Date.current.iso8601, viewer: "unique"
    ), headers: { "Turbo-Frame" => "screen-chart" }

    assert_response :success
    assert_includes response.body, "Unique views"

    get recording_studio_embeddable.stats_management_embed_path(
      @embed, range: "custom", from: Date.current.iso8601, to: Date.current.iso8601, viewer: "humans"
    ), headers: { "Turbo-Frame" => "screen-table" }

    assert_response :success
    assert_includes response.body, "FR"
    assert_includes response.body, "Human views"
    assert_includes response.body, "Bot views"

    get recording_studio_embeddable.stats_management_embed_path(
      @embed, range: "7d", viewer: "all", granularity: "day"
    ), headers: { "Turbo-Frame" => "screen-chart" }

    assert_response :success
    assert_includes response.body, "All views"

    get recording_studio_embeddable.stats_management_embed_path(
      @embed, date_range_preset: "last_90_days"
    ), headers: { "Turbo-Frame" => "screen-filters" }

    assert_response :success
    assert_includes response.body, "last_30_days"
  end

  test "management authorizer 404s before the inline screen and staff screens stay site-admin" do
    outsider = User.create!(
      email: "inline-stats-out-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    sign_in outsider

    get recording_studio_embeddable.stats_management_embed_path(@embed)

    assert_response :not_found

    workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
    root = RecordingStudio.root_recording_for(workspace) ||
           RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: root)
    sign_in @user
    get "/admin/screens/embeds_stats"

    assert_response :not_found
  end

  test "without InlineScreen the fallback chart and countries table still render" do
    insert_view(country: "NZ", digest: "nz-1")
    RecordingStudioEmbeddable::Management::EmbedsController.inline_embed_stats_screen_available = false

    get recording_studio_embeddable.stats_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "NZ"
    assert_includes response.body, "Countries"
    assert_includes response.body, "Last 30 days"
    refute_includes response.body, 'id="screen-filters"'
  ensure
    RecordingStudioEmbeddable::Management::EmbedsController.inline_embed_stats_screen_available = nil
  end

  private

  def stats_path
    recording_studio_embeddable.stats_management_embed_path(@embed)
  end

  def insert_view(country:, digest:, bot: false)
    now = Time.current
    RecordingStudioEmbeddable::EmbeddableViewLog.create!(
      embed: @embed,
      root_recording_id: @page.root_recording_id.presence || @page.id,
      parent_recording_id: @page.id,
      status: "rendered",
      viewed_at: now,
      arrived_at: now,
      bot: bot,
      cache_hit: false,
      rate_limited: false,
      viewer_digest: digest,
      metadata: { "country" => country, "sample_rate" => 1 }
    )
  end
end
