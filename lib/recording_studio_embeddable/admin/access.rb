# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # Same gate Recording Studio Admin uses for blast_radius :site:
    # the access recording is the Accessible admin root, and admin? allows the actor.
    module Access
      module_function

      def allowed?(context)
        return false unless defined?(::RecordingStudioAccessible)
        return false if context.blank?

        actor = context.current_actor if context.respond_to?(:current_actor)
        recording = context.access_recording if context.respond_to?(:access_recording)
        return false if actor.blank? || recording.blank?

        root = RecordingStudioAccessible.admin_root(context: context)
        return false unless root && root == recording

        RecordingStudioAccessible.admin?(actor: actor, role: read_role, context: context)
      end

      def writer?(context)
        return false unless allowed?(context)

        actor = context.current_actor
        RecordingStudioAccessible.admin?(actor: actor, role: :admin, context: context)
      end

      def actor_from(controller)
        return unless controller

        if controller.respond_to?(:current_user, true)
          user = controller.send(:current_user)
          return user if user
        end

        return unless defined?(::Current) && ::Current.respond_to?(:actor)

        ::Current.actor
      end

      def read_role
        return :view unless defined?(::RecordingStudioAdmin)

        RecordingStudioAdmin.configuration.required_access_role
      end
    end
  end
end
