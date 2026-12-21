# frozen_string_literal: true

require "test_helper"

class AdminRegistrationTest < Minitest::Test
  def test_engine_registers_admin_when_admin_is_loaded
    engine = File.read(File.expand_path("../lib/recording_studio_embeddable/engine.rb", __dir__))
    admin = File.read(File.expand_path("../lib/recording_studio_embeddable/admin.rb", __dir__))
    section = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/section.rb", __dir__))
    screen = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/embeds_screen.rb", __dir__))
    embed_stats = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/embed_stats_screen.rb", __dir__))
    sites = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/sites_screen.rb", __dir__))
    site = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/site_screen.rb", __dir__))
    range = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/view_range.rb", __dir__))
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
    assert_includes admin, "RecordingStudioAdmin.register_screen(EmbedStatsScreen)"
    assert_includes admin, "RecordingStudioAdmin.register_widget(widget)"
    assert_includes section, 'key "embeds"'
    assert_includes section, "blast_radius :site"
    assert_includes section, 'widget "widgets.embeds.views_over_time"'
    assert_includes screen, "Queries.views_over_time"
    assert_includes screen, "ViewRange.install(self)"
    assert_includes sites, "ViewRange.install(self)"
    assert_includes site, "ViewRange.install(self)"
    assert_includes range, "default: DEFAULT_PRESET"
    assert_includes range, "last_30_days"
    assert_includes range, "RecordingStudioAdmin::Period"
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
    assert_includes embed_stats, 'key "embeds_stats"'
    assert_includes embed_stats, "blast_radius :recording"
    refute_includes embed_stats, "blast_radius :site"
    assert_includes embed_stats, "Management::StatsQuery"
    assert_includes embed_stats, "recording_studio_admin_inline_screen?"
    query = File.read(File.expand_path("../lib/recording_studio_embeddable/management/stats_query.rb", __dir__))
    refute_includes query, "instance_variable_get"
    refute_includes query, "Embed.find_by"
    assert_includes engine, "SparklineContainment.install!"
    assert_includes engine, "RecordingStudioAdmin::InlineScreen"
    assert_includes engine, "Management::InlineEmbedStats"
  end

  def test_views_sparkline_is_drawn_at_the_card_width
    source = File.read(File.expand_path("../lib/recording_studio_embeddable/admin/sparkline_containment.rb", __dir__))

    assert_includes source, "ResizeObserver"
    assert_includes source, "updateOptions"
    assert_includes source, "width: 100%"
    assert_includes source, "overflow: hidden"
    assert_includes source, "widgets.embeds.views_over_time"
    refute_includes source, "meet"
  end

  def test_sparkline_snippet_is_added_once_on_the_hub_page
    require "recording_studio_embeddable/admin/sparkline_containment"

    page = Struct.new(:media_type, :body).new(
      "text/html",
      "<html><body>widgets.embeds.views_over_time</body></html>"
    )
    other = Struct.new(:media_type, :body).new("text/html", "<html><body>other</body></html>")

    RecordingStudioEmbeddable::Admin::SparklineContainment.inject(page)
    RecordingStudioEmbeddable::Admin::SparklineContainment.inject(page)
    RecordingStudioEmbeddable::Admin::SparklineContainment.inject(other)

    assert_equal 1, page.body.scan("embeddable-sparkline-containment").size
    assert_includes page.body, "ResizeObserver"
    assert_includes page.body, "updateOptions"
    assert_includes page.body, "width: 100%"
    assert_includes page.body, "overflow: hidden"
    refute_includes page.body, "meet"
    assert_equal "<html><body>other</body></html>", other.body
  end
end
