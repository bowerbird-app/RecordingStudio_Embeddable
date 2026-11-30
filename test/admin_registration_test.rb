# frozen_string_literal: true

require "test_helper"

class AdminRegistrationTest < Minitest::Test
  def test_engine_registers_admin_when_admin_is_loaded
    engine = File.read(File.expand_path("../lib/recording_studio_embeddable/engine.rb", __dir__))
    admin = File.read(File.expand_path("../lib/recording_studio_embeddable/admin.rb", __dir__))
    section = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/section.rb", __dir__))
    screen = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/embeds_screen.rb", __dir__))
    query_paths = Dir[
      File.expand_path("../lib/recording_studio_embeddable/admin/queries.rb", __dir__),
      File.expand_path("../lib/recording_studio_embeddable/admin/queries/*.rb", __dir__)
    ]
    queries = query_paths.map { |path| File.read(path) }.join
    controller_path = "../app/controllers/recording_studio_embeddable/admin/embeds_controller.rb"
    controller = File.read(File.expand_path(controller_path, __dir__))
    gemspec = File.read(File.expand_path("../recording_studio_embeddable.gemspec", __dir__))

    assert_includes engine, 'initializer "recording_studio_embeddable.admin"'
    assert_includes engine, "defined?(::RecordingStudioAdmin)"
    assert_includes engine, "RecordingStudioEmbeddable::Admin.register!"
    assert_includes admin, "RecordingStudioAdmin.register_section(Section)"
    assert_includes admin, "RecordingStudioAdmin.register_screen(EmbedsScreen)"
    assert_includes admin, "RecordingStudioAdmin.register_screen(SitesScreen)"
    assert_includes admin, "RecordingStudioAdmin.register_screen(SiteScreen)"
    assert_includes admin, "RecordingStudioAdmin.register_screen(EmbedScreen)"
    assert_includes admin, "RecordingStudioAdmin.register_widget(widget)"
    assert_includes section, 'key "embeds"'
    assert_includes section, "blast_radius :site"
    assert_includes section, 'widget "widgets.embeds.views_over_time"'
    assert_includes screen, "Queries.views_over_time"
    assert_includes screen, "Queries.toggle_url"
    assert_includes screen, "Access.writer?"
    assert_includes queries, "counts_by_period"
    assert_includes queries, "country_totals"
    assert_includes queries, "sample_weight_sql"
    assert_includes queries, "referer_host"
    assert_includes queries, 'turbo_frame: "_top"'
    refute_includes queries, "find_each"
    refute_includes queries, "view_log_raw_referer"
    refute_includes controller, "view_log_raw_referer"
    assert_includes controller, "Api::AdminEmbedWrite.set_enabled!"
    assert_includes controller, "RecordingStudioAccessible.admin?"
    refute_includes gemspec, "recording_studio_admin"
  end
end
