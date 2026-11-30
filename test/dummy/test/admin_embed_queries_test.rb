# frozen_string_literal: true

require "test_helper"

class AdminEmbedQueriesTest < ActiveSupport::TestCase
  setup do
    RecordingStudioEmbeddable::EmbeddableViewLog.delete_all
    RecordingStudioEmbeddable::Embed.delete_all
    @embed = RecordingStudioEmbeddable::Embed.create!(
      enabled: true,
      embed_url_strategy: "dedicated",
      floating_enabled: false,
      token: "querytoken#{SecureRandom.hex(4)}"
    )
    @other = RecordingStudioEmbeddable::Embed.create!(
      enabled: false,
      embed_url_strategy: "cdn",
      floating_enabled: true,
      token: "othertoken#{SecureRandom.hex(4)}"
    )
  end

  test "totals count enabled disabled and floating in one pass" do
    counts = RecordingStudioEmbeddable::Admin::Queries.totals

    assert_equal 2, counts[:total]
    assert_equal 1, counts[:enabled]
    assert_equal 1, counts[:disabled]
    assert_equal 1, counts[:floating]
  end

  test "host and list views scale by sample rate and keep unique viewers raw" do
    insert_view(@embed, host: "news.example", country: "US", sample_rate: 0.25, digest: "a")
    insert_view(@embed, host: "news.example", country: "US", sample_rate: 0.25, digest: "b")
    insert_view(@embed, host: "blog.example", country: "US", sample_rate: 1, digest: "c")
    insert_view(@other, host: "news.example", country: "FR", sample_rate: 0.5, digest: "d", status: "forbidden")

    news = RecordingStudioEmbeddable::Admin::Queries.top_sites.find { |row| row[:host] == "news.example" }
    assert_equal 10, news[:views]
    assert_equal 2, news[:embeds]

    listed = RecordingStudioEmbeddable::Admin::Queries.embed_list.find(@embed.id)
    assert_equal 2, listed.host_site_count.to_i
    assert_equal 9, listed.scaled_views.to_i

    united = RecordingStudioEmbeddable::Admin::Queries.top_countries.find { |row| row[:country] == "US" }
    assert_equal 9, united[:views]
    assert_equal 3, united[:unique_views]

    series = RecordingStudioEmbeddable::Admin::Queries.views_over_time(granularity: "day")
    today = series.first[:data].find { |point| point[:x] == Time.zone.today }
    assert_equal 11, today[:y]
  end

  test "week and month series reuse counts_by_period" do
    insert_view(@embed, host: "news.example", country: "AU", sample_rate: 1, digest: "week")

    %w[week month].each do |granularity|
      series = RecordingStudioEmbeddable::Admin::Queries.views_over_time(granularity: granularity)
      assert_equal 1, series.first[:data].sum { |point| point[:y] }
    end
  end

  test "problems are unpublished cdn embeds and blocked hits" do
    insert_view(@embed, host: "spam.example", country: "US", sample_rate: 0.25, digest: "blocked",
                        status: "oembed_blocked")

    problems = RecordingStudioEmbeddable::Admin::Queries.problem_embeds
    notes = problems.map { |row| [row[:embed_id], row[:note]] }

    assert_includes notes, [@other.id, "CDN not published"]
    assert_includes notes, [@embed.id, "1 blocked hit"]
  end

  test "site rows group hostnames in sql" do
    insert_view(@embed, host: "news.example", country: "US", sample_rate: 0.25, digest: "a")
    insert_view(@other, host: "news.example", country: "US", sample_rate: 1, digest: "b")

    row = RecordingStudioEmbeddable::Admin::Queries.site_rows.find_by(referer_host: "news.example")

    assert_equal 2, row.embed_count.to_i
    assert_equal 5, row.views.to_i
  end

  test "the default range is the last 30 days and drops older views" do
    insert_view(@embed, host: "news.example", country: "US", sample_rate: 1, digest: "now")
    insert_view(@embed, host: "old.example", country: "US", sample_rate: 1, digest: "old",
                        viewed_at: 40.days.ago)

    range = RecordingStudioEmbeddable::Admin::ViewRange.parse(nil)
    assert_equal :last_30_days, range.preset_key
    assert_equal Time.zone.today - 30, range.start_date
    assert_equal "Views (30d)", range.column_label

    listed = RecordingStudioEmbeddable::Admin::Queries.embed_list.find(@embed.id)
    assert_equal 1, listed.scaled_views.to_i

    hosts = RecordingStudioEmbeddable::Admin::Queries.top_sites.map { |row| row[:host] }
    assert_includes hosts, "news.example"
    refute_includes hosts, "old.example"
  end

  test "a preset and a custom range change which views are counted" do
    insert_view(@embed, host: "news.example", country: "US", sample_rate: 0.5, digest: "recent",
                        viewed_at: 2.days.ago)
    insert_view(@embed, host: "old.example", country: "GB", sample_rate: 1, digest: "old",
                        viewed_at: 20.days.ago)

    week = context_with(date_range_preset: "last_7_days")
    week_range = RecordingStudioEmbeddable::Admin::ViewRange.parse(week)
    assert_equal "Views (7d)", week_range.column_label
    assert_equal 2, RecordingStudioEmbeddable::Admin::Queries.embed_list(week).find(@embed.id).scaled_views.to_i
    assert_equal ["news.example"], RecordingStudioEmbeddable::Admin::Queries.site_rows(week).map(&:referer_host)

    start_on = 21.days.ago.to_date
    finish_on = 19.days.ago.to_date
    custom = context_with(start_date: start_on.iso8601, end_date: finish_on.iso8601)
    custom_range = RecordingStudioEmbeddable::Admin::ViewRange.parse(custom)
    assert_equal "Views (3d)", custom_range.column_label
    assert_equal 1, RecordingStudioEmbeddable::Admin::Queries.embed_list(custom).find(@embed.id).scaled_views.to_i
    assert_equal ["old.example"], RecordingStudioEmbeddable::Admin::Queries.top_sites(custom).map { |row| row[:host] }
  end

  test "range parsing swaps inverted dates and caps a span at 365 days" do
    inverted = context_with(start_date: "2026-06-12", end_date: "2026-06-01")
    range = RecordingStudioEmbeddable::Admin::ViewRange.parse(inverted)
    assert_equal Date.new(2026, 6, 1), range.start_date
    assert_equal Date.new(2026, 6, 12), range.end_date

    wide = context_with(start_date: "2020-01-01", end_date: "2026-06-12")
    capped = RecordingStudioEmbeddable::Admin::ViewRange.parse(wide)
    assert_equal Date.new(2026, 6, 12) - 365, capped.start_date
    assert_equal Date.new(2026, 6, 12), capped.end_date
  end

  private

  def context_with(params)
    Struct.new(:params).new(params)
  end

  def insert_view(embed, host:, country:, sample_rate:, digest:, status: "rendered", viewed_at: Time.current)
    RecordingStudioEmbeddable::EmbeddableViewLog.create!(
      embed: embed,
      referer_host: host,
      status: status,
      viewed_at: viewed_at,
      arrived_at: viewed_at,
      bot: false,
      cache_hit: false,
      rate_limited: false,
      viewer_digest: digest,
      metadata: { "country" => country, "sample_rate" => sample_rate }
    )
  end
end
