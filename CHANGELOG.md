# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.18.0] - 2026-12-31

### Changed
- Development and dummy pins move to Recording Studio `v7.17.0`, FlatPack `v0.5.42`, Accessible `v0.71.0`, API `v1.34.0`, Artifacts `v0.7.0`, Attachable `v0.50.0`, Cache `v0.11.0`, Icons `v0.6.0`, Logs `v0.10.0`, Metrics `v0.12.0`, Moveable `v6.2.0`, Publishable `v1.19.0`, Trashable `v1.4.0`, Admin `v2.35.0`, Root Switchable `v0.23.0`, and Orderable `v0.13.0`. Gemspec runtime floors are unchanged. Root and dummy Puma pins loosen to `~> 8.2`. Dummy `image_processing` loosens to `~> 2.0` so the patched 2.x line can resolve, and dummy pins `ruby-vips` `~> 2.2` because image_processing 2 requires it.
- Security: lockfile-only dependency updates (root: debug 1.11.0 → 1.13.3, nokogiri 1.19.7 → 1.20.0, puma 8.1.0 → 8.2.1, rdoc 8.1.0 → 8.2.0, simplecov 0.22.0 → 1.3.3; dummy: addressable 2.9.2 → 2.10.0, bootsnap 1.19.0 → 1.27.1, debug 1.11.0 → 1.13.3, image_processing 1.14.0 → 2.3.4, kamal 2.9.0 → 2.13.0, net-ssh 7.3.8 → 7.3.11, nokogiri 1.19.7 → 1.20.0, puma 8.1.1 → 8.2.1, rdoc 8.1.0 → 8.2.0, rubyzip 3.7.0 → 3.10.2).

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.18.0`. No migration.
- Hosts keep the existing gemspec floors. Dummy Admin now also pins Orderable `v0.13.0`.

## [1.17.1] - 2026-12-23

### Fixed
- A non-wildcard embed domain entry covers its `www` counterpart at match and CSP time. `example.com` allows `www.example.com`, and `www.example.com` allows `example.com`. The same pairing applies to blocked domains. Other subdomains stay excluded. `*.example.com` is unchanged. Stored lists are not rewritten.
- Saving Settings no longer turns embedding off. That form posts `form_context=settings` and does not submit `embed[enabled]`. The Embed tab still owns the toggle, including treating a missing `embed[enabled]` as off.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.17.1`. No migration.
- Dedicated iframe, launcher, and popup responses pick up the pair on the next request. CDN documents already published keep the old `frame-ancestors` until the next publish. There is no bulk republish.
- Re-enable any embed that a Settings save turned off. After this release, Settings saves leave `enabled` as it was.

## [1.17.0] - 2026-12-22

### Added
- Stats at `/management/embeds/:id/stats` consults Recording Studio's `embeddable.stats` gate with `actor: management_actor` and `recording:` the embed's parent. The gem does not register a check. With none registered, the gate allows. A host or another gem registers a check when Stats should be refused.
- A denial with a same-origin `redirect_to` uses `recording_studio_deny`: a full-page visit redirects, and a Turbo Frame request (including the management modal screen) renders the core denial panel in that frame. `details[:title]`, `details[:subtitle]`, and `details[:button]` set the panel words. Blank fields use `recording_studio.gates.denied`. A denial with no same-origin location responds forbidden. `config.tab_gate` still locks Stats and Style with the empty state and lock icon. When `tab_gate` locks Stats, that empty state still wins and the RS_Core deny is not used. A denied `embeddable.stats` gate also shows the lock on the Stats nav pill.

### Changed
- Dummy and root Gemfiles pin Recording Studio `v7.12.0` (`~> 7.12`). The gemspec requires `recording_studio` `>= 7.12`, `< 8.0` (`check_gate` and `recording_studio_deny`).

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.17.0`. No migration.
- Require Recording Studio `>= 7.12` (git tag `v7.12.0`). `recording_studio_deny` landed in that release. `check_gate` was already in 7.8.0.
- Leave the gate unset and Stats stays open, the same as 1.16.0. `config.tab_gate` is unchanged for `:stats` and `:styling`.
- Register a check on `embeddable.stats` to refuse Stats. A same-origin `redirect_to` is followed on a full page and shown in a Turbo Frame. Any other location is forbidden.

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

- `RecordingStudioEmbeddable.stats_allowed?(recording:, actor:)` and `stats_decision(recording:, actor:)` report the same gate. Extra keywords are forwarded to each check. Management still requires `authorize_management!` (`:edit`). Style is not gated by `embeddable.stats`.

## [1.16.0] - 2026-12-21

### Added
- The user-facing Stats tab (`/management/embeds/:id/stats`) renders as a Recording Studio Admin inline screen when `RecordingStudioAdmin::InlineScreen` is loaded (`recording_studio_admin` 2.31.0). The route, management layout, section nav, locked-tab gate, and `authorize_management!` stay the same. Full-page and `?modal=1` keep Embeddable's Turbo Frame. Admin filter, chart, and table frames stay on `request.path`. The inline range control is Admin's date-range filter (Last 30 days, the calendar presets, and custom from/to). `range=7d|30d|90d` still selects those windows when start and end dates are omitted, including on the fallback chart.
- `RecordingStudioEmbeddable::Admin::EmbedStatsScreen` (`embeds_stats`) is the per-embed stats job. It is `blast_radius :recording`. Staff Embeds, Sites, Site, and Embed screens stay `blast_radius :site`.
- `RecordingStudioEmbeddable::Management::StatsQuery` is the shared window, viewer, and country totals used by the inline screen and the fallback view.

### Changed
- Dummy pins `recording_studio_admin` `v2.31.0` and `flat_pack` `v0.5.10` (Admin 2.31 requires Flatpack `>= 0.5.10`). `recording_studio_admin_for` no longer passes `root_section`. The gemspec still does not depend on `recording_studio_admin`. `flat_pack` stays `>= 0.5.2`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.16.0`. No migration.
- Inline Stats needs `recording_studio_admin` `~> 2.31` (tag `v2.31.0`) and `flat_pack` `>= 0.5.10`. Without `InlineScreen`, the tab still renders the Flatpack chart and Countries table.
- Hosts that copied `stats.html.erb` should call `recording_studio_admin_inline_screen` from `stats` and render `render_recording_studio_admin_screen(@screen)` when `@screen` is present.

## [1.15.8] - 2026-12-21

### Fixed
- Style save treats an untouched ColorSwatch value that matches the field's default CSS variable (`var(--…)`) as unset. Saving width, font, or custom style no longer fails with "must be a valid hex color" on those colour fields, and the token is not stored as an override. Real invalid colour strings still fail.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.8`. No migration.
- Style forms that post FlatPack ColorSwatch `var(--…)` defaults no longer need a host-side hex fallback.

## [1.15.7] - 2026-12-20

### Changed
- Full-page embed management screens (`edit`, `preview`, `styling`, `floating`, `settings`, `stats`) no longer pass `anchor_href` or `anchor_tooltip` to `flat_pack_page_nav`. The hardcoded Close control that sent people to `main_app.root_path` is gone. Child screens still set `back_href` and `back_tooltip`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.7`. No migration.
- Full-page management URLs are unchanged. Hosts that copied those views should drop the hardcoded close to the host root if they want the same chrome.

## [1.15.6] - 2026-12-18

### Changed
- Embed management modal is a FlatPack navigable screen. Section pills (Embed, Preview, Style, Launcher, Settings, Stats) render in `data-fp-screen-header-actions` and sit on the same header row as Close. The shared shell uses a fragment `src` until a trigger sets the screen frame (`recording-studio-embeddable-management-screen`). Full-page management screens are unchanged.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.6`. No migration.
- Modal tab links and forms target Turbo Frame `recording-studio-embeddable-management-screen`. A request for that frame (or the previous `recording_studio_embeddable_management` id) still renders the modal variant.

## [1.15.5] - 2026-12-17

### Fixed
- Management modal top nav and section tabs use FlatPack button size `:md`. FlatPack 0.3.8 made `:sm` smaller, and these tabs were still `:sm`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.5`. No migration.
- Visual only. Those nav buttons render at medium size. Stats filters, form Apply buttons, admin badges, loading text, and the modal size stay small.

## [1.15.4] - 2026-12-16

### Changed
- Public embed layout paints the page with FlatPack `--surface-page-background-color`, so `--surface-background-color` stays on cards, inputs, and other surfaces.
- Style ColorSwatch with no branding colour, recordable default, or resolved token uses that field's FlatPack CSS variable (`var(--…)`) instead of `#000000`.
- Style Width is a FlatPack `Button` with `round: true` and `size: :lg` (no `rounded-full` class). Requires FlatPack `0.5.2` so `:lg` ColorSwatch and FontSwatch use `--button-round-size-lg`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.4`. No migration.
- Pin `flat_pack` `>= 0.5.2` (git tag `v0.5.2`).
- Embed HTML that used the layout page fill as a card colour will show the theme page background. Map a colour field to `--surface-page-background-color` when the page fill should stay customisable.

## [1.15.3] - 2026-12-16

### Fixed
- Send to developer evaluates a callable `config.mail_from` and a callable `ActionMailer::Base.default[:from]`. Action Mailer calls only one Proc, so a host lambda was left as the From address and SMTP rejected it (`501 5.1.7 Bad sender address syntax`).

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.3`. No migration.
- A callable from address is called and must return a string. A Proc that takes one argument receives the mailer.

## [1.15.2] - 2026-12-14

### Changed
- Send to developer HTML mail uses a borderless centred 600px table frame. Flatpack EmailCard always draws a border.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.2`. No migration.

## [1.15.1] - 2026-12-14

### Changed
- Send to developer modal: the recipient field is labelled Email, with more space above Send.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.1`. No migration.

## [1.15.0] - 2026-12-14

### Added
- Send to developer on the Embed management screen. When embedding is on, a manager who can edit the recording can email the iframe snippet and the same paste instructions shown on that screen. The gem sends the mail with `deliver_later`. The iframe `src` is the absolute URL from `PublicOrigin` / `config.public_url_host`. An unpublished recording that requires publishable returns 404 and sends nothing.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.15.0`. No migration.
- Configure Action Mailer on the host (`delivery_method`, `default_url_options`, and `ActionMailer::Base.default[:from]`).
- Optional: `config.mail_from` to override that from address for this mail only.
- Optional: `config.send_to_developer_rate_limit` (default 10) and `config.send_to_developer_rate_limit_window` (default 3600 seconds). The limit is per signed-in sender in `Rails.cache`. Production needs a real cache. `NullStore` and a nil cache allow every send. The gem does not store recipients. ActiveJob does not log the recipient on `deliver_later`.
- Featured In and other hosts need a pin bump. No host code change beyond mail delivery.

## [1.14.0] - 2026-12-09

### Changed
- `enable_embed` publishes a per-type input contract when `recording_studio_api` is 1.29.0 or newer. The contract is built from that type's embed declarations. `style_source` is included only for `embed_style_source: :choice`. `font` is included only when `font_family` is declared. `colours` lists exactly the declared colour keys. `width`, `allowed_embedder_domains`, and `blocked_embedder_domains` are included for every embeddable type. Unknown types and types that are not embeddable keep the static contract.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.14.0`. No migration.
- Hosts that load `recording_studio_api` need `>= 1.29.0` (git tag `v1.29.0`) for the per-type contract. This repository's Gemfile and dummy Gemfile pin `~> 1.29` at that tag. The gemspec does not gain a dependency.
- An older loaded API does not accept `input_contract_for`. The engine skips that keyword and keeps the static contract, which lists every field for every type.
- A call with no body still only turns embedding on. Authorization, frame ancestors, CORS, the HTML sanitizer, floating, and `popup_url` are unchanged.
- API 1.26 requires `root_type` on every API. See Recording Studio API's upgrade notes when moving a host from 1.21.

## [1.13.0] - 2026-12-09

### Added
- `enable_embed` accepts an optional body for the Style and Settings values. The fields are `style_source`, `font`, `colours`, `width`, `allowed_embedder_domains`, and `blocked_embedder_domains`. An empty body still only turns embedding on. A rejected field returns 422 and saves nothing.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.13.0`. No migration.
- A call with no body behaves as before.
- `style_source` is `custom` or `inherit`. Send it only when the type declares `embed_style_source: :choice`.
- `font` sets the declared `font_family`. `colours` accepts declared colour keys only. `width` is `auto`, a percent such as `80%`, or pixels such as `640px`. Do not send `height`.
- `allowed_embedder_domains` and `blocked_embedder_domains` use the same host checks as the Settings form. `*` is rejected.
- Unknown fields such as `popup_url` and `floating` are rejected. Frame ancestors, CORS, and the HTML sanitizer are unchanged.

## [1.12.0] - 2026-12-08

### Added
- `config.tab_gate`, called as `call(screen:, controller:, recording:)` for the Stats (`:stats`) and Style (`:styling`) management screens. The default allows both. `true` or `nil` leaves a tab open. `false` keeps the tab in the nav with a lock icon and shows the default empty state ("Stats are on paid plans" or "Style is on paid plans"). A hash `{ message:, upgrade_url:, upgrade_label: }` uses your sentence and an Upgrade button. Any other return raises `ArgumentError`.
- A locked Stats screen does not query view logs, including other formats and query strings on that route. A locked Style screen shows the empty state instead of the form, and `update_styling` responds 403 without writing. Public iframe HTML, CDN documents, theme inheritance, and view logging are unchanged.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.12.0`. No migration. Leave `tab_gate` unset and Stats and Style stay open.
- To lock a tab behind a plan, assign the callable. The gem does not know what a plan is.

```ruby
config.tab_gate = lambda do |screen:, controller:, recording:|
  false
end
```

- Host copy and an upgrade link:

```ruby
config.tab_gate = lambda do |screen:, controller:, recording:|
  {
    message: "Stats are on paid plans.",
    upgrade_url: "/billing",
    upgrade_label: "Upgrade"
  }
end
```

- `message`, `upgrade_url`, and `upgrade_label` are optional strings. `upgrade_url` is a path or an `http`/`https` URL. A locked embed keeps its saved or resolved style. Keep recording public views. Do not expect the Stats screen to return counts while the gate is locked.

## [1.11.0] - 2026-12-08

### Added
- OpenAPI for `:embed`, `:enable_embed`, and `:disable_embed` includes a 200 JSON schema. `enabled` is a boolean. `embed_code` is a string. The schema includes an example. Recording Studio MCP reads that schema for the tool output example. A per-type `override_openapi` title, description, or `tag_suffix` still merges on top, and the 200 schema stays.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.11.0`. No migration.
- The HTTP reply is still `{ enabled, embed_code }`. The 200 response now has `content["application/json"].schema` for those two fields.

## [1.10.0] - 2026-12-08

### Added
- A recordable can declare `embed_style_source:` on `Embeddable.to`. `:custom` (the default) is the existing colour editor. `:choice` lets someone pick Match or Custom. A new embed matches the source. `:inherit` locks the embed to the source and offers no choice.
- `config.theme_resolver`, called as `call(recording:, embed:)`. Return `{ tokens:, label:, url: }`. `tokens` uses the declared embed-style keys. `label` and `url` are optional. Nil, or a blank return, leaves the recordable defaults in place.
- `recording.resolved_embed_theme` returns the resolved style tokens, using that recording's embed when it has one.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.10.0`. No migration. Types left on `:custom` keep today's editor. A `:choice` embed with no stored choice matches the source until someone saves Custom.
- Declare the mode on the type:

```ruby
include RecordingStudio::Capabilities::Embeddable.to(
  embed_style_source: :choice, # or :inherit to lock it
  customizable_embed_styles: { ... }
)
```

- Supply the source once for the host app:

```ruby
config.theme_resolver = lambda do |recording:, embed:|
  {
    tokens: { background_color: "#fff7ed", text_color: "#7c2d12" },
    label: "Press center",
    url: "/press-center/style"
  }
end
```

- Resolution order is recordable defaults, then resolver tokens when the mode is inherit (including a locked type), then saved `appearance` colours only when the mode is custom. A locked type ignores saved colour overrides. Switching to Match keeps those overrides so Custom can restore them. A saved width is kept the same way, and it applies only in Custom mode. Match and a locked embed use the default width. The stored choice is `appearance["style_source"]` (`"inherit"` or `"custom"`). That key is reserved.
- When the source style changes, call `recording.enqueue_embed_cdn_publish!` so a CDN document picks up the new tokens. The public iframe etag includes the resolved theme.
- On the Style tab, Match is the Style dropdown and Save. Custom adds the font, colours, width, and Reset, toggled without a reload. A locked type shows one line, "Styled by the {label}." Eager-load the engine Stimulus controllers next to Flatpack:

```javascript
eagerLoadControllersFrom("controllers/recording_studio_embeddable", application)
```

## [1.9.2] - 2026-12-07

### Changed
- Rails-mount `embed_code` / `embed_public_url` now build an absolute iframe `src` (protocol + host) when the host app has a public URL host. Lookup: `config.public_url_host`, then `Rails.application.routes.default_url_options`, then `Rails.application.config.action_mailer.default_url_options`. Protocol and port from those sources are kept. With none of them set, the relative `/recording_studio_embeddable/embeds/:token` path is unchanged. CDN Artifacts URLs are unchanged. `:embed`, `:enable_embed`, and `:disable_embed` still return `{ enabled, embed_code }`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.9.2`. No migration.
- For absolute iframe URLs on the Rails-mount strategy, set `config.public_url_host` (a host or a full origin). Example: `config.public_url_host = "https://featuredin.press"`. If that is blank, Embeddable uses `routes.default_url_options`, then `action_mailer.default_url_options`. Featured In already assigns those Rails URL options from `AppUrlOptions.resolve` in production and staging, so bumping the gem is enough there. Set `public_url_host` when you want an embed-specific origin, or when those Rails options are unset (typical in development). CDN strategy is unchanged.

## [1.9.1] - 2026-12-07

### Changed
- `:enable_embed` and `:disable_embed` now use Accessible role `:edit` for `required_role` and `authorize!`. Editors can turn embedding on and off. Viewers still cannot. `:embed` stays `:view`. The reply is still `{ enabled, embed_code }`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.9.1`. No migration.
- Callers with edit access can use `:enable_embed` and `:disable_embed`. Admin access still satisfies edit. View-only callers still get 403.

## [1.9.0] - 2026-12-04

### Changed
- `:embed`, `:enable_embed`, and `:disable_embed` now return whether embedding is on (`enabled`) plus the short iframe snippet (`embed_code` from `recording.embed_code`). They no longer return the BrowserPayload (`schema_version`, `html`, `configuration`, `sdk`). Public iframe HTML and `RenderPayload` / `BrowserPayload` for other callers are unchanged. CDN withhold still applies: `embed_code` can be empty until the CDN document is published.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.9.0`. No migration.
- API and MCP callers of `:embed`, `:enable_embed`, and `:disable_embed` must read `enabled` and `embed_code` instead of `html` / `schema_version` / `configuration` / `sdk`. Call `RenderPayload` if you still need the full browser fragment.

## [1.8.2] - 2026-12-03

### Added
- `RecordingStudioEmbeddable::Api.override_openapi` accepts `tag_suffix:`, the docs-sidebar group label. `Api.openapi_for` returns that key on the stored entry so Recording Studio MCP can group the tools. Title and description overrides are unchanged: omit `tag_suffix` and the document has no `tag_suffix` key. Unknown override keys raise `ArgumentError`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.8.2`. No migration.
- Pass `tag_suffix:` on the same `override_openapi` call you already use for a per-type title. You can also pass `tag_suffix:` without a title. A call with no title, description, or tag_suffix raises `ArgumentError` (`pass title, description, or tag_suffix`) instead of Ruby's missing-keyword error for `title:`.

## [1.8.1] - 2026-12-02

### Changed
- The embed management empty state, shown when something has to be published before it can be embedded, now says "Ready to share it on your site?" The body names that type: "Publish this page first, then you can add it to any website." With no recordable it says "item".

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.8.1`. No migration.
- `recording_studio.embeddable.management.edit.unavailable_description` now interpolates `%{thing}` (the recordable's human type name, lowercased). Hosts that override that key should include `%{thing}`. The fallback word is `recording_studio.embeddable.management.edit.unavailable_thing` (`item`).

## [1.8.0] - 2026-11-30

### Added
- A site-admin Embeds section for Recording Studio Admin. It registers when `RecordingStudioAdmin` is loaded. The hub shows embed counts, views over time, top hostnames, top countries, and embeds that need a look. Screens list embeds, hostnames, one hostname's items, and one embed's hostnames plus its allowed and blocked domains.
- Enable and disable on the embeds list. The write goes through `RecordingStudioEmbeddable::Api::AdminEmbedWrite.set_enabled!`, the same `enabled` + `persist_changes` path the public API uses.
- View totals stay SQL aggregates scaled by `sample_rate`, matching `EmbeddableViewLog.counts_by_period`. Unique viewers stay an unscaled distinct count. Hostnames come from `referer_host`. Raw referer URLs stay off.

### Changed
- The hub Views over time line is drawn at the card's content width. Apex redraws when that width changes, so the line runs from the left padding to the right padding.
- Embeds view totals use Admin's date-range filter and default to the last 30 days. The list, the hub view widgets, Sites, and the site drill-down share that range. Column headings include it, for example `Views (30d)`. A custom span longer than 365 days is shortened to the latest year.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.8.0`. No migration. No new gem dependency.
- On the admin-root recordable, enable the section:

```ruby
recording_studio_admin_sections do
  section :embeds
end
```

- The section uses `blast_radius :site`. It shows only when the admin mount's access recording is `RecordingStudioAccessible.admin_root` and `RecordingStudioAccessible.admin?` allows the actor. Turning an embed on or off also requires `admin?` with role `:admin`.
- Do not turn on `view_log_raw_referer` for this screen. It reads hostnames only.

## [1.7.0] - 2026-11-27

### Added
- Soft-registered member `:enable_embed` (`POST`, `required_role: :admin`) on the public Recording Studio API only. It find-or-creates the embed with `ensure_embed!`, sets `enabled` to true, and saves with `persist_changes`. Repeat calls succeed and do not add a second embed row or extra events. The handler returns the same RenderPayload hash as `:embed`.
- Soft-registered member `:disable_embed` (`POST`, `required_role: :admin`) on the public Recording Studio API only. It sets `enabled` to false and saves with `persist_changes`, the same write the management settings form uses. Repeat calls succeed and do not add extra events. A recording with no embed is 404 and does not create a row (`RenderPayload` needs an embed). The handler returns the same RenderPayload hash as `:embed`.
- Hosts can set the OpenAPI and MCP title for `:enable_embed` and `:disable_embed` with `RecordingStudioEmbeddable::Api.override_openapi` the same way they do for `:embed`.

### Changed
- The `:embed` missing-embed error and 404 copy name `enable_embed` (or opening the Embed screen once) instead of telling an editor to use embed settings only.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.7.0`. No migration.
- Allowlist `:enable_embed` and `:disable_embed` on each public recordable type API that should expose them (`capability_actions`).
- Per-type MCP names such as `enable_embed_press_center` and `disable_embed_press_center` stay in the host gem. Call `override_openapi` from that gem for the title.
- `:enable_embed` and `:disable_embed` are registered on `api: :public` only. Operations and staff named APIs do not get them.

## [1.6.1] - 2026-11-23

### Changed
- Behaviour is unchanged since 1.6.0: `:embed` is still read-only, still needs `:view`, and still returns 404 when there is no embed. Only the missing-embed error message and action copy are clearer.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.6.1`. No migration.

## [1.6.0] - 2026-11-20

### Fixed
- The management preview document, the CDN document, and `RenderPayload` assign the same template variables as the public iframe. `@parent_recording` is the embedded recording. `@options` is the embeddable options for that recording. A host template that reads `@parent_recording` renders in the management Preview tab.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.6.0`. No migration.
- On CDN-published HTML and RenderPayload, `@recording` is now the embed's own recording; templates that need the embedded content should read `@parent_recording`.

## [1.5.0] - 2026-11-19

### Changed
- Development pins move to Recording Studio `v7.8.0`, Flatpack `v0.2.0`, Accessible `v0.58.0`, API `v1.21.2`, Artifacts `v0.6.0`, Attachable `v0.34.0`, Cache `v0.8.0`, Icons `v0.5.0`, Logs `v0.9.0`, Metrics `v0.10.0`, Moveable `v6.1.0`, Publishable `v1.5.0`, and Trashable `v1.3.0`.
- The dummy app uses those same pins, plus Admin `v2.20.0` and Root Switchable `v0.17.0`.
- Gemspec runtime floors stay the same.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.5.0`.
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.

## [1.4.0] - 2026-11-18

### Added
- Hosts can set the OpenAPI and MCP title for `:embed` on one recordable type with `RecordingStudioEmbeddable::Api.override_openapi`. Pass `description:` to replace that type's action description. Other types keep the default text. Fields, auth, and responses stay the same.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.4.0`. No migration.
- To show an action-first MCP title, call `override_openapi` from an initializer:

```ruby
RecordingStudioEmbeddable::Api.override_openapi(
  type: "RecordingStudioPressCenters::PressCenter",
  action: :embed,
  title: "Embed press center"
)
```

- Omit `description` to keep the default action description. An unknown action, a blank type, or a blank title raises `ArgumentError`.

## [1.3.2] - 2026-11-17

### Changed
- OpenAPI copy for the `:embed` capability action. Summary, description, and 200/403/404 response text now say what the action reads, what it needs first, what it rejects, and what it returns. Action name, fields, and behavior did not change.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.3.2`. No migration.
- MCP and OpenAPI text for `:embed` changed. The action still has no input fields and still only reads an existing embed.

## [1.3.1] - 2026-11-17

### Fixed
- `PublishEmbedToCdn` uses `Security::PublicAccess`. A recordable whose `public_embed_allowed?(viewer:)` does not return exactly `true` is written to the Artifacts object as the unavailable page. A later publish replaces a previously allowed document with that page.
- `public_embed_allowed?` allows the embed only when the return value is exactly `true`. Any other object is a refusal.
- When the recordable defines `public_embed_allowed?`, the public iframe response is `Cache-Control: no-store`. Conditional GET and the public cache policy are skipped.
- A private `public_embed_allowed?` is a refusal.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.3.1`. No migration.
- CDN publish now follows `public_embed_allowed?(viewer:)`. A refusal overwrites the Artifacts HTML with the unavailable page. Republish after the hook starts returning `true` again to put the document back.
- A truthy object from `public_embed_allowed?` no longer counts as allow. Return exactly `true`.
- Recordables that define `public_embed_allowed?` are not publicly cached on the iframe route.
- Declare `public_embed_allowed?` as a public method. A private method refuses the embed.

## [1.3.0] - 2026-11-16

### Added
- A recordable may define `public_embed_allowed?(viewer:)`. `Security::PublicAccess` calls it after the publishable check. `viewer` is nil. False, nil, and a raised error refuse the public iframe, launcher, and popup the same way an unpublished recording is refused: a 404 and no view log. A raised error logs a warning with the error class and not the message.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.3.0`. No migration.
- Recordables that do not define `public_embed_allowed?` keep today's public embed behavior.
- Define `public_embed_allowed?(viewer:)` to refuse an otherwise published embed. `viewer` is nil.

## [1.2.2] - 2026-11-16

### Changed
- `view_log_success_sample_rate` is applied in `CaptureView` before a view row is written or `LogViewJob` is enqueued. `0` writes nothing. `1` writes every view. `0.1` writes about one view in ten. The rate is stored on the row as `metadata["sample_rate"]`.
- A 304 Not Modified response does not write a view log and does not enqueue `LogViewJob`.
- Embed stats aggregate in SQL (`date_trunc` on `viewed_at` in the app time zone). View, human, and bot totals are the sum of `1 / sample_rate`. Unique visitors count sampled rows only.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.2.2`. No migration.
- Existing rows have no `sample_rate` and still count as one view each.
- Set `view_log_success_sample_rate` below 1 to sample the public views that still log. Stats scale view, human, and bot totals back up. Unique visitors count sampled rows only.
- 304s stop appearing in new view logs and in stats.

## [1.2.1] - 2026-11-16

### Changed
- The public launcher and popup run `Security::PublicAccess` before they build a title or a document. A disabled embed, a trashed parent, an unpublished parent when that type requires publishing, or `public_embeds_enabled = false` is an empty 404.
- `disable_embed!` sets `floating_enabled` to false.
- The launcher (`GET` and `OPTIONS`) and the popup use the same per-IP limit and invalid-token miss budget as the public embed. Both checks run before the token lookup. A 404 from the launcher or the popup spends that miss budget.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.2.1`. No migration.
- A floating button whose embed was left `enabled: false` stops responding until you enable the embed again. `disable_embed!` now turns the button off. After you enable the embed, turn floating back on if you still want the button.
- The launcher and the popup share `per_ip_rate_limit` and `invalid_token_rate_limit` with public embed requests. An IP that spends the miss budget on embeds is also 429 on the launcher and the popup. A launcher or popup 404 spends that same budget.

## [1.2.0] - 2026-11-16

### Changed
- Embed images now load in a constant number of queries regardless of image count (PR #63).

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.2.0`. No migration.

## [1.1.0] - 2026-11-16

### Changed
- Public embed requests are limited per IP before the token is loaded. The bucket key is `public-ip:` plus a digest of the IP (`per_ip_rate_limit` 600, `per_ip_rate_limit_window` 60).
- Unknown, disabled, and denied tokens share a stricter per-IP miss budget (`invalid_token_rate_limit` 30, `invalid_token_rate_limit_window` 60). Once that budget is spent, the next request is 429 and does not look the token up.
- The existing per-token and IP limit is unchanged. Its key is still a digest, so the raw token is not stored in the limiter.
- Unknown tokens, not-found embeds (disabled, unpublished, missing), and rate-limited requests do not write view logs and do not enqueue `LogViewJob`. A sampled logger line replaces them (`invalid_token_log_sample_rate` 0.01). The line has no raw token.
- The 404 for an unknown token and the 404 for a disabled or other not-found embed use the same response.
- `rate_limit_fail_closed` still applies when a limiter read or write errors.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.1.0`. No migration.
- Set `per_ip_rate_limit`, `per_ip_rate_limit_window`, `invalid_token_rate_limit`, `invalid_token_rate_limit_window`, and `invalid_token_log_sample_rate` if the defaults are wrong for the host. Leaving them unset uses the defaults above.
- Stats and view-log rows for `invalid_token`, `not_found`, `disabled`, `unpublished`, and `rate_limited` public embed requests stop growing. Rendered embeds and 304s still log. A 403 still logs until that IP has used the miss budget, then it is a 429 with no view log.
- An IP that sprays tokens, or sends more than `per_ip_rate_limit` public embed requests in the window, receives 429. A normal single-embed view stays on the existing per-token limit.

## [1.0.0] - 2026-11-15

### Removed
- `RecordingStudioEmbeddable::Hooks`.
- `RecordingStudioEmbeddable::Services::BaseService`.
- `RecordingStudioEmbeddable.configuration.hooks`.
- The `:hooks_registered` key on `RecordingStudioEmbeddable.configuration.to_h`.

### Changed
- `RenderPayload`, `RenderEmbedDocument`, `EnsureEmbedImageVariants`, and `PublishEmbedToCdn` inherit `RecordingStudio::Services::BaseService`.
- `.call` still returns an object with `success?`, `failure?`, `value`, `error`, `errors`, `on_success`, `on_failure`, and `value!`. That object is `RecordingStudio::Services::BaseService::Result`.
- Those four services run `before_service`, `after_service`, and `around_service` on `RecordingStudio.configuration.hooks`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `1.0.0`. This gem has no migration.
- Delete references to `RecordingStudioEmbeddable::Hooks`, `RecordingStudioEmbeddable::Services::BaseService`, and `RecordingStudioEmbeddable.configuration.hooks`.
- Register service hooks on `RecordingStudio.configuration.hooks`. A `before_service` or `after_service` hook now sees these four services. An `around_service` hook now wraps them.
- Stop reading `:hooks_registered` from `RecordingStudioEmbeddable.configuration.to_h`.

## [0.17.0] - 2026-11-15

### Changed
- Require Recording Studio `>= 7.0, < 8.0`.
- Recording Studio sibling runtime dependencies are open lower bounds: Accessible `>= 0.44.0`, Artifacts `>= 0.5.0`, Attachable `>= 0.28.0`, Cache `>= 0.6`, Logs `>= 0.8.0`, and Publishable `>= 0.18.1`.
- Development and dummy Gemfiles pin Recording Studio `v7.0.0` and the core 7 addon tags the dummy actually uses. Artifacts moves to `v0.5.0` because `v0.4.7` requires `recording_studio < 7`. FlatPack moves to `v0.1.376` because Attachable `0.28.0` requires `flat_pack >= 0.1.376`. Cache stays `v0.6.3`. Icons stay `v0.2.1`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.17.0`. This gem has no migration.
- Pin `flat_pack` to `v0.1.376`. The gemspec floor is `>= 0.1.376, < 1.0`.
- Hosts need Recording Studio 7. Hosts that create roots call `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds.
- Run core's `events.root_recording_id` migration before booting app code that writes events. The dummy copies that migration, and API `0.24.0`'s `arrived_at` / `latency_bucket_ms` columns on request logs.
- Trashable `0.17` removed `kept_sql`. Use `Recording.kept`.
- Admin `2.16.0` removed `site_admin_recording_resolver`. The dummy keeps the same root lookup on `access_recording_resolver`.
- Development and the dummy pin Puma `8.1.0`.

## [0.16.2] - 2026-11-15

### Changed
- Allow recording_studio < 8.0 (core 7 phase 1).

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.16.2`. No migration.
- The gemspec requirement is `recording_studio >= 6.3.0, < 8.0` (was `~> 6.0, >= 6.3.0`). The floor stays `6.3.0`.

## [0.16.1] - 2026-11-14

### Changed
- `ensure_embed!` creates the embed recording through `Recording#record`. The embed recording gets a `created` event with the actor, and `before_record` / `after_record` hooks run. The one-embed-per-parent unique index still returns the existing embed on a race.
- `update_embed!`, `enable_embed!`, and `disable_embed!` still mutate the embed row in place (the public token stays on that row) and append `embeddable.embed.updated` on the embed recording. The event includes the actor and `embed_id`. A logging failure raises.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.16.1`. No migration.
- Pass `actor:` to `ensure_embed!` and the update helpers, or set `RecordingStudio` `config.actor`. Writes no longer skip authorisation.
- Read the embed recording's `created` event. There is no `embeddable.embed.created` event.

## [0.16.0] - 2026-11-14

### Changed
- Development and dummy Gemfiles pin FlatPack `v0.1.364`. The gemspec floor is `flat_pack >= 0.1.364, < 1.0`.
- Management screens use Flatpack Notice, Alert, Card, Heading, Text, and Embed. The embed-code switch no longer overrides the track colour. Rich embed fallback copy lives in the English locale.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.16.0`. No migration.
- Pin `flat_pack` to GitHub tag `v0.1.364` (not on RubyGems). `0.1.363` adds `FlatPack::Notice`. `0.1.364` fixes the switch track so it follows the checkbox. Hosts below that tag will fail to render Style, Settings, Floating, Stats, and Preview.

## [0.15.5] - 2026-11-14

### Changed
- Removed the redundant `to_prepare` re-include of `RecordingMethods` and `Recordable`. Core applies the capability on prepare, and the recordable mixin is included when Active Record loads.
- Added a boot/reload test that the mixin is present at boot, after reload, and on a real recording.
- Development and dummy Gemfiles pin the wave 5 GitHub release tags: FlatPack `v0.1.356`, Recording Studio `v6.7.0`, Accessible `v0.32.0`, Artifacts `v0.4.7`, Attachable `v0.23.0`, Cache `v0.6.3`, Logs `v0.7.4`, Metrics `v0.8.0`, Publishable `v0.14.0`, Trashable `v0.14.0`, API `v0.23.0`, Moveable `v4.1.1`, Icons `v0.2.1`, Admin `v2.13.0`, and Root Switchable `v0.15.0`.
- Removed the Bundler widen hook. Artifacts `v0.4.7` already allows Recording Studio 6.x.
- Dummy writes set `config.authorize_write` so an actor is required (Recording Studio 6.5+).

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.5`. No migration. Hosts do not re-include these mixins.
- Gemspec floors are unchanged. Hosts that follow these development tags should pin the same releases.
- Hosts on Recording Studio 6.5+ need `config.authorize_write` (or `config.allow_unauthorized_writes = true`).
- Hosts that install Trashable `0.14.0` should run `bin/rails generate recording_studio_trashable:migrations` and migrate so `recording_studio_recordings.purge_at` exists.

## [0.15.4] - 2026-11-13

### Changed
- Widen 0.x `recording_studio_*` and `flat_pack` gemspec ranges to `>=` the previous floor and `< 1.0`. Artifacts is `>= 0.4.0, < 1.0` (was `~> 0.4.0`, which rejected `0.5` and later). Accessible is `>= 0.24, < 1.0`, Attachable `>= 0.22, < 1.0`, Cache `>= 0.6, < 1.0`, and Publishable `>= 0.13, < 1.0`. Logs stays `>= 0.7.1, < 1.0`. FlatPack is `>= 0.1.341, < 1.0`.
- Core is `~> 6.0, >= 6.3.0`. Rails stays `~> 8.1.0`. `view_component` stays `>= 4.14, < 5`.
- Development and dummy GitHub tags stay on the current floors.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.4`. No migration.
- Hosts can resolve later 0.x siblings and FlatPack below `1.0`, and Recording Studio `6.x` at or above `6.3.0`.

## [0.15.3] - 2026-11-05

### Changed
- Lock Rails `8.1.4.1` in the gem and dummy lockfiles. `rack` `3.2.8`, `nokogiri` `1.19.7`, `loofah` `2.25.3`, and `rails-html-sanitizer` `1.7.2` stay. Dummy `net-ssh` stays `7.3.8`.
- Launcher JSON still sets `Vary: Origin`. Rails `8.1.4.1` then appends `Accept` and `X-Requested-With` for format negotiation.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.3` and `bundle update rails` so hosts land on Rails `8.1.4.1`. No migration.
- If a host asserted launcher `Vary` as exactly `Origin`, expect `Origin, Accept, X-Requested-With`. CORS still echoes an allowlisted origin and never `*`.

## [0.15.2] - 2026-11-04

### Changed
- Pin `recording_studio_accessible` `~> 0.24` (git tag `v0.24.0`).
- Development and dummy pin `recording_studio_metrics` `>= 0.7.2, < 1.0` (git tag `v0.7.2`).
- Dummy Admin pin is `v2.5.1` (was `v2.2.0`). Core stays `>= 6.3.0` (`v6.3.0`). FlatPack stays `>= 0.1.341` (`v0.1.341`). `view_component` stays `>= 4.14`, `< 5`.
- Patch security gems: `rack` `3.2.8`, `crass` `1.0.8`, `nokogiri` `1.19.7`, `rails-html-sanitizer` `1.7.2`, `bcrypt` `3.1.22`, `devise` `5.0.4`, `puma` `~> 7.2.1`. Dummy also patches `addressable` `2.9.2`, `msgpack` `1.8.7`, and `net-ssh` `7.3.8`.
- Pin `recording_studio_artifacts` `~> 0.4.5` (git tag `v0.4.5`) in the root Gemfile, matching dummy.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.2` and pin Accessible `~> 0.24` (git tag `v0.24.0`). That floor is narrower than `~> 0.23` (which already includes `0.24.0`) because it drops Accessible `0.23` for host apps. Development and dummy also pin Metrics `v0.7.2`. Dummy Admin is `v2.5.1`. No migration.
- Development and dummy pin `puma` `~> 7.2.1` for the PROXY Protocol advisories. `view_component` is unchanged.
- Layout is unchanged: gem screens still use `recording_studio_layout` with `config.layout` falling through to core's Default Layout. Public iframe and popup layouts stay chromeless.
- Pin Artifacts `v0.4.5` in the host Gemfile if you still use `v0.4.4`.

## [0.15.1] - 2026-11-03

### Changed
- Pin `flat_pack` `>= 0.1.341` (git tag `v0.1.341`).
- Style reset dispatches `font-swatch:reset` with `detail.value` set to the theme default font stack.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.1` and pin `flat_pack` `>= 0.1.341` (git tag `v0.1.341`). No migration.
- Reload kit JavaScript so Font Swatch reset is available. Do not rerun the FlatPack install generator.

## [0.15.0] - 2026-10-30

### Changed
- Pin `flat_pack` `>= 0.1.331` (git tag `v0.1.331`).
- Pin `recording_studio_publishable` `~> 0.13` (git tag `v0.13.0`).
- Disabled management section buttons pass `disabled:` and drop `href` so FlatPack renders `<button disabled>`.
- Style reset dispatches `color-swatch:reset` with `detail.value` set to the theme default hex.
- Embed code and stats country titles use `FlatPack::Heading::Component`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.15.0`, pin `flat_pack` `>= 0.1.331` (git tag `v0.1.331`), and pin `recording_studio_publishable` `~> 0.13` (git tag `v0.13.0`). No migration.
- Reload kit JavaScript so Color Swatch reset is available. Rebuild host Tailwind so heading size tokens (`text-[length:var(--text-base)]`, `text-[length:var(--text-sm)]`) exist if the host did not already use them. Do not rerun the FlatPack install generator.
- Disabled section controls are `<button disabled>`, not muted links. Font Swatch reset is unchanged.

## [0.14.0] - 2026-10-29

### Added
- Opt-in `sandbox` and `allow` on the floating launcher popup iframe. Set either key on `floating_options` or `config.floating_defaults` as a string or an array of tokens. The embed jsonb still stores `position` only.
- Unknown sandbox tokens, unknown allow features, and allow origin lists (such as `camera 'self'`) raise `ArgumentError` when `floating_defaults` is assigned and when a type registers `floating_options`. The public launcher and the host helper do not validate again. Only the popup settings are frozen. Changing `floating_defaults` or `floating_options` in place raises `FrozenError`.
- `allow` accepts bare permissions-policy feature names only. A non-lowercase name such as `Camera` is an unknown feature. An origin list names the offending token.
- With neither key set, the popup iframe stays `sandbox="allow-scripts allow-forms allow-same-origin"` and has no `allow` attribute.
- Hosting the Recording Studio Agents ChatKit page in the popup can pass `sandbox: %w[allow-scripts allow-same-origin allow-forms allow-popups]` and `allow: "clipboard-write"`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.14.0`. No migration. Leave `sandbox` and `allow` unset to keep today's popup iframe markup.
- A bad `sandbox` or `allow` raises when `floating_defaults` is assigned and when the type is registered. With eager load, that is boot. In development without eager loading, validation may happen on the first request rather than at boot.
- Assigning `nil` to `floating_defaults` or `floating_options` raises `ArgumentError` (`must be a hash`).
- Only the popup settings are frozen. Mutating `floating_defaults` or `floating_options` after validation raises `FrozenError`. The rest of the capability options stay mutable.
- `FloatingWidget::Interactive` `frame-ancestors` behavior is unchanged.

## [0.13.3] - 2026-10-29

### Changed
- Stats countries list renders with `FlatPack::Table` (`data:`, `dividers: true`, `style: :plain`). Column titles and values are unchanged: Country, Views, Unique views, Human views, Bot views.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.13.3`. No migration. Stats copy is unchanged.

## [0.13.2] - 2026-10-28

### Changed
- SimpleCov output under `coverage/` and `test/dummy/coverage/` is untracked and gitignored.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.13.2`. No migration. Default `allowed_embed_modes` is unchanged (`%i[iframe oembed]`).

## [0.13.1] - 2026-10-28

### Changed
- Require `recording_studio` `>= 6.3.0` (git tag `v6.3.0`) with no pessimistic pin.
- Pin `flat_pack` `>= 0.1.328` (git tag `v0.1.328`).
- Raise sibling floors to Accessible `~> 0.23` (`v0.23.1`), Artifacts git tag `v0.4.4` (gem `VERSION` is still `0.4.0`, so the constraint stays `~> 0.4.0`), Attachable `~> 0.22` (`v0.22.0`), Cache `~> 0.6` (`v0.6.0`), Logs `>= 0.7.1, < 1.0` (`v0.7.1`), Publishable `~> 0.12` (`v0.12.0`). Development and the dummy app pin Metrics `v0.7.0`.
- Dummy RootSwitchable moves from `v0.8.0` to `v0.11.0` so Metrics `0.7.0` can resolve. Artifacts `0.4.4` still declares `recording_studio` `~> 4.2`, so the Bundler widen hook stays for that gem and for API `v0.5.5`. Accessible `0.23.1` needs Trashable `v0.12.0` from GitHub.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.13.1` and pin the sibling git tags above. Keep `view_component` at `>= 4.14`, `< 5` and Rails `~> 8.1.0`.
- No migration. Embed mixin and public payload APIs are unchanged.

## [0.13.0] - 2026-10-26

### Changed
- Require `recording_studio` `>= 6.1.0` (git tag `v6.1.0`) and `flat_pack` `>= 0.1.315`. Development and the dummy app pin flatpack commit `1fcbafe94f8eb118f0a22182f63f5110fcc97a56` (`FlatPack::VERSION` `0.1.319`). The gemspec requires `view_component` `>= 4.14`, `< 5`.
- The dummy app ignores `style:` on `FlatPack::Card` and restores `recording_studio_page_nav` for Recording Studio API 0.5.5 admin HTML. Those views still use both, and Publishable 0.12.0 does not own that render path.
- `RecordingStudioEmbeddable.configuration.layout` defaults to `nil`. `nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. `false` renders no layout. A string is a layout name. A callable is invoked as `call(controller:)`. Invalid values raise `ArgumentError`.
- `RecordingStudioEmbeddable::ApplicationController` calls `recording_studio_layout`. Management full pages use that resolution. The management modal still uses `recording_studio_embeddable/management_modal`. Public iframe, launcher, and widget responses stay on their chromeless layouts.
- Management and dummy studio pages set `content_for :title` and `content_for :subtitle`. Back and close use `flat_pack_page_nav(round: true, style: :default, ...)`. This gem no longer ships `recording_studio/_default_layout_head`.
- Management sections (Embed, Preview, Style, the launcher when the type floats, Settings, Stats) register with `register_page_nav`. The default layout draws them in the top-right page nav button group. The management modal draws that same group. The styling title is "Style".
- Dummy cards no longer pass `style:` to `FlatPack::Card`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.13.0`, `recording_studio` to `>= 6.1.0` (tag `v6.1.0`), and `flat_pack` to `>= 0.1.315`.
- Remove `include RecordingStudio::UsesDefaultLayout` and `layout "recording_studio/default_layout"` from host controllers that render these screens. The engine base controller already calls `recording_studio_layout { RecordingStudioEmbeddable.configuration.layout }`.
- Leave `config.layout` as `nil` unless the host shell should replace the core default.
- On studio pages, replace `recording_studio_page_nav` and a second `FlatPack::PageTitle` with `content_for :title`, `content_for :subtitle`, and `flat_pack_page_nav`. Register page actions with `register_page_nav`.
- Delete a copied `recording_studio/_default_layout_head` that links `flat_pack/application`. The v6 layout already loads Flatpack stylesheets before Tailwind.
- Sibling gems that still depend on `recording_studio` `~> 4.x` need a Bundler override until those gems raise their floor. This repository loads `test/support/widen_recording_studio_requirement.rb` from the Gemfile for that reason.

## [0.12.1] - 2026-10-22

### Changed
- Lifted the `recording_studio_logs` ceiling to `< 1.0` (CI tested with Logs 0.5.0). No code change.

## [0.12.0] - 2026-10-21

### Added
- RecordingStudioLogs `>= 0.4.1, < 0.6` (dummy and development pin GitHub tag
  `v0.5.0`) for the existing embed view log. The raw table stays unpartitioned
  (`partition_interval: nil`, UUID `id`). New columns are `root_recording_id`
  (backfilled from the parent or embed recording) and `arrived_at`.
  Registration uses `retention: :indefinite`. There are no daily summaries.

### Changed
- `PruneViewsJob` is unchanged: it still uses `config.prune_views_after`
  (default 90 days) and deletes raw rows older than that window.
  RecordingStudioLogs cleanup does not prune this log. Hosts that already
  schedule `PruneViewsJob` do not need a new job name.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.12.0` and pin
  `recording_studio_logs` to GitHub tag `v0.5.0` (allowed range
  `>= 0.4.1, < 0.6`).
- Run `bin/rails generate recording_studio_embeddable:migrations` and
  `bin/rails db:migrate`. Existing `recording_studio_embeddable_view_logs`
  rows are kept. Do not schedule partition maintenance for this unpartitioned
  table.

## [0.11.2] - 2026-10-21

### Changed
- Require `flat_pack` `~> 0.1.289` (GitHub tag `v0.1.289`), up from `0.1.287`.
- Embed management tabs stay a trackless `FlatPack::Button::Pill::Component` (no `track: true`). Flatpack 0.1.289 drops the group padding on those rows, so the first pill sits flush with the heading and the rest of the screen. The row shifts left by about 8px.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.11.2` and `flat_pack` to `~> 0.1.289` (tag `v0.1.289`) in the host Gemfile. Reload Flatpack kit CSS. Rebuild host Tailwind so it emits `bg-[var(--tabs-pill-list-background-color)]`. Do not rerun `bin/rails generate flat_pack:install`. No migration.

## [0.11.1] - 2026-10-21

### Changed
- Embed management tabs (Embed, Preview, Embed style, Chat button, Settings, Stats) render with `FlatPack::Button::Pill::Component`. The open tab uses the neutral pill active surface (grey background). The other tabs use the inactive pill. The same row is on the full page and in the modal Turbo Frame, including after a failed save (`422`).
- Save, Apply, and other actions stay `FlatPack::Button::Component` with `style: :primary`.
- Require `flat_pack` `~> 0.1.287` (GitHub tag `v0.1.287`), up from `0.1.213`.
- Require `recording_studio` `~> 4.7.1` (GitHub tag `v4.7.1`), up from `4.5.0`. That release's default layout page nav uses Flatpack `with_back` / `with_close`. `4.5.0` still passes removed `PageNav` keywords such as `back_icon` and raises on Flatpack `0.1.287`.
- The Stats chart range control uses `FlatPack::Chart::Component`'s `top_right_slot`. `actions` is deprecated in this Flatpack release.
- Unpublished Embed and Settings empty states put Publish Settings in `FlatPack::EmptyState::Component`'s `item` slot. `actions` is gone.
- The Chat button snippet still copies from the field. Flatpack now wires that control as `flat-pack--clipboard#copy`.
- Dummy cards that used `FlatPack::Card` `style: :outlined` use `:default`. Flatpack `0.1.287` accepts `default`, `shaded`, `brand`, `brand_subtle`, and `gradient`.

### Upgrade notes
- Bump `recording_studio_embeddable` to `0.11.1`, `flat_pack` to `~> 0.1.287` (tag `v0.1.287`), and `recording_studio` to `~> 4.7.1` (tag `v4.7.1`) in the host Gemfile. Reload Flatpack kit CSS. No migration.
- `recording_studio_embeddable_management_tab_style` is removed. It returned `:primary` or `:secondary` for those tabs. The open tab is now `recording_studio_embeddable_management_tab_active?`. Hosts that styled the old primary tab need the pill markup instead.

## [0.11.0] - 2026-10-21

### Added
- `GET /management/recordings/:recording_id/embed` (`management_recording_embed`) finds or creates the embed for one recording and redirects to its management screen. The redirect keeps `tab`, `variant=modal`, `modal=1`, and the Turbo Frame `recording_studio_embeddable_management`.
- `recording_studio_embeddable_management_path` and `recording_studio_embeddable_management_url` build that URL through the mounted engine. Hosts use this one link instead of a hard-coded `script_name` and a controller that calls `ensure_embed!`.
- The management modal opens that route, so the button works before an embed exists. The button sets `data-turbo-prefetch="false"`.

### Changed
- Management actions authorize `:edit` on the parent recording. `management_authorizer` is called with `controller:` and `recording:`. The default reads `current_user` and calls `RecordingStudioAccessible.authorized?(actor:, recording:, role: :edit)`. A false return or a raised error is a 404, including on existing embed screens. A person who can edit one recording cannot manage another recording's embed.
- Prefetch requests (`Sec-Purpose`, `X-Sec-Purpose`, or `Purpose` containing `prefetch`) respond with `204` and do not create an embed.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.11.0`. No migration.
- Update `config.management_authorizer` so it accepts `recording:` and returns true only when that actor may edit the recording. A signed-in `RS_accessible` user no longer manages every embed. `:admin` still satisfies `:edit`. `:view` does not.
- Point host links at `recording_studio_embeddable_management_path(recording)` with `data-turbo-prefetch="false"`. Remove host controllers whose only job was `ensure_embed!` plus a redirect.
- `recording_studio_embeddable_management_modal` no longer needs `ensure_embed!` first.

## [0.10.0] - 2026-10-16

### Changed
- The engine no longer adds its `lib/` directory to Rails `autoload_paths` or
  `eager_load_paths`. Zeitwerk therefore does not try to eager-load gem `lib/`
  (including generators and already-required files). Host apps no longer need
  to strip `RecordingStudioEmbeddable::Engine.root.join("lib")` from those
  paths. Library code under `lib/` still loads through the gem entrypoint
  requires; helpers and models under `app/` stay on the engine's normal
  autoload paths.
- Because `lib/` is no longer on the autoload paths, edits under gem `lib/` are
  not reloadable in development — restart the process after changing those
  files. Engine `app/` code remains reloadable as before.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.10.0` first, then remove the
  featured_in-style initializer workaround that strips this engine's `lib/`
  from `config.eager_load_paths` / `config.autoload_paths`. Removing that
  strip on `<= 0.9.0` breaks eager load. No migration.

## [0.9.0] - 2026-10-16

### Changed
- Public embed rate limiting now uses shared
  `RecordingStudioCache::RateLimiter` (`recording_studio_cache` `~> 0.5`,
  git tag `v0.5.0`). Host config keys stay the same (`rate_limiter`, `redis`,
  `rate_limit`, `rate_limit_window`, `rate_limit_fail_closed`,
  `rate_limiting_enabled`). `RateLimiters::{Null,RailsCache,Redis}` remain as
  thin adapters (same `allow?(key:, limit:, window:)` surface). Fixed-window
  keys stay `recording_studio_embeddable:rate:<key>:<bucket>`; HTTP `429` still
  sets `Retry-After` to `rate_limit_window`; backend errors still follow
  `rate_limit_fail_closed` via `rescue_errors: [StandardError]`.
  `:rails_cache` still uses `Rails.cache` (main had no gem `cache_store`
  setting — not `RecordingStudioCache.store`).
- Adapters keep main's edge-case outcomes that the shared limiter does not:
  `limit.to_i <= 0` (including `nil` / `""`) still **blocks** (main compared
  `count.to_i <= limit.to_i`; shared treats `limit <= 0` as disabled/allow);
  non-positive / blank windows still follow `rate_limit_fail_closed` (main
  raised `ZeroDivisionError` on `window.to_i` in the key, then rescued).
  String windows/limits such as `"60"` / `"5"` still work via `.to_i`.
  Blank keys raise `ArgumentError` from the shared limiter; adapters map that
  through `rate_limit_fail_closed` (outer rescue). Redis clients that only
  implement `incr` / `expire` (no `eval`) still raise `ArgumentError`.
- Key TTL: main already applied `expires_in` (rails_cache) and `EXPIRE`
  (redis). Shared still TTLs keys — this is not a new TTL where none existed.
  Redis TTL is no longer refreshed on every hit (Lua sets `EXPIRE` when
  `count == 1` or `TTL == -1`); fixed-window bucket keys still expire with the
  window.
- Version bump to `0.9.0`.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.9.0` and add
  `recording_studio_cache` `~> 0.5` (pin git tag `v0.5.0` until published).
  No migration.
- Redis rate-limiter clients must respond to `eval` (Lua). Clients that only
  implement `incr` / `expire` now raise `ArgumentError` from the shared
  limiter. Pass a full Redis client via `config.redis` (or as
  `config.rate_limiter` when that object responds to `incr`, as before).
  This is the deliberate parity break vs main's `incr`/`expire` path.

## [0.8.0] - 2026-10-15

### Added
- Optional modal for embed management. `recording_studio_embeddable_management_modal(recording:, tab: :styling)` opens Embed, Preview, Embed style, Settings, the floating screen, or Stats in a Flatpack modal.
- The modal uses Flatpack `scroll: :page` and `body_height_mode: :auto`, so the dialog follows the content. Close it with the Flatpack X, Escape, or the backdrop.
- Management responses for Turbo Frame `recording_studio_embeddable_management`, `?variant=modal`, or `?modal=1` render inside that frame, without the page back and close bar. Tab links and forms stay in the frame. A successful save redirects inside the frame. A 422 re-renders the frame with the errors.
- Embed style is two columns. Controls and Save are on the left. The live preview is on the right. Save sits under the controls. Colour swatches wrap onto the next line (`flex flex-wrap`) instead of scrolling sideways.
- Every management screen has a tab: Embed, Preview, Embed style, Chat button (when the type floats), Settings, and Stats. The open screen's tab is a primary button. The others stay secondary. That row is on the full page and in the modal. Switching tabs renders that screen again, so the primary tab moves with the screen.
- Preview is the management screen: the embed document sits in a frame under those tabs. The document itself is the same path with `?document=1`. Embed style's live preview uses that document URL. The document still forces a full load (`turbo-visit-control`) and allows same-origin framing.
- The dummy app shows the modal for a Page and for the floating Widget at `/embed-modals`.

### Changed
- The floating snippet tells people to add it on every page, just before the closing `</head>` tag.
- The Embed screen tells people to put the iframe markup in the page HTML where the recording should appear.
- Neither help text mentions Squarespace, Wix, or WordPress.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.8.0`. No migration and no compatibility shim.
- Full-page Embed style, Settings, Stats, and Preview show the same tab row as the modal. Opening Preview shows that screen. The bare embed document is `?document=1` on the preview path.
- The styling tab uses `management.styling.title` ("Embed style").
- Call `ensure_embed!` before the helper. `tab` accepts `:edit`, `:preview`, `:styling`, `:settings`, `:floating`, and `:stats`.

## [0.7.0] - 2026-10-13

### Added
- Opt-in floating launcher for embeddable types via
  `RecordingStudio::Capabilities::Embeddable.to(floating: true, floating_popup: { controller:, action: })`.
  Types that do not opt in (Page, Article) never float.
- `floating_enabled` and `floating` jsonb on embeds. Launcher settings are
  validated (position, edge spacing, popup size, allowlisted or Attachable icon).
  Launcher colours come from the existing embed theme.
- `GET /recording_studio_embeddable/embeds/:token/launcher` returns JSON config.
  Public id is `embed.token`. CORS echoes an allowlisted `Origin`, never `*`,
  and fails closed when `Origin` is missing. `popup_url` is built per request
  and is not stored.
- Stable `GET /recording_studio_embeddable/widget.js` launcher script, plus
  `recording_studio_floating_widget` and `recording_studio_floating_widget_snippet`.
  The local helper renders the same JSON as the endpoint. The snippet does not.
- `RecordingStudioEmbeddable::FloatingWidget::Interactive` for host popup
  controllers: frame-ancestors from the domain allowlist, private no-store,
  rate limit, and a path-scoped `SameSite=None; Secure; Partitioned` CSRF cookie
  that does not use the host session. `widget_bridge.js` posts close and resize
  to an explicit parent origin. Popups are not published to Artifacts.
- Launcher management screen for types that opt in: enable, Position radios
  (Bottom left or Bottom right, default Bottom right when unset), the install
  snippet with its copy control, and a live preview. The Embed screen keeps
  only the inline embed code. Style still owns accent colours.
- Edge spacing, panel size, and the icon are host configuration:
  `floating_options` on `Embeddable.to`, falling back to
  `config.floating_defaults`. They are not stored on the embed and not shown
  on the launcher form. Launcher JSON still emits the host values.
- The management name for the launcher is host configuration too: `label` on
  `floating_options`, then `config.floating_defaults`, then "Floating button".
  Tab, heading, form copy, snippet section, and the save flash
  interpolate `%{label}`. Routes and form ids stay `launcher`.
- The launcher management preview uses the same iframe frame as Style and
  loads the production `widget.js`. The popup starts open, at the host size,
  and stays inside the frame. Position radios move it. The button toggles it.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.7.0` and run migrations. New columns:
  `recording_studio_embeddable_embeds.floating_enabled` (boolean, default false)
  and `floating` (jsonb, default `{}`).
- No compatibility shim. Existing inline embeds stay inline until a type opts in
  and a person enables the launcher.
- Host popup routes must accept `:token` and match `floating_popup`.
- Optional `config.floating_icon_hosts` allowlists icon URL hosts. Attachable
  direct URLs on the parent recording are allowed without that list.
- Set spacing, panel size, and `icon_url` with `floating_options:` or
  `config.floating_defaults`. The strip migration deletes those keys from
  existing `floating` jsonb. The launcher form no longer edits them.
- Optional `label` on `floating_options` or `config.floating_defaults` names
  the launcher on the management screen. The default word is "Floating button".
- `RenderPayload`, `HtmlSanitizer`, and CDN publish ignore floating settings.

## [0.6.0] - 2026-10-13

### Added
- Dummy committed encrypted `config/credentials/test.yml.enc` (same shared RS
  key and shape as `development.yml.enc`). Gitignored `test.key` / `*.key` /
  `master.key` stay local. CI boots without a key (`require_master_key = false`)
  and keeps MemoryStorage + dummy hosts via `DummyDevCredentials`.
- English Rails I18n under `recording_studio.embeddable` in `config/locales/en.yml`.
  Every `t(...)` / `I18n.t(...)` passes English `default:` so a host locale
  without a fallback never shows "translation missing".
- Host English override coverage: test-only fixture
  `test/dummy/test/locales/embeddable_host_override.en.yml` plus a real-page
  assert; always-loaded boot-order guard
  `test/dummy/config/locales/recording_studio_embeddable_host.en.yml` for the
  rarely shown `flashes.styling_disabled` key.
- Locale regression: every `lib/**/*.rb` file must not mention `i18n.load_path` /
  `I18n.load_path`. Engine exposes `config/locales/en.yml` without an explicit
  load-path initializer.
- Validation i18n coverage for the string-typed invalid-domain error: English
  `errors.details` stays byte-identical to main; non-English locales and host
  overrides carry the translated string as the error type.

### Changed
- Management views, flashes, stats filter labels, public not-found empty state,
  and domain validation copy resolve through `t(..., default: <main English>)`
  (English output unchanged).
- Version bump to `0.6.0`.

### Upgrade notes
- Bump to `recording_studio_embeddable` `0.6.0`. No migration.
- English hosts need no change. Override by defining the same nested keys under
  `recording_studio.embeddable` in host `config/locales`.
- No dependency on `recording_studio_internationalization`.
- Recordable `label` / `plural_label`, OpenAPI strings, generator CLI text,
  developer `ArgumentError`s / service failures, CDN unavailable HTML
  (`UNAVAILABLE_HTML`), CDN/published embed document chrome (layout `<title>`,
  rich-body fallbacks and Gallery heading — English literals as on main), and
  public helpers that return data (including `embed_code` iframe title default)
  stay English literals so published HTML is locale- and host-override-stable.
- For the string-typed `Invalid embedder domain: …` validation, `errors.details`
  carries the translated string in non-English locales (English unchanged).

## [0.5.1] - 2026-10-09

### Fixed
- Dummy host wires `recording_studio_root_switchable` + `AdminRoot` so
  RecordingStudioApi admin HTML (`/recording_studio_api/admin_api` and
  settings / rate_limiting / requests / errors / logs) resolves
  `current_root_recording` instead of raising `NameError`.

### Upgrade notes
- Dummy / hosts that mount RecordingStudioApi admin browser pages need
  `recording_studio_root_switchable`, an `AdminRoot` recordable, Accessible
  grants on that root, and RootSwitchable defaulting to AdminRoot (see
  `test/dummy` and the API gem dummy). No engine API change.

## [0.5.0] - 2026-10-08

### Added
- Rich Flatpack embed body (shared `_rich_body`) with title, description, cover
  image, and gallery. Images use Attachable **direct** URLs (`url_mode: :direct`)
  with `srcset`/`sizes` across preprocessed variants, `loading="lazy"` (eager for
  the cover), and explicit `width`/`height`.
- `DirectImageUrls` + `DirectImageHelper` — build image tags from Attachable's
  public API only (`original_url` / `url_for_variant` with `mode: :direct`,
  `variant_processed?`). Unprocessed variants are omitted from `srcset` instead
  of falling back to Rails preview paths.
- `EnsureEmbedImageVariants` — before Artifacts publish, runs Attachable's
  `PreprocessVariantsJob` synchronously for every image on the recording and
  verifies `variant_processed?` for each configured preprocessed name.
- `PublishedHtmlGuard` — refuses to publish HTML that still contains
  `/rails/active_storage` or Attachable Rails preview/file paths. If variants
  are not ready after sync processing, publish **defers** and re-enqueues
  `PublishEmbedToCdnJob` (`config.cdn_variant_retry_wait`, default 15s).
- Dummy Attachable pin `v0.9.0` with `direct_url_host = "cdn.example.test"`,
  seed cover + gallery fixtures on **every** embeddable example (Page + Article),
  and a dummy-only `DummyCdnController` / `DummyCdnHost` middleware so direct
  URLs resolve locally for screenshots.
- Dummy local R2 wiring without committing plaintext secrets: development reads
  Active Storage `:r2`, `recording_studio_artifacts.cdn`, and
  `recording_studio_attachable.direct_url_host` from committed encrypted
  `config/credentials/development.yml.enc` (gitignored `development.key`);
  CI / clones without the key keep dummy fallbacks.

### Changed
- Version bump to `0.5.0`.
- Public embed 404 EmptyState title is **Oops** with heroicon `exclamation-circle`
  (still HTTP 404, still Flatpack EmptyState).
- Runtime dependency on `recording_studio_attachable` `~> 0.9`.
- Pin `flat_pack` to `~> 0.1.207` (Attachable 0.9 requires `>= 0.1.205`).
- CI installs **libvips** so dummy direct-image / CDN publish tests can run
  Attachable `PreprocessVariantsJob` (Active Storage `:vips`).
- Embed figure captions use Flatpack Carousel-style layout: `overflow-hidden` +
  radius on the media wrapper only, `figcaption` with `px-4 py-3` so caption
  text is not clipped on the left edge.

### Upgrade notes
- Bump the gem to `0.5.0` and add/upgrade `recording_studio_attachable` to
  `~> 0.9` (GitHub tag `v0.9.0`).
- For direct image URLs on embeds, set Attachable:
  `config.url_mode = :direct` and `config.direct_url_host = "images.example.com"`.
  Calling `:direct` without a host raises `RecordingStudioAttachable::ConfigurationError`.
- Ensure Active Storage `track_variants` stays enabled. Default preprocessing is
  `small`/`med`/`large` plus host-added `image_variants` names.
- No data migration. Existing embeds republish on the next CDN job; HTML then
  uses direct host URLs only when images are present and variants are processed.

## [0.4.0] - 2026-10-08

### Added
- `config.artifacts_enabled` (default `false`) — explicit host-wide Artifacts/CDN
  usage switch. The Artifacts gem stays a hard dependency; the switch only
  controls whether Embeddable enqueues publish/purge jobs and returns CDN URLs.
  When off, partner URLs use the Rails mount even if an embed row still says
  `embed_url_strategy: "cdn"`. Turning OFF does not delete R2 objects.
- Public embed `404` renders a Flatpack `EmptyState` (with icon) in the embed
  layout instead of a bare `head :not_found`. Same generic copy for missing /
  disabled / unpublished tokens — no leaked detail. Artifacts “unavailable”
  CDN document is unchanged.
- DomainPolicy treats same-origin Referer/Origin as allowed so opening the
  dedicated public path from the host app no longer returns an empty `403`.
- Management Preview forces a full document load (`turbo-visit-control` +
  `data-turbo="false"`) and allows same-origin framing so the preview is not
  blank under Turbo Drive / styling iframes.

### Changed
- Version bump to `0.4.0`.
- Dummy seeds bootstrap Accessible owner access with
  `bootstrap_owner_access!` (then `grant_access` for the viewer). Plain
  `grant_access` for the first admin fails closed, which left publishable
  edit/preview as empty `403` / `404`.
- Dummy mounts a Flatpack Artifacts home at `/recording_studio_artifacts`
  so the engine root is not a blank `head :ok`. Optional
  `RECORDING_STUDIO_ARTIFACTS_ENABLED=true` flips the dummy switch for
  local/screenshot runs without changing the default.

### Upgrade notes
- Bump the gem to `0.4.0`.
- Artifacts/CDN usage is off by default. Hosts that already publish via
  Artifacts must set `config.artifacts_enabled = true` (and keep
  `embed_url_strategy = :cdn` where needed).
- No data migration. Existing `metadata.artifact` rows stay; with Artifacts off,
  `embed_code` / public URLs fall back to `/recording_studio_embeddable/embeds/:token`.
- Hosts that seed Accessible the way the old dummy did (`grant_access` for the
  first admin with no manager) should switch the first grant to
  `bootstrap_owner_access!`.

## [0.3.0] - 2026-10-07

### Added
- CDN publish via `recording_studio_artifacts` (`~> 0.4.0`): `PublishEmbedToCdn` /
  `PublishEmbedToCdnJob` pre-render iframe HTML and call
  `RecordingStudioArtifacts.publish` (first time) or `.update` (re-publish).
  Partner URLs are Artifacts public URLs
  (`https://{sub}.{domain}/recording_studio_artifacts/{uuid}`).
- `embed_url_strategy: "cdn"` flips `public_path` / `embed_public_url` /
  `embed_code` to the stored Artifacts URL only — never the App Platform mount
  `/recording_studio_embeddable/embeds/:token`.
- `recording.enqueue_embed_cdn_publish!` for parent recording / theme / publishable changes.
- Domain allowlist baked at publish (`DomainPolicy#frame_ancestors` → HTML CSP marker).
- `docs/CDN.md` for Artifacts consumer wiring (no Spaces).
- Dummy installs Artifacts (create + revision/purge migrations + MemoryStorage
  initializer) so CDN publish is exercisable without real R2 credentials.
- Shared dummy credentials (`test/dummy/config/credentials.yml.enc`) include
  `recording_studio_artifacts.cdn` placeholder keys (`dev_placeholder`, fake
  `public_base_url`). Hosts still own real `ARTIFACT_CDN_*` / R2 secrets.
- Dummy mounts Recording Studio API at `/recording_studio_api` and allowlists GET `:embed` on Page. An AccessGrant client can fetch BrowserPayload schema v1 (`schema_version`, `html`, `configuration`, `sdk`) without a host-owned handler.

### Changed
- Pin `flat_pack` to `~> 0.1.198` (GitHub tag `v0.1.198`).
- Pin `recording_studio` to GitHub tag `v4.2.2` (still `~> 4.2` in the gemspec).
- Pin `recording_studio_accessible` to GitHub tag `v0.11.1` (gemspec stays `~> 0.9`, which already allows 0.11.x).
- Pin `recording_studio_publishable` to `~> 0.4` (GitHub tag `v0.4.2`).
- Pin `recording_studio_artifacts` to `~> 0.4.0` (GitHub tag `v0.4.0`).
- Dummy pins Attachable `v0.7.1` and Admin `v2.0.4`. API stays at `v0.5.5`.
- Dummy Accessible schema now includes access invitations and stores access roles as strings (`view`, `edit`, `admin`).
- Dummy API initializer exposes `RecordingStudio::Access.roles` from Accessible's ranked names so API `v0.5.5` can still authorize member actions.

### Removed
- DigitalOcean Spaces / `EMBED_CDN_*` publish path (closed PR #10). Artifacts → R2
  is the only CDN publish path.

### Upgrade notes
- Bump the gem to `0.3.0`. Add `recording_studio_artifacts` `~> 0.4.0`
  (GitHub tag `v0.4.0`), run Artifacts install + migrations (including
  `revision` / `purge_error` / `purged_at`), and set `ARTIFACT_CDN_*`
  (or credentials). `aws-sdk-s3` is a runtime dependency of Artifacts `0.4.0+`.
- Drain or ignore in-flight Artifacts `PublishArtifactJob` jobs that used a
  single `artifact_id` argument; `0.4.0` jobs take `(artifact_id, revision)`.
  Embeddable does not enqueue that job.
- Purge failures no longer fail an Artifacts publish (`purge_error` is recorded
  instead). Embeddable still treats publish/update success as the CDN publish
  success signal.
- Embeddable does not destroy embeds and does not call
  `RecordingStudioArtifacts.unpublish`. Disable overwrites the same artifact with
  an unavailable document so the partner URL stays stable. Hosts that need to
  remove the R2 object can call `unpublish(id:)` and clear `metadata.artifact`.
- To serve partners from CDN: set `config.embed_url_strategy = :cdn` (or per-embed),
  configure Artifacts public base / R2, and call `enqueue_embed_cdn_publish!` after
  parent content, theme, or publishable changes.
- Embed metadata stores `artifact.id` + `artifact.public_url`. Do not point hosts at
  Spaces object keys or `EMBED_CDN_SPACES_*`.
- `EmbedsController` remains as an optional origin fallback during migration.
  Partner snippets must use the Artifacts URL once strategy is `cdn`.
- CDN hits do not run `CaptureView` or Rails rate limiting — use Cloudflare analytics /
  rate limits. Browser-payload / API embeds are unchanged. Pretty-URL CF Worker is deferred.
- Hosts that use Publishable with this gem need Publishable `~> 0.4` (for example tag `v0.4.2`).
- Accessible `0.11` stores roles as strings and adds access invitations. Hosts moving from Accessible `0.9.x` must run Accessible's 0.8–0.11 migrations and `db:migrate`.
- Recording Studio API stays on `v0.5.5` here. That tag still expects `Access.roles`. Dummy shims it; hosts on API 0.5.x with Accessible 0.11 should do the same until API is compatible with Accessible 0.11.

## [0.2.1] - 2026-09-15

### Changed
- Pin `recording_studio_accessible` to `~> 0.9` (GitHub tag `v0.9.1`).
- Soft-registered `:embed` uses Accessible role `:view` for `required_role` and `authorize!`.

### Upgrade notes
- Bump the gem to `0.2.1`. Require Accessible `~> 0.9` (for example tag `v0.9.1`).
- Accessible `0.8+` adds `depends_on_recording_id`. Hosts moving from Accessible `0.7.x` must run Accessible's migration generator and `db:migrate`. Embeddable itself adds no migration.
- `:embed` no longer declares or authorizes `:read`. Accessible roles are `view`, `edit`, and `admin` only. A `:read` required_role fails Recording Studio API boot.
- Soft registration stays Moveable-style. There is still no hard gemspec dependency on `recording_studio_api`.
- Iframe public path, domain policy, cache, rate limit, management UI, `RenderPayload`, and `HtmlSanitizer` are unchanged.

## [0.2.0] - 2026-09-14

### Added
- Browser-payload mode for the WordPress Plugin Demo SDK: `RenderPayload` returns a `BrowserPayload` matching schema version 1 (`schema_version`, `html`, `configuration`, `sdk`).
- `HtmlSanitizer` (Loofah scrubber) strips `script` / `iframe` / `object` / `embed` / `link` / `meta`, `on*` attributes, and `javascript:` URLs at the Ruby boundary.
- Soft `:embed` capability-action registration via `RecordingStudioEmbeddable::Api` when `recording_studio_api` is present (Moveable-style; no gemspec dependency).
- `Api.descriptor` hash for discoverability; `Api::EmbedRecording` returns `payload.to_h` and does not call `CaptureView`.

### Changed
- README documents iframe mode and browser-payload mode, including the view-logging policy.
- Pin `flat_pack` to `~> 0.1.143` (GitHub tag `v0.1.143`).
- Replace Style width chips (Full / Readable / Compact) with a round FlatPack Button in the OverflowRow. Order is FontSwatch, width Button (tooltip-only “Width”), ColorSwatches. The popover has a Width heading and FlatPack Tabs (`Auto` / `Custom`). Auto has no field (`100%` fill). Custom has one TextInput with help_text `% or px`. Height stays `auto`.
- Replace `Styling::WidthPresets` with `Styling::WidthMode` (`auto` vs `custom`). Legacy Readable/Compact values load as Custom.

### Upgrade notes
- Bump the gem to `0.2.0`. No host migration is required.
- Iframe public path, domain policy, cache, rate limit, management UI, and `CaptureView` behavior are unchanged.
- Call `RecordingStudioEmbeddable::RenderPayload.call(recording:, embed:)` for fragment payloads. Do not route SDK/API embeds through `EmbedsController` if you need to avoid public view counts — browser-payload / API embeds intentionally do **not** log public iframe views.
- If the host loads `recording_studio_api`, the engine registers a member `:embed` GET action with `required_role: :view` automatically. Hosts that already register `:embed` keep their existing action.
- Payload `sdk.minimum_version` is `"0.3.0"` (WordPress Plugin Demo SDK). `configuration` exposes allowlisted `theme` tokens and `sizing` keys only (`width`, `mode`, `max_width`, `min_height`, `height`).

## [0.1.3] - 2026-09-02

Cloud Agent Builds for this gem now match Billing 0.9.13. Boot files are
tracked. A warm snapshot skips provision and still fetches skills.

### Added
- `.cursor/fetch-skills.sh`, `.cursor/install.sh`, `.cursor/start.sh`, and
  `.cursor/environment.json` for Cloud Agent boot. Install skips apt,
  ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are
  already usable. A skippable provision failure does not fail the Build.
  Fetch-skills always runs last. Start only brings PostgreSQL up.

### Upgrade notes
- No host or schema changes. Rebuild the Cloud Agent environment with Draft
  off so Build loads the pack. Product embed behavior is unchanged.

## [0.1.2] - 2026-08-29

### Changed
- Pin `flat_pack` to `~> 0.1.141` (GitHub tag `v0.1.141`) in the gemspec, root Gemfile, and dummy Gemfile/locks.
- Replace the long Styling colour form with FlatPack `ColorSwatch` circles plus one FlatPack `FontSwatch` inside one FlatPack `OverflowRow` (`gap: :md`). Tooltip names only; no under-labels. Padding/radius and other non-font fields are no longer rendered on Styling.
- OverflowRow owns the one-row strip: hidden scrollbar, trailing fade only while more content remains to the right, fade clears at the end. No Embeddable overflow/fade CSS.
- Font posts a curated CSS `font-family` stack through FontSwatch’s hidden input (`embed[appearance][font_family]`). Legacy stack keys (`sans` / `serif` / `mono`) still resolve.
- Show a live embed preview (management preview iframe) below the swatch row on Style. Drop the separate Preview button from that screen.
- Title the Style screen “Style” (PageTitle and page nav). Subtitle remains the recordable name.
- OverflowRow order is FontSwatch first, then ColorSwatch circles.
- Move embed width onto Style under the live preview: FlatPack ChipGroup (`wrap: false`) with Full (`100%`), Readable (`40rem`), Compact (`24rem`), and Custom (reveals a Width TextInput). Height always saves as `auto`. Live preview width follows the selected chip before Save.
- Remove Width/Height fields from Settings; Settings keeps allowed/blocked domains and Save only.
- Default embed sizing height is `auto` (replacing `320px`).
- Reset restores ColorSwatch native colour inputs and the FontSwatch hidden input to resolved/default values, resets width to Full, and repaints the live preview.
- Show the recordable name as the default-size FlatPack PageTitle subtitle on Settings, Style, and Stats (no `large_subtitle`). Dummy Article/Document seed titles are human names (“Spring release”, “Workspace notes”), not capability notes.

### Fixed
- Calling `recording_studio_embeddable` now enables the `:embeddable` RecordingStudio capability on the recordable, so `RecordingStudioEmbeddable::Embed` can be recorded under embeddable parents such as Page.
- Management screens use core `recording_studio/default_layout` via `RecordingStudio::UsesDefaultLayout`. The customer-facing iframe keeps the chrome-free embed layout.
- Copy FlatPack `rounded` onto `<html>` and load `flat_pack/application` through `recording_studio/_default_layout_head` so OverflowRow fade/scrollbar chrome and charcoal primaries work under default_layout.
- Dummy Tailwind `@source` now resolves FlatPack and Recording Studio from `Gem.loaded_specs` / `Bundler.bundle_path` before each CSS build, so Switch and icon size utilities compile under vendor, CI, and local `BUNDLE_PATH`.
- Replace dummy table action stacks with FlatPack `Button::Dropdown` (icon `ellipsis-vertical`, `show_chevron: false`).
- Keep the embed enablement control as a FlatPack `Switch` labeled Embeddable.
- Remove placeholder dummy copy (`This text uses the main text color.`).
- Cap embed-code, settings, and styling forms with FlatPack `Grid` `cols: 2` (width cap only; fields stay one per row).
- Show the embed snippet in a wrapping FlatPack `TextArea` with short help “Paste this into your page.”
- Keep Embed title, recordable subtitle, and Preview/Styling/Settings/Stats nav on the embed-code screen.
- Title Settings as “Embed settings” with the recordable name as subtitle (domains only).
- Put Style Save and Reset in one row of separate FlatPack Buttons (Save primary).

### Upgrade notes
- Require FlatPack `~> 0.1.143` (tag `v0.1.143`) for `FlatPack::ColorSwatch::Component`, `FlatPack::FontSwatch::Component`, `FlatPack::OverflowRow::Component`, `FlatPack::Button::Component`, and `FlatPack::Popover::Component` on the Style screen.
- Hosts using `recording_studio/default_layout` for management screens must load `flat_pack/application` (core layout only ships variables + rich_text). This gem’s `recording_studio/_default_layout_head` does that when the host does not override the partial.
- No host migration is required for existing embed appearance data. Colour values still post from ColorSwatch native inputs. Font may now save as a CSS stack string from FontSwatch; stack keys continue to work when resolving themes.
- Existing embed `sizing.width` of `100%` maps to Auto; other leftover widths (including legacy Readable/Compact values) map to Custom on Style. Style save always writes `sizing.height` as `auto`.

## [0.1.1] - 2026-04-28

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.2` to `0.1.33` and pinned it by tag in `test/dummy/Gemfile`

## [0.1.0] - 2025-12-04

### Added
- Initial release
- Rails mountable engine structure
- PostgreSQL with UUID primary keys support
- TailwindCSS v4 integration
- GitHub Codespaces devcontainer configuration
- Docker Compose setup with PostgreSQL and Redis
- Install generator for host applications
- Comprehensive README and documentation
- Basic test suite with Minitest

[Unreleased]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.18.0...HEAD
[1.18.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.17.1...v1.18.0
[1.17.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.17.0...v1.17.1
[1.17.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.16.0...v1.17.0
[1.9.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.9.1...v1.9.2
[1.9.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.9.0...v1.9.1
[1.9.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.8.2...v1.9.0
[1.8.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.8.1...v1.8.2
[1.8.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.8.0...v1.8.1
[1.8.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.7.0...v1.8.0
[1.7.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.6.1...v1.7.0
[1.6.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.6.0...v1.6.1
[1.6.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.5.0...v1.6.0
[1.5.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v1.4.0...v1.5.0
[1.0.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.17.0...v1.0.0
[0.17.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.16.2...v0.17.0
[0.16.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.16.1...v0.16.2
[0.16.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.16.0...v0.16.1
[0.16.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.5...v0.16.0
[0.15.5]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.4...v0.15.5
[0.15.4]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.3...v0.15.4
[0.15.3]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.2...v0.15.3
[0.15.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.1...v0.15.2
[0.15.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.15.0...v0.15.1
[0.15.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.13.3...v0.14.0
[0.13.3]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.13.2...v0.13.3
[0.13.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.13.1...v0.13.2
[0.13.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.13.0...v0.13.1
[0.13.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.12.1...v0.13.0
[0.12.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.11.2...v0.12.0
[0.9.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.6.0
[0.3.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.3.0
[0.2.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.2.1
[0.2.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.2.0
[0.1.3]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.1.3
[0.1.2]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.1.2
[0.1.1]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.1.1
[0.1.0]: https://github.com/bowerbird-app/RecordingStudio_Embeddable/releases/tag/v0.1.0
