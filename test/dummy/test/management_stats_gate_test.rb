# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class ManagementStatsGateTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  LOCK_PATH = "M16.5 10.5V6.75"

  setup do
    RecordingStudio::Gates.reset!
    @previous_gate = RecordingStudioEmbeddable.configuration.tab_gate
    @user = User.create!(
      email: "stats-gate-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    sign_in @user
    Current.actor = @user
    workspace = Workspace.create!(name: "Stats gate #{SecureRandom.hex(4)}")
    root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: root)
    @page = root.record(Page, actor: @user) { |record| record.title = "Stats gate page" }
    @embed = @page.ensure_embed!(actor: @user, enabled: true, allowed_embedder_domains: ["example.com"])
    insert_view
  end

  teardown do
    RecordingStudio::Gates.reset!
    RecordingStudioEmbeddable.configuration.tab_gate = @previous_gate
    Current.actor = nil if defined?(Current)
  end

  test "no registered check allows stats and does not lock the tab" do
    queries = view_log_selects { get stats_path }

    assert_response :success
    assert RecordingStudioEmbeddable.stats_allowed?(recording: @page, actor: @user)
    refute_includes response.body, "You can't open this yet"
    refute_lock_icon("Stats")
    refute_lock_icon("Style")
    assert queries.any?, "expected the open stats screen to read view logs"
  end

  test "an allowing check still shows stats" do
    register_check { true }

    queries = view_log_selects { get stats_path }

    assert_response :success
    refute_includes response.body, "You can't open this yet"
    refute_lock_icon("Stats")
    assert queries.any?, "expected an allowed stats screen to read view logs"
  end

  test "a denying check forbids stats without a query" do
    register_check { false }

    queries = view_log_selects { get stats_path }

    assert_response :forbidden
    assert_empty queries
    refute_includes response.body, "ZZ"
    refute_includes response.body, "Stats are on paid plans"
    refute RecordingStudioEmbeddable.stats_allowed?(recording: @page, actor: @user)
  end

  test "a redirecting gate redirects a full page and renders inside a turbo frame" do
    register_check do
      RecordingStudio::GateDecision.deny(
        redirect_to: "/docs/config",
        details: {
          title: "Stats need a paid plan",
          subtitle: "See who has been looking.",
          button: "See plans"
        }
      )
    end

    queries = view_log_selects { get stats_path }

    assert_redirected_to "/docs/config"
    assert_empty queries
    refute_includes response.body, "Stats need a paid plan"

    queries = view_log_selects { get stats_path, headers: frame_headers }

    assert_response :success
    assert_empty queries
    assert_equal "text/html", response.media_type
    assert_nil response.headers["Location"]
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID} h3",
                  text: "Stats need a paid plan"
    assert_includes response.body, "See who has been looking."
    assert_select "a[data-turbo-frame='_top'][href='/docs/config']", text: "See plans"
    refute_includes response.body, "ZZ"
    refute_includes response.body, "<html"
  end

  test "a turbo frame with no panel words uses the recording studio denial" do
    register_check { RecordingStudio::GateDecision.deny(redirect_to: "/docs/config") }

    get stats_path, headers: frame_headers

    assert_response :success
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID} h3",
                  text: "You can't open this yet"
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID} p",
                  text: "Your account doesn't include this."
    assert_select "a[data-turbo-frame='_top'][href='/docs/config']", text: "See options"
    refute_includes response.body, "ZZ"
  end

  test "a modal query without a frame still redirects" do
    register_check { RecordingStudio::GateDecision.deny(redirect_to: "/docs/config") }

    get recording_studio_embeddable.stats_management_embed_path(@embed, modal: "1")

    assert_redirected_to "/docs/config"
  end

  test "a modal query with the management frame renders the denial panel" do
    register_check do
      RecordingStudio::GateDecision.deny(
        redirect_to: "/docs/config",
        details: { title: "Stats need a paid plan", button: "See plans" }
      )
    end

    get recording_studio_embeddable.stats_management_embed_path(@embed, modal: "1"),
        headers: frame_headers

    assert_response :success
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID} h3",
                  text: "Stats need a paid plan"
    assert_select "a[data-turbo-frame='_top'][href='/docs/config']", text: "See plans"
    refute_includes response.body, "ZZ"
  end

  test "a denied gate locks stats in the nav on another screen" do
    register_check { RecordingStudio::GateDecision.deny(redirect_to: "/docs/config") }

    get recording_studio_embeddable.edit_management_embed_path(@embed)

    assert_response :success
    assert_lock_icon("Stats")
    refute_lock_icon("Style")
    refute_lock_icon("Embed")
  end

  test "tab_gate still locks stats with the empty state when the RS_Core gate also denies" do
    RecordingStudioEmbeddable.configuration.tab_gate = ->(screen:, controller:, recording:) { screen != :stats }
    register_check { RecordingStudio::GateDecision.deny(redirect_to: "/docs/config") }

    queries = view_log_selects { get stats_path }

    assert_response :success
    assert_empty queries
    assert_includes response.body, "Stats are on paid plans"
    refute_includes response.body, "ZZ"
    assert_nil response.headers["Location"]
    assert_lock_icon("Stats")
  end

  test "tab_gate still locks style and leaves stats open when the RS_Core gate allows" do
    RecordingStudioEmbeddable.configuration.tab_gate = lambda do |screen:, controller:, recording:|
      screen != :styling
    end
    register_check { true }

    get recording_studio_embeddable.styling_management_embed_path(@embed)

    assert_response :success
    assert_includes response.body, "Style is on paid plans"
    assert_lock_icon("Style")
    refute_lock_icon("Stats")

    queries = view_log_selects { get stats_path }

    assert_response :success
    assert queries.any?, "expected tab_gate styling lock not to close stats"
    refute_includes response.body, "Stats are on paid plans"
  end

  test "an off-site redirect is refused" do
    register_check { RecordingStudio::GateDecision.deny(redirect_to: "https://evil.test/plans") }

    get stats_path
    assert_response :forbidden
    assert_nil response.headers["Location"]

    get stats_path, headers: frame_headers
    assert_response :forbidden
    refute_includes response.body, "You can't open this yet"
  end

  private

  def stats_path
    recording_studio_embeddable.stats_management_embed_path(@embed, range: "30d", viewer: "humans")
  end

  def frame_headers(frame_id = RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID)
    {
      "Turbo-Frame" => frame_id,
      "Accept" => "text/html, application/xhtml+xml"
    }
  end

  def register_check(&)
    RecordingStudio.register_gate("embeddable.stats", "host.plan", &)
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
end
