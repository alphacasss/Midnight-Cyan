# Deep Tide Refine — FR165 watch face UI refresh

## Intent

Make the current face feel smoother and more at home on the Forerunner 165 AMOLED panel without changing what it shows or how it is configured. The user asked for “smoother” and “cooler”; after seeing three mockups they picked **A · Deep Tide Refine**. This is a finish pass, not a redesign: deeper blacks, softer luminous arcs, a quieter tick ring, and a clearer rhythm across the three data cards.

## Size

Small change to the existing procedural face. No new layout, settings, metrics, or typography system.

## Goals

- Deepen the background toward true AMOLED black while keeping the navy → teal identity.
- Soften the active HR/battery gauges with a low-alpha halo under the solid stroke.
- Make the outer tick ring finer and quieter.
- Give the three data cards a shared baseline so the row reads as one calm group.
- Keep every value legible against every part of the gradient.

## Non-goals / anti-goals

- No animation, breathing glow, or frosted card boxes. That was direction B and is deliberately not being built.
- No move to pure black with cyan hairlines. That was direction C.
- No changes to data collection, settings choices, weekly persistence, distance conversion, date text/position, or AOD behaviour.
- No new SDK fonts. The alpha Montserrat digits stay.
- Anything that introduces banding, overlaps text, or drops ink contrast below roughly 4.5:1 is a failure even if it looks “smoother” in isolation.
- Keep the compiled PRG within a few KB of the current 151 KB; do not add a full-screen background bitmap.

## Constraints

- 390 × 390 round panel, RGB565 (16-bit), 8-bit alpha PNG blending works, SDK bitmap fonts do not antialias here.
- Background is a 390 × 8 Bayer-dithered tile blitted 49 times. `dc.setAntiAlias(true)` smooths primitives, not text.
- The clock must stay centred, hour not zero-padded, no AM/PM.
- Date stays compact `NOV 23` at `DATE_Y = 350`; bars stay on `BAR_BASE_Y = 330`.
- Face must remain configurable on-device via `FR165Settings.mc`.

## Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| **A · Deep Tide Refine** | Restrained changes inside the current drawing code. Lowest risk to legibility, memory, and build. | **Picked by user.** |
| B · Aurora Glass | Breathing halo and frosted cards look dramatic, but add per-frame drawing, more alpha blending on RGB565, and higher banding/budget risk. | Rejected for this pass; can borrow later. |
| C · Pure Black Pulse | Best contrast and battery, but removes the gradient that gives the face its identity and is stark rather than smoother. | Rejected. |

## Decided design

All edits are in `source/FR165WatchView.mc` plus the background tile generator/asset.

1. **Palette** — deepen the three ramp stops:
   - `G_LEFT = 0x030912` (near-black navy)
   - `G_MID  = 0x082B3D` (deep petrol)
   - `G_RIGHT = 0x0C6076` (darkened ocean cyan; still ≈6.8:1 against `C_INK`)
   - Keep `C_INK = 0xF2FAFC`.
   - Update the palette arrays in the background generator and copy it to `tools/makebg.ps1` so the tile is reproducible. Regenerate `resources/drawables/bg_dither.png` with the same 8 × 8 Bayer pattern; keep the existing 390 × 8 tile shape and 49-blit draw loop.

2. **Outer gauges** — factor the per-segment arc sampler into a small helper that takes `width` and `alpha`, e.g. `drawArcBand(dc, radius, start, end, width, alpha)`, sampling `bgAtX()` per segment as the current track does. Then:
   - Track: width `7 → 6`, alpha `0.30 → 0.22`.
   - Active HR/battery sweep: draw a width-12 band at alpha `0.10` over the active portion, then the existing solid `C_INK` core at width 6.
   - End-cap radius `4 → 3`.
   - Keep the existing start/end angles, gap, HR fraction, and battery fraction logic.

3. **Tick ring** — replace the 12-tick loop with 24 ticks every 15°:
   - Major at multiples of 90°: radii 188–192, width 2, alpha `0.24`.
   - Medium at multiples of 30°: radii 189–192, width 1, alpha `0.16`.
   - Minor ticks: radii 190–192, width 1, alpha `0.10`.
   - This keeps the ticks outside the gauge (radius 183, width 6 → outer edge 186).

4. **Clock** — keep alpha Montserrat digits, tracking, centring, and 12-hour/24-hour rules unchanged. Only soften the colon surround: glow radius `5 → 4`, alpha `0.32 → 0.24`; core stays radius 3 in solid ink.

5. **Data cards** — add one quiet 1 px rail at `y = 222` from `x - 36` to `x + 36` in `inkOver(bgAtX(x), 0.14)`, drawn after the value and before the foot row. Keep card x positions, icon/value/foot constants, fonts, sparkline, and units unchanged.

6. **Week chart** — keep geometry and persistence. Soften the fill:
   - Baseline alpha `0.22 → 0.16`.
   - Past bars alpha `0.38 → 0.32`.
   - Today’s bar gets a 2 px expanded rounded halo at alpha `0.14` before the solid ink bar.
   - Corner radius `3 → 4`.

7. **Untouched** — date draw, settings menu, persistence keys, `METRIC_*` behaviour, AOD blank clear, manifest version `1.0.3`.

## Left to the builder / verification

- Implement the above, keeping Monkey C conventions already used in the file (`import Toybox.X`, typed nullable members, `%.1f`-style float formats).
- Build both products with the existing `monkeyc.bat` command for `fr165` and `fr165m`; both must succeed.
- Deploy to the simulator, crop `client.png` at origin `(87, 231)`, and confirm: no clipped date, no text/gauge overlap, colon and card rail visible, bars still clear, gradient not banded.
- Regenerate `docs/preview.png`.
- Record new SHA-256 hashes for both PRGs and note the size delta from the current 151,372-byte builds.
