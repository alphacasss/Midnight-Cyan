# Design — more data, smoother type, and a third theme

## Objective

Extend the shipped FR165 Resource Watch face with:

1. More selectable custom data, including an installed-app check chosen from the
   on-device settings menu.
2. Smoother, less jagged type edges without changing type size or layout.
3. One additional selectable theme.

## Authority and constraints

- Preserve Mockup A geometry, ring angles, tick spacing, bar width/gap, compact
  date, and all existing type sizes and advances.
- Midnight Cyan and Sunset Amber palettes stay byte-stable; the third theme is
  additive. Ink remains `0xF2FAFC`.
- Keep the awake-only, HR-only pixel pulse at 300 ms.
- Keep AOD blank, day rollover, cm→m conversion, and persisted settings intact.
- Connect IQ 9.3 exposes `System.isAppInstalled(uri)` but cannot enumerate the
  apps installed on the watch. Therefore the app option checks a small fixed set
  of known Connect IQ store IDs and shows `YES` or `NO`; the wearer selects
  which app to check in the customize menu.
- Version becomes `1.1.0`; both `fr165` and `fr165m` must build with no warnings.

## Behaviour

### Data

- Add two metrics to the card/mini lists: `Battery` and `App check`.
- Battery shows the truncated system battery percentage with `%` under card
  values and `BAT nn%` in a mini chip.
- App check shows `YES` / `NO` on cards and `APP Y` / `APP N` in a mini chip.
- Add an **App check** settings row that cycles Spotify, Komoot, YouTube Music,
  and Strava Relative Effort. Store the target as `appCheck` (id `9`).
- Weekly bars keep their existing metric list; no historical data is invented.

### Type edges

- Keep every glyph cell and advance unchanged.
- Render type at the same size, but convert anti-aliased edges to a 4×4 ordered
  dither of fully transparent / fully opaque pixels in the PNG assets. This
  matches the panel's 1-bit bitmap alpha path and removes hard threshold jaggies.
- Add value glyphs `Y E S N O %` so the new card statuses use the same Chrome
  raster and edge treatment as every other card value.

### Theme

- Add **Aurora Green** (`THEME_AURORA = 2`) with radial stops
  `0x123F35`, `0x0C2E29`, `0x071C1A`, `0x030B0B` and accent/colon/pulse
  `0x7EF7B0`.
- Generate `bg_radial_aurora.png` with the locked radial geometry and dither.
- Generate `PulseG0..3.png` in the Aurora accent and add a third pulse frame set.
- Theme setting cycles Midnight → Sunset → Aurora → Midnight.

## Verification

- Extend `tools/check-ui-refresh.ps1` first and watch it fail.
- Regenerate backgrounds and glyphs with the existing PowerShell generators.
- Build both products with SDK 9.3.0 and require `BUILD SUCCESSFUL`, no warnings.
- Hash both PRGs and the generated previews/assets.
- Install the `fr165` PRG through MTP and verify copy-back hash if the watch is
  connected.
- Commit to the existing private GitHub repo via API because no local Git binary
  or repository exists.
