# Card type metrics and spacing — design

## Problem

The wearer reports jagged lettering and HR / distance text that looks cramped.
Measurements from the current simulator capture confirm both:

- Card value ink occupies `y263..280`.
- The HR sparkline starts at `y279`, so it overlaps the value by 2 px.
- The distance unit (`KM`) cell starts at `y279`, overlapping the value by 1 px.
- `Val0` ink is 13 px wide but `valueAdv()` advances only 12 px, so value
  glyphs can also collide horizontally. This is the same class of bug already
  fixed for the clock by using measured run widths.

Reference review:

- `fevieira27/MoveToBeActive` places each character with explicit offsets and
  `getTextWidthInPixels` instead of guessed advances.
- `victorpaul/garmin-watchFace` uses `.fnt` bitmap fonts with per-glyph
  `xadvance` and `antialias="true"`.

The FR165 panel still collapses PNG alpha to 1 bit (verified by an earlier
simulator probe), so importing a `.fnt` atlas will not add true grey levels.
The fix therefore uses the references' *metric discipline*, not their font
files.

## Decisions

1. Keep the shipped Mockup A design, themes, data sources, settings keys,
   clock-run PNGs, and all existing cell sizes (`Val*` 20×24, `Gl*` 8×12,
   `Lg*` 12×14). No new font assets or licences are added.
2. Derive value advances from the Chrome raster instead of hand-guessed
   numbers. The generator reports each glyph's measured ink width; the source
   advance table is updated so every glyph has at least 1 px clearance from
   the next cell. The same `valueAdv(ch)` call sites remain unchanged.
3. Keep value ink anchored at the Mockup A position (`CARD_VALUE_Y = 263`) and
   move only the foot row down: `CARD_FOOT_Y = 285 → 289`. Sparkline becomes
   `y284`, tiny unit ink `y284..293`. This leaves at least 3 px between value
   ink and foot for both HR and distance cards.
4. Keep Floyd–Steinberg diffusion. The current 1-bit panel cannot render true
   anti-aliasing; the harness verifies binary alpha and ink clearance rather
   than claiming grey pixels.

## Verification

- Extend `tools/check-ui-refresh.ps1` with assertions for the measured advance
  table, `CARD_FOOT_Y = 289`, and a ≥3 px value/foot gap derived from the
  glyph ink boxes.
- Regenerate glyphs, rebuild `fr165` and `fr165m` with SDK 9.3.0 / API 5.2 and
  require `BUILD SUCCESSFUL`, no warnings.
- Capture the simulator and measure that HR value and sparkline, and distance
  value and `KM`, no longer share any row.
- Keep version `1.1.0`; publish only on explicit request.
