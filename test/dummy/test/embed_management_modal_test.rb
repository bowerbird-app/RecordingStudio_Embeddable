# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class EmbedManagementModalTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.find_or_create_by!(email: "admin@admin.com") do |record|
      record.password = "Password"
      record.password_confirmation = "Password"
    end
    sign_in @user
    Current.actor = @user

    workspace = Workspace.create!(name: "Modal #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(workspace, actor: @user)
    grant_embed_management!(actor: @user, recording: @root)
    @page = @root.record(Page, actor: @user) { |record| record.title = "Modal page" }
    @page_embed = @page.ensure_embed!(enabled: true, allowed_embedder_domains: ["example.com"])
    @widget = @root.record(Widget, actor: @user) { |widget| widget.title = "Modal chat" }
    @widget_embed = @widget.ensure_embed!(
      enabled: true,
      floating_enabled: true,
      floating: { "position" => "bottom-right" },
      allowed_embedder_domains: ["example.com"]
    )
  end

  teardown { Current.actor = nil }

  test "current tab is the active pill on the full page and after a frame change" do
    get recording_studio_embeddable.floating_management_embed_path(@widget_embed)

    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID}", count: 0
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 0
    assert_active_section "Chat button"
    assert_inactive_section "Embed"
    assert_inactive_section "Preview"
    assert_inactive_section "Style"
    assert_inactive_section "Settings"
    assert_inactive_section "Stats"

    get recording_studio_embeddable.styling_management_embed_path(@widget_embed),
        headers: frame_headers

    assert_modal_frame
    assert_active_section "Style"
    assert_inactive_section "Embed"
    assert_inactive_section "Preview"
    assert_inactive_section "Chat button"
    assert_inactive_section "Settings"

    get recording_studio_embeddable.settings_management_embed_path(@widget_embed),
        headers: frame_headers

    assert_modal_frame
    assert_active_section "Settings"
    assert_inactive_section "Style"
    assert_inactive_section "Chat button"
  end

  test "full page management screens omit the hardcoded close anchor" do
    screens = {
      edit: recording_studio_embeddable.edit_management_embed_path(@page_embed),
      preview: recording_studio_embeddable.preview_management_embed_path(@page_embed),
      styling: recording_studio_embeddable.styling_management_embed_path(@page_embed),
      settings: recording_studio_embeddable.settings_management_embed_path(@page_embed),
      stats: recording_studio_embeddable.stats_management_embed_path(@page_embed)
    }

    screens.each do |action, path|
      get path

      assert_response :success, "#{action} should render"
      assert_select "nav[aria-label='Page navigation']", count: 1
      assert_select "nav[aria-label='Page navigation'] a[aria-label='Close']", count: 0
      assert_select "nav[aria-label='Page navigation'] a[href=?]", root_path, count: 0
    end

    %i[preview styling settings stats].each do |action|
      get screens.fetch(action)

      assert_select "nav[aria-label='Page navigation'] a[href=?]",
                    recording_studio_embeddable.edit_management_embed_path(@page_embed)
    end

    get recording_studio_embeddable.floating_management_embed_path(@widget_embed)

    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "nav[aria-label='Page navigation'] a[aria-label='Close']", count: 0
    assert_select "nav[aria-label='Page navigation'] a[href=?]", root_path, count: 0
    assert_select "nav[aria-label='Page navigation'] a[href=?]",
                  recording_studio_embeddable.edit_management_embed_path(@widget_embed)
  end

  test "full page styling keeps the default layout" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID}", count: 0
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 0
    assert_includes response.body, "Style"
    refute_includes response.body, "variant=modal"
    assert_active_section "Style"
    assert_inactive_section "Embed"
    assert_inactive_section "Preview"
    assert_inactive_section "Settings"
    assert_inactive_section "Stats"
    assert_select "[data-fp-style=primary]", text: "Save", count: 1

    get recording_studio_embeddable.edit_management_embed_path(@page_embed)

    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID}", count: 0
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 0
    assert_active_section "Embed"
    assert_inactive_section "Preview"
    assert_select "a[href=?]", recording_studio_embeddable.preview_management_embed_path(@page_embed)
    assert_select "a[data-turbo=false]", count: 0
    refute_includes response.body, "variant=modal"

    assert_unpublished_embed_copy("page")
    assert_select ".fp-button-group-menu__row a", text: "Style", count: 0
    assert_select ".fp-button-group-menu__row button[disabled]", text: "Style", count: 1
    assert_select ".fp-button-group-menu__row button[disabled]", text: "Settings", count: 1
    assert_select ".fp-button-group-menu__row button[disabled]", text: "Stats", count: 1
  end

  test "unpublished settings and a second type use that type's name" do
    get recording_studio_embeddable.settings_management_embed_path(@page_embed)

    assert_response :success
    assert_unpublished_embed_copy("page")

    article = @root.record(Article, actor: @user) { |record| record.title = "Modal article" }
    article_embed = article.ensure_embed!(enabled: true, allowed_embedder_domains: ["example.com"])

    get recording_studio_embeddable.edit_management_embed_path(article_embed)

    assert_response :success
    assert_unpublished_embed_copy("article")
    refute_includes response.body, "Publish this page first"

    get recording_studio_embeddable.settings_management_embed_path(article_embed)

    assert_response :success
    assert_unpublished_embed_copy("article")
  end

  test "style color swatch reset targets are six-digit hex" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    swatches = css_select("[data-default-color]")
    assert_operator swatches.size, :>, 0
    swatches.each do |node|
      assert_match(/\A#[0-9a-fA-F]{6}\z/, node["data-default-color"].to_s)
    end
  end

  test "style color swatches without branding use theme css variables not black" do
    previous_resolver = RecordingStudioEmbeddable.configuration.theme_resolver
    original_defaults = RecordingStudioEmbeddable::Styling::RecordableDefaults.method(:call)
    RecordingStudioEmbeddable.configuration.theme_resolver = nil
    RecordingStudioEmbeddable::Styling::RecordableDefaults.define_singleton_method(:call) do |recording:|
      original_defaults.call(recording: recording).merge(defaults: {})
    end

    begin
      get recording_studio_embeddable.styling_management_embed_path(@page_embed)

      assert_response :success
      assert_select "[data-default-color='#000000']", count: 0
      assert_select "[data-default-color='var(--surface-background-color)']"
      assert_select "[data-default-color='var(--surface-content-color)']"
      assert_select "[data-default-color='var(--color-primary)']"
      assert_includes response.body, "background-color: var(--surface-background-color)"
      assert_includes response.body, "background-color: var(--surface-content-color)"
      assert_includes response.body, "background-color: var(--color-primary)"
    ensure
      RecordingStudioEmbeddable::Styling::RecordableDefaults.define_singleton_method(:call, original_defaults)
      RecordingStudioEmbeddable.configuration.theme_resolver = previous_resolver
    end
  end

  test "style width trigger is a round lg FlatPack button matching lg swatches" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    trigger = css_select("#embed-width-trigger").first
    assert trigger, "expected #embed-width-trigger"
    classes = trigger["class"].to_s
    assert_includes classes, "button-round-size-lg"
    refute_includes classes, "rounded-full"
    assert_includes response.body, "h-[var(--button-round-size-lg)]"
    assert_includes response.body, "w-[var(--button-round-size-lg)]"
    assert_select "[data-controller~='flat-pack--color-swatch']"
    assert_select "[data-controller~='flat-pack--font-swatch']"
  end

  test "style font swatch reset uses the kit event" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    assert_includes response.body, "font-swatch:reset"
    assert_select "[data-default-font]", minimum: 1
  end

  test "turbo frame request renders the modal variant" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed),
        headers: frame_headers

    assert_modal_frame
    assert_includes response.body, "Style"
    assert_operator response.body.index(">Save<"), :<, response.body.index('id="embed-styling-preview"')
    assert_operator response.body.index("</form>"), :<, response.body.index('id="embed-styling-preview"')
    assert_includes response.body, "variant=modal"
    assert_includes response.body, ">Settings<"
    assert_select "a[data-turbo=false]", count: 0
    assert_match(/data-turbo-frame="#{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}"/, response.body)
  end

  test "locked style and stats stay in the modal header actions" do
    get recording_studio_embeddable.styling_management_embed_path(@page_embed, lock_tabs: "1"),
        headers: frame_headers

    assert_modal_frame
    assert_includes response.body, "Style is on paid plans."
    assert_header_lock "Style"
    assert_header_lock "Stats"
    assert_select "[data-fp-screen-header-actions] a", text: "Embed"
    assert_select "[data-fp-screen-header-actions] a", text: "Preview"
    assert_select "[data-fp-screen-header-actions] a", text: "Settings"
  end

  test "variant and modal params render the modal variant without a frame header" do
    get recording_studio_embeddable.settings_management_embed_path(@widget_embed, variant: "modal")

    assert_modal_frame
    assert_includes response.body, "Embed settings"
    assert_includes response.body, "Allowed domains (one per line)"

    get recording_studio_embeddable.stats_management_embed_path(@widget_embed, modal: "1")

    assert_modal_frame
    assert_includes response.body, "Stats"
  end

  test "preview screen marks preview as the active pill and the document stays framable" do
    document_path = recording_studio_embeddable.preview_management_embed_path(@page_embed, document: 1)

    get recording_studio_embeddable.preview_management_embed_path(@page_embed)

    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID}", count: 0
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 0
    assert_active_section "Preview"
    assert_inactive_section "Embed"
    assert_inactive_section "Style"
    assert_select "iframe[src=?][loading=eager][referrerpolicy=?]", document_path, "strict-origin-when-cross-origin"
    assert_includes response.body, "h-[32rem]"
    refute_includes response.body, 'name="turbo-visit-control"'

    get document_path

    assert_response :success
    assert_includes response.body, 'name="turbo-visit-control"'
    refute_includes response.body, RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID
    refute_includes response.body, RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID
    assert_equal "frame-ancestors 'self'", response.headers["Content-Security-Policy"]
    assert_nil response.headers["X-Frame-Options"]

    get recording_studio_embeddable.preview_management_embed_path(@page_embed),
        headers: frame_headers

    assert_modal_frame
    assert_active_section "Preview"
    assert_inactive_section "Embed"
    assert_select "iframe[src=?][loading=eager][referrerpolicy=?]", document_path, "strict-origin-when-cross-origin"
  end

  test "settings validation error and successful save stay in the frame" do
    patch recording_studio_embeddable.management_embed_path(@widget_embed),
          params: settings_params("localhost"),
          headers: frame_headers

    assert_response :unprocessable_entity
    assert_modal_frame
    assert_select "[role=alert]", text: /Invalid embedder domain: localhost/
    assert_includes response.body, "Embed settings"
    assert_active_section "Settings"
    assert_inactive_section "Style"
    assert_select "[data-fp-style=primary]", text: "Save changes", count: 1

    patch recording_studio_embeddable.management_embed_path(@widget_embed),
          params: settings_params("partner.example"),
          headers: frame_headers

    assert_response :redirect
    assert_match(/variant=modal/, response.location)
    follow_redirect!

    assert_response :success
    assert_modal_frame
    assert_includes response.body, "Embed settings updated."
    @widget_embed.reload
    assert_includes @widget_embed.allowed_domains, "partner.example"
    assert @widget_embed.enabled?
  end

  test "full page settings save still redirects into the default layout" do
    patch recording_studio_embeddable.management_embed_path(@widget_embed),
          params: {
            form_context: "settings",
            embed: { allowed_embedder_domains_text: "partner.example" }
          }

    assert_response :redirect
    refute_match(/variant=modal/, response.location)
    follow_redirect!
    assert_response :success
    assert_select "nav[aria-label='Page navigation']", count: 1
    assert_includes response.body, "Embed settings updated."
    assert_active_section "Settings"
    assert_select "[data-fp-style=primary]", text: "Save changes", count: 1
  end

  test "modal section tabs render at medium size" do
    get recording_studio_embeddable.floating_management_embed_path(@widget_embed),
        headers: frame_headers

    assert_modal_frame
    [ "Embed", "Preview", "Style", "Chat button", "Settings", "Stats" ].each do |label|
      nodes = css_select("[data-fp-screen-header-actions] .fp-button-group-menu__row a, [data-fp-screen-header-actions] .fp-button-group-menu__row button").select do |node|
        node.text.strip == label
      end
      assert_equal 1, nodes.size, "expected one section tab #{label.inspect}"
      classes = nodes.first["class"].to_s
      assert_includes classes, "fp-control-size-md", label
      refute_includes classes, "fp-control-size-sm", label
    end
  end

  test "floating screen renders in the modal frame" do
    get recording_studio_embeddable.floating_management_embed_path(@widget_embed),
        headers: frame_headers

    assert_modal_frame
    assert_includes response.body, "Chat button"
    assert_select "iframe#embed-floating-preview"
    assert_includes response.body, "flat-pack--clipboard#copy"
    assert_includes response.body, "contentDocument"
    assert_includes response.body, "turbo:frame-load"
  end

  test "styling validation error stays in the frame" do
    patch recording_studio_embeddable.styling_management_embed_path(@page_embed),
          params: {
            variant: "modal",
            embed: { appearance: { text_color: "not-a-color" }, sizing: { width: "100%", height: "auto" } }
          },
          headers: frame_headers

    assert_response :unprocessable_entity
    assert_modal_frame
    assert_select "[role=alert]", text: /Text color must be a valid hex color/
    assert_active_section "Style"
    assert_inactive_section "Settings"
    assert_select "[data-fp-style=primary]", text: "Save", count: 1
  end

  test "disabled styling renders a status notice" do
    previous = RecordingStudioEmbeddable.configuration.allow_custom_styling
    RecordingStudioEmbeddable.configuration.allow_custom_styling = false

    get recording_studio_embeddable.styling_management_embed_path(@page_embed)

    assert_response :success
    assert_select "[role=status]", text: /Custom styling is currently disabled for this embed/
    assert_select "[role=alert]", count: 0
  ensure
    RecordingStudioEmbeddable.configuration.allow_custom_styling = previous
  end

  test "demo page renders one modal shell and an opener for page and widget" do
    Rails.application.load_seed
    get embed_modals_path

    assert_response :success
    assert_select "##{RecordingStudioEmbeddable::MANAGEMENT_MODAL_ID}", count: 1
    assert_select ".flat-pack-modal__header", count: 1
    assert_select ".flat-pack-modal__footer", count: 1
    assert_select ".fp-modal__close button", minimum: 1
    assert_select "[data-controller~='flat-pack--navigable']", count: 1
    assert_select "[data-fp-modal-scroll=page]", count: 1
    refute_includes response.body, "fp-modal-dialog-cap"
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 1
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_FRAME_ID}", count: 0
    assert_includes response.body, RecordingStudioEmbeddable::MANAGEMENT_MODAL_PLACEHOLDER_SRC
    assert_includes response.body, RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID
    assert_select "[data-recording-studio-embeddable-management-src]", count: 2
    assert_select "button", text: "Page embed"
    assert_select "button", text: "Chat button"
    page_src = css_select("[data-recording-studio-embeddable-management-src]").first["data-recording-studio-embeddable-management-src"]
    widget_src = css_select("[data-recording-studio-embeddable-management-src]").last["data-recording-studio-embeddable-management-src"]
    page = Page.find_by!(title: "Getting Started")
    widget = Widget.find_by!(title: "Hello")
    page_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: page)
    widget_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: widget)
    assert_includes page_src, "/management/recordings/#{page_recording.id}/embed"
    assert_includes page_src, "tab=styling"
    assert_includes page_src, "variant=modal"
    refute_includes page_src, "/styling"
    assert_includes widget_src, "/management/recordings/#{widget_recording.id}/embed"
    assert_includes widget_src, "tab=floating"
    assert_includes widget_src, "variant=modal"
    assert_select "[data-recording-studio-embeddable-management-src][data-turbo-prefetch=false]", count: 2
  end

  private

  def frame_headers
    { "Turbo-Frame" => RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID }
  end

  def settings_params(domains)
    {
      variant: "modal",
      form_context: "settings",
      embed: { allowed_embedder_domains_text: domains }
    }
  end

  def assert_active_section(text)
    nodes = css_select(".fp-button-group-menu__row a[aria-current=page]").select { |node| node.text.strip == text }
    assert_equal 1, nodes.size, "expected one active section #{text.inspect}"
    assert_includes nodes.first["class"].to_s, "fp-button-current"
  end

  def assert_inactive_section(text)
    nodes = css_select(".fp-button-group-menu__row a").select { |node| node.text.strip == text }
    assert_equal 1, nodes.size, "expected one section link #{text.inspect}"
    assert_nil nodes.first["aria-current"]
    refute_includes nodes.first["class"].to_s, "fp-button-current"
  end

  def assert_unpublished_embed_copy(kind)
    assert_includes response.body, "Ready to share it on your site?"
    assert_includes response.body, "Publish this #{kind} first, then you can add it to any website."
    refute_includes response.body, "Embeddable unavailable"
    refute_includes response.body, "You need to publish this page before you can enable embeddable."
  end

  LOCK_PATH = "M16.5 10.5V6.75"

  def assert_header_lock(label)
    node = css_select("[data-fp-screen-header-actions] a, [data-fp-screen-header-actions] button").find do |control|
      control.text.strip == label
    end
    assert node, "expected #{label.inspect} in the modal header actions"
    assert_includes node.to_s, LOCK_PATH, "expected a lock icon on #{label}"
  end

  def assert_modal_frame
    assert_response :success unless response.redirect? || response.unprocessable?
    assert_select "turbo-frame##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", count: 1
    assert_select "[data-fp-screen-header-actions] .fp-button-group-menu__row", minimum: 1
    assert_select "nav[aria-label='Page navigation']", count: 0
    refute_match(/<html/i, response.body)
  end
end
