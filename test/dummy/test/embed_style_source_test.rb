# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class EmbedStyleSourceTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.find_or_create_by!(email: "admin@admin.com") do |record|
      record.password = "Password"
      record.password_confirmation = "Password"
    end
    sign_in @user
    Current.actor = @user

    workspace = Workspace.create!(name: "Style source #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: @root)

    @page = @root.record(Page, actor: @user) { |record| record.title = "Custom page" }
    @page_embed = @page.ensure_embed!(enabled: true, allowed_embedder_domains: ["example.com"])

    @article = @root.record(Article, actor: @user) { |record| record.title = "Choice article" }
    @article_embed = @article.ensure_embed!(enabled: true, allowed_embedder_domains: ["example.com"])

    @widget = @root.record(Widget, actor: @user) { |record| record.title = "Locked widget" }
    @widget_embed = @widget.ensure_embed!(
      enabled: true,
      floating_enabled: true,
      allowed_embedder_domains: ["example.com"]
    )

    @previous_resolver = RecordingStudioEmbeddable.configuration.theme_resolver
    RecordingStudioEmbeddable.configuration.theme_resolver = DummyEmbedTheme.method(:resolve)
  end

  teardown do
    RecordingStudioEmbeddable.configuration.theme_resolver = @previous_resolver
    Current.actor = nil
  end

  test "style tab renders custom, choice, and locked modes" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    assert_select "select[name='embed[appearance][style_source]']", count: 0
    refute_includes response.body, "Styled by the"
    refute_includes response.body, "Match Journal"
    assert_select "input[name='embed[appearance][text_color]']"
    assert_select "input[name='embed[sizing][width]']:not([disabled])"
    assert_select "#embed-width-trigger"
    assert_select "button[type=submit]", text: "Save"
    assert_select "button", text: "Reset"

    get recording_studio_embeddable.styling_management_embed_path(@article_embed)

    assert_response :success
    assert_select "select[name='embed[appearance][style_source]'] option[value=inherit][selected]"
    assert_select "[data-recording-studio-embeddable--style-source-target=customControls][hidden]"
    assert_select "select[name='embed[appearance][style_source]'] option[value=inherit]", text: "Match Journal"
    assert_select "select[name='embed[appearance][style_source]'] option[value=custom]", text: "Custom"
    refute_includes response.body, "Matching the"
    refute_includes response.body, "Change in"
    assert_select "a[href='/journal/style']", count: 0
    assert_select "input[name='embed[appearance][text_color]'][value='#7c2d12']"
    assert_select "input[name='embed[sizing][width]'][disabled]"
    assert_select "button[type=submit]", text: "Save"
    assert_select "[data-recording-studio-embeddable--style-source-target=customControls][hidden] button", text: "Reset"

    @article_embed.appearance = { "style_source" => "custom", "text_color" => "#112233" }
    @article_embed.persist_changes!

    get recording_studio_embeddable.styling_management_embed_path(@article_embed)

    assert_response :success
    assert_select "select[name='embed[appearance][style_source]'] option[value=custom][selected]"
    assert_select "[data-recording-studio-embeddable--style-source-target=customControls]"
    assert_select "[data-recording-studio-embeddable--style-source-target=customControls][hidden]", count: 0
    assert_select "input[name='embed[appearance][text_color]'][value='#112233']"
    assert_select "input[name='embed[sizing][width]']:not([disabled])"
    assert_select "#embed-width-trigger"
    assert_select "button", text: "Reset"

    get recording_studio_embeddable.styling_management_embed_path(@widget_embed)

    assert_response :success
    assert_select "select[name='embed[appearance][style_source]']", count: 0
    assert_includes response.body, "Styled by the press center."
    refute_includes response.body, "Change in"
    assert_select "a[href='/press-center/style']", count: 0
    assert_select "input[name='embed[appearance][accent_color]']", count: 0
    assert_select "input[name='embed[sizing][width]']", count: 0
    assert_select "#embed-width-trigger", count: 0
    assert_select "button[type=submit]", count: 0
    assert_select "button", text: "Reset", count: 0
  end

  test "choice custom prefills empty swatches from the inherited colours" do
    @article_embed.appearance = { "style_source" => "custom" }
    @article_embed.persist_changes!

    get recording_studio_embeddable.styling_management_embed_path(@article_embed)

    assert_response :success
    assert_select "input[name='embed[appearance][text_color]'][value='#7c2d12']"
    assert_select "input[name='embed[appearance][background_color]'][value='#fff7ed']"
  end

  test "switching to inherit keeps the saved colours and custom brings them back" do
    @article_embed.appearance = {
      "style_source" => "custom",
      "text_color" => "#112233",
      "background_color" => "#abcdef"
    }
    @article_embed.sizing = { "width" => "60%", "height" => "auto" }
    @article_embed.persist_changes!

    patch recording_studio_embeddable.styling_management_embed_path(@article_embed),
          params: {
            embed: {
              appearance: { style_source: "inherit", text_color: "#000000", background_color: "#111111" },
              sizing: { width: "80%", height: "auto" }
            }
          }

    assert_response :redirect
    @article_embed.reload
    assert_equal "inherit", @article_embed.appearance["style_source"]
    assert_equal "#112233", @article_embed.appearance["text_color"]
    assert_equal "#abcdef", @article_embed.appearance["background_color"]
    assert_equal "60%", @article_embed.sizing["width"]
    assert_equal "100%", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: @article, embed: @article_embed)
    assert_equal "#7c2d12", @article.resolved_embed_theme[:text_color]

    patch recording_studio_embeddable.styling_management_embed_path(@article_embed),
          params: {
            embed: {
              appearance: { style_source: "custom" },
              sizing: { width: "80%", height: "auto" }
            }
          }

    assert_response :redirect
    @article_embed.reload
    assert_equal "custom", @article_embed.appearance["style_source"]
    assert_equal "#112233", @article_embed.appearance["text_color"]
    assert_equal "#abcdef", @article_embed.appearance["background_color"]
    assert_equal "80%", @article_embed.sizing["width"]
    assert_equal "80%", RecordingStudioEmbeddable::Styling::WidthMode.applied_width(recording: @article, embed: @article_embed)
    assert_equal "#112233", @article.resolved_embed_theme[:text_color]
  end

  test "saving non-color styling with default css variable swatches succeeds" do
    @page_embed.appearance = {
      "background_color" => "#ffffff",
      "text_color" => "#0f172a"
    }
    @page_embed.persist_changes!

    patch recording_studio_embeddable.styling_management_embed_path(@page_embed),
          params: {
            embed: {
              appearance: {
                background_color: "var(--surface-background-color)",
                text_color: "var(--surface-content-color)",
                muted_text_color: "var(--surface-muted-content-color)",
                accent_color: "var(--color-primary)",
                border_color: "var(--surface-border-color)",
                font_family: "serif"
              },
              sizing: { width: "80%", height: "auto" }
            }
          }

    assert_response :redirect
    follow_redirect!
    assert_response :success
    refute_includes response.body, "must be a valid hex color"
    @page_embed.reload
    refute @page_embed.appearance.key?("background_color")
    refute @page_embed.appearance.key?("text_color")
    refute @page_embed.appearance.key?("muted_text_color")
    refute @page_embed.appearance.key?("accent_color")
    refute @page_embed.appearance.key?("border_color")
    refute_equal "var(--surface-background-color)", @page_embed.appearance["background_color"]
    assert_equal "serif", @page_embed.appearance["font_family"]
    assert_equal "80%", @page_embed.sizing["width"]
  end

  test "switching style to custom with default css variable colours does not store those tokens" do
    patch recording_studio_embeddable.styling_management_embed_path(@article_embed),
          params: {
            embed: {
              appearance: {
                style_source: "custom",
                background_color: "var(--surface-background-color)",
                text_color: "var(--surface-content-color)",
                accent_color: "var(--color-primary)"
              },
              sizing: { width: "100%", height: "auto" }
            }
          }

    assert_response :redirect
    @article_embed.reload
    assert_equal "custom", @article_embed.appearance["style_source"]
    refute @article_embed.appearance.key?("background_color")
    refute @article_embed.appearance.key?("text_color")
    refute @article_embed.appearance.key?("accent_color")
  end

  test "resetting colours by posting default css variable tokens clears saved overrides" do
    @page_embed.appearance = {
      "background_color" => "#abcdef",
      "text_color" => "#123456",
      "muted_text_color" => "#654321",
      "accent_color" => "#ff00aa",
      "border_color" => "#00ffaa"
    }
    @page_embed.persist_changes!

    patch recording_studio_embeddable.styling_management_embed_path(@page_embed),
          params: {
            embed: {
              appearance: {
                background_color: "var(--surface-background-color)",
                text_color: "var(--surface-content-color)",
                muted_text_color: "var(--surface-muted-content-color)",
                accent_color: "var(--color-primary)",
                border_color: "var(--surface-border-color)"
              },
              sizing: { width: "100%", height: "auto" }
            }
          }

    assert_response :redirect
    @page_embed.reload
    refute @page_embed.appearance.key?("background_color")
    refute @page_embed.appearance.key?("text_color")
    refute @page_embed.appearance.key?("muted_text_color")
    refute @page_embed.appearance.key?("accent_color")
    refute @page_embed.appearance.key?("border_color")
  end

  test "a blank resolver falls back and a locked embed ignores stored colours" do
    @widget_embed.appearance = { "accent_color" => "#ff0000", "style_source" => "custom" }
    @widget_embed.persist_changes!

    assert_equal "#0f766e", @widget.resolved_embed_theme[:accent_color]
    assert_equal "#ff0000", @widget_embed.reload.appearance["accent_color"]

    RecordingStudioEmbeddable.configuration.theme_resolver = nil

    assert_equal "#111827", @widget.resolved_embed_theme[:accent_color]

    RecordingStudioEmbeddable.configuration.theme_resolver = ->(**) { {} }

    assert_equal "#111827", @widget.resolved_embed_theme[:accent_color]
  end
end
