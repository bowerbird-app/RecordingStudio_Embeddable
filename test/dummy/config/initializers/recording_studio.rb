# frozen_string_literal: true

RecordingStudio.configure do |config|
  # Registered delegated_type recordables (strings or classes)
  config.recordable_types = [
    "Workspace",
    "Folder",
    "Page",
    "Article",
    "Document",
    "Widget",
    "AdminRoot",
    "AdminHomeWidget",
    "RecordingStudioEmbeddable::Embed",
    "RecordingStudioPublishable::Publishable",
    "RecordingStudioAttachable::Attachment",
    "RecordingStudioAttachable::Library",
    "RecordingStudioAttachable::Placement"
  ]

  # Keep fallback enabled unless all installed RecordingStudio addons
  # declare their registered types with recording_studio_recordable.
  config.require_recordable_declarations = false

  # Actor resolver for events when no actor is explicitly supplied
  config.actor = -> { Current.actor }

  # Recording Studio 6.5+ fails closed. Allow a write when an actor is present.
  config.authorize_write = ->(actor:, **) { actor.present? }

  # Emit ActiveSupport::Notifications events
  config.event_notifications_enabled = true

  # Idempotency behavior for log_event!
  config.idempotency_mode = :return_existing # or :raise

  # Recordable duplication strategy for revisions
  config.recordable_dup_strategy = :dup

  # Built-in capabilities remain disabled until you opt a recordable type into
  # them by including the relevant RecordingStudio capability module.
end
