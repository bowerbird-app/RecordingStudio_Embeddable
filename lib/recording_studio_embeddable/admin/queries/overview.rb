# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    module Queries
      module_function

      def totals
        row = Embed.pick(
          Arel.sql("COUNT(*)"),
          Arel.sql("COUNT(*) FILTER (WHERE enabled = TRUE)"),
          Arel.sql("COUNT(*) FILTER (WHERE enabled = FALSE)"),
          Arel.sql("COUNT(*) FILTER (WHERE floating_enabled = TRUE)")
        )
        total, enabled, disabled, floating = Array(row).map(&:to_i)
        { total: total, enabled: enabled, disabled: disabled, floating: floating }
      end

      def views_over_time(context = nil, granularity: "day")
        window = ViewRange.parse(context)
        relation = EmbeddableViewLog.where(viewed_at: window.time_range)
        counts = EmbeddableViewLog.counts_by_period(relation, granularity: granularity)
        buckets = buckets_for(window.start_date..window.end_date, granularity)
        [{ name: "Views", data: buckets.map { |day| { x: day, y: counts[day].to_i } } }]
      end

      def top_sites(context = nil, limit: 8)
        window = ViewRange.parse(context)
        weight = EmbeddableViewLog.sample_weight_sql
        EmbeddableViewLog.where(viewed_at: window.time_range)
                         .where.not(referer_host: [nil, ""])
                         .group(:referer_host)
                         .order(Arel.sql("2 DESC, 1 ASC"))
                         .limit(limit)
                         .pluck(
                           :referer_host,
                           Arel.sql("ROUND(COALESCE(SUM(#{weight}), 0))"),
                           Arel.sql("COUNT(DISTINCT embed_id)")
                         )
                         .map { |host, views, embeds| { host: host, views: views.to_i, embeds: embeds.to_i } }
      end

      def top_countries(context = nil, limit: 8)
        window = ViewRange.parse(context)
        EmbeddableViewLog.country_totals(EmbeddableViewLog.where(viewed_at: window.time_range), limit: limit)
      end

      def problem_embeds(context = nil, limit: 8)
        unpublished = unpublished_cdn_embeds.limit(limit).pluck(:id)
        blocked = blocked_hits(context, limit)
        ids = (unpublished + blocked.map(&:first)).uniq
        labels = ParentNames.by_embed_id(ids)
        items = unpublished.map do |id|
          { embed_id: id, name: labels[id] || "Embed", note: "CDN not published" }
        end
        blocked.each do |id, hits|
          next if unpublished.include?(id)

          count = hits.to_i
          items << { embed_id: id, name: labels[id] || "Embed", note: "#{count} blocked #{'hit'.pluralize(count)}" }
        end
        items.first(limit)
      end

      def unpublished_cdn_embeds
        Embed.where(embed_url_strategy: "cdn").where(<<~SQL.squish)
          COALESCE(metadata #>> '{artifact,published_at}', metadata #>> '{cdn,published_at}') IS NULL
        SQL
      end

      def blocked_hits(context, limit)
        window = ViewRange.parse(context)
        scope = EmbeddableViewLog.where(status: BLOCKED_STATUSES).where(viewed_at: window.time_range)
        scope = scope.where.not(embed_id: nil)
        scope = scope.group(:embed_id).order(Arel.sql("COUNT(*) DESC")).limit(limit)
        scope.pluck(:embed_id, Arel.sql("COUNT(*)"))
      end

      def buckets_for(range, granularity)
        case granularity.to_s
        when "month" then month_buckets(range)
        when "week" then week_buckets(range)
        else (range.begin..range.end).to_a
        end
      end

      def month_buckets(range)
        cursor = range.begin.beginning_of_month
        months = []
        while cursor <= range.end
          months << cursor
          cursor = cursor.next_month.beginning_of_month
        end
        months
      end

      def week_buckets(range)
        cursor = range.begin.beginning_of_week
        weeks = []
        while cursor <= range.end
          weeks << cursor
          cursor += 7
        end
        weeks
      end
    end
  end
end
