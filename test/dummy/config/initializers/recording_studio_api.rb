# frozen_string_literal: true

RecordingStudioApi.configure do |config|
  config.openapi_title = "WordPress Plugin Demo"
  # Public keys belong to Workspace roots. API 1.26 requires root_type.
  config.root_type = "Workspace"
  config.rate_limit_api_pre_auth_enabled = false
  config.rate_limit_api_enabled = false
  config.rate_limit_oauth_enabled = false
end

# API 0.5.5 still reads the old Access integer-enum map. Accessible 0.11 stores
# role names as strings and no longer defines Access.roles.
Rails.application.config.to_prepare do
  next unless defined?(RecordingStudio::Access)
  next if RecordingStudio::Access.respond_to?(:roles)
  next unless defined?(RecordingStudio::AccessRoles::ORDER)

  RecordingStudio::Access.define_singleton_method(:roles) do
    RecordingStudio::AccessRoles::ORDER
  end
end

RecordingStudioApi.register_recordable_type_api(
  "Page",
  operations: %i[show],
  capability_actions: %i[embed enable_embed disable_embed],
  serializer: ->(page, **) { { title: page.title } },
  output_keys: { title: { type: :string } }
)
