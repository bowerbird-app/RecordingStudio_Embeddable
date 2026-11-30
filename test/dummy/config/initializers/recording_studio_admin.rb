# frozen_string_literal: true

# Site screens (blast_radius :site) resolve only when this recording is the
# Accessible admin root and RecordingStudioAccessible.admin? allows the actor.
# The dummy admin root is the Studio Workspace, not AdminRoot.
site_admin_root = lambda do |_context|
  RecordingStudioAccessible.admin_root
end

RecordingStudioAdmin.configure do |config|
  config.default_mount_path = "/admin"
  config.authentication_method = :authenticate_user!
  config.current_actor_method = :current_user
  config.access_recording_resolver = site_admin_root
  config.current_root_recording_resolver = site_admin_root
end
