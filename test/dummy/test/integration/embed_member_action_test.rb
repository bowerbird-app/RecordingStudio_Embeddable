# frozen_string_literal: true

require "test_helper"

class EmbedMemberActionTest < ActionDispatch::IntegrationTest
  TEST_PASSWORD = "EmbedProofPassword!2026"

  def test_get_embed_actions_path_returns_snippet_payload
    page_recording, token = provision_view_client_and_page_embed!
    view_log_count = RecordingStudioEmbeddable::EmbeddableViewLog.count

    get "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/embed",
        headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: true)
    assert_equal view_log_count, RecordingStudioEmbeddable::EmbeddableViewLog.count
  end

  def test_get_embed_short_alias_returns_snippet_payload
    page_recording, token = provision_view_client_and_page_embed!

    get "/recording_studio_api/api/v1/pages/#{page_recording.id}/embed",
        headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: true)
  end

  def test_get_embed_without_bearer_token_is_unauthorized
    page_recording, = provision_view_client_and_page_embed!

    get "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/embed"

    assert_response :unauthorized
  end

  def test_get_embed_out_of_scope_page_is_not_found
    _page_recording, token = provision_view_client_and_page_embed!
    other_page = provision_foreign_page_embed!

    get "/recording_studio_api/api/v1/pages/#{other_page.id}/actions/embed",
        headers: { "Authorization" => "Bearer #{token}" }

    assert_response :not_found
  end

  def test_soft_registered_embed_handler_is_gem_owned
    action = RecordingStudioApi.capability_action(:embed)

    assert action
    assert_equal RecordingStudioEmbeddable::Api::EmbedRecording, action.handler
  end

  def test_embed_action_openapi_copy_describes_the_payload_without_access_roles
    action = RecordingStudioApi.capability_action(:embed)
    openapi = action.openapi
    responses = openapi.fetch(:responses)
    description = openapi.fetch(:description)

    assert_equal RecordingStudioEmbeddable::Api::ACTION_SUMMARY, openapi.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::ACTION_DESCRIPTION, description
    refute_includes description, "Press Kit"
    RecordingStudioEmbeddable::Api::ACTION_RESPONSE_DESCRIPTIONS.each do |status, text|
      response = responses[status] || responses[status.to_s] || responses[status.to_sym]
      assert response, "missing #{status} response in #{responses.keys.inspect}"
      assert_equal text, response.fetch(:description)
    end

    blob = [
      openapi.fetch(:summary),
      description,
      *responses.values.map { |entry| entry.fetch(:description) }
    ].join(" ").downcase
    assert_match(/enabled/, blob)
    assert_match(/embed_code/, blob)
    assert_match(/iframe/, blob)
    assert_match(/read/, blob)
    assert_match(/\bview access\b/, blob)
    %w[role admin authorized accessible permission].each do |word|
      refute_match(/\b#{Regexp.escape(word)}\b/, blob)
    end
    refute_includes blob, ":view"
    refute_includes blob, ":edit"
  end

  def test_view_caller_with_existing_embed_returns_payload
    page_recording, token = provision_view_only_client_and_page!(with_embed: true)

    get "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/embed",
        headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: true)
  end

  def test_recording_without_embed_is_not_found_and_does_not_create_one
    page_recording, token = provision_view_only_client_and_page!

    assert_nil page_recording.embed

    get "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/embed",
        headers: { "Authorization" => "Bearer #{token}" }

    assert_response :not_found
    assert_match(/isn't set up for this recording yet/i, response.body)
    assert_match(/enable_embed/i, response.body)
    assert_match(/open the Embed screen once/i, response.body)
    refute_match(/press center/i, response.body)
    assert_nil page_recording.reload.embed
    assert_equal 0, embed_count(page_recording)
  end

  def test_enable_embed_action_openapi_copy_avoids_forbidden_words
    action = RecordingStudioApi.capability_action(:enable_embed)
    openapi = action.openapi
    responses = openapi.fetch(:responses)
    description = openapi.fetch(:description)

    assert_equal RecordingStudioEmbeddable::Api::ENABLE_EMBED_ACTION_SUMMARY, openapi.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::ENABLE_EMBED_ACTION_DESCRIPTION, description
    refute_includes description, "Press Kit"
    RecordingStudioEmbeddable::Api::ENABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS.each do |status, text|
      response = responses[status] || responses[status.to_s] || responses[status.to_sym]
      assert response, "missing #{status} response in #{responses.keys.inspect}"
      assert_equal text, response.fetch(:description)
    end

    blob = [
      openapi.fetch(:summary),
      description,
      *responses.values.map { |entry| entry.fetch(:description) }
    ].join(" ").downcase
    assert_match(/enabled/, blob)
    assert_match(/embed_code/, blob)
    %w[role admin authorized accessible permission access authorization].each do |word|
      refute_match(/\b#{Regexp.escape(word)}\b/, blob)
    end
    refute_includes blob, ":view"
    refute_includes blob, ":edit"
    refute_includes blob, ":admin"
  end

  def test_enable_embed_is_registered_on_public_api_only
    public_action = RecordingStudioApi.capability_action(:enable_embed, api: :public)
    operations_action = if RecordingStudioApi.configuration.respond_to?(:fetch_api)
                          begin
                            RecordingStudioApi.capability_action(:enable_embed, api: :operations)
                          rescue StandardError
                            nil
                          end
                        end

    assert public_action
    assert_equal RecordingStudioEmbeddable::Api::EnableEmbedRecording, public_action.handler
    assert_equal :edit, public_action.required_role
    assert_nil operations_action
  end

  def test_admin_enable_embed_turns_embedding_on_and_returns_payload
    page_recording, token = provision_role_client_and_page!(role: :admin)

    assert_nil page_recording.embed

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/enable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: true)
    embed = page_recording.reload.embed
    assert embed
    assert embed.enabled?
    assert_equal 1, embed_count(page_recording)
  end

  def test_enable_embed_is_idempotent
    page_recording, token = provision_role_client_and_page!(role: :admin)
    page_recording.ensure_embed!(enabled: true, actor: Current.actor)
    child = page_recording.embed_child_recording
    created_before = events_for(child, "created").size
    updated_before = events_for(child, "embeddable.embed.updated").size

    2.times do
      post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/enable_embed",
           headers: { "Authorization" => "Bearer #{token}" }
      assert_response :ok
    end

    assert_equal 1, embed_count(page_recording)
    assert page_recording.reload.embed.enabled?
    assert_equal created_before, events_for(child, "created").size
    assert_equal updated_before, events_for(child, "embeddable.embed.updated").size
  end

  def test_editor_can_enable_embed
    page_recording, token = provision_role_client_and_page!(role: :edit)

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/enable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: true)
    embed = page_recording.reload.embed
    assert embed
    assert embed.enabled?
  end

  def test_viewer_cannot_enable_embed
    page_recording, token = provision_role_client_and_page!(role: :view)

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/enable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :forbidden
    assert_nil page_recording.reload.embed
  end

  def test_disable_embed_action_openapi_copy_avoids_forbidden_words
    action = RecordingStudioApi.capability_action(:disable_embed)
    openapi = action.openapi
    responses = openapi.fetch(:responses)
    description = openapi.fetch(:description)

    assert_equal RecordingStudioEmbeddable::Api::DISABLE_EMBED_ACTION_SUMMARY, openapi.fetch(:summary)
    assert_equal RecordingStudioEmbeddable::Api::DISABLE_EMBED_ACTION_DESCRIPTION, description
    refute_includes description, "Press Kit"
    RecordingStudioEmbeddable::Api::DISABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS.each do |status, text|
      response = responses[status] || responses[status.to_s] || responses[status.to_sym]
      assert response, "missing #{status} response in #{responses.keys.inspect}"
      assert_equal text, response.fetch(:description)
    end

    blob = [
      openapi.fetch(:summary),
      description,
      *responses.values.map { |entry| entry.fetch(:description) }
    ].join(" ").downcase
    assert_match(/enabled/, blob)
    assert_match(/embed_code/, blob)
    %w[role admin authorized accessible permission access authorization].each do |word|
      refute_match(/\b#{Regexp.escape(word)}\b/, blob)
    end
    refute_includes blob, ":view"
    refute_includes blob, ":edit"
    refute_includes blob, ":admin"
  end

  def test_disable_embed_is_registered_on_public_api_only
    public_action = RecordingStudioApi.capability_action(:disable_embed, api: :public)
    operations_action = if RecordingStudioApi.configuration.respond_to?(:fetch_api)
                          begin
                            RecordingStudioApi.capability_action(:disable_embed, api: :operations)
                          rescue StandardError
                            nil
                          end
                        end

    assert public_action
    assert_equal RecordingStudioEmbeddable::Api::DisableEmbedRecording, public_action.handler
    assert_equal :edit, public_action.required_role
    assert_nil operations_action
  end

  def test_admin_disable_embed_turns_embedding_off_and_returns_payload
    page_recording, token = provision_role_client_and_page!(role: :admin)
    page_recording.ensure_embed!(enabled: true, actor: Current.actor)

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/disable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: false)
    embed = page_recording.reload.embed
    assert embed
    refute embed.enabled?
    assert_equal 1, embed_count(page_recording)
  end

  def test_disable_embed_is_idempotent
    page_recording, token = provision_role_client_and_page!(role: :admin)
    page_recording.ensure_embed!(enabled: false, actor: Current.actor)
    child = page_recording.embed_child_recording
    created_before = events_for(child, "created").size
    updated_before = events_for(child, "embeddable.embed.updated").size

    2.times do
      post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/disable_embed",
           headers: { "Authorization" => "Bearer #{token}" }
      assert_response :ok
    end

    assert_equal 1, embed_count(page_recording)
    refute page_recording.reload.embed.enabled?
    assert_equal created_before, events_for(child, "created").size
    assert_equal updated_before, events_for(child, "embeddable.embed.updated").size
  end

  def test_editor_can_disable_embed
    page_recording, token = provision_role_client_and_page!(role: :edit)
    page_recording.ensure_embed!(enabled: true, actor: Current.actor)

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/disable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    assert_snippet_payload(JSON.parse(response.body), enabled: false)
    refute page_recording.reload.embed.enabled?
  end

  def test_viewer_cannot_disable_embed
    page_recording, token = provision_role_client_and_page!(role: :view)
    page_recording.ensure_embed!(enabled: true, actor: Current.actor)

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/disable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :forbidden
    assert page_recording.reload.embed.enabled?
  end

  def test_disable_embed_without_embed_is_not_found_and_does_not_create_one
    page_recording, token = provision_role_client_and_page!(role: :admin)

    assert_nil page_recording.embed

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/disable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :not_found
    assert_match(/isn't set up for this recording yet/i, response.body)
    assert_match(/no embed to turn off/i, response.body)
    assert_nil page_recording.reload.embed
    assert_equal 0, embed_count(page_recording)
  end

  def test_enable_embed_rejects_a_recording_that_is_not_embeddable
    page_recording, token = provision_role_client_and_page!(role: :admin)
    original = RecordingStudioEmbeddable::Renderer.method(:options_for)
    RecordingStudioEmbeddable::Renderer.define_singleton_method(:options_for) { |*| { enabled: false } }

    post "/recording_studio_api/api/v1/pages/#{page_recording.id}/actions/enable_embed",
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :not_found
    assert_nil page_recording.reload.embed
  ensure
    RecordingStudioEmbeddable::Renderer.define_singleton_method(:options_for, original) if original
  end

  def test_enable_embed_lookup_contract_follows_each_recordable
    looked = RecordingStudioApi.lookup(action: :enable_embed, api: :public)
    page = looked.input_contract_for("Page")
    article = looked.input_contract_for("Article")
    widget = looked.input_contract_for("Widget")

    assert_nil looked.input_contract_for("Document")
    assert_nil looked.input_contract_for("Folder")
    assert_nil looked.input_contract_for("Missing::Recordable")

    refute_includes contract_field_names(page), :style_source
    assert_includes contract_field_names(page), :font
    assert_equal page_colour_names, colour_property_names(page)

    assert_includes contract_field_names(article), :style_source
    assert_includes contract_field_names(article), :font
    assert_equal %w[accent_color background_color text_color], colour_property_names(article)
    refute_includes colour_property_names(article), "font_family"
    refute_includes colour_property_names(article), "max_width"
    refute_includes colour_property_names(article), "padding_scale"

    refute_includes contract_field_names(widget), :style_source
    refute_includes contract_field_names(widget), :font
    assert_equal %w[accent_color accent_text_color background_color text_color], colour_property_names(widget)

    %i[width allowed_embedder_domains blocked_embedder_domains].each do |name|
      assert_includes contract_field_names(page), name
      assert_includes contract_field_names(article), name
      assert_includes contract_field_names(widget), name
    end
  end

  def test_enable_embed_catalog_publishes_page_fields_and_keeps_the_success_schema
    catalog = RecordingStudioApi::Services::DocumentationCatalog.call
    endpoint = catalog_action_endpoint(catalog, resource: "pages", action: "enable_embed")
    properties = request_properties(endpoint)
    fields = endpoint.dig(:input_contract, :fields) || endpoint.dig("input_contract", "fields")

    refute_includes properties.keys.map(&:to_s), "style_source"
    assert_includes properties.keys.map(&:to_s), "font"
    assert_includes properties.keys.map(&:to_s), "colours"
    assert_includes properties.keys.map(&:to_s), "width"
    assert_equal page_colour_names, colour_property_names(fields)
    assert_includes success_required(endpoint), "enabled"
    assert_includes success_required(endpoint), "embed_code"
  end

  def test_enable_embed_rejects_style_source_for_page
    page_recording, token = provision_role_client_and_page!(role: :admin)

    post enable_embed_path(page_recording),
         params: { style_source: "inherit" },
         as: :json,
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :unprocessable_entity
    assert_match(/style_source/, response.body)
    assert_nil page_recording.reload.embed
    assert_equal 0, embed_count(page_recording)
  end

  def test_enable_embed_rejects_an_undeclared_colour_and_a_wildcard_domain
    page_recording, token = provision_role_client_and_page!(role: :admin)

    post enable_embed_path(page_recording),
         params: { colours: { not_a_colour: "#ffffff" } },
         as: :json,
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :unprocessable_entity
    assert_match(/not_a_colour/, response.body)
    assert_nil page_recording.reload.embed

    post enable_embed_path(page_recording),
         params: { allowed_embedder_domains: ["*"] },
         as: :json,
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :unprocessable_entity
    assert_match(/Invalid embedder domain/, response.body)
    assert_nil page_recording.reload.embed
    assert_equal 0, embed_count(page_recording)
  end

  def test_enable_embed_saves_width_and_domains_for_page
    page_recording, token = provision_role_client_and_page!(role: :admin)

    post enable_embed_path(page_recording),
         params: {
           width: "80%",
           allowed_embedder_domains: ["news.example.com"],
           blocked_embedder_domains: ["spam.example"]
         },
         as: :json,
         headers: { "Authorization" => "Bearer #{token}" }

    assert_response :ok
    embed = page_recording.reload.embed
    assert embed.enabled?
    assert_equal "80%", embed.sizing["width"]
    assert_equal "auto", embed.sizing["height"]
    assert_equal ["news.example.com"], embed.allowed_domains
    assert_equal ["spam.example"], embed.blocked_domains
    assert_equal 1, embed_count(page_recording)
  end

  def test_iframe_embed_route_still_mounted
    recognized = Rails.application.routes.recognize_path(
      "/recording_studio_embeddable/embeds/example-token"
    )

    assert_equal "recording_studio_embeddable/embeds", recognized[:controller]
    assert_equal "show", recognized[:action]
  end

  private

  def assert_snippet_payload(body, enabled:)
    assert_equal %w[embed_code enabled].sort, body.keys.sort
    assert_equal enabled, body.fetch("enabled")
    snippet = body.fetch("embed_code")
    assert snippet.is_a?(String)
    if snippet.empty?
      return
    end

    assert_includes snippet, "<iframe"
    refute_includes snippet.downcase, "<!doctype"
    refute_includes snippet.downcase, "<html"
    assert_match(
      %r{src="https://example.com/recording_studio_embeddable/embeds/[^"]+"},
      snippet
    )
  end

  def events_for(recording, action)
    RecordingStudio::Event.where(recording_id: recording.id, action: action)
  end

  def provision_role_client_and_page!(role:)
    owner = create_user
    Current.actor = owner
    workspace = Workspace.create!(name: "Embed #{role} #{SecureRandom.hex(4)}")
    root_recording = RecordingStudio.create_root_recording!(workspace, actor: owner)
    bootstrap_admin!(root_recording: root_recording, actor: owner)
    page_recording = record_page!(root_recording: root_recording, title: "Embed #{role} page")
    token = issue_client_token!(
      access_point_recording: root_recording,
      manager_actor: owner,
      role: role,
      name: "Embed #{role} client"
    )

    [ page_recording, token ]
  end

  def provision_view_only_client_and_page!(with_embed: false)
    owner = create_user
    Current.actor = owner
    workspace = Workspace.create!(name: "Embed view-only #{SecureRandom.hex(4)}")
    root_recording = RecordingStudio.create_root_recording!(workspace, actor: owner)
    bootstrap_admin!(root_recording: root_recording, actor: owner)
    page_recording = record_page!(root_recording: root_recording, title: "Embed view-only page")
    page_recording.ensure_embed!(enabled: true, actor: owner) if with_embed
    token = issue_client_token!(
      access_point_recording: root_recording,
      manager_actor: owner,
      role: :view,
      name: "Embed view-only client"
    )

    [ page_recording, token ]
  end

  def provision_view_client_and_page_embed!
    user = create_user
    Current.actor = user
    workspace = Workspace.create!(name: "Embed proof #{SecureRandom.hex(4)}")
    root_recording = RecordingStudio.create_root_recording!(workspace, actor: user)
    access_recording = bootstrap_admin!(root_recording: root_recording, actor: user)
    page_recording = record_page!(root_recording: root_recording, title: "Embed proof page")
    page_recording.ensure_embed!(enabled: true, actor: user)
    token = issue_client_token!(access_recording: access_recording, name: "Embed proof client")

    [ page_recording, token ]
  end

  def provision_foreign_page_embed!
    user = create_user(email: "foreign-#{SecureRandom.hex(4)}@example.com")
    Current.actor = user
    workspace = Workspace.create!(name: "Foreign #{SecureRandom.hex(4)}")
    root_recording = RecordingStudio.create_root_recording!(workspace, actor: user)
    bootstrap_admin!(root_recording: root_recording, actor: user)
    page_recording = record_page!(root_recording: root_recording, title: "Foreign page")
    page_recording.ensure_embed!(enabled: true, actor: user)
    page_recording
  end

  def create_user(email: "embed-#{SecureRandom.hex(4)}@example.com")
    User.create!(email: email, password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD)
  end

  def bootstrap_admin!(root_recording:, actor:)
    result = RecordingStudioAccessible.bootstrap_owner_access!(
      recording: root_recording,
      actor: actor
    )
    raise result.error unless result.success?

    result.value
  end

  def record_page!(root_recording:, title:)
    root_recording.record(Page, actor: Current.actor) do |page|
      page.title = title
    end
  end

  def enable_embed_path(recording)
    "/recording_studio_api/api/v1/pages/#{recording.id}/actions/enable_embed"
  end

  def contract_field_names(fields)
    fields.keys.map { |key| key.to_sym }
  end

  def colour_property_names(fields)
    colours = fields[:colours] || fields["colours"] || {}
    properties = colours[:properties] || colours["properties"] || {}
    properties.keys.map(&:to_s).sort
  end

  def page_colour_names
    %w[
      accent_color
      accent_hover_color
      accent_text_color
      background_color
      border_color
      border_hover_color
      muted_background_color
      muted_text_color
      page_background_color
      text_color
    ]
  end

  def catalog_action_endpoint(catalog, resource:, action:)
    sections = catalog[:resources] || catalog["resources"]
    section = sections.find { |entry| (entry[:resource] || entry["resource"]).to_s == resource }
    endpoints = section[:endpoints] || section["endpoints"]
    endpoints.find do |entry|
      path = (entry[:path] || entry["path"]).to_s
      path.end_with?("/actions/#{action}")
    end
  end

  def request_properties(endpoint)
    openapi = endpoint[:openapi] || endpoint["openapi"]
    body = openapi[:request_body] || openapi[:requestBody] || openapi["request_body"] || openapi["requestBody"]
    content = body[:content] || body["content"]
    schema = content["application/json"][:schema] || content["application/json"]["schema"]
    schema[:properties] || schema["properties"]
  end

  def success_required(endpoint)
    openapi = endpoint[:openapi] || endpoint["openapi"]
    responses = openapi[:responses] || openapi["responses"]
    response = responses["200"] || responses[200]
    content = response[:content] || response["content"]
    schema = content["application/json"][:schema] || content["application/json"]["schema"]
    Array(schema[:required] || schema["required"])
  end

  def embed_count(recording)
    RecordingStudio::Recording.where(
      parent_recording_id: recording.id,
      recordable_type: "RecordingStudioEmbeddable::Embed",
      trashed_at: nil
    ).count
  end

  def issue_client_token!(name:, access_recording: nil, access_point_recording: nil, manager_actor: nil, role: nil)
    provision_args = { name: name }
    provision_args[:access_recording] = access_recording if access_recording
    provision_args[:access_point_recording] = access_point_recording if access_point_recording
    provision_args[:manager_actor] = manager_actor if manager_actor
    provision_args[:role] = role if role
    provision = RecordingStudioApi::Services::ProvisionApiClient.call(**provision_args)
    raise provision.error unless provision.success?

    token = RecordingStudioApi::Services::IssueOauthAccessToken.call(
      grant_type: "client_credentials",
      client_id: provision.value.fetch(:credential).oauth_client_id,
      client_secret: provision.value.fetch(:token)
    )
    raise token.error unless token.success?

    token.value.fetch(:access_token)
  end
end
