# Mockup Exact Match Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the FR165 watch face visually match Mockup A exactly — radial dithered background, cyan accents, single conic ring, 12 ticks, bare cards — without changing data behavior.

**Architecture:** The face stays fully procedural except for one 390×390 pre-dithered radial bitmap. All partial-ink colours are pre-blended against the radial background via a 2D sampler `bgAt(x, y)` that mirrors the generator, because Connect IQ on this panel has no per-pixel alpha. A new accent colour is layered with the same `lerpColor()` helper.

**Tech Stack:** Connect IQ SDK 9.3.0 / API 5.2, Monkey C, 390×390 RGB565 AMOLED, PowerShell PNG generator, `monkeyc.bat` builds, Garmin simulator.

**Spec:** `docs/superpowers/specs/2026-11-23-mockup-exact-match-design.md`

## Global Constraints

- Target devices: `fr165` and `fr165m`; both PRGs must build with `BUILD SUCCESSFUL` and no size/memory warning.
- App version stays `1.0.3`; data sources, settings, storage keys, weekly persistence, day rollover, cm→m distance conversion, AOD blank clear are unchanged.
- Clock: centred, hour not zero-padded, no AM/PM, alpha Montserrat digit bitmaps.
- Date stays compact `NOV 23` at `DATE_Y = 350`; bar baseline stays `BAR_BASE_Y = 330`.
- No text labels added (`HR`, `BPM`, `DIST`, `STEPS`, day letters, weekly caption stay absent).
- Accent colours: `C_ACCENT = 0x7EE9F8`, `C_COLON = 0x6CE6F5`; main ink stays `C_INK = 0xF2FAFC`.
- Radial centre `(109, 70)` px, farthest-corner radius `426` px; stops `#0D3A4E@0`, `#0A2C3E@0.32`, `#071426@0.68`, `#02070E@1`; vignette 34 px / 0.55.
- Asset is 390×390 with 8-phase column-shifted ordered dither; worst mean error vs ideal < 1/255.
- **No git repository and no git executable exist.** Every task's "Commit" step is replaced by: append the task result and a `Ruling:` line to `.superpowers/sdd/2026-11-23-mockup-exact-match/progress.md`, then sync the verified checkpoint directory. Do not attempt git commands.

## Review Focus

1. **One-digit hour (9:42) vs two-digit hour (10:42)** — clock must stay centred. Test: harness asserts `var totalW = hW + colon + mW;` and `var x0 = CX - (totalW / 2);` remain in `drawClock()`.
2. **Distance below 1 km and above 10 km** — formatting thresholds must not regress. Test: harness asserts `km >= 100.0`, `km >= 10.0`, and `%.2f` remain in `distanceText()`.
3. **No heart-rate samples** — sparkline must fall back to a quiet line, not crash. Test: harness asserts `var n = _hrSeries.size();` together with `if (n < 2)` in `drawSparkline()`.
4. **All-zero week history** — chart must not divide by zero. Test: harness asserts `chartFloor()` and `if (h < 3) { h = 3; }` remain in `drawWeekChart()`.
5. **Bottom of the round face** — compact date must stay inside the safe area and clear of bars. Test: harness asserts `const BAR_BASE_Y = 330;`, `const DATE_Y = 350;`, and the `months[...] + " " + info.day` compact-date expression.

---

### Task 1: Radial background asset and generator

**Files:**
- Modify: `tools/makebg.ps1`
- Create: `resources/drawables/bg_radial.png`
- Delete: `resources/drawables/bg_dither.png`
- Modify: `resources/drawables/drawables.xml:5`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: nothing.
- Produces: `Rez.Drawables.BgRadial` bitmap resource (390×390), regenerable by `tools/makebg.ps1`. `tools/check-ui-refresh.ps1` gains assertions for the asset width/height and the radial palette/stop comments.

- [ ] **Step 1: Write the failing assertions**

Add to `tools/check-ui-refresh.ps1` at the top asset section: assert a PNG named `bg_radial.png` exists under `resources\drawables`; load it with `System.Drawing.Bitmap` and assert `Width -eq 390` and `Height -eq 390`; assert its length is greater than 10,000 bytes (the old tile was 1,175); assert `drawables.xml` contains `id="BgRadial" filename="bg_radial.png"`; assert `tools/makebg.ps1` contains `0x0d,0x3a,0x4e` and `0x02,0x07,0x0e`. Keep the existing general checks running.

- [ ] **Step 2: Run the harness to verify it fails**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL on the missing `bg_radial.png` asset.

- [ ] **Step 3: Rewrite `tools/makebg.ps1` as the radial generator**

Replace the horizontal `Ideal($x)` with a farthest-corner radial `Ideal($dx, $dy)` using centre `(0.28*390, 0.18*390)`, radius = distance to farthest corner, and the four stops in Global Constraints. Apply the 34 px / 0.55 vignette with a squared falloff. Keep the 8-phase dither `t = ((y + x) % 8 + 0.5)/8` and the RGB565 quantisation `steps = @(8,4,8)`, `maxq = @(248,252,248)`. Save to `..\resources\drawables\bg_radial.png`. Replace the per-column verification with a radial verification that samples at least the centre, the four stop radii along the +x axis, and the bottom-right corner; report worst error and require < 1/255. Remove the dead debug loop (existing Minor finding).

- [ ] **Step 4: Update the resource declaration**

In `resources/drawables/drawables.xml`, replace the `BgDither` line with `<bitmap id="BgRadial" filename="bg_radial.png" />`. Delete `resources/drawables/bg_dither.png`.

- [ ] **Step 5: Regenerate and verify the asset**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\makebg.ps1`
Expected: writes `bg_radial.png`, reports worst radial mean error < 1/255, and mentions the 390×390 size.

- [ ] **Step 6: Run the harness to verify it passes**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: PASS on the new asset assertions (later tasks' assertions may still fail if already added; add only this task's assertions in Step 1).

- [ ] **Step 7: Record the result**

Append to the ledger: task result, generator output, asset byte size, and a `Ruling:` line noting that the full-screen asset supersedes the earlier "no bitmap" constraint with the user's explicit A1 approval.

---

### Task 2: 2D radial background sampling in the watch face

**Files:**
- Modify: `source/FR165WatchView.mc` (constants near 34–52, `onLayout()` ~111, `drawBackground()` ~378, `bgAtX()` ~405, and all 11 `bgAtX(...)` call sites listed in the spec)

**Interfaces:**
- Consumes: `Rez.Drawables.BgRadial` from Task 1.
- Produces: `bgAt(x as Number, y as Number) as Number`, `radialColor(d as Float) as Number`, `scaleColor(c as Number, f as Float) as Number`; `_bgTile` now holds the full-screen bitmap. All later tasks call `bgAt(x, y)`, never `bgAtX`.

- [ ] **Step 1: Write the failing assertions**

In `tools/check-ui-refresh.ps1`, assert the source contains `function bgAt(x as Number, y as Number) as Number`, `function radialColor(d as Float) as Number`, `function scaleColor(c as Number, f as Float) as Number`, `const BG_CX = 109`, `const BG_CY = 70`, `const BG_R = 426`, `const BG_0 = 0x0D3A4E`, `const BG_3 = 0x02070E`, and `dc.drawBitmap(0, 0, tile);`. Assert the string `bgAtX(` does not occur.

- [ ] **Step 2: Run the harness to verify it fails**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL on the missing `bgAt(x, y)` signature.

- [ ] **Step 3: Add radial constants and helpers**

Next to the existing palette constants add `BG_CX = 109`, `BG_CY = 70`, `BG_R = 385`, `BG_0..BG_3` for the four stops, and `BG_VIGNETTE_PX = 34`, `BG_VIGNETTE_A = 0.55`. Implement `radialColor(d as Float) as Number` (piecewise linear between stops, clamped), `scaleColor(c as Number, f as Float) as Number` (multiply RGB channels, clamp 0–255), and `bgAt(x as Number, y as Number) as Number` (distance from `(BG_CX, BG_CY)`, `radialColor`, then squared vignette falloff for pixels within 34 px of any square edge). Keep `lerpColor()` and `inkOver()` unchanged.

- [ ] **Step 4: Switch the background draw to one blit**

In `onLayout()`, load `Rez.Drawables.BgRadial` into `_bgTile`. In `drawBackground()`, when `_bgTile != null` call `dc.drawBitmap(0, 0, tile)` once and return. Replace the missing-resource fallback with concentric filled circles from the outside in, sampled from `bgAt()` at each circle's upper-left quadrant; keep it dark and usable but it need not be dithered.

- [ ] **Step 5: Update every blend call site**

Replace all `bgAtX(...)` calls with `bgAt(x, y)` using the coordinates listed in the spec: pin hole, tick start point, arc midpoint (also compute `py` from the same angle), colon glow at `(dotX, TIME_CY)`, flame cut-out, sparkline foot row, card rail (if still present at this point), week baseline, bar halo and bar fill at bar mid-y, and date at `(CX, DATE_Y)`. Remove `bgAtX()` entirely.

- [ ] **Step 6: Run the harness to verify it passes**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: PASS for this task's assertions.

- [ ] **Step 7: Build both products**

Run the two `monkeyc.bat` commands from Global Constraints.
Expected: `BUILD SUCCESSFUL` twice, no warnings; record sizes and hashes in the ledger.

- [ ] **Step 8: Record the result**

Append task result, build output, and a `Ruling:` line on the 2D sampler: it keeps pre-blended ink correct away from the centre row; cost is a handful of extra multiplications per frame.

---

### Task 3: Cyan accents and bare cards

**Files:**
- Modify: `source/FR165WatchView.mc` (`C_ACCENT`/`C_COLON` constants, `drawClock()` colon ~557–565, `drawDataCard()` ~624–645, `drawCardRail()` ~649–653, icon functions ~289–319 and ~690–717, `drawSparkline()` ~719–759, `drawWeekChart()` today halo ~822–827)
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: `bgAt(x, y)` and `lerpColor()` from Task 2.
- Produces: `accentOver(bg as Number, a as Float) as Number`. No remaining `drawCardRail` function or call.

- [ ] **Step 1: Write the failing assertions**

In `tools/check-ui-refresh.ps1`, assert the source contains `const C_ACCENT = 0x7EE9F8`, `const C_COLON = 0x6CE6F5`, `function accentOver(bg as Number, a as Float) as Number`, `accentOver(bgAt(bx + (barW / 2), by + (h / 2)), 0.14)` for the today halo, and that `drawCardRail(` does not occur.

- [ ] **Step 2: Run the harness to verify it fails**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL on the missing accent constant.

- [ ] **Step 3: Add accent helpers and apply cyan**

Add `C_ACCENT`, `C_COLON`, and `accentOver(bg, a)` using `lerpColor(bg, C_ACCENT, a)`. Change the colon core to `C_COLON` and its soft shadow to `accentOver(bgAt(dotX, TIME_CY), 0.24)`. Change every metric icon fill (`drawHeart`, `drawFootprint`, `drawPin`, `drawFlame`, `drawStairs`, `drawMiniClock`) and the HR sparkline to `C_ACCENT`. Keep `drawPin`'s punched hole blended against `bgAt(cx, cy)`.

- [ ] **Step 4: Remove the card rail**

Delete `drawCardRail()` and its call in `drawDataCard()`. Keep icon/value/foot coordinates unchanged.

- [ ] **Step 5: Give today's bar a cyan halo**

In `drawWeekChart()`, replace the white halo blend with `accentOver(bgAt(bx + (barW / 2), by + (h / 2)), 0.14)`; keep the solid bar core at `C_INK` and past bars at the existing white 0.32 blend.

- [ ] **Step 6: Run the harness and build**

Run the harness, then both `monkeyc.bat` builds.
Expected: `UI refresh checks PASS` and two `BUILD SUCCESSFUL`.

- [ ] **Step 7: Record the result**

Append task result and a `Ruling:` line on using two accent constants instead of one: the mockup uses a slightly different cyan for the colon and icons; cost is one extra constant.

---

### Task 4: Conic ring and 12-tick index

**Files:**
- Modify: `source/FR165WatchView.mc` (ring constants ~18–19, `drawOuterGauges()` ~228–266, `drawCap()` ~279–284, `drawTickRing()` ~324–338, `drawArcBand()` ~435–452)
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: `bgAt(x, y)`, `inkOver()`, `drawRingArc()`.
- Produces: `drawRingBand(dc as Graphics.Dc, radius as Number, startDeg as Number, endDeg as Number, width as Number, alpha as Float) as Void`; ring lane constants `RING_A0 = 100`, `RING_A1 = 179`, `RING_GAP0 = 280`, `RING_GAP1 = 294`, `RING_B1 = 381`. `drawCap()` is removed.

- [ ] **Step 1: Write the failing assertions**

In `tools/check-ui-refresh.ps1`, assert the source contains `const RING_A0 = 100`, `const RING_A1 = 179`, `const RING_GAP0 = 280`, `const RING_GAP1 = 294`, `const RING_B1 = 381`, `function drawRingBand(dc as Graphics.Dc`, and `for (var d = 0; d < 360; d += 30)`. Assert no `drawCap(`, no `RING_GAP`, and no `drawArcBand(` occur.

- [ ] **Step 2: Run the harness to verify it fails**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL on the missing lane constants.

- [ ] **Step 3: Implement `drawRingBand()`**

Signature: `drawRingBand(dc as Graphics.Dc, radius as Number, startDeg as Number, endDeg as Number, width as Number, alpha as Float) as Void`. Split the sweep into 30 short segments, compute each segment's midpoint `(x, y)` with `Math.cos`/`Math.sin`, blend with `inkOver(bgAt(px, py), alpha)`, and draw with `drawRingArc()` at `width`. Reset pen width to 1 at the end. This replaces `drawArcBand()`; delete the old function.

- [ ] **Step 4: Rewrite `drawOuterGauges()`**

Draw the dim track with `drawRingBand(..., 0, RING_GAP0, 6, 0.14)` and `drawRingBand(..., RING_GAP1, 360, 6, 0.14)`. Draw HR lit sweep from `RING_A0` toward `RING_A1` by `hrFraction()` and battery lit sweep from `RING_GAP1` toward `RING_B1` by `_battery / 100`, splitting the battery sweep at 360 so it wraps to 21°. Use a solid `C_INK` pen of width 6 via `drawRingArc()`, with no halo and no end caps. Call `drawTickRing()` once as before.

- [ ] **Step 5: Reduce the tick ring to 12 marks**

In `drawTickRing()`, loop `d += 30`, use radius 188 → 192, alpha 0.24, pen width 1, and always blend with `bgAt(p0[0], p0[1])`. Remove the major/medium/minor tier logic.

- [ ] **Step 6: Delete `drawCap()`**

Remove the function entirely; no caller remains.

- [ ] **Step 7: Run the harness and build**

Run the harness, then both `monkeyc.bat` builds.
Expected: `UI refresh checks PASS` and two `BUILD SUCCESSFUL`.

- [ ] **Step 8: Record the result**

Append task result and a `Ruling:` line on rounding the mockup's fractional lane ends (179.2 → 179, 294.4 → 294, 380.8 → 381) to whole screen degrees; cost is about 2 px of lane length.

---

### Task 5: Final assertion harness and dual build

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Modify: `docs/ui-refresh-verification.md`
- Test: `tools/check-ui-refresh.ps1`, both `monkeyc.bat` builds, `Get-FileHash`

**Interfaces:**
- Consumes: all source and asset changes from Tasks 1–4.
- Produces: green harness, two PRGs, recorded sizes and SHA-256 hashes, updated verification doc.

- [ ] **Step 1: Add the five Review Focus assertions**

Append to `tools/check-ui-refresh.ps1` the five assertions from the Review Focus section verbatim in intent: clock centring (`totalW`/`x0`), distance thresholds (`100.0`, `10.0`, `%.2f`), HR fallback (`var n = _hrSeries.size();` with `if (n < 2)`), week chart (`chartFloor()` and the `h < 3` clamp), and date/bar geometry (`BAR_BASE_Y = 330`, `DATE_Y = 350`, compact month+day expression).

- [ ] **Step 2: Run the harness to verify it passes**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [ ] **Step 3: Run both builds and capture sizes**

Run the two `monkeyc.bat` commands. Record each PRG's byte length and the delta from 151,980 bytes.
Expected: two `BUILD SUCCESSFUL`, no size/memory warning. If a warning appears, stop and report instead of continuing.

- [ ] **Step 4: Record hashes and update the verification doc**

Run `Get-FileHash ... -Algorithm SHA256` on both PRGs. Replace the old size/hash table in `docs/ui-refresh-verification.md` with the new values, note the radial asset's byte size, and mark the visual check as pending Task 6.

- [ ] **Step 5: Record the result**

Append task result, sizes, hashes, and a `Ruling:` line on the size increase: the 31 KB radial asset is accepted under A1; cost is a larger PRG, with no warning as the gate.

---

### Task 6: Simulator verification, preview, checkpoint, final review

**Files:**
- Create/Modify: `docs/preview.png`, `docs/ui-refresh-verification.md`, `C:\Users\ASUS\AppData\Local\Temp\opencode\ui-refresh-checkpoint\`
- Test: simulator capture, fresh-context review

**Interfaces:**
- Consumes: both PRGs and the green harness from Task 5.
- Produces: refreshed preview, completed verification doc, 7-file checkpoint, review outcome.

- [ ] **Step 1: Deploy to the simulator**

Check for existing `simulator`/`java` processes. Launch `simulator.exe -t fr165` with `Start-Process`, wait about 18 s, then deploy `bin\FR165ResourceWatch.prg` via `monkeydo.bat` with `Start-Process` and wait about 12 s. Capture the simulator client with `C:\Users\ASUS\AppData\Local\Temp\opencode\cap.ps1`.

- [ ] **Step 2: Crop and record the visual check**

Crop `client.png` at origin `(87, 231)` to 390×390 and save as `docs/preview.png`. Check: radial glow at upper-left, dark vignette at edges, cyan colon/icons, single conic ring with two lit lanes and one gap, 12 ticks, bare cards, cyan today-bar glow, compact date clear of bars. Open the preview in the browser for visual confirmation. Update the Visual check section of `docs/ui-refresh-verification.md` with observed results.

- [ ] **Step 3: Create the verified checkpoint**

Create `C:\Users\ASUS\AppData\Local\Temp\opencode\ui-refresh-checkpoint` and copy the seven artifacts: `source\FR165WatchView.mc`, `tools\check-ui-refresh.ps1`, `tools\makebg.ps1`, `resources\drawables\bg_radial.png`, both PRGs, and `docs\preview.png`. Re-run the harness after the copy.

- [ ] **Step 4: Final whole-branch review**

Dispatch one fresh-context general reviewer with the spec, plan, review package, ledger `Ruling:` lines, and a Review Focus list. Grade findings by user impact. Apply one RED→GREEN fix pass for Critical/Important findings only, then re-run harness and both builds.

- [ ] **Step 5: Close out**

Update the ledger and todos with every ruling and deferred minor. Report the final summary with sizes, hashes, files, and rulings. Because there is no git repository or git executable, there is no merge/push/PR step; the verified working tree is the deliverable.
