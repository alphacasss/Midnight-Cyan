# Card type metrics — execution ledger

## Task 1: RED harness

- Command: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
- Observed: `card foot Y not 289` (exit 1).
- This is the expected missing-feature failure: source still has `CARD_FOOT_Y = 285`.
- Decision: use raster-derived value advances plus `CARD_FOOT_Y = 289`, per approved design.
- Added harness checks:
  - `VALUE_ADV_DIGITS = [15, 12, 14, 14, 16, 14, 16, 15, 15, 15]`
  - Exact `valueAdv()` returns for comma/dot/K/dash/Y/E/S/N/O/%
  - Each `Val*` PNG's `maxX` leaves at least 2 px before the next advance
  - Tiny foot ink and sparkline ink start at least 3 rows below value ink bottom (280)

## Task 2: GREEN implementation

- Set `CARD_FOOT_Y = 289` (comment: value ink ends at y280, foot ink starts at y284).
- Added `VALUE_ADV_DIGITS = [15, 12, 14, 14, 16, 14, 16, 15, 15, 15]`.
- Rewrote `valueAdv()`: comma 6, dot 7, K 17, dash 10, percent 22, Y 17, E 14, S 15, N 19, O 20, digits from the measured table, fallback 14.
- `tools/makeglyphs.ps1` now reports each `Val*` sprite's measured ink width after generation; rendering and diffusion unchanged.
- Harness command: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
- Observed: `UI refresh checks PASS`.
- Parser check: `tools\check-ui-refresh.ps1` parseErrors=0; `tools\makeglyphs.ps1` parseErrors=0.

## User report: jagged type and clipped battery percent

- Investigation, no fix applied yet.
- Battery `%`: source Chrome raster for `%` at `700 13px system-ui` has ink width 15 px (`x13..27`), but `Save-ChromeGlyph` forces every `Lg*` sprite into a 12 px cell and drops pixels with `dx >= W`. Final `LgPct.png` ink is `x1..11`, touching the cell edge, so ~3 px of the symbol are clipped. Digits have 3–6 px clearance; `%` has only 1 px. Root cause: cell width too small for the `%` glyph at the current size.
- Jagged type: PNG alpha on this panel is 1-bit only. Prior simulator probe with 341 partially transparent pixels produced no additional grey levels. Current sprites therefore contain only alpha 0/255, and Floyd–Steinberg diffusion can only scatter binary pixels; it cannot create true greys. `antialias="true"` on reference `.fnt` fonts cannot override this device limit.
- Hypothesis for battery fix: render a compact `%` that fits the fixed 12×14 cell (do not change the cell/advance). Hypothesis for jaggedness: perceived edge quality can be tuned, but true anti-aliasing is not available on this hardware path.
