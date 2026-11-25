# Battery percent per-glyph advance and edge tuning — design

## Problem

The battery percentage looks clipped. Measurement:

- Chrome raster for `%` at `700 13px system-ui` is 15 px wide.
- `LgPct.png` is forced into a 12 px cell, so `Save-ChromeGlyph` drops pixels past `dx >= 12`.
- Final ink is `x1..11`, touching the cell edge; digits leave 3–6 px.

Separately, type still looks jagged because the FR165 PNG alpha path is 1-bit.
A prior simulator probe with 341 partially transparent pixels produced no grey
levels. Floyd–Steinberg diffusion spreads the quantisation error but cannot
create true anti-aliasing.

## Reference basis

- `fevieira27/MoveToBeActive` positions text from measured widths
  (`dc.getTextWidthInPixels`) instead of a guessed fixed advance.
- `victorpaul/garmin-watchFace` uses per-glyph `xadvance` in its `.fnt` atlas.
  Its `%` glyph is 15 px wide with `xadvance=18`, so `%` is never squeezed into
  a digit-width cell.
- `krasimir/kago` supplies the third reference: `Montserrat_22.fnt` declares
  `%` as `width=18`, `xadvance=19`, and `KagoView.mc` positions every text block
  from `dc.getTextDimensions(str, font)` rather than a guessed cell count. Its
  `aa=1` is a rasteriser hint only; the FR165 PNG path still ends at 1-bit alpha.

## Approaches considered

1. **Per-glyph advance for `%` (chosen).** Render `LgPct` at 18 px wide with an
   18 px advance; digits keep 12 px. This matches both reference atlases
   (`xadvance=18/19`) and leaves at least 2 px clearance around the 15 px ink.
   Cost: relaxes the earlier "all `Lg*` are 12×14" rule for one glyph only.
2. Compress `%` into the 12 px cell. Keeps the old rule but makes `%`
   visibly smaller than digits. Rejected: hides the symbol instead of fixing
   its metric.
3. Replace battery text with `drawText` + `getTextWidthInPixels`. Closer to
   MoveToBeActive but uses built-in fonts that have not been shown to be
   smoother on this 1-bit panel, and changes more layout code. Rejected.

## Decisions

- Add `LARGE_PCT_ADV = 18`. Keep `LARGE_ADVANCE = 12` for every other glyph.
- Generate `LgPct.png` as 18×14; all other `Lg*` sprites stay 12×14.
- Add `largeAdv(ch)` and `measureLargeText(text)`. `drawLargeTinyText()` uses the
  measured sum before centring and advances by `largeAdv(ch)` per glyph, like
  the references' `xadvance`/`getTextDimensions`. Battery `textW` uses the same
  helper so the low-battery underline ends with the `%` ink.
- Keep Floyd–Steinberg diffusion and binary alpha. Apply a small coverage bias
  of `+0.06` before thresholding to slightly thicken edge pixels; this is a
  tuning, not true anti-aliasing. Harness pins binary alpha, coverage range,
  and ink clearance so the bias cannot silently erase the fix.
- Version stays `1.1.0`. Publish remains skipped unless explicitly requested.

## Verification

- Harness RED before implementation: assert 18 px `LgPct`, `LARGE_PCT_ADV = 18`,
  summed advances in `drawLargeTinyText()`/`drawHeader()`, and the new diffusion bias.
- Regenerate glyphs, rebuild `fr165` and `fr165m` with SDK 9.3.0 / API 5.2 and
  require `BUILD SUCCESSFUL`, no warnings.
- Measure `LgPct` ink ends with at least 2 px clearance in its new 18 px cell.
- Simulator check: battery `%` ink is complete, not flush with a cell edge.
- Record hashes and install status in `docs/ui-refresh-verification.md`; keep
  status `BLOCKED — built but not installed` unless an MTP install is verified.
