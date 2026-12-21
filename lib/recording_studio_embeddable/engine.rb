# frozen_string_literal: true

module RecordingStudioEmbeddable
  class Engine < ::Rails::Engine
    isolate_namespace RecordingStudioEmbeddable

    # Keep engine lib/ off Zeitwerk autoload and eager-load paths. Gem code under
    # lib/ loads via classic requires from lib/recording_studio_embeddable.rb, so
    # it is not reloadable in development (restart the process after lib/ edits).
    # Putting lib/ on eager_load_paths forced hosts to strip it so Zeitwerk would
    # not treat generators and already-required files as app constants.

    initializer "recording_studio_embeddable.require_family", before: :load_config_initializers do
      require "recording_studio"
      require "recording_studio_accessible"
      require "recording_studio_publishable"
      require "recording_studio_attachable"
      require "recording_studio_logs"
      require "flat_pack"

      RecordingStudio.register_capability(
        :embeddable,
        recording_methods: RecordingStudioEmbeddable::RecordingMethods,
        source: "recording_studio_embeddable",
        child_recordables: ["RecordingStudioEmbeddable::Embed"]
      )
    end

    initializer "recording_studio_embeddable.load_config" do |app|
      if app.respond_to?(:config_for)
        begin
          yaml = app.config_for(:recording_studio_embeddable)
          RecordingStudioEmbeddable.configuration.merge!(yaml) if yaml.respond_to?(:each)
        rescue StandardError
          nil
        end
      end

      next unless app.config.respond_to?(:x) && app.config.x.respond_to?(:recording_studio_embeddable)

      xcfg = app.config.x.recording_studio_embeddable
      RecordingStudioEmbeddable.configuration.merge!(xcfg.respond_to?(:to_h) ? xcfg.to_h : xcfg)
    end

    initializer "recording_studio_embeddable.recording_methods" do
      ActiveSupport.on_load(:active_record) do
        include RecordingStudioEmbeddable::Recordable
      end

      ActiveSupport.on_load(:action_view) do
        require_dependency "recording_studio_embeddable/embed_layout_helper"
        require_dependency "recording_studio_embeddable/direct_image_helper"
        require_dependency "recording_studio_embeddable/floating_widget_helper"
        require_dependency "recording_studio_embeddable/management_modal_helper"
        include RecordingStudioEmbeddable::EmbedLayoutHelper
        include RecordingStudioEmbeddable::DirectImageHelper
        include RecordingStudioEmbeddable::FloatingWidgetHelper
        include RecordingStudioEmbeddable::ManagementModalHelper
      end
    end

    initializer "recording_studio_embeddable.register_recording_studio_api_action",
                before: "recording_studio_api.after_initialize" do
      RecordingStudioEmbeddable::Api.register_capability_action!
    end

    initializer "recording_studio_embeddable.logs", before: "recording_studio_logs.prepare" do
      config.to_prepare { RecordingStudioEmbeddable::LogsRegistration.register! }
    end

    initializer "recording_studio_embeddable.assets" do |app|
      app.config.assets.paths << root.join("app/javascript")
    end

    initializer "recording_studio_embeddable.importmap", before: "importmap" do |app|
      next unless app.config.respond_to?(:importmap)

      app.config.importmap.paths << root.join("config/importmap.rb")
    end

    initializer "recording_studio_embeddable.admin" do
      config.to_prepare do
        next unless defined?(::RecordingStudioAdmin)

        require "recording_studio_embeddable/admin"
        RecordingStudioEmbeddable::Admin.register!
        RecordingStudioEmbeddable::Admin::SparklineContainment.install!
        next unless defined?(::RecordingStudioAdmin::InlineScreen)

        require "recording_studio_embeddable/management/inline_embed_stats"
        controller = RecordingStudioEmbeddable::Management::EmbedsController
        unless controller.included_modules.include?(::RecordingStudioAdmin::InlineScreen)
          controller.include(::RecordingStudioAdmin::InlineScreen)
        end
        unless controller.included_modules.include?(RecordingStudioEmbeddable::Management::InlineEmbedStats)
          controller.include(RecordingStudioEmbeddable::Management::InlineEmbedStats)
        end
      end
    end
  end
end
