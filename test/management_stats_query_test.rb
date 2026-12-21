# frozen_string_literal: true

require "test_helper"

class ManagementStatsQueryTest < Minitest::Test
  def test_preset_windows_and_legacy_range_tokens
    query = RecordingStudioEmbeddable::Management::StatsQuery.from(embed: nil, params: { range: "7d" })
    finish = Time.current.to_date

    assert_equal "7d", query.range_picker
    assert_equal finish - 6, query.window.start_date
    assert_equal finish, query.window.end_date
    assert_equal "all", query.viewer
    assert_equal "day", query.granularity
  end

  def test_custom_from_to_and_viewer_granularity
    query = RecordingStudioEmbeddable::Management::StatsQuery.from(
      embed: nil,
      params: { from: "2026-11-01", to: "2026-11-10", viewer: "unique", granularity: "week" }
    )

    assert_equal "custom", query.range_picker
    assert_equal Date.iso8601("2026-11-01"), query.window.start_date
    assert_equal Date.iso8601("2026-11-10"), query.window.end_date
    assert_equal "unique", query.viewer
    assert_equal "week", query.granularity
  end

  def test_admin_date_range_preset_maps_to_the_same_window
    query = RecordingStudioEmbeddable::Management::StatsQuery.from(
      embed: nil,
      params: { date_range_preset: "last_90_days" }
    )
    finish = Time.current.to_date

    assert_equal "90d", query.range_picker
    assert_equal finish - 89, query.window.start_date
  end

  def test_embed_from_uses_the_controller_reader
    embed = Object.new
    controller = Object.new
    controller.define_singleton_method(:inline_stats_embed) { embed }
    context = Struct.new(:controller, :params, :access_recording).new(controller, {}, nil)

    assert_same embed, RecordingStudioEmbeddable::Management::StatsQuery.embed_from(context)
  end

  def test_embed_from_uses_access_recording_when_the_controller_has_no_embed
    embed = Object.new
    recording = Object.new
    recording.define_singleton_method(:embed) { embed }
    context = Struct.new(:controller, :params, :access_recording).new(nil, {}, recording)

    assert_same embed, RecordingStudioEmbeddable::Management::StatsQuery.embed_from(context)
  end

  def test_unknown_filters_fall_back
    query = RecordingStudioEmbeddable::Management::StatsQuery.from(
      embed: nil,
      params: { range: "nope", viewer: "robots", granularity: "hour" }
    )

    assert_equal "30d", query.range_picker
    assert_equal "all", query.viewer
    assert_equal "day", query.granularity
  end
end
