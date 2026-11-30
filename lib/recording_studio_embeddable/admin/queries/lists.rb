# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    module Queries
      module_function

      def embed_list
        since = Embed.connection.quote(30.days.ago)
        weight = EmbeddableViewLog.sample_weight_sql("logs")
        inner = Embed.select(<<~SQL.squish)
          #{EMBEDS}.*,
          (
            SELECT COUNT(DISTINCT logs.referer_host)
            FROM #{LOGS} logs
            WHERE logs.embed_id = #{EMBEDS}.id
              AND NULLIF(logs.referer_host, '') IS NOT NULL
          ) AS host_site_count,
          (
            SELECT ROUND(COALESCE(SUM(#{weight}), 0))
            FROM #{LOGS} logs
            WHERE logs.embed_id = #{EMBEDS}.id
              AND logs.viewed_at >= #{since}
          ) AS views_30d
        SQL
        Embed.from(inner, EMBEDS)
      end

      def site_rows
        wrap_logs(grouped_sites)
      end

      def site_embed_rows(host)
        weight = EmbeddableViewLog.sample_weight_sql
        inner = EmbeddableViewLog.where(referer_host: host)
        inner = inner.group(:embed_id).select(
          "embed_id",
          "ROUND(COALESCE(SUM(#{weight}), 0)) AS views",
          "MAX(viewed_at) AS last_seen"
        )
        wrap_logs(inner)
      end

      def embed_host_rows(embed_id)
        weight = EmbeddableViewLog.sample_weight_sql
        inner = EmbeddableViewLog.where(embed_id: embed_id).where.not(referer_host: [nil, ""])
        inner = inner.group(:referer_host).select(
          "referer_host",
          "ROUND(COALESCE(SUM(#{weight}), 0)) AS views",
          "MAX(viewed_at) AS last_seen"
        )
        wrap_logs(inner)
      end

      def kind_for(embed)
        return "Floating" if embed.floating_enabled?
        return "CDN" if embed.embed_url_strategy.to_s == "cdn"

        "Iframe"
      end

      def apply_kind(relation, value)
        case value.to_s
        when "floating" then relation.where(floating_enabled: true)
        when "cdn" then relation.where(embed_url_strategy: "cdn", floating_enabled: false)
        when "iframe" then relation.where(floating_enabled: false).where.not(embed_url_strategy: "cdn")
        else relation
        end
      end

      def apply_enabled(relation, value)
        case value.to_s
        when "on" then relation.where(enabled: true)
        when "off" then relation.where(enabled: false)
        else relation
        end
      end

      def apply_search(relation, value)
        term = value.to_s.strip
        return relation if term.blank?

        escaped = term.gsub(/[\\%_]/) { |char| "\\#{char}" }
        relation.where("token ILIKE ? ESCAPE '\\'", "%#{escaped}%")
      end

      def grouped_sites
        weight = EmbeddableViewLog.sample_weight_sql("logs")
        scope = EmbeddableViewLog.from("#{LOGS} logs")
        scope = scope.where("NULLIF(logs.referer_host, '') IS NOT NULL")
        scope.group("logs.referer_host").select(
          "logs.referer_host AS referer_host",
          "COUNT(DISTINCT logs.embed_id) AS embed_count",
          "COUNT(DISTINCT logs.parent_recording_id) AS item_count",
          "ROUND(COALESCE(SUM(#{weight}), 0)) AS views",
          "MAX(logs.viewed_at) AS last_seen"
        )
      end

      def wrap_logs(relation)
        EmbeddableViewLog.from(relation, LOGS)
      end
    end
  end
end
