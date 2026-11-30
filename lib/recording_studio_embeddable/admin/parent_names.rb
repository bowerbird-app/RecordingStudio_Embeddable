# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Admin
    # One lookup for a page of embeds. View logs are not loaded here.
    module ParentNames
      module_function

      def by_embed_id(embed_ids)
        ids = Array(embed_ids).compact.uniq
        return {} if ids.empty? || !defined?(::RecordingStudio::Recording)

        recordings = RecordingStudio::Recording.where(
          recordable_type: Embed.name,
          recordable_id: ids,
          trashed_at: nil
        )
        parents = RecordingStudio::Recording.where(id: recordings.map(&:parent_recording_id).compact.uniq)
                                            .includes(:recordable)
                                            .index_by(&:id)
        recordings.each_with_object({}) do |recording, labels|
          labels[recording.recordable_id] = label_for(parents[recording.parent_recording_id]&.recordable)
        end
      end

      def label_for(recordable)
        return "Embed" if recordable.nil?

        if recordable.respond_to?(:recording_studio_label)
          text = recordable.recording_studio_label.to_s.squish
          return text if text.present?
        end

        recordable.try(:title).presence || recordable.try(:name).presence || "Embed"
      end

      def for_rows(context, rows)
        cache = context.instance_variable_get(:@recording_studio_embeddable_parent_names) || {}
        key = rows.map { |row| row.try(:embed_id) || row.id }.join(",")
        return cache[key] if cache.key?(key)

        cache[key] = by_embed_id(rows.map { |row| row.try(:embed_id) || row.id })
        context.instance_variable_set(:@recording_studio_embeddable_parent_names, cache)
        cache[key]
      end
    end
  end
end
