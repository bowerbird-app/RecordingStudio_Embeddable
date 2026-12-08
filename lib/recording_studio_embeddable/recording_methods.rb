# frozen_string_literal: true

module RecordingStudioEmbeddable
  module RecordingMethods
    def embed
      embed_child_recording&.recordable
    end

    def resolved_embed_theme = Renderer.embed_theme_for(self, embed: embed)

    def current_embed
      embed
    end

    def embed_child_recording
      return unless defined?(RecordingStudio::Recording)

      RecordingStudio::Recording
        .where(parent_recording_id: id, recordable_type: "RecordingStudioEmbeddable::Embed", trashed_at: nil)
        .first
    end

    def ensure_embed!(actor: nil, **attributes)
      raise NotEmbeddableError, "recording is not embeddable" unless embeddable?
      return embed if embed

      attributes = sanitize_floating_attributes(attributes)
      RecordingStudioEmbeddable::Embed.transaction do
        existing = embed
        return existing if existing

        embed_record = RecordingStudioEmbeddable::Embed.new(attributes.reverse_merge(enabled: false))
        record(embed_record, actor: actor, parent_recording: self)
        embed_record
      end
    rescue ActiveRecord::RecordNotUnique
      reload.embed
    end

    def embeddable?
      options = RecordingStudioEmbeddable::Renderer.options_for(self)
      options[:enabled] == true
    end

    def floating_capable?
      Floating::Capability.for(self).enabled?
    end

    def embed_enabled?
      !!embed&.enabled?
    end

    def embed_public_path
      embed&.public_path
    end

    # When the embed uses CDN strategy, returns the Artifacts public URL (never the Rails mount).
    # +host+ / +protocol+ are ignored for CDN strategy — the Artifacts public URL wins.
    # On the Rails mount, omit host to use PublicOrigin (config host, then Rails URL options).
    def embed_public_url(host: nil, protocol: nil)
      return unless embed

      embed.public_url(host: host, protocol: protocol)
    end

    def embed_code(**html_options)
      return "" if withhold_cdn_snippet?

      public_url = embed_public_url(**html_options.slice(:host, :protocol))
      return "" unless public_url

      title = ERB::Util.html_escape(html_options[:title] || "Embedded recording")
      src = ERB::Util.html_escape(public_url)
      sizing = embed&.sizing || {}
      iframe_width = html_options[:width].presence || sizing[:width].presence || sizing["width"].presence ||
                     sizing[:max_width].presence || sizing["max_width"].presence || "100%"
      iframe_height = html_options[:height].presence || sizing[:height].presence || sizing["height"].presence ||
                      sizing[:min_height].presence || sizing["min_height"].presence || "auto"
      [
        %(<iframe src="#{src}" title="#{title}" loading="lazy"),
        %(referrerpolicy="strict-origin-when-cross-origin" sandbox="allow-scripts allow-same-origin"),
        %(style="border:0;width:#{iframe_width};height:#{iframe_height};max-width:100%"></iframe>)
      ].join(" ")
    end

    def update_embed!(actor: nil, **attributes)
      record = ensure_embed!(actor: actor)
      record.assign_attributes(sanitize_floating_attributes(attributes))
      record.persist_changes!
      log_embeddable_event("embeddable.embed.updated", actor: actor, embed: record)
      record
    end

    def disable_embed!(actor: nil)
      update_embed!(actor: actor, enabled: false, floating_enabled: false)
    end

    def enable_embed!(actor: nil)
      update_embed!(actor: actor, enabled: true)
    end

    # Hosts should call this after parent recording / theme / publishable changes that affect the document.
    def enqueue_embed_cdn_publish!
      embed&.enqueue_cdn_publish!
    end

    private

    def sanitize_floating_attributes(attributes)
      attrs = attributes.symbolize_keys
      return attrs if floating_capable?

      floating_enabled = attrs[:floating_enabled]
      attrs = attrs.except(:floating_enabled, :floating)
      attrs[:floating_enabled] = false if floating_enabled == false
      attrs
    end

    def withhold_cdn_snippet?
      return false unless embed.respond_to?(:cdn_url_strategy?) && embed.cdn_url_strategy?
      return false unless Cdn.withhold_snippet_until_published?
      return false unless embed.respond_to?(:cdn_published?)

      !embed.cdn_published?
    end

    def log_embeddable_event(name, actor:, embed:)
      embed_child_recording.log_event!(
        action: name,
        actor: actor,
        metadata: { embed_id: embed.id }
      )
    end
  end

  class NotEmbeddableError < StandardError; end
end
