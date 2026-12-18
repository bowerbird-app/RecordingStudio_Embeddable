# frozen_string_literal: true

require "application_system_test_case"

class EmbedManagementModalTest < ApplicationSystemTestCase
  setup do
    Rails.application.load_seed
    @user = User.find_by!(email: "admin@admin.com")
    @page = Page.find_by!(title: "Getting Started")
    @page_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: @page)
    @page_embed = @page_recording.embed
    @widget = Widget.find_by!(title: "Hello")
    @widget_recording = RecordingStudio::Recording.unscoped.find_by!(recordable: @widget)
    @widget_embed = @widget_recording.embed
  end

  teardown do
    Current.actor = @user
    restore_page_embed
    restore_widget_embed
    Current.actor = nil
  end

  test "page embed modal keeps tab changes, validation, and save inside the window" do
    sign_in_and_open_modals
    click_button "Page embed"

    assert_pills_in_dialog_header
    within_management_frame do
      assert_selector "h1", exact_text: "Style"
      assert_selector "[data-styling-form='true'][data-live-preview-bound='true']"
    end
    assert_active_section "Style"
    assert_inactive_section "Settings"
    click_management_section "Preview"
    within_management_frame do
      assert_selector "h1", exact_text: "Preview"
      assert_selector "iframe[loading='eager']"
    end
    assert_active_section "Preview"
    click_management_section "Embed"
    within_management_frame { assert_selector "h1", exact_text: "Embed" }
    assert_active_section "Embed"
    click_management_section "Style"
    assert_active_section "Style"
    click_management_section "Stats"
    within_management_frame { assert_selector "h1", exact_text: "Stats" }
    assert_active_section "Stats"
    click_management_section "Settings"
    within_management_frame do
      assert_selector "h1", exact_text: "Embed settings"
      assert_selector "[data-fp-style='primary']", exact_text: "Save changes"
      domains.fill_in with: "localhost"
      click_on "Save changes"
      assert_text "Invalid embedder domain: localhost"
      assert_text "Embed settings"
    end
    assert_active_section "Settings"
    assert_inactive_section "Style"
    within_management_frame do
      domains.fill_in with: "example.com"
      click_on "Save changes"
      assert_text "Embed settings updated."
    end
    assert_active_section "Settings"

    assert_current_path embed_modals_path
    within "[role=dialog]" do
      find(".flat-pack-modal__close button").click
    end
    assert_selector "##{RecordingStudioEmbeddable::MANAGEMENT_MODAL_ID}[aria-hidden='true']", visible: :all
  end

  test "chat button screen works inside the modal" do
    sign_in_and_open_modals
    click_button "Chat button"

    assert_pills_in_dialog_header
    assert_active_section "Chat button"
    assert_inactive_section "Style"
    within_management_frame do
      assert_text "Show the Chat button"
      assert_selector "iframe#embed-floating-preview"
      assert_selector "[data-action*='flat-pack--clipboard#copy']"
      choose "Bottom left"
    end

    within_frame "embed-floating-preview" do
      assert_selector "[data-recording-studio-widget][data-position='bottom-left']"
    end
    assert_current_path embed_modals_path
  end

  test "embed switch autosaves and keeps the accessible checked state" do
    sign_in_and_open_modals
    click_button "Page embed"

    click_management_section "Embed"
    within_management_frame do
      assert_selector "h1", exact_text: "Embed"
      assert_predicate embed_switch, :checked?
      assert_equal "true", accessible_checked
      assert_equal resolved_token("--switch-track-checked-background-color"), track_color
    end

    click_embed_switch

    within_management_frame do
      assert_text "Embeddable is off"
      refute_predicate embed_switch, :checked?
      assert_equal "false", accessible_checked
      assert_equal resolved_token("--switch-track-background-color"), track_color
    end

    click_embed_switch

    within_management_frame do
      assert_text "Embed code"
      assert_predicate embed_switch, :checked?
      assert_equal "true", accessible_checked
      assert_equal resolved_token("--switch-track-checked-background-color"), track_color
    end
  end

  private

  def sign_in_and_open_modals
    visit new_user_session_path
    click_button "Sign In"
    assert_selector "h1", exact_text: "Dummy embeddables"
    visit embed_modals_path
    assert_selector "h1", exact_text: "Manage embeds"
  end

  def assert_active_section(text)
    link = find(header_actions_selector + " a[aria-current='page']", exact_text: text)
    assert_includes link[:class], "fp-button-current"
  end

  def assert_inactive_section(text)
    link = find(header_actions_selector + " a", exact_text: text)
    assert_nil link["aria-current"]
    refute_includes link[:class], "fp-button-current"
  end

  def click_management_section(text)
    find(header_actions_selector + " a", exact_text: text).click
  end

  def assert_pills_in_dialog_header
    within "[role=dialog] .flat-pack-modal__header" do
      assert_selector "[data-flat-pack--navigable-target='headerActions'] a", text: "Embed"
      assert_selector ".flat-pack-modal__close button"
    end
  end

  def header_actions_selector
    "[data-flat-pack--navigable-target='headerActions'] .fp-button-group-menu__row"
  end

  def within_management_frame(&block)
    within "##{RecordingStudioEmbeddable::MANAGEMENT_SCREEN_FRAME_ID}", &block
  end

  def domains
    find("textarea[name='embed[allowed_embedder_domains_text]']")
  end

  def embed_switch
    find("input[name='embed[enabled]'][role='switch']", visible: :all)
  end

  def click_embed_switch
    embed_switch.find(:xpath, "./parent::label").click
  end

  def track_color
    page.evaluate_script(<<~JS)
      (() => {
        const input = document.querySelector("input[name='embed[enabled]'][role='switch']")
        return getComputedStyle(input.nextElementSibling).backgroundColor
      })()
    JS
  end

  def resolved_token(name)
    page.evaluate_script(<<~JS, name)
      (() => {
        const specified = getComputedStyle(document.documentElement).getPropertyValue(arguments[0]).trim()
        const probe = document.createElement("div")
        probe.style.backgroundColor = specified
        probe.hidden = true
        document.body.appendChild(probe)
        const color = getComputedStyle(probe).backgroundColor
        probe.remove()
        return color
      })()
    JS
  end

  def accessible_checked
    browser = page.driver.browser
    document = browser.execute_cdp("DOM.getDocument", depth: 0)
    node = browser.execute_cdp(
      "DOM.querySelector",
      nodeId: document.dig("root", "nodeId"),
      selector: "input[name='embed[enabled]'][role='switch']"
    )
    tree = browser.execute_cdp(
      "Accessibility.getPartialAXTree",
      nodeId: node.fetch("nodeId"),
      fetchRelatives: false
    )
    checked = tree.dig("nodes", 0, "properties")&.find { |property| property["name"] == "checked" }

    checked.dig("value", "value")
  end

  def restore_page_embed
    return unless @page_embed

    @page_embed.reload
    @page_embed.enabled = true
    @page_embed.allowed_embedder_domains = ["example.com"]
    @page_embed.persist_changes
  end

  def restore_widget_embed
    return unless @widget_embed

    @widget_embed.reload
    @widget_embed.floating_enabled = true
    @widget_embed.floating = { "position" => "bottom-right" }
    @widget_embed.persist_changes
  end
end
