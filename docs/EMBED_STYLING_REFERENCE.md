# Embed Styling Reference

Embed styling works in layers:

1. The host app's FlatPack theme provides the baseline.
2. A recordable can declare `customizable_embed_styles` with code defaults.
3. When the type inherits, or someone chooses Match, `config.theme_resolver` tokens replace those defaults for the declared keys.
4. Per-embed overrides from the management UI apply last, and only while the embed is on custom colours.

## Recordable Schema

Declare customizable fields on the embeddable capability or macro options:

```ruby
include RecordingStudio::Capabilities::Embeddable.to(
  renderer: "pages/embed",
  customizable_embed_styles: {
    background_color: {
      label: "Background color",
      css_variable: "--surface-background-color",
      input: :color,
      default: "#ffffff"
    },
    font_family: {
      label: "Font",
      css_property: "font-family",
      input: :font_select
    },
    max_width: {
      label: "Max width",
      css_property: "max-width",
      input: :select,
      choices: [["Reading", "720px"], ["Wide", "1200px"]],
      default: "720px"
    }
  }
)
```

Supported field metadata:

- `label:` human-readable field label.
- `css_variable:` FlatPack CSS variable to override.
- `css_property:` Direct CSS property for layout-only values.
- `input:` `:color`, `:select`, `:font_select`, `:length`, `:text`, or `:integer`.
- `choices:` option list for `:select` fields.
- `default:` recordable-level default.

## Recommended FlatPack Variables

These variables map cleanly to embed customization and already fit the engine layouts and dummy examples:

- `--surface-page-background-color` — public embed layout page fill (not cards, inputs, or other surfaces)
- `--surface-background-color` — cards, inputs, and other component surfaces
- `--surface-content-color`
- `--surface-muted-content-color`
- `--surface-border-color`
- `--color-primary`

These are useful supporting FlatPack variables when your embed templates need them:
- `--surface-muted-background-color`
- `--surface-border-hover-color`
- `--color-primary-hover`
- `--color-primary-text`
- `--radius-sm`
- `--radius-md`
- `--radius-lg`
- `--radius-xl`
- `--stack-gap-sm`
- `--stack-gap-md`
- `--stack-gap-lg`

FlatPack's broader theming surface is documented in:

- `/usr/local/bundle/ruby/3.3.0/bundler/gems/flatpack-af4a11ec13ef/docs/theming.md`
- `/usr/local/bundle/ruby/3.3.0/bundler/gems/flatpack-af4a11ec13ef/docs/custom_theming.md`

## Direct CSS Properties

Use direct CSS properties for values that are layout decisions rather than FlatPack theme tokens:

- `font-family`
- `padding`
- `border-radius`
- `max-width`
- `min-height`

The engine's helper converts common token values automatically:

- `padding_scale`: `none`, `xs`, `sm`, `md`, `lg`, `xl`
- `radius_scale`: `none`, `sm`, `md`, `lg`, `xl`
- `font_family`: curated CSS stacks from FlatPack FontSwatch, legacy stack keys (`sans`, `serif`, `mono`), or a Google font name

## Host Theme Inheritance

If a recordable does not declare a field default and an embed does not override it, the helper writes nothing for that field. That keeps the host app's FlatPack theme in control.

## Matching another style

`embed_style_source:` on the embeddable declaration chooses who picks the colours:

- `:custom` (the default) is the colour editor. A host `theme_resolver` is not consulted.
- `:choice` offers Match or Custom. With no stored choice, the embed matches the source.
- `:inherit` always follows the resolver. People get no toggle. Saved colour overrides stay in `appearance` and are ignored until the declaration changes.

```ruby
include RecordingStudio::Capabilities::Embeddable.to(
  embed_style_source: :inherit,
  customizable_embed_styles: { ... }
)
```

The host supplies the source once:

```ruby
RecordingStudioEmbeddable.configure do |config|
  config.theme_resolver = lambda do |recording:, embed:|
    {
      tokens: { background_color: "#fff7ed", text_color: "#7c2d12" },
      label: "Press center",
      url: "/press-center/style"
    }
  end
end
```

`tokens` may only use keys declared in `customizable_embed_styles`. `label` is the name on the Style tab ("Match Press center", "Styled by the press center."). `url` is kept for callers and is not shown on the Style tab. A relative path or an `http(s)` URL is kept. Anything else is dropped. Nil, `{}`, or `{ tokens: nil }` falls back to the recordable defaults.

The stored choice is `appearance["style_source"]`, `"inherit"` or `"custom"`. Switching to Match does not delete the saved colours or the saved width. The width applies only while Custom is selected. Match and a locked embed use the default width.

`recording.resolved_embed_theme` returns the same token map the iframe uses. It reads that recording's embed when one exists. Public iframe HTML, the management preview, the CDN document, and `RenderPayload` all go through that resolution. The public iframe etag includes the resolved theme. After the source style changes, call `recording.enqueue_embed_cdn_publish!` so a CDN copy updates.

Width is sizing, not a colour. It is editable in Custom mode. Match and a locked embed ignore a saved width and use the default.

## Management UI

### Style

Style owns fonts, colours, and embed width (not domains).

- Font, colour, and width share one wrapping row: `FontSwatch` first, then a round FlatPack `Button` for width, then `ColorSwatch` circles. The row is `flex flex-wrap items-start gap-[var(--stack-gap-md)]`. Extra swatches wrap onto the next line. The row does not scroll sideways.
- Colour names, the font name, and Width are tooltip-only (no label under the circle). The width Button composes `FlatPack::Tooltip::Component` (`text: "Width"`).
- Clicking a colour circle opens the native colour picker; clicking FontSwatch opens its FlatPack Popover menu (tooltip hides while open).
- Save posts ColorSwatch colour inputs and FontSwatch’s hidden `name` with the form (`embed[appearance][...]`).
- ColorSwatch uses a saved colour, then inherited/resolved theme tokens, then the recordable default. When none of those are set, it paints `var(--…)` from the field's declared FlatPack CSS variable. It does not fall back to `#000000`. Saving posts that token as-is. `ValidateOverrides` treats a colour that equals `var(#{css_variable})` as unset (no override stored; an existing override for that key is cleared). Other non-hex strings still fail with "must be a valid hex color". Live preview leaves the iframe theme token in place when the swatch still holds `var(--…)`.
- A live embed preview iframe sits in the column beside the controls (management preview). There is no separate Preview button on this screen. The Preview tab is its own screen.
- Width is a FlatPack `Button` (`round: true`, `size: :lg`) in that wrapping row. `:lg` ColorSwatch and FontSwatch use the same `--button-round-size-lg` token. It opens a FlatPack `Popover` titled Width (heading in the popover content) with FlatPack `Tabs` (`variant: :underline`) for Auto (`100%` fill, no field) and Custom (one `TextInput` with help_text `% or px`). There is no Width field under the preview. Height is always `auto` (no height field). Style save posts `embed[sizing][width]` and `embed[sizing][height]=auto`. The snippet and live preview use `style="width:…"` with `max-width: 100%`.
- Padding, radius, and other non-font fields are not shown on this screen.
- When the type is `:choice`, a FlatPack `Select` labelled Style offers "Match {label}" and "Custom". A new embed matches the source. Match shows that dropdown and Save. Custom adds the font picker, colour swatches, and width control, then Save and Reset. The swatches are prefilled from the inherited colours when none are saved. The switch is client-side. Locked (`:inherit`) is one line, "Styled by the {label}." `:custom` is the font, swatches, width, Save, and Reset, with no dropdown.
- Save and Reset are separate FlatPack Buttons in one row (Save primary).
- Reset restores each ColorSwatch colour and the FontSwatch font to resolved/default values, resets width to Auto (`100%`), and refreshes the live preview.

### Settings

Settings owns allowed/blocked domains and Save. Width and height are not edited on Settings.

`enable_embed` can set those same Style and Settings values in one API call. The body fields are `style_source`, `font`, `colours`, `width`, `allowed_embedder_domains`, and `blocked_embedder_domains`. Colours and fonts go through `ValidateOverrides`. Width goes through `WidthMode.stored_width`. Domains use the same host cleanup as Settings, then `DomainPolicy.valid_domain?`. An empty body only turns embedding on. A rejected field saves nothing. With `recording_studio_api` 1.29.0 or newer, the published contract includes `style_source` only when the type declares `embed_style_source: :choice`, `font` only when `font_family` is declared, and `colours` with exactly the declared colour keys. `width` and both domain lists are included for every embeddable type.

Require FlatPack `>= 0.5.2` (GitHub tag `v0.5.2`) for `:lg` ColorSwatch, FontSwatch, and round Button sharing `--button-round-size-lg`.

Example composition:

```erb
<div class="flex flex-wrap items-start gap-[var(--stack-gap-md)]">
  <%= render FlatPack::FontSwatch::Component.new(
    font: current_css_family,
    options: [
      ["Sans", "ui-sans-serif, system-ui, sans-serif"],
      ["Serif", "ui-serif, Georgia, serif"],
      ["Mono", "ui-monospace, SFMono-Regular, monospace"]
    ],
    name: "embed[appearance][font_family]",
    text: "Sans",
    size: :lg
  ) %>
  <%= render FlatPack::Tooltip::Component.new(text: "Width", placement: :top) do %>
    <%= render FlatPack::Button::Component.new(
      icon: "arrows-right-left",
      icon_only: true,
      style: :secondary,
      size: :lg,
      round: true,
      type: "button",
      id: "embed-width-trigger",
      aria: { label: "Width" }
    ) %>
  <% end %>
  <%= render FlatPack::ColorSwatch::Component.new(
    color: "#ffffff",
    text: "Background",
    name: "embed[appearance][background_color]",
    size: :lg
  ) %>
</div>
```

## Practical Guidance

- Prefer FlatPack variables for colors and component-surface theming.
- Prefer direct CSS properties for width, height, padding, and font family.
- Keep defaults in code on the recordable declaration.
- Use per-embed overrides only for the fields that the recordable explicitly exposes.
