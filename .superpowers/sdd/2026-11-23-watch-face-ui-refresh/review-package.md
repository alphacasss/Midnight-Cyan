# Review package — Deep Tide Refine

No git repository exists, so there is no commit range. Review the working tree directly.

## Changed files

- `source/FR165WatchView.mc` — all UI drawing changes
- `resources/drawables/bg_dither.png` — regenerated 390 × 8 tile
- `tools/makebg.ps1` — reproducible generator with deepened palette and fixed 8-phase dither
- `tools/check-ui-refresh.ps1` — assertion harness with Review Focus regressions
- `docs/superpowers/specs/2026-11-23-watch-face-ui-refresh-design.md` — approved spec
- `docs/superpowers/plans/2026-11-23-watch-face-ui-refresh.md` — implementation plan
- `docs/ui-refresh-verification.md` — build hashes and generator verification
- `docs/preview.png` — regenerated preview

## What changed

1. Palette stops deepened to `#030912 → #082B3D → #0C6076`; `C_INK` unchanged.
2. `drawArcTrack` replaced by `drawArcBand(dc, radius, startDeg, endDeg, width, alpha)`; track width 6 / alpha 0.22, active halo width 12 / alpha 0.10, solid core width 6, caps radius 3.
3. Tick ring: 24 marks every 15°, three alpha levels (0.24 / 0.16 / 0.10), radii 188–192 / 189–192 / 190–192.
4. Colon glow radius 4 / alpha 0.24; new `drawCardRail(dc, x)` draws a 1 px rail at y=222, x±36, alpha 0.14.
5. Week chart: baseline alpha 0.16, past bars 0.32, today halo alpha 0.14, corner radius 4.
6. Untouched: data collection, settings, persistence keys, distance units, date text/position, AOD blank, manifest version.

## Review Focus (verbatim from plan)

1. One-digit versus two-digit hour — clock stays centred.
2. Distance below 1 km and above 10 km — formatting thresholds unchanged.
3. No HR samples — sparkline fallback remains.
4. All-zero week history — chart floor and height clamp remain.
5. Bottom of round face — compact date at `DATE_Y=350`, clear of bars at `BAR_BASE_Y=330`.

## Ledger

See `progress.md` in this directory for all rulings and task results.
