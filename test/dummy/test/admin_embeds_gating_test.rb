# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminEmbedsGatingTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @password = "AdminEmbedsPassword!2026"
    @admin = User.create!(email: "embed-admin-#{SecureRandom.hex(4)}@example.com") do |user|
      user.password = @password
      user.password_confirmation = @password
    end
    @outsider = User.create!(email: "embed-outsider-#{SecureRandom.hex(4)}@example.com") do |user|
      user.password = @password
      user.password_confirmation = @password
    end
    workspace = Workspace.find_or_create_by!(name: "Studio Workspace")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @admin)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: @root, actor: @admin)
    raise result.error unless result.success?

    @embed = RecordingStudioEmbeddable::Embed.create!(
      enabled: true,
      token: "gatetoken#{SecureRandom.hex(4)}"
    )
  end

  test "a site admin can open the embeds section and list" do
    sign_in @admin

    get "/admin/sections/embeds"
    assert_response :success
    assert_includes response.body, "Embeds"

    get "/admin/screens/embeds_list"
    assert_response :success
    assert_includes response.body, "Views (30d)"
    assert_includes response.body, "date_range_preset"

    RecordingStudioEmbeddable::Embed.create!(
      enabled: false,
      token: "gateoff#{SecureRandom.hex(4)}"
    )
    get "/admin/screens/embeds_list/chart"
    assert_response :success
    assert_includes response.body, "Last 30 days"
    refute_includes response.body, "+100%"

    get "/admin/screens/embeds_list/table"
    assert_response :success
    assert_includes response.body, "Views (30d)"
    assert_includes response.body, "Off"
    assert_includes response.body, "Enable"

    get "/admin/screens/embeds_sites"
    assert_response :success
    assert_includes response.body, "Sites"
  end

  test "someone who is not a site admin is refused" do
    sign_in @outsider

    get "/admin/sections/embeds"
    assert_response :forbidden

    get "/admin/screens/embeds_list"
    assert_response :forbidden
  end

  test "only a site admin can toggle an embed" do
    sign_in @outsider
    post recording_studio_embeddable.toggle_admin_embed_path(@embed)
    assert_response :forbidden
    assert @embed.reload.enabled?

    sign_in @admin
    post recording_studio_embeddable.toggle_admin_embed_path(@embed)
    assert_response :redirect
    refute @embed.reload.enabled?

    post recording_studio_embeddable.toggle_admin_embed_path(@embed)
    assert_response :redirect
    assert @embed.reload.enabled?
  end

  test "the dummy pins the admin screen filter controller" do
    tags = ApplicationController.helpers.javascript_importmap_tags.to_s
    assert_includes tags, "controllers/recording_studio_admin/screen_filters_controller"
  end

  test "queries stay empty unless the access recording is the admin root" do
    context = Struct.new(:current_actor, :access_recording, :params).new(@outsider, @root, {})
    assert_equal 0, RecordingStudioEmbeddable::Admin::Queries.embeds(context).count

    admin_context = Struct.new(:current_actor, :access_recording, :params).new(@admin, @root, {})
    assert_operator RecordingStudioEmbeddable::Admin::Queries.embeds(admin_context).count, :>=, 1
  end
end
