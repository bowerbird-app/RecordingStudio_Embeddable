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
    assert_equal 9, listed.views_30d.to_i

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

  private

  def insert_view(embed, host:, country:, sample_rate:, digest:, status: "rendered")
    RecordingStudioEmbeddable::EmbeddableViewLog.create!(
      embed: embed,
      referer_host: host,
      status: status,
      viewed_at: Time.current,
      arrived_at: Time.current,
      bot: false,
      cache_hit: false,
      rate_limited: false,
      viewer_digest: digest,
      metadata: { "country" => country, "sample_rate" => sample_rate }
    )
  end
end
