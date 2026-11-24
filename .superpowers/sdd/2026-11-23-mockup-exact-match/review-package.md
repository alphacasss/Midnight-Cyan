# Review package — Mockup exact match

No git repository or git executable exists. Review these working-tree files directly.

## What changed

The FR165 watch face was changed from the earlier "Deep Tide Refine" finish to an
exact match of Mockup A in `docs/ui-directions.html`:

1. `resources/drawables/bg_dither.png` (390×8 horizontal tile) was replaced by
   `resources/drawables/bg_radial.png` (390×390 dithered radial asset) and resource
   id `BgRadial`.
2. `source/FR165WatchView.mc`: background now blits the full asset once; a 2D
   `bgAt(x, y)` sampler mirrors the generator; cyan `C_ACCENT`/`C_COLON` colour the
   icons, colon, sparkline and today-bar halo; the card rail was removed; the ring
   became one conic band with HR/battery lit lanes and one gap; ticks are 12 at 30°.
3. `tools/makebg.ps1` regenerates and verifies the radial asset;
   `tools/check-ui-refresh.ps1` was rewritten as the assertion harness.
4. `docs/preview.png` and `docs/ui-refresh-verification.md` were refreshed.

## Exact decisions to verify

- Radial centre `(109, 70)`, farthest-corner radius `426`, stops
  `#0D3A4E@0`, `#0A2C3E@0.32`, `#071426@0.68`, `#02070E@1`, vignette 34 px / 0.55.
- Accent colours `C_ACCENT = 0x7EE9F8`, `C_COLON = 0x6CE6F5`, main ink `0xF2FAFC`.
- Ring lanes in screen degrees: HR `100→179`, gap `280→294`, battery `294→381`.
- 12 ticks at 30°, radius 188→192, alpha 0.24, pen 1.
- PRG size grew from 151,980 to 301,772 bytes; no compiler warning; simulator loaded it.

## Key source locations

- `source/FR165WatchView.mc:18-26` ring lane constants.
- `source/FR165WatchView.mc:53-65` radial and accent palette.
- `source/FR165WatchView.mc:241-263` `drawOuterGauges()`.
- `source/FR165WatchView.mc:314-323` `drawTickRing()`.
- `source/FR165WatchView.mc:361-424` `drawBackground()`, `radialColor()`,
  `scaleColor()`, `bgAt()`.
- `source/FR165WatchView.mc:426-428` `accentOver()`.
- `source/FR165WatchView.mc:449-469` `drawRingBand()`.
- `source/FR165WatchView.mc:550-588` `drawClock()` and cyan colon.
- `source/FR165WatchView.mc:690-695` `distanceText()`.
- `source/FR165WatchView.mc:726-...` `drawSparkline()`.
- `source/FR165WatchView.mc:800-...` `drawWeekChart()`.
- `source/FR165WatchView.mc:850-...` `drawDate()`.

## Evidence

- `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS.
- `tools/makebg.ps1` → `bg_radial.png` 30,864 bytes, worst 8×8 block mean error 0.47/255.
- Both `monkeyc.bat -d fr165` and `-d fr165m` → BUILD SUCCESSFUL, sizes 301,772 bytes.
- Hashes in `docs/ui-refresh-verification.md`.
- Simulator crop `docs/preview.png` opened in browser Review pane; radial glow and
  cyan accents confirmed by pixel probes.

## Review outcome

Fresh-context review returned 0 Critical, 1 Important, 4 Minor. Applied:

- Important: `README.md` rewritten — it documented the removed 390×8 tile, 49
  blits, horizontal palette, rounded caps, `bg_dither.png` and the old size claim.
  RED gate added first (`README still omits the radial background asset`), then
  the README was updated; harness now PASS.
- Minor: stale `128 KB` class comment replaced with the accepted 301 KB trade.
- Minor: generator worst-error diagnostic corrected from `$y` to `$by`.
- Minor: harness now asserts both middle stops and both vignette constants.

Deferred with rationale in the ledger: the never-executed missing-resource
fallback and re-staging five simulator states for the Review Focus cases.

## Spec and plan

- `docs/superpowers/specs/2026-11-23-mockup-exact-match-design.md`
- `docs/superpowers/plans/2026-11-23-mockup-exact-match.md`
- Ledger: `.superpowers/sdd/2026-11-23-mockup-exact-match/progress.md` (all `Ruling:` lines)

## Review Focus (verbatim from plan)

1. One-digit hour (9:42) vs two-digit hour (10:42) — clock must stay centred.
2. Distance below 1 km and above 10 km — formatting thresholds must not regress.
3. No heart-rate samples — sparkline must fall back to a quiet line, not crash.
4. All-zero week history — chart must not divide by zero.
5. Bottom of the round face — compact date must stay inside the safe area and clear of bars.

## Out of scope

Data sources, settings, storage keys, weekly persistence, day rollover, cm→m
distance conversion, HR sampling, AOD behaviour, app version `1.0.3`, signing,
physical watch installation.
