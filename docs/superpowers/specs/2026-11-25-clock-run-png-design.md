# Clock run PNG design — 2026-11-25

## Intent

The wearer reported that after enlarging the type, the clock digits collide and
still look jagged. Root cause of the collision is measured, not guessed: the
57 px digit ink is wider than the old `DIGIT_ADV` steps. In `10:42`, digit `0`
ends at x43 while digit `4` starts at x41 (3 px overlap), and `4` ends at x46
while `2` starts at x45 (2 px overlap).

The wearer chose precision: render each whole hour run and minute run as a PNG
sprite instead of composing loose digits. This bakes the spacing into the
raster and lets Floyd–Steinberg diffusion flow across the entire run.

## Goals

- No digit collision for any valid 12-hour or 24-hour time.
- Clock stays centred on the same `CX` / `TIME_CY` with the same colon slot.
- Edges keep the binary-alpha coverage spread; no repeating 4×4 Bayer grid.
- Both `fr165` and `fr165m` build with SDK 9.3.0 / API 5.2, no warnings.
- Harness stays green and records the new asset/ID invariants.
- Install on the Forerunner 165 and verify the copy-back SHA-256 if the watch is
  visible over MTP.

## Non-goals

- True grayscale anti-aliasing. A simulator probe showed the FR165 collapses
  PNG alpha to a 1-bit mask (341 partially transparent pixels produced no
  extra on-screen grey levels), so no asset layout can add intermediate greys.
- 1440 pre-rendered full-clock PNGs. Estimated around 3 MB and a memory risk.
- Changing any other theme, palette, card, bar, pulse, or setting behaviour.
- Bumping the version; this stays a same-version `1.1.0` build revision.

## Constraints

- `manifest.xml` remains `1.1.0`.
- Cell sizes and advances outside the clock stay untouched: `Lg*` stays
  `-W 12 -H 14`, `LARGE_ADVANCE` stays 12, other atlases unchanged.
- Text ink stays `0xF2FAFC`; Midnight Cyan, Sunset Amber and Aurora Green are
  unchanged.
- Alpha in generated glyph PNGs stays strictly 0 or 255.
- HR pulse animation stays low-cost, awake-only, HR-only, 300 ms cadence.

## Approaches considered

1. **Keep per-digit PNGs and widen `DIGIT_ADV`** — smallest change, PRG stays
   near 624 KB, but diffusion still restarts at every digit boundary. Rejected
   because the wearer asked for the precise whole-run option.
2. **Hour run PNGs + minute run PNGs** — chosen. 24 hour sprites (`H0`..`H23`)
   and 60 minute sprites (`M00`..`M59`) cover both 12-hour and 24-hour modes.
   Diffusions spans the full run; spacing is baked in. Estimated 84 small
   assets and roughly 100–150 KB of extra PRG, still expected warning-free.
3. **1440 full-clock PNGs** — highest fidelity but roughly 3 MB and likely to
   trip device memory limits. Rejected.

## Design

### Generator (`tools/makeglyphs.ps1`)

- Keep loading `tools/glyph-alpha.ps1`.
- Render hour strings `0`..`23` and minute strings `00`..`59` with headless
  Chrome, using the same `system-ui 800` raster at 57 px and the same
  `1.3369863` scale already used for the clock digits.
- Composite each string into a fixed `RUN_CELL_W × 58` cell, centred in that
  cell. Measured maximum ink is 82 px for hours and 89 px for minutes, so a
  single 93 px cell gives at least 2 px clearance on each side for every run.
  Preserve Chrome's own letter-spacing. Apply `Convert-ErrorDiffusedAlpha` to
  the whole composed run, then save `H0.png`..`H23.png` and
  `M00.png`..`M59.png`.
- Remove the now-unused `digit0`..`digit9` generation and declarations so the
  PRG does not carry dead clock assets. Other atlas generation stays intact.
- Print measured maximum ink width and chosen cell width for the harness/docs.

### Resources (`resources/drawables/drawables.xml`)

- Declare all `H0`..`H23` and `M00`..`M59` bitmaps.
- Remove the ten `Digit0`..`Digit9` declarations.

### Watch view (`source/FR165WatchView.mc`)

- Add run ID arrays for hours and minutes, plus `RUN_CELL_W = 93`,
  `RUN_CELL_H = 58` and the existing `COLON_SLOT = 20`.
- Replace `trackedWidth`, `drawDigits` and `DIGIT_ADV` with a single
  `drawClockRun(dc, x, cy, ids, index)` helper that loads the run bitmap and
  draws it at `x`, `cy - RUN_CELL_H / 2`. Keep a `drawText` fallback using
  `FONT_NUMBER_MEDIUM` if a resource fails to load.
- Keep hour formatting unchanged: 24-hour uses `0`..`23`; 12-hour uses
  `1`..`12`; minutes stay `00`..`59`; no AM/PM suffix.
- Centring: `totalW = 2 * RUN_CELL_W + COLON_SLOT`;
  `x0 = CX - totalW / 2`. With `CX = 195` and `RUN_CELL_W = 93`, the colon
  centre `x0 + RUN_CELL_W + COLON_SLOT / 2` is exactly `CX`.

### Harness (`tools/check-ui-refresh.ps1`)

- RED first: assert generator emits `H0`/`H23`/`M00`/`M59`, XML declares them,
  source draws run bitmaps, and per-digit clock draw helpers are gone.
- Assert every generated run PNG has alpha 0/255 only, cell size exactly
  `RUN_CELL_W × 58`, and ink inside the cell with no clipping.
- Assert a spacing invariant: for every generated run, ink starts at least 1 px
  from both cell edges, so adjacent runs cannot touch.
- Keep all existing theme, data, settings and pulse assertions unchanged.

### Verification and rollout

- Run `tools/check-ui-refresh.ps1`; expected `UI refresh checks PASS`.
- Build both targets with the existing `monkeyc.bat` commands; require
  `BUILD SUCCESSFUL` and no warnings.
- Record new sizes, SHA-256 hashes, asset count and measured run cell in
  `README.md`, `docs/ui-refresh-verification.md`, the plan and the SDD ledger.
- Retry the MTP install with copy-back hash verification. If the watch is
  absent, record it as blocked instead of claiming installation.

## Builder calls already made

- Colon remains a vector draw rather than being baked into 1440 sprites.
- One 93 px cell is used for both runs, so the colon stays exactly on `CX` and
  both hour and minute ink keep at least 2 px clearance from cell edges.
- Per-digit clock assets are removed rather than kept as dead fallbacks.
