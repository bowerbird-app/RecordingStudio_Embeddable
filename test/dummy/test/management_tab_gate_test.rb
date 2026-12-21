# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "active_job/test_helper"

class ManagementTabGateTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  LOCK_PATH = "M16.5 10.5V6.75"

  setup do
    @previous_gate = RecordingStudioEmbeddable.configuration.tab_gate
    @user = User.create!(
      email: "tab-gate-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    sign_in @user
    Current.actor = @user
    workspace = Workspace.create!(name: "Tab gate #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: root)
    @page = root.record(Page, actor: @user) { |record| record.title = "Gated page" }
    @embed = @page.ensure_embed!(actor: @user, enabled: true, allowed_embedder_domains: ["example.com"])
    @embed.appearance = { "background_color" => "#123456" }
    @embed.persist_changes!
    publish!(@page)
    insert_view
  end

  teardown do
    RecordingStudioEmbeddable.configuration.tab_gate = @previous_gate
    Current.actor = nil if defined?(Current)
  end

  test "open stats still queries and shows the country" do
    queries = view_log_selects do
      get recording_studio_embeddable.stats_management_embed_path(@embed)
    end

    assert_response :success
    assert queries.any?, "expected the open stats screen to read view logs"
    refute_includes response.body, "Stats are on paid plans"
    refute_lock_icon("Stats")
    refute_lock_icon("Style")

    get recording_studio_embeddable.stats_management_embed_path(@embed),
        headers: { "Turbo-Frame" => "screen-table" }
    assert_response :success
    assert_includes response.body, "ZZ"
  end

  test "false locks stats without a query and with the default copy" do
    RecordingStudioEmbeddable.configuration.tab_gate = ->(screen:, controller:, recording:) { false }

    queries = view_log_selects { get stats_path }

    assert_response :success
    assert_empty queries
    assert_includes response.body, "Stats are on paid plans"
    assert_includes response.body, "See who has been looking."
    refute_includes response.body, "ZZ"
    assert_select "a", text: "Upgrade", count: 0
    assert_lock_icon("Stats")
    assert_lock_icon("Style")
    refute_lock_icon("Embed")
    refute_lock_icon("Settings")
  end

  test "a hash locks stats with the upgrade link and blocks other formats" do
    RecordingStudioEmbeddable.configuration.tab_gate = lambda do |screen:, controller:, recording:|
      next true unless screen == :stats

      { message: "Pro plans include view stats.", upgrade_url: "/plans", upgrade_label: "See plans" }
    end

    queries = view_log_selects { get stats_path }

    assert_response :success
    assert_empty queries
    assert_includes response.body, "Pro plans include view stats."
    assert_select "a[href='/plans']", text: "See plans"
    refute_includes response.body, "ZZ"
    refute_includes response.body, "Stats are on paid plans"

    queries = view_log_selects { get stats_path, as: :json }

    assert_response :success
    assert_empty queries
    assert_includes response.body, "Pro plans include view stats."
    refute_includes response.body, "ZZ"
  end

  test "false rejects styling updates and the public embed keeps its colour" do
    RecordingStudioEmbeddable.configuration.tab_gate = ->(screen:, controller:, recording:) { false }
    before = @embed.reload.appearance

    get recording_studio_embeddable.styling_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "Style is on paid plans"
    assert_includes response.body, "Colours and type stay as they are."
    assert_select "input[name='embed[appearance][background_color]']", count: 0
    assert_select "button", text: "Save", count: 0
    assert_lock_icon("Style")

    patch recording_studio_embeddable.styling_management_embed_path(@embed),
          params: { embed: { appearance: { background_color: "#abcdef" } } }

    assert_response :forbidden
    assert_includes response.body, "Style is on paid plans"
    assert_equal before, @embed.reload.appearance

    get recording_studio_embeddable.settings_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "Allowed domains (one per line)"
    refute_includes response.body, "Style is on paid plans"

    assert_public_embed_keeps_colour_and_logs
  end

  test "a hash locks style with the upgrade link" do
    RecordingStudioEmbeddable.configuration.tab_gate = lambda do |screen:, controller:, recording:|
      { message: "Colour picks are on paid plans.", upgrade_url: "https://billing.example/upgrade", upgrade_label: "Upgrade" }
    end

    get recording_studio_embeddable.styling_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "Colour picks are on paid plans."
    assert_select "a[href=?]", "https://billing.example/upgrade", text: "Upgrade"
    assert_select "input[name='embed[appearance][background_color]']", count: 0
    assert_equal "#123456", @page.resolved_embed_theme[:background_color]
  end

  test "the dummy request flag locks both tabs" do
    queries = view_log_selects do
      get recording_studio_embeddable.stats_management_embed_path(@embed, lock_tabs: "1")
    end

    assert_response :success
    assert_empty queries
    assert_includes response.body, "Stats are on paid plans."
    assert_select "a[href='/docs/config']", text: "Upgrade"
    assert_lock_icon("Stats")
    assert_lock_icon("Style")
    refute_includes response.body, "ZZ"
  end

  private

  def stats_path
    recording_studio_embeddable.stats_management_embed_path(@embed, range: "30d", viewer: "humans")
  end

  def view_log_selects
    queries = []
    callback = lambda do |_name, _start, _finish, _id, payload|
      sql = payload[:sql].to_s
      queries << sql if sql.match?(/recording_studio_embeddable_view_logs/i) && sql.match?(/\A\s*SELECT/i)
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
    queries
  end

  def assert_lock_icon(label)
    control = nav_control(label)
    assert control, "expected a #{label} tab"
    assert_includes control.to_s, LOCK_PATH, "expected a lock icon on #{label}"
  end

  def refute_lock_icon(label)
    control = nav_control(label)
    assert control, "expected a #{label} tab"
    refute_includes control.to_s, LOCK_PATH, "expected #{label} to stay unlocked"
  end

  def nav_control(label)
    css_select("a, button").find { |node| node.text.strip == label }
  end

  def insert_view
    RecordingStudioEmbeddable::EmbeddableViewLog.create!(
      embed: @embed,
      root_recording_id: @page.root_recording_id.presence || @page.id,
      parent_recording_id: @page.id,
      status: "rendered",
      viewed_at: Time.current,
      arrived_at: Time.current,
      bot: false,
      cache_hit: false,
      rate_limited: false,
      viewer_digest: "viewer-zz",
      metadata: { "country" => "ZZ", "sample_rate" => 1 }
    )
  end

  def publish!(recording)
    return if recording.currently_published?

    result = RecordingStudioPublishable::Services::Publishables::Update.call(
      parent_recording: recording,
      actor: @user,
      attributes: { slug: "tab-gate-#{SecureRandom.hex(3)}", status: "published" }
    )
    raise result.error unless result.success?
  end

  def assert_public_embed_keeps_colour_and_logs
    previous = {
      rate_limiting_enabled: RecordingStudioEmbeddable.configuration.rate_limiting_enabled,
      view_logging_enabled: RecordingStudioEmbeddable.configuration.view_logging_enabled,
      view_log_success_sample_rate: RecordingStudioEmbeddable.configuration.view_log_success_sample_rate,
      async_view_logging: RecordingStudioEmbeddable.configuration.async_view_logging
    }
    RecordingStudioEmbeddable.configuration.rate_limiting_enabled = false
    RecordingStudioEmbeddable.configuration.view_logging_enabled = true
    RecordingStudioEmbeddable.configuration.view_log_success_sample_rate = 1
    RecordingStudioEmbeddable.configuration.async_view_logging = true

    assert_enqueued_jobs 1, only: RecordingStudioEmbeddable::LogViewJob do
      get "/recording_studio_embeddable/embeds/#{@embed.token}", headers: { "Origin" => "https://example.com" }
    end
    assert_response :success
    assert_includes response.body, "#123456"
    assert_difference -> { RecordingStudioEmbeddable::EmbeddableViewLog.where(embed: @embed).count }, 1 do
      perform_enqueued_jobs
    end
    assert_equal "#123456", @page.resolved_embed_theme[:background_color]

    document = RecordingStudioEmbeddable::Services::RenderEmbedDocument.call(recording: @page, embed: @embed.reload)
    assert document.success?, document.error.to_s
    assert_includes document.value!, "#123456"
  ensure
    previous&.each { |key, value| RecordingStudioEmbeddable.configuration.public_send("#{key}=", value) }
  end
end
