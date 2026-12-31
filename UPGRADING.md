# Upgrading Recording Studio Embeddable

## 1.18.0

Bump `recording_studio_embeddable` to `1.18.0`. No migration.

This release moves development and dummy git pins to the current Recording Studio, FlatPack, and addon tags. Gemspec runtime floors stay the same. Dummy Admin also pins Orderable `v0.13.0`.

## 1.17.1

Bump `recording_studio_embeddable` to `1.17.1`. No migration.

A stored host such as `example.com` now allows `www.example.com` on the server-side check and in `frame-ancestors`. A stored `www.example.com` also allows `example.com`. Blocking uses the same pair. Other subdomains stay excluded. Wildcard entries such as `*.example.com` keep the previous match and CSP sources. Domain lists stay as entered.

Dedicated iframe, launcher, and popup responses use the pair on the next request. Already-published CDN embed documents keep the baked `frame-ancestors` until the next publish. This release does not republish them.

Saving Settings no longer writes `enabled`. That form posts `form_context=settings` and the domain lists, and it does not submit the Embeddable switch. The Embed tab still owns that switch. A missing `embed[enabled]` on the Embed form still means off. Style and Launcher save through their own actions and were already leaving `enabled` alone. If a Settings save on 1.17.0 turned an embed off, turn Embeddable back on.

## 1.17.0

Bump `recording_studio_embeddable` to `1.17.0`. No migration.

Require Recording Studio `>= 7.12` (git tag `v7.12.0`). That release added `recording_studio_deny`. `check_gate` was already in 7.8.0.

Stats at `/management/embeds/:id/stats` consults `embeddable.stats` with the management actor and the embed's parent recording. The gem does not register a check. With none registered, Stats stays open. `config.tab_gate` still locks Stats and Style. When `tab_gate` locks Stats, the existing empty state still renders. A denied `embeddable.stats` gate uses `recording_studio_deny` and shows the lock on the Stats nav pill. Style is not gated by `embeddable.stats`.

Register a check to refuse Stats. A same-origin `redirect_to` is followed on a full-page visit. A Turbo Frame request, including `?modal=1` with the management screen frame, renders the core denial panel in that frame. A denial with no same-origin location responds forbidden.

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

`RecordingStudioEmbeddable.stats_allowed?(recording:, actor:)` is only that gate. Management still requires `authorize_management!`.

## 1.16.0

Bump `recording_studio_embeddable` to `1.16.0`. No migration.

Stats at `/management/embeds/:id/stats` stays on that URL, in Embeddable's management layout, with section nav and the locked-tab gate. When the host loads `recording_studio_admin` 2.31.0, the stats body is an Admin inline screen (`EmbedStatsScreen`). The host still authenticates through `authorize_management!`. Admin authorizes Accessible on the parent recording (`blast_radius :recording`), not the staff admin root. Filter, chart, and table Turbo frames request the same path. The management modal frame is not used for those regions.

Pin `recording_studio_admin` `~> 2.31` (tag `v2.31.0`) and `flat_pack` `>= 0.5.10` to get that body. This gem does not add Admin as a runtime dependency. Without `RecordingStudioAdmin::InlineScreen`, the existing Flatpack chart and Countries table still render. The fallback chart still uses Last 7 / 30 / 90 days. The inline screen uses Admin's date-range filter plus viewer and granularity.

A copied `stats.html.erb` keeps the old chart until it renders `render_recording_studio_admin_screen(@screen)` when `@screen` is present. Include `RecordingStudioAdmin::InlineScreen` on the management controller and call `recording_studio_admin_inline_screen(RecordingStudioEmbeddable::Admin::EmbedStatsScreen, actor: management_actor, access_recording: @recording)`.

## 1.15.8

Bump `recording_studio_embeddable` to `1.15.8`. No migration.

Style save treats a ColorSwatch value that equals that field's declared CSS variable token (`var(--…)`) as unset. Untouched default colours no longer fail hex validation or get stored as overrides. Invalid colour strings still return "must be a valid hex color".

## 1.15.7

Bump `recording_studio_embeddable` to `1.15.7`. No migration.

Full-page embed management screens no longer pass `anchor_href` or `anchor_tooltip` to `flat_pack_page_nav`, so they no longer render a Close control that points at `main_app.root_path`. Child screens still set `back_href` and `back_tooltip`. Hosts that copied those views should drop the hardcoded close to the host root if they want the same chrome.

## 1.15.6

Bump `recording_studio_embeddable` to `1.15.6`. No migration.

The embed management modal is FlatPack `navigable: true`. Section pills sit in the dialog header next to Close. Hosts that open the modal with `recording_studio_embeddable_management_modal` do not change their call. Tab links and forms inside the modal target Turbo Frame `recording-studio-embeddable-management-screen`. Full-page management URLs are unchanged.

## 1.15.4

Bump `recording_studio_embeddable` to `1.15.4`. No migration.

Pin `flat_pack` `>= 0.5.2` (git tag `v0.5.2`). Style Width is `round: true` `size: :lg`. `:lg` ColorSwatch and FontSwatch use `--button-round-size-lg`.

The public embed layout fills the page with `--surface-page-background-color`. `--surface-background-color` is left for cards, inputs, and other surfaces. Hosts that want a customisable page fill should declare that colour against `--surface-page-background-color`.

On Style, a ColorSwatch with no branding token or recordable default paints `var(--…)` from the field's declared FlatPack variable. It does not fall back to `#000000`.

## 1.15.3

Bump `recording_studio_embeddable` to `1.15.3`. No migration.

Send to developer calls a callable `config.mail_from` or `ActionMailer::Base.default[:from]` and uses the string it returns. A Proc that takes one argument receives the mailer. A host that sets `from:` to a lambda can leave `mail_from` blank.

## 1.15.0

Bump `recording_studio_embeddable` to `1.15.0`. No migration.

The Embed screen can email the iframe snippet to a developer. The host must be able to send mail.

1. Set Action Mailer on the host: `delivery_method`, `default_url_options`, and `ActionMailer::Base.default[:from]`.
2. Leave `config.mail_from` blank to use that from address. Set it when this gem should use a different from address.
3. For absolute iframe URLs on the Rails mount, set `config.public_url_host` or Rails URL options. Same lookup as 1.9.2.
4. Optional: `config.send_to_developer_rate_limit` (default 10) and `config.send_to_developer_rate_limit_window` (default 3600). The counter is per sender, in `Rails.cache`. Production needs a store that actually counts (`MemoryStore`, Redis, MemCache). `NullStore` and a nil cache allow every send, which is what development and this dummy's test env do.

The gem does not store a recipient list. Featured In only needs this pin.

Earlier versions: see [CHANGELOG.md](CHANGELOG.md).
