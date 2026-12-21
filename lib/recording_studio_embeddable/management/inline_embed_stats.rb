# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Management
    module InlineEmbedStats
      def recording_studio_admin_surface
        surface = super
        surface.current_root_recording_resolver = lambda { |_context|
          recording = recording_studio_admin_inline_access_recording
          return unless recording

          recording.try(:root_recording) || recording
        }
        surface
      end
    end
  end
end
