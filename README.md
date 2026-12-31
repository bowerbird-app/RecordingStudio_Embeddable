# RecordingStudio Embeddable

RecordingStudio Embeddable is the Rails engine for secure public embeds in Recording Studio. Hosts opt recordable models into embeddable pages, control which domains may embed them, and manage cache, rate limiting, styling, and view logging from one place.

Two delivery modes ship in this gem:

1. **Iframe mode** — tokenized public HTML document for `<iframe src="…">` (dedicated Rails mount, or CDN via Artifacts).
2. **Browser-payload mode** — sanitized HTML fragment plus configuration for the WordPress Plugin Demo SDK (schema version 1).

## What It Includes

- Public embed routes for tokenized iframe recordings.
- CDN publish through [`recording_studio_artifacts`](https://github.com/bowerbird-app/RecordingStudio_artifacts) (Cloudflare R2) when `config.artifacts_enabled` is true and `embed_url_strategy` is `:cdn`.
- `RenderPayload` / `BrowserPayload` for API and SDK consumers (fragment + theme/sizing, no document chrome).
- Soft `:embed`, `:enable_embed`, and `:disable_embed` capability-action registration when `recording_studio_api` is present (no hard dependency). Those actions return `enabled` plus `embed_code`. `:enable_embed` and `:disable_embed` are public-API only.
- A management UI for previewing, editing, styling, and reviewing stats for embeds.
- An optional site-admin Embeds section for Recording Studio Admin (counts, views, hostnames, and enable/disable).
- Host-side configuration for access control, cache policy, rate limiting, and logging.
- A Rails generator that mounts the engine, installs an initializer, and copies migrations.
- Helper methods for generating embed URLs and iframe markup from a recordable model.

## Requirements

- Ruby 3.3 or newer.
- Rails 8.1 or newer.
- A host application that can mount the engine and run the supplied migrations.
- `recording_studio` `>= 7.12`, `< 8.0` (development git tag `v7.17.0`).
- `flat_pack` `>= 0.5.2, < 1.0` (dummy git tag `v0.5.42`). Style Width and `:lg` ColorSwatch / FontSwatch share `--button-round-size-lg`. Inline Stats needs `0.5.10` when Admin 2.31 is loaded.
- `view_component` `>= 4.14`, `< 5`.
- `recording_studio_artifacts` `>= 0.5.0` (development git tag `v0.5.0`;
  usage gated by `config.artifacts_enabled`, default off).
- `recording_studio_attachable` `>= 0.28.0` for direct image URLs on rich embeds
  (`url_mode: :direct` + `direct_url_host`; development git tag `v0.28.0`).
- `recording_studio_cache` `>= 0.6` (development git tag `v0.6.3`) for the shared public-embed rate limiter.
- `recording_studio_logs` `>= 0.8.0` (development git tag `v0.8.0`) for embed view-log
  registration. The table stays unpartitioned; prune is still `PruneViewsJob`.
- `recording_studio_accessible` `>= 0.44.0` (development git tag `v0.44.0`) and
  `recording_studio_publishable` `>= 0.18.1` (development git tag `v0.18.1`).
- Development pins `recording_studio_api` `~> 1.34` (git tag `v1.34.0`). The gemspec
  does not depend on it. Per-type `enable_embed` contracts need `>= 1.29.0`. An older
  loaded API keeps the static contract. API, Moveable, and Icons are not on RubyGems.

## Install

Add the gem to your host app's `Gemfile`, then run the install generator:

```ruby
gem "recording_studio_embeddable"
```

If you're developing against this repository directly, use a local path or git source instead.

```bash
bin/rails generate recording_studio_embeddable:install
bin/rails db:migrate
```

The install generator will:

- Mount `RecordingStudioEmbeddable::Engine` in your routes.
- Create `config/initializers/recording_studio_embeddable.rb`.
- Copy the engine migrations into your app.
- Optionally create `config/recording_studio_embeddable.yml`.

If you prefer to install pieces manually, the default mount path is `/recording_studio_embeddable`.

Do not strip this engine's `lib/` from the host's `eager_load_paths` or
`autoload_paths` once you are on `0.10.0` or newer. The engine keeps gem `lib/`
off those lists; code there loads through the gem entrypoint and is not
reloadable in development (restart after `lib/` edits). Engine `app/`
(controllers, helpers, models, jobs) stays on the normal Rails autoload paths.
Bump to `0.10.0` before removing any older featured_in-style strip — removing
it on `<= 0.9.0` breaks eager load.

## Opt In a Model

Declare the embeddable capability on any model you want to expose publicly:

```ruby
class Article < ApplicationRecord
  recording_studio_embeddable renderer: "articles/embed"
end
```

Once the record is ready, create an embed and use the generated public URL or iframe helper:

```ruby
article.ensure_embed!(actor: current_user)
article.embed_public_url
article.embed_code
```

On the Rails-mount strategy, omit `host:` and the iframe `src` is an absolute URL when the app has a public origin. You can still pass `host:` / `protocol:` to override that origin for one call.

`ensure_embed!` creates the embed through `Recording#record` on the parent. Pass `actor:`, or set `RecordingStudio` `config.actor`. The embed recording gets a `created` event for that actor, and `before_record` / `after_record` hooks run. A second call returns the same embed.

`update_embed!`, `enable_embed!`, and `disable_embed!` write the same embed row in place, so the public token stays put. Each of those calls appends `embeddable.embed.updated` on the embed recording, with the actor and `embed_id` in the event metadata. A logging failure raises. `disable_embed!` sets `enabled` and `floating_enabled` to false.

`embed_code` is the iframe markup. Put it in the page HTML where the recording should appear, such as inside a page or a blog post. The floating launcher is separate and belongs in the page head.

## Template variables

A host template such as `articles/embed` receives the same variables on the public iframe, the management preview document, the CDN document, and `RenderPayload`.

- `@parent_recording` is the recording that was embedded.
- `@parent_recordable` and `@recordable` are that recording's recordable.
- The recordable is also assigned under its model name, for example `@article`.
- `@options` is the embeddable options for that recording.
- `@embed` is the embed.
- `@embed_theme` is the resolved style tokens. A type can follow another style via `embed_style_source:` and `config.theme_resolver`. See [Embed styling](docs/EMBED_STYLING_REFERENCE.md). `recording.resolved_embed_theme` returns the same tokens.
- `@recording` is the embed's own recording.

Read the embedded recording from `@parent_recording`. The floating preview renders the launcher, not this template. That screen sets `@recording` to the embedded recording so the launcher can find the embed.

## Floating launcher

The public document and the floating launcher share one access check. `enabled` has to be on for the iframe, the CDN document, the launcher, and the popup. `floating_enabled` switches the button. `disable_embed!` turns both off. Types that do not opt in never float and never show launcher controls. Page and Article in the dummy app stay inline-only. Management preview still draws the button so you can place it before the embed is public.

```ruby
include RecordingStudio::Capabilities::Embeddable.to(
  floating: true,
  floating_popup: { controller: "widget_popups", action: :show },
  floating_options: {
    label: "Chat button",
    edge_spacing: 24,
    popup_width: 400,
    popup_height: 640,
    icon_url: "https://images.example.com/launcher.png"
  },
  require_publishable: false
)
```

`floating_popup` is the host route that renders inside the panel. The route must accept `:token`. The gem builds `popup_url` from that controller, action, and `embed.token` on each request. It is not stored.

People choose whether the button is on, and which corner it sits in. The embed stores only `position` (`bottom-left` or `bottom-right`). New embeds, and embeds with no position stored, use `bottom-right`.

Spacing, panel size, the icon, and the management label are host configuration. `floating_options` on the capability wins. Anything it omits falls back to `config.floating_defaults` (string or symbol keys):

- `label`: the word on the management screen (default "Floating button"). Blank or longer than 40 characters is ignored. Routes, form ids, and the script stay `launcher`.
- `edge_spacing`: pixels from the screen edge, 0–64 (default 20)
- `popup_width`: 280–440 (default 380)
- `popup_height`: 360–720 (default 560)
- `icon_url`: optional. An Attachable direct URL for that recording, or an `http(s)` URL on `config.floating_icon_hosts`. A script URL or an unlisted host is dropped.
- `sandbox`: optional popup iframe `sandbox` tokens. A string or an array. Unknown tokens raise `ArgumentError` when `config.floating_defaults` is assigned, or when the type registers `floating_options`. Omit it and the iframe stays `sandbox="allow-scripts allow-forms allow-same-origin"`.
- `allow`: optional popup iframe `allow` features. Bare feature names only, such as `clipboard-write`. A string or an array. Origin lists such as `camera 'self'` are rejected. Unknown features raise `ArgumentError` at that same assignment or registration. Omit it and the iframe has no `allow` attribute.

`sandbox` and `allow` are not stored on the embed. A type's `floating_options` replace the app-wide value for that key. Several bare features in `allow` are rendered with `; ` between them. `sandbox` tokens are rendered in the order you list them, separated by a single space. The launcher request and the host helper read those stored strings. They do not validate again. Only the popup settings are frozen. Changing `floating_defaults` or `floating_options` in place raises `FrozenError`. Assign that hash again instead. The rest of the capability options stay mutable.

Hosting the Recording Studio Agents ChatKit page in the popup needs scripts, same-origin, forms, popups, and the clipboard. That combination is opt-in:

```ruby
floating_options: {
  sandbox: %w[allow-scripts allow-same-origin allow-forms allow-popups],
  allow: "clipboard-write"
}
```

Leave both keys unset for every other popup. The built-in iframe markup does not change.

Some sandbox tokens change what the framed page can do:

- `allow-top-navigation` and `allow-top-navigation-by-user-activation` let the frame navigate the host page.
- `allow-top-navigation-to-custom-protocols` lets the popup open external-protocol links (`mailto:`, `tel:`, app schemes).
- `allow-popups-to-escape-sandbox` gives those popups no sandbox.
- `allow-scripts` together with `allow-same-origin` lets the framed page remove its own sandbox. That pair is already the default. The popup is cross-origin to embedders, so `allow-same-origin` keeps the popup's own origin and does not grant access to the embedding page.
- Dropping `allow-scripts` breaks interactive popups.

Management copy lives under `recording_studio.embeddable` and interpolates `%{label}`. A locale translates the sentence. It does not translate the host's word.

Launcher colours are the embed theme accent (`accent_color`, `accent_text_color` via `ResolveTheme`). There is no second colour editor.

The public config endpoint is:

`GET /recording_studio_embeddable/embeds/:token/launcher`

The JSON `id` is `embed.token`. Browsers must send an `Origin` header. The response echoes that exact origin in `Access-Control-Allow-Origin` when the domain policy allows it, and never `*`. A missing or rejected origin fails closed, with no credential header. The launcher checks the shared public per-IP limit and the invalid-token miss budget before it looks up the embed token, then the launcher token limit. A 404 spends that miss budget. Management forms are the only place that can turn floating on; the public embed request cannot.

The launcher and the popup call `Security::PublicAccess` before they build a title or a document. That is the same check as the public embed: `public_embeds_enabled`, `embed.enabled?`, an embeddable parent, `require_publishable` when the type asks for it, and `public_embed_allowed?(viewer:)` when the recordable defines it. Only an exact `true` allows the embed. A trashed parent is a bare 404 as well. Failure is an empty 404, with no title. The domain allowlist and the CORS echo stay in place. `OPTIONS` uses the same gate, the same per-IP limit, and the same miss budget. A preflight 404 spends the miss budget too.

`RenderPayload`, `HtmlSanitizer`, and `PublishEmbedToCdn` do not read floating settings. Turning the launcher on does not change the inline document or the CDN object.

### Script and local helper

Partners install one classic script on every page where the button should appear. Paste it just before the closing `</head>` tag. The URL is not fingerprinted:

```html
<script async src="https://example.com/recording_studio_embeddable/widget.js" data-embed="TOKEN"></script>
```

`TOKEN` is `embed.token`. The script reads `document.currentScript` and fetches the launcher JSON. It draws the button and opens an iframe to `popup_url`. Several tokens on one page each get their own button.

On a host page, render the same launcher without the iframe embed code:

```erb
<%= recording_studio_floating_widget(recording: recording) %>
```

That helper inlines the same JSON the endpoint would return, so a same-origin page does not depend on a cross-origin fetch. It uses the same public gate, except `preview: true` on the management screen. Copy the external snippet from the floating screen with `recording_studio_floating_widget_snippet` when the launcher is on. The Embed screen keeps only the inline embed code. A Page or Article never gets either control.

When that JSON includes `sandbox` or `allow`, `widget.js` sets those attributes on the popup iframe. When it does not, the iframe is `sandbox="allow-scripts allow-forms allow-same-origin"` and has no `allow` attribute.

### Interactive popup

Include `RecordingStudioEmbeddable::FloatingWidget::Interactive` on the host controller that renders `floating_popup`. Inherit `ActionController::Base` (or another controller that does not load the host session). The concern:

- Sets `Content-Security-Policy: frame-ancestors` from the embed domain allowlist and drops `X-Frame-Options`. A non-wildcard host also lists its `www` counterpart.
- Checks the same per-IP limit and invalid-token miss budget as the public embed before the embed lookup, then the popup token limit. A 404 spends that miss budget. A response that gets past the limit sets `Cache-Control: private, no-store`.
- Issues `recording_studio_embeddable_widget_csrf` (`HttpOnly`, `Secure`, `SameSite=None`, `Partitioned`), path-scoped to the popup. It does not read or write the host session cookie.
- Renders `recording_studio_widget_bridge_tag` so the iframe can `postMessage` `close` and `resize` to the parent origin only. The target origin is never `*`.

The popup HTML is a live host response. It is not an Artifact and `PublishEmbedToCdn` does not upload it. A static popup can be plain HTML. An interactive one, such as the dummy contact form, posts back to the host with the widget CSRF cookie.

`widget.js` sets the popup iframe `sandbox` and `allow` attributes. `FloatingWidget::Interactive` does not. Its `frame-ancestors` policy is separate.

### Management screen

Capable types get a screen next to Style. Its tab, heading, form labels, snippet section, and save flash all use `label`. It turns the button on and chooses Position with Bottom left or Bottom right (Bottom right when unset). When the button is on, that screen also shows the install snippet and its copy control. The snippet goes on every page, just before the closing `</head>` tag. Spacing, panel size, and the icon are not on this form. The preview is the same kind of iframe frame as Style, and it loads `widget.js` — the production launcher — open, at the host size and colours. Position radios move that launcher inside the frame. The button closes and reopens the popup. Style still owns the accent colours. The Embed screen does not show the launcher snippet. Types that did not opt in do not get the screen.

### Options

| Setting | Where | Notes |
| --- | --- | --- |
| `floating: true` | recordable capability | Opt in. Off types never float. |
| `floating_popup` | capability | `{ controller:, action: }`. Route accepts `:token`. |
| `floating_options` | capability | `label`, `edge_spacing`, `popup_width`, `popup_height`, optional `icon_url`, optional `sandbox`, optional `allow`. Overrides `config.floating_defaults` for that type. |
| `floating_enabled` | embed column | Show switch. The public launcher also needs `enabled`. `disable_embed!` clears both. |
| `floating` | embed jsonb | `position` only. `sandbox` and `allow` stored here are rejected. |
| `config.floating_defaults` | initializer | App-wide label, spacing, panel size, and icon. Optional `sandbox` and `allow`. `label` defaults to "Floating button". Omit `sandbox` and `allow` to keep the built-in popup iframe. |
| `config.floating_icon_hosts` | initializer | Extra icon hosts. Attachable direct URLs are also allowed. |
| Accent colours | existing theme | `accent_color` and `accent_text_color`. No launcher colour editor. |

`popup_url` is computed on each request from `floating_popup` and `embed.token`. It is not stored.

Run the migrations after you upgrade. `floating_enabled` and `floating` are new columns. A later migration removes `edge_spacing`, `popup_width`, `popup_height`, and `icon_url` from existing `floating` documents. Set those on `floating_options` or `config.floating_defaults`.

## Public access

After the publishable check, `Security::PublicAccess` calls `public_embed_allowed?(viewer:)` when the recordable defines it, including a private method. The embed is allowed only when that method is public and returns exactly `true`. `false`, `nil`, any other object, a private method, and a raised error are refused like an unpublished recording: the iframe 404 page, or an empty 404 from the launcher and popup, with no view log. The warning on a raised error names the error class and leaves out the message. `viewer` is nil, because these requests are anonymous and this check has no signed-in actor. Recordables that omit the method stay allowed.

`PublishEmbedToCdn` asks `Security::PublicAccess` before it writes the Artifacts object. A refusal overwrites that object with the unavailable page (`frame-ancestors 'none'`). The next publish that is allowed writes the document again.

When the recordable defines the hook, the public iframe response sends `Cache-Control: no-store` and skips conditional GET. The public cache policy still applies to recordables that omit the method.

## Iframe mode

### Dedicated (default)

The public embed route is token-based and lives under the mounted engine path:

`/recording_studio_embeddable/embeds/:token`

That path returns a full HTML document (embed layout, FlatPack CSS, theme CSS variables). It applies domain policy, HTTP cache validators, rate limiting, and **counts as a public view** via `CaptureView` / `EmbeddableViewLog`.

### CDN (Artifacts)

`recording_studio_artifacts` is always installed. Default
`config.artifacts_enabled = false` keeps every partner URL on the Rails mount
and never enqueues publish/purge jobs. Turning the switch off later falls
existing CDN embeds back to host URLs without deleting R2 objects.

To enable CDN partner URLs: run the Artifacts install + migrations, set
`config.artifacts_enabled = true`, then `config.embed_url_strategy = :cdn`
(or per-embed).

Embeddable pre-renders the iframe document and calls:

```ruby
RecordingStudioArtifacts.publish(body: html, content_type: "text/html; charset=utf-8", ...)
# re-publish:
RecordingStudioArtifacts.update(id: artifact_id, body: html, content_type: "...")
```

`embed_public_url` / `embed_code` then return `result.value[:public_url]` (also stored
on `embed.metadata["artifact"]`). That URL looks like
`https://{subdomain}.{domain}/recording_studio_artifacts/{uuid}` — never the Rails mount.

Install and configure Artifacts first. **Hosts supply real CDN secrets** via
`ARTIFACT_CDN_*` ENV or host credentials under `recording_studio_artifacts.cdn`
(`aws-sdk-s3` comes with Artifacts `0.4.0+`). This gem does not ship production R2 keys.
Dummy uses Artifacts `MemoryStorage` and safe placeholders in the shared dummy
credentials file. Details: [`docs/CDN.md`](docs/CDN.md).

Hosts should call `recording.enqueue_embed_cdn_publish!` after parent content, theme,
or publishable changes that affect the rendered document.

### Rich embeds and Attachable direct images

The shared Flatpack embed body (`recording_studio_embeddable/embeds/rich_body`)
renders title, description, cover, and gallery. Missing description and title,
plus the gallery heading, come from `config/locales/en.yml` under
`recording_studio.embeddable.public`. Image `src` / `srcset` values come
from Attachable direct URLs only:

```ruby
RecordingStudioAttachable.configure do |config|
  config.url_mode = :direct
  config.direct_url_host = "images.example.com"
  # optional: config.image_variants = { poster: { resize_to_limit: [1280, 720] } }
  # optional exact list: config.preprocessed_variants = %i[small med large poster]
end
```

Before CDN publish, Embeddable processes preprocessed variants synchronously and
refuses to upload HTML that still points at Rails / Active Storage delivery paths.
See [`docs/CDN.md`](docs/CDN.md).

## Browser-payload mode

For the WordPress Plugin Demo SDK (and other authenticated API callers), render a schema v1 payload without going through the public iframe controller:

```ruby
result = RecordingStudioEmbeddable::RenderPayload.call(
  recording: parent_recording,
  embed: parent_recording.embed
)
hash = result.value!.to_h
# {
#   "schema_version" => 1,
#   "html" => "<…fragment…>",
#   "configuration" => { "theme" => {...}, "sizing" => {...} },
#   "sdk" => { "minimum_version" => "0.3.0" }
# }
```

`html` is a fragment (`layout: false`), sanitized server-side (no `script` / `iframe` / `object` / `embed` / `link` / `meta`, no `on*` handlers, no `javascript:` URLs). `configuration.theme` is the allowlisted token map from `ResolveTheme`; `configuration.sizing` is the allowlisted sizing subset (`width`, `mode`, `max_width`, `min_height`, `height`).

When `recording_studio_api` is loaded, the engine soft-registers three member actions on `RecordingStudioEmbeddable::Api`. They return `{ "enabled" => true/false, "embed_code" => recording.embed_code }`, not the BrowserPayload above. `embed_code` is the short iframe tag (empty when CDN withhold applies). On the Rails mount, that tag uses an absolute `src` when `config.public_url_host` or Rails URL options are set.

- `:embed` (`GET`, `required_role: :view`) on every named API. The caller needs view access. The recording must already have embedding turned on. Turn embedding on once with `:enable_embed`, or open the Embed screen once. The action only reads and never creates an embed. A recording with no embed is 404.
- `:enable_embed` (`POST`, `required_role: :edit`) on the public named API only (`api: :public`). It is not registered on operations or staff APIs. The handler calls `ensure_embed!(actor:)`, sets `enabled` to true, and saves with `persist_changes`. Repeat calls with no body succeed and do not add a second embed or extra events. A recording that is not embeddable is 404. The body is optional. With no fields, the call only turns embedding on. The same call can set the Style and Settings values. `style_source` is `custom` or `inherit`, and only when the type declares `embed_style_source: :choice`. `font` sets the declared `font_family`. `colours` sets hex colours for colour keys declared in `customizable_embed_styles`, and other keys are rejected. `width` is `auto`, a percent, or pixels. Height stays `auto`, and `height` is rejected. `allowed_embedder_domains` and `blocked_embedder_domains` are host lists. `*` is rejected. A rejected field returns 422 and saves nothing. The input contract also rejects unknown keys such as `popup_url` and `floating`. On `recording_studio_api` 1.29.0 or newer, the published contract, catalog, and OpenAPI request body list only the fields that type declares. `style_source` is published only for `embed_style_source: :choice`. `font` is published only when `font_family` is declared. `colours` lists exactly the declared colour keys. `width` and both domain lists are published for every embeddable type. An unknown type, or a type that is not embeddable, keeps the static contract. `openapi_for` uses that same request field set. The 200 schema and title overrides stay.
- `:disable_embed` (`POST`, `required_role: :edit`) on the public named API only (`api: :public`). It is not registered on operations or staff APIs. The handler sets `enabled` to false and saves with `persist_changes`, the same write the management settings form uses. Repeat calls succeed and write nothing new. A recording with no embed is 404 and does not create a row. A recording that is not embeddable is 404.

OpenAPI summary, description, and response text for `:embed`, `:enable_embed`, and `:disable_embed` live on the registration in `RecordingStudioEmbeddable::Api`. The 200 response for each action has a JSON schema. `enabled` is a boolean. `embed_code` is a string. The schema includes an example of that reply.

Set a per-type title so MCP can show an action-first name such as "Embed press center". The override replaces that title. Pass `description:` to replace the description for that type. Pass `tag_suffix:` for the docs-sidebar group label. The action, fields, auth, and 200 schema stay the same. Call it from an initializer:

```ruby
RecordingStudioEmbeddable::Api.override_openapi(
  type: "RecordingStudioPressCenters::PressCenter",
  action: :embed,
  title: "Embed press center",
  tag_suffix: "Settings"
)
RecordingStudioEmbeddable::Api.override_openapi(
  type: "RecordingStudioPressCenters::PressCenter",
  action: :enable_embed,
  title: "Enable embed press center",
  tag_suffix: "Settings"
)
RecordingStudioEmbeddable::Api.override_openapi(
  type: "RecordingStudioPressCenters::PressCenter",
  action: :disable_embed,
  title: "Disable embed press center",
  tag_suffix: "Settings"
)
```

`type` is the recordable class or its name. `action` is `:embed`, `:enable_embed`, or `:disable_embed`. `title` is the OpenAPI and MCP title for that type. `tag_suffix` is optional; omit it and that type keeps the default docs group. A type with no override keeps the default summary and description. An unknown action, a blank type, a blank title, an unknown override key, or a call with none of title, description, or tag_suffix raises `ArgumentError`. `RecordingStudioEmbeddable::Api.openapi_for(type:, action:)` returns that type's summary, description, and responses. The responses include the 200 schema. The document includes `title` and `tag_suffix` when the type has those overrides. Per-type MCP tool names such as `embed_press_center`, `enable_embed_press_center`, and `disable_embed_press_center` belong in the host gem, not here.

The dummy app mounts that public API at `/recording_studio_api` and allowlists `:embed`, `:enable_embed`, and `:disable_embed` on Page. That is the HTTP proof for WordPress Plugin Demo clients. Named-API enablement for FlatPack hosts remains a later step.

Admin HTML under `/recording_studio_api/admin_api` needs a host
`current_root_recording` that is an `AdminRoot`. The dummy supplies that through
`recording_studio_root_switchable` (ControllerSupport; dummy pin `v0.16.0`, plus
`recording_studio_metrics` `v0.9.0`), a seeded AdminRoot
with Accessible owner access, and a RootSwitchable default that prefers
AdminRoot — the same contract as the RecordingStudio_api dummy.

### View logging policy

Browser-payload and API embeds do **not** count as public iframe views. `CaptureView` stays on `EmbedsController` only. That avoids double-counting when the WordPress Plugin Demo SDK refreshes or previews a payload.

Unknown tokens, disabled or other not-found embeds, and rate-limited requests do not write a view log and do not enqueue `LogViewJob`. Those requests write a sampled `Rails.logger` line instead (`invalid_token_log_sample_rate`). The line has a reason and an IP digest. It does not include the raw token. A 304 Not Modified response is not a view and is not logged. Rendered embeds, and a domain block (403) until that IP has used its miss budget, are logged according to `view_log_success_sample_rate`.

## Configuration

The default configuration is intentionally locked down. At a minimum, you will usually want to set allowed embedder domains and any app-specific management authorization.

Common settings include:

- `artifacts_enabled` (default `false`) — host-wide Artifacts/CDN switch
- `embed_url_strategy` (`:dedicated` / `:cdn`) — used when Artifacts is enabled
- `public_url_host` (default `nil`) — origin for Rails-mount `embed_code` / `embed_public_url` when the caller does not pass `host:`. A host (`featuredin.press`) or a full origin (`https://featuredin.press`) is fine. Protocol and non-default port are kept. Blank falls through to `Rails.application.routes.default_url_options`, then `Rails.application.config.action_mailer.default_url_options`. With none of those, the iframe `src` stays the relative `/recording_studio_embeddable/embeds/:token` path. CDN Artifacts URLs ignore this setting.
- `mail_from` (default `nil`) — from address for Send to developer. A callable is called and must return a string. Blank uses `ActionMailer::Base.default[:from]`, and a callable there is called the same way. A Proc that takes one argument receives the mailer.
- `send_to_developer_rate_limit` (default 10) and `send_to_developer_rate_limit_window` (default 3600) — sends per signed-in actor per window. `0` turns the limit off. The gem does not store recipients. `NullStore` and a nil `Rails.cache` allow every send. Production needs a store that counts.
- `allowed_embedder_domains` and `blocked_embedder_domains` — a non-wildcard host covers its `www` counterpart in both directions (`example.com` and `www.example.com`). Blocking uses the same pair. Other subdomains stay excluded. `*.example.com` is unchanged. Lists stay as stored.
- `require_domain_allowlist` and `allow_any_domain`
- `require_publishable` and `fallback_to_publishable_renderer`
- `rate_limiting_enabled`, `rate_limiter`, `rate_limit` (default 120), and `rate_limit_window` (default 60) — one embed token plus the IP
- `per_ip_rate_limit` (default 600) and `per_ip_rate_limit_window` (default 60) — every public embed, launcher, and popup request from one IP, checked before the token lookup. The key is `public-ip:` plus a digest of the IP
- `invalid_token_rate_limit` (default 30) and `invalid_token_rate_limit_window` (default 60) — unknown, disabled, and denied public embeds, plus launcher and popup 404s, from one IP. Once the budget is spent, the next request is 429 and does not look the token up. The key is `public-ip-miss:` plus a digest of the IP
- `invalid_token_log_sample_rate` (default `0.01`) — chance of a logger line for a rejected public embed. `0` logs nothing. `1` logs every rejection. The line never includes the raw token
- `view_log_success_sample_rate` (default `1`) — chance `CaptureView` writes a public view, checked before the row or `LogViewJob`. `0` writes nothing. `1` writes every view. `0.1` writes about one view in ten. The rate is stored on the row as `metadata["sample_rate"]`. Stats estimate view totals as the sum of `1 / sample_rate` (a missing rate counts as 1). Unique visitors count sampled rows only. Day, week, and month buckets are `date_trunc` on `viewed_at` in the app time zone
- `rate_limit_fail_closed` (default false) — when the limiter errors, block the request if true. The same flag covers the per-IP check, the miss check, and the token check
- Limiters are the existing `RateLimiters` (`:rails_cache`, `:redis`, `:null`, or any object with `allow?`). Redis clients need `eval`
- `cache_mode` and `cache_policy`
- `view_logging_enabled` and the related sampling/privacy flags
- `prune_views_after` (default 90 days) — `PruneViewsJob` deletes raw view logs
  older than this window. RecordingStudioLogs registers the table with
  indefinite retention, so Logs cleanup does not prune it.
- `management_authorizer` — `call(controller:, recording:)` must allow `:edit` on that recording

`RenderPayload`, `RenderEmbedDocument`, `EnsureEmbedImageVariants`, and `PublishEmbedToCdn` inherit `RecordingStudio::Services::BaseService`. Register `before_service`, `after_service`, and `around_service` on `RecordingStudio.configuration.hooks`.

The initializer generator writes a working starting point at `config/initializers/recording_studio_embeddable.rb`.

## Management UI

The engine ships management screens for people who can edit a recording. From there you can:

- Edit embed settings. Saving Settings updates the domain lists and leaves the Embeddable switch as it was.
- When embedding is on, send the iframe snippet to a developer. The button opens a modal with one email field. A valid send flashes "Sent to" that address. The mail has the recording title, the same paste instructions as the screen, the iframe (absolute URL on the Rails mount), and who sent it.

- Preview the embed in a frame, with the same tabs as the other screens.
- Adjust styling overrides.
- Review summary and stats views. The Stats countries list is a FlatPack Table (Country, Views, Unique views, Human views, Bot views).

Each screen registers a section link: Embed, Preview, Style, Chat button (when the type floats), Settings, and Stats. `register_page_nav` stores them, and the default layout draws that group in the top-right page nav. The open screen sets `current: true`. The management modal is a FlatPack navigable screen and draws the same group in the dialog header, next to Close.

### Mail delivery

Send to developer uses this gem's `DeveloperMailer` and `deliver_later`. The host must deliver mail. The HTML part is a centred 600px table with no card border (same shape as Recording Studio Users auth mail). It does not use Flatpack EmailCard.

1. Set `config.action_mailer.delivery_method` (and SMTP or the adapter you use).
2. Set `config.action_mailer.default_url_options` so links and iframe URLs can be absolute. Rails-mount iframe URLs also use `config.public_url_host` (same lookup as 1.9.2).
3. Set `ActionMailer::Base.default[:from]` to a string, or to a callable that returns a string. A Proc that takes one argument receives the mailer.
4. Leave `RecordingStudioEmbeddable.configuration.mail_from` blank to use that from address. Set a string, or a callable that returns a string, when this gem should send from a different address.

The gem does not store recipients. The address can appear in the normal Action Mailer delivery log. The `deliver_later` job does not log arguments, so the address is not in the ActiveJob log. Production rate limits need a real `Rails.cache` store. `NullStore` allows every send.

### One link per recording

Hosts link to a single route. The engine finds or creates the embed, then redirects to the editor. Do not hard-code `script_name`, and do not add a host controller whose only job is `ensure_embed!`.

```erb
<%= link_to "Embed",
      recording_studio_embeddable_management_path(recording, tab: :settings),
      data: { turbo_prefetch: false } %>
```

`recording_studio_embeddable_management_path` and `recording_studio_embeddable_management_url` build that URL through the mounted engine, from a host view or from inside the engine. `tab` is optional: `:edit` (the default), `:preview`, `:styling`, `:settings`, `:floating`, or `:stats`. Extra keyword options are query params (`variant`, `modal`).

`GET /management/recordings/:recording_id/embed` (`management_recording_embed`) loads the parent recording. A missing recording, a recording the actor cannot edit, or a recording that is not embeddable returns 404. Otherwise it calls `ensure_embed!(actor: current_user)` and redirects to that embed's management screen. The redirect keeps `tab`, `variant=modal`, `modal=1`, and a request for Turbo Frame `recording-studio-embeddable-management-screen` (or the previous `recording_studio_embeddable_management` id).

Prefetch requests do not create an embed. A request whose `Sec-Purpose`, `X-Sec-Purpose`, or `Purpose` header contains `prefetch` gets `204 No Content`. Put `data-turbo-prefetch="false"` on the link so a hover does not prefetch it.

Calling the route twice returns the same embed.

### Who can open management

`config.management_authorizer` is called as `call(controller:, recording:)` on this route and on every existing management action (`edit`, `update`, styling, settings, floating, preview, stats, `send_to_developer`). Return true only when the actor may edit that parent recording. A false return or a raised error is a 404, including when the embed id belongs to some other recording. `send_to_developer` also requires the embed to be on, and it checks the email format on the server.

The default reads `current_user` and calls `RecordingStudioAccessible.authorized?(actor:, recording:, role: :edit)`. Existing management actions load the embed, then run that check on its parent recording. A signed-in user cannot manage an embed they cannot edit.

```ruby
config.management_authorizer = lambda do |controller:, recording:|
  next false unless controller.respond_to?(:current_user, true)

  actor = controller.send(:current_user)
  next false if actor.blank? || recording.blank?
  next false unless defined?(RecordingStudioAccessible)

  RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :edit)
end
```

`:admin` satisfies `:edit`. `:view` does not. A host that resolves a different actor should read that actor in the lambda and still require `:edit` on `recording`. `ensure_embed!` records `current_user` on the embed recording's `created` event.

### Lock Stats or Style

`config.tab_gate` decides whether Stats and Style are open. The gem does not know what a plan is. You do.

It is called as `call(screen:, controller:, recording:)` for `:stats` and `:styling`. That covers the Stats screen (every query string and format on that route) and both the Style screen and `update_styling`. Other management screens do not call it. The default is `->(**) { true }`, so both tabs stay open.

| Return | Result |
| --- | --- |
| `true` or `nil` | The tab stays open. |
| `false` | The tab stays in the nav with a lock icon. The screen shows the default empty state. |
| `{ message:, upgrade_url:, upgrade_label: }` | Same lock, with your sentence and an Upgrade button. Each key is optional. |

`upgrade_url` is a path (`/billing`) or an `http`/`https` URL. A different return value, a non-string, or an unknown key raises `ArgumentError`.

```ruby
config.tab_gate = lambda do |screen:, controller:, recording:|
  false
end
```

A locked Stats screen does not query view logs and does not include counts or countries. A locked Style screen shows the empty state instead of the form. `update_styling` responds 403 and does not write. The embed keeps its saved or resolved style. Public iframe HTML, CDN documents, and theme inheritance do not read the gate. Public view logging still runs.

The default empty states are "Stats are on paid plans" and "Style is on paid plans". A hash `message` replaces that sentence. `upgrade_label` defaults to "Upgrade" when you pass `upgrade_url`.

The dummy app locks both tabs when `RECORDING_STUDIO_EMBEDDABLE_LOCK_TABS` is true, or when the request includes `lock_tabs=1`. Leave both unset to see the open tabs.

Stats also consults Recording Studio's `embeddable.stats` gate. The gem does not register a check, so with none registered the gate allows. `authorize_management!` still has to allow the request. Style is not on that gate.

A host or another gem registers a check when Stats should be refused. A same-origin `redirect_to` is followed on a full-page visit. A Turbo Frame request, including the management modal screen, renders Recording Studio's denial panel in that frame. `details[:title]`, `details[:subtitle]`, and `details[:button]` set the words. Blank fields use `recording_studio.gates.denied`. A denial with no same-origin location responds forbidden. The Stats nav pill shows a lock when this gate denies. When `tab_gate` already locks Stats, the tab-gate empty state still wins.

```ruby
RecordingStudio.register_gate("embeddable.stats", "host.plan") do |actor:, recording:, **|
  if plan_allows_stats?(actor, recording)
    true
  else
    RecordingStudio::GateDecision.deny(
      redirect_to: "/plans",
      details: {
        title: "Stats are on paid plans",
        subtitle: "See who has been looking.",
        button: "See plans"
      }
    )
  end
end
```

`RecordingStudioEmbeddable.stats_allowed?(recording:, actor:)` is only `embeddable.stats`. `stats_decision(recording:, actor:)` returns the `RecordingStudio::GateDecision` when the caller needs `redirect_to` or `reason`. Extra keywords are forwarded to each check.

Studio and management screens use `recording_studio/default_layout` through `recording_studio_layout`. `config.layout` defaults to `nil`. `nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. `false` renders no layout. A string is a layout name. A callable is invoked as `call(controller:)`. Do not wrap these screens in a second application shell. The core layout sets `data-theme="rounded"` on `<html>` and loads `flat_pack/variables`, `flat_pack/application`, and `flat_pack/rich_text` before Tailwind. The public iframe at `/recording_studio_embeddable/embeds/:token` stays on the chrome-free embed layout.

Page headings are `content_for :title` and `content_for :subtitle`. Full-page management screens call `flat_pack_page_nav(round: true, style: :default)`. Child screens also pass `back_href:` and `back_tooltip:`. They do not set `anchor_href:` or `anchor_tooltip:`. Page actions, including the management sections, are `register_page_nav`. The management modal keeps its own layout (`flat_pack_modal_screen` with `page_nav: true`) and reads the same title slots, without the studio back and close bar.

### Open management in a modal

Full pages stay the default. A host can open the same screens in a Flatpack modal. Tab changes, saves, validation errors, and the success message stay in that modal.

Call the helper once for the shell, then again for each extra opener. The second call adds a button and reuses the modal.

```erb
<%= recording_studio_embeddable_management_modal(recording: page_recording, tab: :styling, label: "Page embed") %>
<%= recording_studio_embeddable_management_modal(recording: widget_recording, tab: :floating, label: "Chat button") %>
```

`recording` is the parent recording. The opener works before an embed exists: the frame loads `management_recording_embed`, which finds or creates the embed and redirects to the tab. `tab` is one of `:edit`, `:preview`, `:styling`, `:settings`, `:floating`, or `:stats`. The button sets `data-turbo-prefetch="false"`.

The modal is a FlatPack navigable screen. The Turbo Frame id is `recording-studio-embeddable-management-screen`. The host page has to load Turbo (`import "@hotwired/turbo-rails"`). A request for that frame, the previous `recording_studio_embeddable_management` frame id, `?variant=modal`, or `?modal=1` renders the screen without the page back and close bar. The shared shell uses a fragment `src` until an opener sets the real URL on the screen frame. The modal uses Flatpack `scroll: :page`, so the dialog grows with the screen. Close it with the Flatpack X, Escape, or the backdrop. Leave the modal params off and the screen still renders in `recording_studio/default_layout`.

Style is two columns: the controls and Save sit on the left, the live preview on the right. Colour swatches wrap onto the next line when they do not fit. Preview shows that same embed document in a frame, without the style controls. The Chat button preview is separate: it loads the launcher, not the inline embed. A section change renders that screen again, in the frame or on the full page, so the current section moves with it. Copy buttons, the Style preview, and the Chat button preview run again when the frame loads. The dummy app shows both openers at `/embed-modals`.

## Site admin

When the host loads Recording Studio Admin, this gem registers an Embeds section. It does not add `recording_studio_admin` as a dependency. Nothing registers unless that constant is already defined.

Enable it on the recordable that owns the Accessible admin root:

```ruby
recording_studio_admin_sections do
  section :embeds
end
```

The section is `blast_radius :site`. Staff see it only when the admin mount's access recording is `RecordingStudioAccessible.admin_root` and `RecordingStudioAccessible.admin?` allows them. The hub shows how many embeds are on, off, and floating, views over time (day, week, or month from the Embeds screen), top hostnames, top countries, and embeds that need a look: CDN embeds with no publish stamp, and embeds with forbidden or blocked hits. The hub Views over time line is drawn at the card's content width and redraws when the card changes size, so it runs from the left padding to the right padding.

View totals use Admin's date-range filter, the same control as the page-views screen, and default to the last 30 days. The Embeds list, Sites, the site drill-down, and an embed's hostnames share that range. Column headings show it, for example `Views (30d)`. A custom span longer than 365 days is shortened to the latest year, the same limit as per-embed stats.

The Embeds screen lists each item, whether it is on, the type (iframe, floating, or CDN), distinct hostnames, scaled views for the selected range, and the created date. Filter, sort, and pagination come from Admin. Enable and disable call `Api::AdminEmbedWrite.set_enabled!`. Sites lists one row per hostname. Open a site for the items it embeds, or an embed for its hostnames plus allowed and blocked domains. The embed screen links to the existing per-embed stats page.

Totals are SQL aggregates. View counts use `sum(1 / sample_rate)`, the same weight as `EmbeddableViewLog.counts_by_period`. Unique viewers stay a distinct count of logged digests. The screens read `referer_host` only. They do not turn on `view_log_raw_referer` and they do not add a beacon.

The dummy app mounts Admin at `/admin` and points that mount at the Studio Workspace admin root. Its import map pins the Admin Stimulus controllers, so the Embeds screen filters refresh the chart and the table. Sign in as `admin@admin.com` / `Password` and open `/admin`.

Per-embed Stats is a user-facing management screen, not that staff hub. When `RecordingStudioAdmin::InlineScreen` is defined, `/management/embeds/:id/stats` keeps Embeddable's chrome and renders `EmbedStatsScreen` on that URL. Authorization is `authorize_management!` plus Accessible on the parent recording. The staff embed screen still lists referer hosts.

## Development

For local development in this repository:

```bash
bundle install
bundle exec rake test
bundle exec rake test:dummy
cd test/dummy && bin/dev
```

The dummy app under `test/dummy` is the quickest way to verify host-app integration while working on the engine. It pins Recording Studio `v7.17.0`, Accessible `v0.71.0`, Artifacts `v0.7.0`, Publishable `v1.19.0`, Attachable `v0.50.0`, Trashable `v1.4.0`, Admin `v2.35.0`, Orderable `v0.13.0`, Recording Studio API `v1.34.0`, Moveable `v6.2.0`, Icons `v0.6.0`, RootSwitchable `v0.23.0`, Logs `v0.10.0`, Cache `v0.11.0`, Metrics `v0.12.0`, and FlatPack `v0.5.42`. It mounts the public API so GET `:embed` can be exercised over HTTP. Dummy grants access through Accessible's public services. `config.admin_root_resolver` returns the Studio Workspace root recording so Accessible's mounted page authorizer can allow that root's admins. Writes go through `config.authorize_write`, which allows the write when an actor is present. Roots are created with `create_root_recording!`.

Dummy credentials (`test/dummy/config/credentials.yml.enc`) are encrypted with the shared RecordingStudio_* development master key. Set `RAILS_MASTER_KEY` or put that key in `test/dummy/config/master.key` (gitignored). Keep the encrypted file; do not generate a per-repo dummy key. The dummy blob includes `recording_studio_artifacts.cdn` placeholders (`dev_placeholder`, fake `public_base_url`) so the key shape is visible — **never real R2 secrets** (this repo is public).

### Running the dummy against real dev R2

Real local R2 values live in committed encrypted
`test/dummy/config/credentials/development.yml.enc` and
`test/dummy/config/credentials/test.yml.enc`, decrypted by gitignored
`development.key` / `test.key` (same shared RecordingStudio_* key across RS
repos — never commit keys). Key names match featured_in (`r2.*`) and Artifacts
(`recording_studio_artifacts.cdn.*`) plus
`recording_studio_attachable.direct_url_host` — see
`test/dummy/config/credentials/development.yml.example`.

```bash
cd test/dummy
# development.key present locally; *.yml.enc already committed
export RECORDING_STUDIO_ARTIFACTS_ENABLED=true
bin/rails db:seed
bin/dev
```

Without the env key / `RAILS_MASTER_KEY`, dummy fallbacks (`cdn.example.test`,
MemoryStorage) keep CI green — no CI secret required for `test.yml.enc`. Full
steps: [`test/dummy/README.md`](test/dummy/README.md).

## Internationalization

Customer-facing copy in this gem resolves through Rails I18n under
`recording_studio.embeddable.*`. The gem ships English only in
`config/locales/en.yml`. Every lookup passes an English `default:` so a host
locale without a fallback never shows "translation missing".

Hosts override by defining the same nested keys in their own `config/locales`.
Do not add an explicit `i18n.load_path` initializer for this gem, and do not
add `recording_studio_internationalization` as a dependency of this gem.

Recordable labels, OpenAPI strings, generator CLI text, developer errors,
helpers that return data, CDN unavailable HTML, and CDN/published embed
document chrome (layout title, rich-body fallbacks, Gallery heading) stay
English literals so published HTML is stable across locales and host overrides.
Translate management and flash copy at render sites.

## Cloud Agent boot

Cloud Agent Builds run `.cursor/install.sh`, then `.cursor/fetch-skills.sh`.
The install hook provisions a cold image. On a warm snapshot it skips apt,
ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are
already usable. If `RAILS_MASTER_KEY` is set, `install.sh` writes gitignored
`test/dummy/config/master.key` so dummy credentials decrypt. Fetch-skills
always runs last. `.cursor/start.sh` starts PostgreSQL on each boot. Rebuild
with Draft off to load a new pack. See
[Cursor skills in Cloud Agents](docs/cursor-skills.md).

## License

MIT
