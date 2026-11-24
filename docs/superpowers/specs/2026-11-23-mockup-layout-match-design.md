# Design — Mockup A full layout match (top to bottom)

Date: 2026-11-23
Status: approved by user ("go")
Supersedes the layout assumption in `2026-11-23-mockup-exact-match-design.md`,
which matched only the finish and kept the old vertical positions.

## Intent / why

The user compared the installed face with Mockup A (`docs/ui-directions.html`)
and found it does not look the same "from top to bottom". Root cause, measured
from the rendered face: every element above the week bars sits 9–78 px higher
than the mockup places it, and card values are drawn larger / icons smaller than
the mockup. The finish (radial background, cyan accents, conic ring, 12 ticks)
already matches; the layout does not. The user wants the whole face to look like
Mockup A.

## Goal

Reproduce Mockup A's vertical rhythm and element sizes on the 390×390 face by
scaling the mockup's 292×292 proportions by 390/292 ≈ 1.336.

## Non-goals / anti-goals

- Do NOT change data sources, settings keys, storage/persistence, day rollover,
  cm→m distance conversion, HR sampling, AOD blank clear, or version `1.0.3`.
- Do NOT change the radial background asset, ring lane angles, or tick count —
  those already match and are verified.
- Do NOT add new metrics or screens.

## Constraint (honest)

Connect IQ exposes fixed system font sizes (ink ≈ 0.6 × line height):
FONT_XTINY ≈ 18 px, FONT_SMALL ≈ 27 px, FONT_MEDIUM ≈ 32 px. The mockup's card
value is ~21 px, which no system font hits exactly. Positions and proportions
will match; type size uses the nearest available font. This is a platform limit,
not a choice.

## Approved mapping (390×390 target coordinates)

| Element | Constant / call | Now | Target |
|---|---|---|---|
| Battery row centre | `BATTERY_Y` | 32 | 64 |
| Clock centre | `TIME_CY` | 88 | 142 |
| Card x (left/mid/right) | `drawDataCard` calls | 86 / 195 / 304 | 97 / 195 / 293 |
| Card icon centre | `CARD_ICON_Y` | 158 | 236 |
| Card value centre | `CARD_VALUE_Y` | 191 | 263 |
| Card foot / spark centre | `CARD_FOOT_Y` | 245 | 285 |
| Bars baseline | `BAR_BASE_Y` | 330 | 339 |
| Bars max height | `BAR_MAX_H` | 52 | 56 |
| Bars gap | `drawWeekChart` gap | 9 | 11 |
| Date centre | `DATE_Y` | 350 | 363 |

Unchanged: `RING_RADIUS` 183, ring lane constants, 12-tick loop, bar width 15,
clock digit glyphs (71 px ink ≈ mockup 73 px), radial asset, accents.

## Builder calls (mine, not user-decided)

- Card value font: use `FONT_SMALL` (~27 px ink) for all three cards so the value
  size is uniform like the mockup, replacing the current large=`FONT_MEDIUM` /
  middle=`FONT_SMALL` split. Nearest bold readable size to the mockup's ~21 px.
- Card icons: grow to ~24 px to match the mockup's 18 px-on-292 icons.
- Icon shapes for the three mockup metrics: heart stays; steps becomes a
  half-filled circle (mockup ◒); distance becomes a crosshair/target (mockup ⌖).
  Other configurable metrics keep their existing cyan icons.
- Sparkline and unit foot keep their current drawing, repositioned to the new
  `CARD_FOOT_Y`.
- Low-battery rule, date text, and all pre-blend `bgAt(x, y)` sampling follow the
  new coordinates automatically.

## Verification

- Extend `tools/check-ui-refresh.ps1` with the new layout constants (RED→GREEN).
- Dual `monkeyc.bat` build for `fr165` / `fr165m`, no warnings.
- Simulator capture; row-band analysis must show content at the target y bands.
- Reinstall to the connected watch and hash-verify the transfer.