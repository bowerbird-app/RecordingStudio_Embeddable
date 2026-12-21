# frozen_string_literal: true

require_relative "admin/access"
require_relative "admin/parent_names"
require_relative "admin/queries"
require_relative "admin/section"
require_relative "admin/widgets"
require_relative "admin/sparkline_containment"
require_relative "admin/embeds_screen"
require_relative "admin/sites_screen"
require_relative "admin/site_screen"
require_relative "admin/embed_screen"
require_relative "admin/embed_stats_screen"

module RecordingStudioEmbeddable
  module Admin
    module_function

    def register!
      return unless defined?(::RecordingStudioAdmin)

      RecordingStudioAdmin.register_section(Section)
      RecordingStudioAdmin.register_screen(EmbedsScreen)
      RecordingStudioAdmin.register_screen(SitesScreen)
      RecordingStudioAdmin.register_screen(SiteScreen)
      RecordingStudioAdmin.register_screen(EmbedScreen)
      RecordingStudioAdmin.register_screen(EmbedStatsScreen)
      Widgets::ALL.each { |widget| RecordingStudioAdmin.register_widget(widget) }
    end
  end
end
