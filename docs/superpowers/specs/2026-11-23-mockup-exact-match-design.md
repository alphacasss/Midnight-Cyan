# Design — make the face match Mockup A exactly

Date: 2026-11-23
Status: **awaiting approval**

## Context

The user picked **A · Deep Tide Refine** from `docs/ui-directions.html`, then reviewed
the built face in `docs/mockup-vs-current.html` and asked for it to be "the same as
mockup". They chose approach **A1 — Exact mockup** from three options.

This supersedes two constraints in the earlier `2026-11-23-watch-face-ui-refresh-design.md`:

- "do not add a full-screen background bitmap"
- "keep the compiled PRG within a few KB of 151 KB"

An exact radial match cannot meet those constraints. A measured 390 × 390 dithered
radial PNG is **31,004 bytes** (`docs/radial-probe.png`), versus the current 390 × 8
tile at 1,175 bytes. The user explicitly accepted the exact match.

## Goal

Match the five visible differences called out in `docs/mockup-vs-current.html`, while
preserving every behavior the earlier spec protected: data sources, settings keys,
on-device field selection, weekly persistence, `NOV 23` date row, `BAR_BASE_Y = 330`,
AOD blank clear, and app version `1.0.3`.

## Decisions

### 1. Background — radial asset, not a horizontal tile

- Replace `resources/drawables/bg_dither.png` (390 × 8) with a **390 × 390** dithered
  PNG, renamed `bg_radial.png` / resource id `BgRadial`.
- Radial ramp from the mockup, centre at 28% / 18% of the square, farthest-corner
  radius (426 px), stops:
  `#0D3A4E @0%` → `#0A2C3E @32%` → `#071426 @68%` → `#02070E @100%`.
- Bake the mockup's `inset 0 0 34px rgba(0,0,0,.55)` face vignette into the same
  asset, approximated with a squared falloff over the outer 34 px.
- Keep the 8-phase column-shifted ordered dither so RGB565 banding stays below
  1/255. Verify radial column/row means against the ideal function.
- `drawBackground()` becomes a single `dc.drawBitmap(0, 0, tile)`.
- Fallback when the resource is missing: concentric filled circles sampled from the
  same radial function (keeps a usable face without the asset; no horizontal ramp).

### 2. Blend sampling becomes 2D

`bgAtX(x)` currently samples the horizontal ramp and is used for every pre-blended
mark (tick ring, arc bands, colon glow, card rail, sparkline, bars, date). With a
radial background that would put the wrong colour under marks away from the centre
row. Replace it with `bgAt(x, y)` using the same radial function as the generator,
and update all call sites to pass the mark's actual y coordinate:

- pin hole → `(cx, cy)`
- ticks → `(p0[0], p0[1])`
- arc bands → arc midpoint `(px, py)`
- colon glow → `(dotX, TIME_CY)`
- HR sparkline → `(x + w/2, foot-row y)`
- bars → `(bx + barW/2, bar mid-y)` for both halo and fill
- date → `(CX, DATE_Y)`

`inkOver(bg, alpha)` and `lerpColor()` are unchanged.

### 3. Accent colour

Mockup accents are cyan; current face is single-ink white. Add:

- `C_ACCENT = 0x7EE9F8` — card icons (heart, footprint, pin).
- `C_COLON = 0x6CE6F5` — clock colon.
- Today bar: white core with a `C_ACCENT` halo underneath (mockup's cyan glow).
- Everything else stays `C_INK = 0xF2FAFC`.

Contrast check: all accent/ink colours exceed 4.5:1 against the brightest radial
stop `#0D3A4E`.

### 4. Ring — one conic band, two lit arcs, one gap

Replace the two haloed arcs and their 15° gaps at 12/6 with the mockup's single
conic band. In screen degrees (0 = 3 o'clock, clockwise):

| Segment | Screen degrees | Meaning |
|---|---|---|
| Lit A | 100 → 179.2 | heart rate, fills by `hrFraction()` |
| Dim A | 179.2 → 280 | quiet remainder |
| Gap | 280 → 294.4 | transparent |
| Lit B | 294.4 → 380.8 (wraps to 20.8) | battery, fills by `_battery / 100` |
| Dim B | 20.8 → 100 | quiet remainder |

- Draw one dim track (alpha ≈ 0.14) across all non-gap degrees, sampled from
  `bgAt()` for the radial background.
- Draw each lit sweep from its lane start by its fraction, flat ends (no round
  caps, no 12 px halo) — the mockup band has flat radial ends.
- Keep `drawArcBand()` but retire the halo width/alpha calls and `drawCap()`.
- `RING_GAP` and the old `leftStart/leftEnd/rightStart/rightEnd` constants go away.

This is the one place where the mockup's geometry differs most from the current
watch face; the HR arc moves to the lower-left and the battery arc to the upper-right.

### 5. Ticks — 12, every 30°

Mockup uses `repeating-conic-gradient(... 30deg)`. Replace the 24 marks / three
alpha levels / 2 px majors with **12 uniform marks at 30°**, radius 188 → 192,
alpha 0.24, 1 px pen.

### 6. Cards — remove the rail

Delete `drawCardRail()` and its call. Mockup cards are bare: cyan icon, white value,
dim white unit. Card positions (`CARD_ICON_Y = 158`, `CARD_VALUE_Y = 191`,
`CARD_FOOT_Y = 245`) stay.

### 7. Week chart

Keep the current seven-bar layout, baseline, and 3 px minimum height. Only change
the today bar to white core + cyan halo; past bars stay recessed white. Corner
radius 4 remains (deferred minor from the last review).

## Files to change

- `source/FR165WatchView.mc` — all drawing changes above.
- `resources/drawables/bg_radial.png` — new 390 × 390 asset (replaces `bg_dither.png`).
- `resources/drawables/drawables.xml` — resource id `BgRadial`.
- `tools/makebg.ps1` — radial generator + verification, replaces horizontal tile logic.
- `tools/check-ui-refresh.ps1` — assertions for radial asset dimensions, new
  constants, 12 ticks, accent colours, removed rail, and mockup ring lanes.
- `docs/preview.png`, `docs/ui-refresh-verification.md` — refreshed evidence.
- SDD ledger/progress and review package.

## Verification gates

1. `tools/makebg.ps1` regenerates the asset; worst mean error vs ideal radial
   function < 1/255; no banding visible in the probe.
2. `tools/check-ui-refresh.ps1` passes exact-value assertions for every decision above.
3. `monkeyc.bat -d fr165` and `-d fr165m` both report `BUILD SUCCESSFUL` with no
   size or memory warning. Record new sizes and SHA-256 hashes.
   - If the compiler reports a size/memory warning, stop and report before
     continuing; mitigation options are fewer dither phases or a lower-colour asset.
4. Simulator capture at `(87, 231)` → 390 × 390, compare against
   `docs/ui-directions.html` Mockup A: radial glow position, cyan accents, ring
   lanes, 12 ticks, bare cards, today-bar glow, date clearance.
5. Fresh-context review; fix any Critical/Important finding with one RED→GREEN pass.

## Out of scope

Data sources, settings, storage keys, weekly persistence, day rollover, cm→m
distance conversion, HR sampling, AOD behaviour, app version, signing, and physical
watch installation.
