# frozen_string_literal: true

module RecordingStudioEmbeddable
  module Api
    ACTION_SUMMARY = "Get whether embedding is on, plus the short iframe snippet."
    ACTION_DESCRIPTION =
      "An embed lets this recording be shown inside another web page. " \
      "This returns whether embedding is on, plus the short iframe snippet to paste. " \
      "You need view access on the recording. " \
      "Run it on the recording itself, using that recording's id (the same id you use for " \
      "its other actions). This action only reads. The recording must already " \
      "have embedding turned on. Turn embedding on once with enable_embed, or " \
      "open the Embed screen once. This action never creates an embed. A " \
      "recording that is not found, or one where embedding is not set up " \
      "yet, is rejected. Repeat calls change nothing and return the same " \
      "reply while the embed is unchanged. Returns enabled (true when embedding " \
      "is on, false when it is off) and embed_code (the short iframe tag). " \
      "On the Rails mount, embed_code uses a full iframe URL when the host app " \
      "has a public URL host or Rails URL options. " \
      "embed_code uses the same CDN withhold rules as the management snippet, " \
      "so it can be empty until the CDN document is published."
    ACTION_RESPONSE_DESCRIPTIONS = {
      "200" => "Whether embedding is on, plus the short iframe snippet to paste.",
      "403" => "The caller does not have view access on this recording.",
      "404" => "This recording was not found, or embedding is not set up yet. " \
               "Turn embedding on once with enable_embed, or open the Embed screen once."
    }.freeze

    ENABLE_EMBED_ACTION_SUMMARY = "Turn embedding on for this recording."
    ENABLE_EMBED_ACTION_DESCRIPTION =
      "An embed lets this recording be shown inside another web page. " \
      "This turns embedding on so the recording can be embedded publicly on other sites. " \
      "The recording must already exist, be published, and be embeddable. " \
      "Run it on the recording itself, using that recording's id (the same id you use for " \
      "its other actions). Every body field is optional. With no fields, this only turns " \
      "embedding on. style_source is custom or inherit, and only when the type offers that " \
      "choice. font sets the declared font. colours sets declared colour keys. width is auto, " \
      "a percent, or pixels, and height stays auto. allowed_embedder_domains and " \
      "blocked_embedder_domains are domain lists. A rejected field saves nothing. A recording " \
      "that is not found, or one that is not embeddable, is rejected. If embedding is already " \
      "on and the call sends no fields, the call succeeds and writes nothing new. It does not " \
      "create a second embed. Returns enabled (true when embedding " \
      "is on, false when it is off) and embed_code (the short iframe tag to paste). " \
      "On the Rails mount, embed_code uses a full iframe URL when the host app " \
      "has a public URL host or Rails URL options. " \
      "embed_code uses the same CDN withhold rules as the management snippet, " \
      "so it can be empty until the CDN document is published."
    ENABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS = {
      "200" => "Embedding is on. Whether embedding is on, plus the short iframe snippet to paste.",
      "403" => "The caller cannot turn embedding on for this recording.",
      "404" => "This recording was not found, or it is not embeddable.",
      "422" => "The body was rejected, or embedding could not be turned on for this recording."
    }.freeze

    DISABLE_EMBED_ACTION_SUMMARY = "Turn embedding off for this recording."
    DISABLE_EMBED_ACTION_DESCRIPTION =
      "An embed lets this recording be shown inside another web page. " \
      "This turns embedding off so the recording is no longer shown publicly on other sites. " \
      "The recording must already exist, be embeddable, and already have an embed. " \
      "Run it on the recording itself, using that recording's id (the same id you use for " \
      "its other actions). Send no body fields. A recording that is not found, is not " \
      "embeddable, or has no embed yet, is rejected. This action never creates an embed. " \
      "If embedding is already off, the call succeeds and writes nothing new. Returns " \
      "enabled (true when embedding is on, false when it is off) and embed_code (the short " \
      "iframe tag to paste). On the Rails mount, embed_code uses a full iframe URL when the " \
      "host app has a public URL host or Rails URL options. embed_code uses the same CDN " \
      "withhold rules as the management snippet, so it can be empty until the CDN document " \
      "is published."
    DISABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS = {
      "200" => "Embedding is off. Whether embedding is on, plus the short iframe snippet to paste.",
      "403" => "The caller cannot turn embedding off for this recording.",
      "404" => "This recording was not found, it is not embeddable, or embedding is not set up yet.",
      "422" => "Embedding could not be turned off for this recording."
    }.freeze

    COPY = {
      embed: {
        summary: ACTION_SUMMARY,
        description: ACTION_DESCRIPTION,
        responses: ACTION_RESPONSE_DESCRIPTIONS
      },
      enable_embed: {
        summary: ENABLE_EMBED_ACTION_SUMMARY,
        description: ENABLE_EMBED_ACTION_DESCRIPTION,
        responses: ENABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS
      },
      disable_embed: {
        summary: DISABLE_EMBED_ACTION_SUMMARY,
        description: DISABLE_EMBED_ACTION_DESCRIPTION,
        responses: DISABLE_EMBED_ACTION_RESPONSE_DESCRIPTIONS
      }
    }.freeze
  end
end
