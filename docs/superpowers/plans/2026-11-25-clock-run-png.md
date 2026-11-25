# Clock Run PNG Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace per-digit clock compositing with whole-hour and whole-minute binary-alpha PNG runs so digits no longer collide and diffusion spans the full run.

**Architecture:** `tools/makeglyphs.ps1` renders 24 hour runs and 60 minute runs with headless Chrome, centres each in a 93×58 cell, applies the shared Floyd–Steinberg helper to the whole run, and writes `H*.png` / `M*.png`. `source/FR165WatchView.mc` draws two run bitmaps with the existing 20 px colon between them; the hour and minute cells are equal width so the colon stays exactly on `CX`.

**Tech Stack:** Monkey C / Connect IQ SDK 9.3.0 API 5.2, PowerShell 5, System.Drawing, headless Chrome rasterisation, Floyd–Steinberg alpha diffusion.

**Spec:** `docs/superpowers/specs/2026-11-25-clock-run-png-design.md`

## Global Constraints

- `manifest.xml` stays `version="1.1.0"`; no version bump.
- SDK `connectiq-sdk-win-9.3.0-2026-10-20-95888f262`; targets `fr165` and `fr165m`; both must print `BUILD SUCCESSFUL` with no warnings.
- Generated clock PNG alpha is only `0` or `255`; cell size is exactly `93 × 58`.
- `COLON_SLOT` stays `20`; `CX = 195`; `TIME_CY = 146`.
- Text ink stays `0xF2FAFC`; Midnight Cyan, Sunset Amber and Aurora Green palettes are unchanged.
- `Lg*` cell `-W 12 -H 14`, `LARGE_ADVANCE = 12`, all other atlases, advances, settings keys, day rollover, cm→m conversion, HR sampling and AOD clear are unchanged.
- No local Git repo or Git binary exists; record progress in the plan/SDD ledger instead of `git commit`.

## Review Focus

- 12-hour mode hour 12: must draw `H12`, never `H24` — Task 3 tests the hour array bound and 12-hour formatting.
- 24-hour mode hour 0: must draw `H0` — Task 3 tests `H0` in `HOUR_IDS` and the 0-hour path.
- Minute boundaries 00 and 59: must draw `M00` and `M59` — Task 1 asserts both assets/IDs.
- Ink touching a cell edge: would recreate collision — Task 1 asserts at least 2 px horizontal and 2 px top / 1 px bottom clearance for every run sprite.
- Missing bitmap resource: must fall back to `drawText` rather than blank — Task 3 asserts the fallback branch remains in `drawClockRun`.

---

### Task 1: Harness RED for run sprites

**Files:**
- Modify: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: existing `Assert`, `Assert-ErrorDiffusedAlpha`, `Assert-InkBox`, `$glyphGen`, `$xml`, `$src`.
- Produces: `Assert-ClockRunSprite($name)` plus source/XML/generator assertions that fail until Tasks 2–3 land.

- [ ] **Step 1: Replace the old digit-clock assertions with run-sprite assertions**

In `tools/check-ui-refresh.ps1`, remove the assertions that pin `DIGIT_ADV`, `-Name "digit$d" -W 52 -H 58`, and `Assert-InkBox 'digit0'/'digit8'`. Add:

```powershell
function Assert-ClockRunSprite($name) {
  $path = Join-Path $PSScriptRoot "..\resources\drawables\$name.png"
  Assert (Test-Path $path) "$name.png missing for clock run check"
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  Assert ($bmp.Width -eq 93 -and $bmp.Height -eq 58) "$name.png cell changed from 93x58"
  $minX = 999; $maxX = -1; $minY = 999; $maxY = -1; $partial = 0
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $a = $bmp.GetPixel($x, $y).A
      if ($a -gt 0 -and $a -lt 255) { $partial++ }
      if ($a -gt 0) {
        if ($x -lt $minX) { $minX = $x }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  $bmp.Dispose()
  Assert ($partial -eq 0) "$name.png has $partial partial-alpha pixels"
  Assert ($maxX -ge 0) "$name.png has no ink"
  Assert ($minX -ge 2 -and $maxX -le 90) "$name.png ink touches a cell edge: $minX..$maxX"
  Assert ($minY -ge 2 -and $maxY -le 56) "$name.png ink touches a cell edge: $minY..$maxY"
  Assert (($maxY - $minY + 1) -ge 54) "$name.png ink is too short"
}

Assert ($glyphGen -match "Save-ChromeRun.*H0") 'hour run generator missing'
Assert ($glyphGen -match "Save-ChromeRun.*M00") 'minute run generator missing'
Assert ($xml -match 'id="H0"\s+filename="H0\.png"') 'H0 drawable missing'
Assert ($xml -match 'id="H23"\s+filename="H23\.png"') 'H23 drawable missing'
Assert ($xml -match 'id="M00"\s+filename="M00\.png"') 'M00 drawable missing'
Assert ($xml -match 'id="M59"\s+filename="M59\.png"') 'M59 drawable missing'
Assert ($xml -notmatch 'id="Digit0"') 'dead Digit0 drawable still declared'
Assert ($src -match 'const\s+RUN_CELL_W\s*=\s*93') 'RUN_CELL_W not 93'
Assert ($src -match 'const\s+RUN_CELL_H\s*=\s*58') 'RUN_CELL_H not 58'
Assert ($src -match 'const\s+HOUR_IDS\s*=\s*\[') 'HOUR_IDS missing'
Assert ($src -match 'const\s+MIN_IDS\s*=\s*\[') 'MIN_IDS missing'
Assert ($src -match 'function\s+drawClockRun\(dc as Graphics\.Dc') 'drawClockRun missing'
Assert ($src -match 'dc\.drawBitmap\(x,\s*cy\s*-\s*RUN_CELL_H\s*/\s*2') 'run bitmap not centred vertically'
Assert ($src -match 'Graphics\.FONT_NUMBER_MEDIUM') 'clock fallback drawText missing'
Assert ($src -notmatch 'const\s+DIGIT_ADV') 'old DIGIT_ADV still present'
Assert ($src -notmatch 'function\s+drawDigits') 'old drawDigits still present'
Assert ($src -notmatch 'function\s+trackedWidth') 'old trackedWidth still present'
foreach ($runName in @('H0','H12','H23','M00','M42','M59')) {
  Assert-ClockRunSprite $runName
}
```

- [ ] **Step 2: Run the harness and verify the expected RED failure**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL with `hour run generator missing` (the first new assertion to fail).

- [ ] **Step 3: Record the RED result in the plan status**

Add the exact failure message to the Status section at the bottom of this plan. Do not edit generator or view code yet.

---

### Task 2: Generate hour and minute run PNGs

**Files:**
- Modify: `tools/makeglyphs.ps1`
- Modify: `resources/drawables/drawables.xml`

**Interfaces:**
- Consumes: `$scale = 1.3369863`, `$clockFontCss = '800 57px system-ui'`, `Render-ChromeStrip`, `Convert-ErrorDiffusedAlpha` from `tools/glyph-alpha.ps1`.
- Produces: `H0.png`..`H23.png`, `M00.png`..`M59.png`, each `93 × 58` with alpha 0/255; XML IDs `H0`..`H23`, `M00`..`M59`.

- [ ] **Step 1: Add `Save-ChromeRun` and emit the 84 run sprites**

In `tools/makeglyphs.ps1`, add a helper with signature `Save-ChromeRun -Bitmap -Name -W -H -PenX -NextPenX`. It must measure the ink box in the Chrome strip, copy the antialiased luminance into a fresh `93 × 58` ARGB bitmap with the ink centred horizontally and its top at y=2, then call `Convert-ErrorDiffusedAlpha` before saving. Replace the `digit0`..`digit9` generation loop with two strips rendered at 140 CSS px steps: strings `0`..`23` (saved as `H0`..`H23`) and `00`..`59` (saved as `M00`..`M59`). Strip width must be `[Math]::Ceiling((10 + count * 140) * $scale) + 10`.

- [ ] **Step 2: Replace the drawable declarations**

In `resources/drawables/drawables.xml`, remove the ten `Digit0`..`Digit9` bitmap lines and add all 84 run bitmap lines using `filename="H0.png"` through `filename="H23.png"` and `filename="M00.png"` through `filename="M59.png"`.

- [ ] **Step 3: Regenerate and check one run visually by measurement**

Run: `powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1`
Expected: script prints generation counts and `H23`/`M59` ink boxes inside 93×58. Then run the harness; expected FAIL now moves to `RUN_CELL_W not 93` because the view still uses per-digit code.

- [ ] **Step 4: Record the generator output and asset count in this plan's Status section**

---

### Task 3: Draw the clock from run bitmaps

**Files:**
- Modify: `source/FR165WatchView.mc`

**Interfaces:**
- Consumes: `Rez.Drawables.H0`..`H23`, `Rez.Drawables.M00`..`M59`, `COLON_SLOT = 20`, `CX`, `TIME_CY`, `accentOver`, `bgAt`, `colonColor`.
- Produces: `RUN_CELL_W = 93`, `RUN_CELL_H = 58`, `HOUR_IDS`, `MIN_IDS`, `drawClockRun(dc, x, cy, ids, index, text)`, rewritten `drawClock`.

- [ ] **Step 1: Replace the per-digit clock constants and helpers**

Add `const RUN_CELL_W = 93;`, `const RUN_CELL_H = 58;`, `HOUR_IDS` with 24 entries `Rez.Drawables.H0`..`H23`, and `MIN_IDS` with 60 entries `Rez.Drawables.M00`..`M59`. Delete `DIGIT_ADV`, `DIGIT_CELL_H`, `DIGIT_PAD`, `trackedWidth` and `drawDigits`. Add `private function drawClockRun(dc as Graphics.Dc, x as Number, cy as Number, ids as Array, index as Number, text as String) as Void` that loads `ids[index]`, draws it at `(x, cy - RUN_CELL_H / 2)`, and falls back to `dc.drawText(..., Graphics.FONT_NUMBER_MEDIUM, text, ...)` on exception.

- [ ] **Step 2: Rewrite `drawClock` centring**

Keep hour formatting (`0`..`23` for 24-hour, `1`..`12` for 12-hour, no AM/PM) and `mm = t.min.format("%02d")`. Set `totalW = 2 * RUN_CELL_W + COLON_SLOT`, `x0 = CX - totalW / 2`, draw the hour run at `x0`, keep the two-colon vector draw at `x0 + RUN_CELL_W + COLON_SLOT / 2`, and draw the minute run at `x0 + RUN_CELL_W + COLON_SLOT`.

- [ ] **Step 3: Run the full harness to GREEN**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`. If any other assertion fails, fix it in this task before moving on.

---

### Task 4: Build, record, install

**Files:**
- Modify: `README.md`
- Modify: `docs/ui-refresh-verification.md`
- Modify: `docs/superpowers/plans/2026-11-25-clock-run-png.md`
- Modify: `.superpowers/sdd/2026-11-25-more-data-themes-font/progress.md`

**Interfaces:**
- Consumes: final harness PASS, both PRGs, their SHA-256 hashes, 84-run asset count, measured `RUN_CELL_W = 93`.

- [ ] **Step 1: Build both targets**

Run the two existing `monkeyc.bat` commands with `-d fr165` and `-d fr165m`. Expected: `BUILD SUCCESSFUL` twice, no warnings. Record sizes and SHA-256 hashes.

- [ ] **Step 2: Update docs with the new revision**

Record the new hashes, sizes, asset count, 93 px cell, and the fact that per-digit clock assets were removed. Mark earlier `CA26595B…` build as superseded. Do not claim install until Step 3 succeeds.

- [ ] **Step 3: Install and verify, if the watch is present**

Run: `powershell -ExecutionPolicy Bypass -File "$env:TEMP\opencode\watch-install2.ps1"`
Expected: `VERIFIED: hashes match - install OK` with the new `fr165` hash. If it reports `Forerunner 165 not found in MTP`, record BLOCKED and do not claim installation.

- [ ] **Step 4: Final verification**

Run the harness once more and re-hash both PRGs. Expected: harness PASS and hashes identical to the values written in the docs.

---

## Status

- Task 1: complete — RED observed `RUN_CELL_W not 93` (the plan anticipated
  `hour run generator missing`; source assertions ran first, so the observed
  failure was the same missing-feature class and the harness was kept as written).
- Task 2: complete — 24 hour + 60 minute run PNGs generated at 93×58 with alpha
  0/255, `drawables.xml` declares all 84 IDs, old `digit0..digit9` PNGs deleted.
  Generator bug fixed: ink `minX` was seeded at 999, which is below the start of
  later 140 px steps and produced a false 182 px width for H6; now seeded with
  `[int]::MaxValue`.
- Task 3: complete — `drawClockRun` draws the two run bitmaps with the 20 px
  colon between them; `DIGIT_ADV`, `drawDigits` and `trackedWidth` removed.
  Harness GREEN: `UI refresh checks PASS`.
- Task 4: complete except install (BLOCKED). Both targets built with SDK 9.3.0 /
  API 5.2: `BUILD SUCCESSFUL`, no warnings. `fr165` 683,548 bytes
  `E0BE46A931B6E134B57E868BAD11EBCA3FEF28CFD19CE3C24A12927F9C28CA17`;
  `fr165m` 683,548 bytes
  `E56825F986E420FB261BE75592455FB03A31AD61E3F012D4D54F51141B56DCF2`.
  MTP retry printed `Forerunner 165 not found in MTP`, so this revision is
  built but NOT installed; the earlier `CA26595B…` build remains on the watch.
