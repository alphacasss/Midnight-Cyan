# Deep Tide Refine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply the approved Deep Tide Refine finish to the FR165 watch face — darker AMOLED gradient, softer gauges, quieter ticks, calmer cards and bars — without changing data, settings, layout, or date behaviour.

**Architecture:** All drawing remains procedural in `source/FR165WatchView.mc`. One small PowerShell assertion harness (`tools/check-ui-refresh.ps1`) pins the exact constants and signatures. The background stays a regenerated 390 × 8 Bayer-dithered tile; no full-screen bitmap is added.

**Tech Stack:** Garmin Connect IQ Monkey C, SDK 9.3.0, FR165/FR165M targets, RGB565 panel, alpha PNG resources, PowerShell 5.1 verification.

**Spec:** `docs/superpowers/specs/2026-11-23-watch-face-ui-refresh-design.md`

## Global Constraints

- Products: `fr165` and `fr165m`; manifest `version="1.0.3"`, `minApiLevel="5.0.0"`.
- Panel: 390 × 390 round AMOLED, 16-bit RGB565. SDK bitmap fonts do not antialias; alpha PNG digits do.
- Background: 390 × 8 Bayer-dithered `BgDither` tile, blitted 49 times. Do not replace with a full-screen bitmap.
- `dc.setAntiAlias(true)` smooths primitives only, never SDK text.
- Clock: centred, hour not zero-padded, no AM/PM, alpha Montserrat digit bitmaps unchanged.
- Date: compact `MONTH DD` (`NOV 23`) at `DATE_Y = 350`; bars baseline `BAR_BASE_Y = 330`.
- Settings remain on-device via `FR165Settings.mc`; four metric selectors and date toggle unchanged.
- AOD stays blank; no watch-face tap/button handling is added.
- Keep compiled PRG within a few KB of the current 151,372 bytes.
- Workspace is not a git repository. Commit steps are replaced by a verified checkpoint copy at the end.

## Review Focus

These are the cases the spec implies but the normal build check will not catch. Each is pinned by an assertion added to `tools/check-ui-refresh.ps1` in Task 6.

1. **One-digit hour (e.g. 9:42) versus two-digit hour (10:42)** — clock must stay centred. Test: assert `trackedWidth`, `totalW`, and `x0 = CX - (totalW / 2)` remain in `drawClock()`.
2. **Distance below 1 km and above 10 km** — formatting thresholds must not regress. Test: assert `distanceText()` still contains `%.0f`, `%.1f`, and `%.2f` branches.
3. **No heart-rate samples** — sparkline must fall back to a quiet line, not crash. Test: assert `_hrSeries.size() < 2` fallback branch remains in `drawSparkline()`.
4. **All-zero week history** — chart must not divide by zero. Test: assert `chartFloor()` and the `if (h < 3) { h = 3; }` clamp remain in `drawWeekChart()`.
5. **Bottom of the round face** — compact date must stay inside the safe area and clear of bars. Test: simulator crop check in Task 6 Step 4 plus assertions that `DATE_Y = 350`, `BAR_BASE_Y = 330`, and the two-line `months[...] + " " + day` date text remain.

---

### Task 1: Background palette and assertion harness

**Files:**
- Create: `tools/check-ui-refresh.ps1`
- Create: `tools/makebg.ps1`
- Modify: `resources/drawables/bg_dither.png`
- Modify: `source/FR165WatchView.mc` (three palette constants only)

**Interfaces:**
- Consumes: existing temp generator `C:\Users\ASUS\AppData\Local\Temp\opencode\cap\makebg.ps1`.
- Produces: `tools/check-ui-refresh.ps1` with palette/tile assertions; reproducible `tools/makebg.ps1`; regenerated 390 × 8 tile.

- [ ] **Step 1: Write the failing assertion harness**

Create `tools/check-ui-refresh.ps1` with exactly these checks:

```powershell
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
$src = Get-Content (Join-Path $root 'source\FR165WatchView.mc') -Raw
function Assert($ok, $msg) { if (-not $ok) { throw $msg } }

Assert ($src -match 'const\s+G_LEFT\s*=\s*0x030912')  'G_LEFT not deepened'
Assert ($src -match 'const\s+G_MID\s*=\s*0x082B3D')   'G_MID not deepened'
Assert ($src -match 'const\s+G_RIGHT\s*=\s*0x0C6076') 'G_RIGHT not deepened'

$png = Join-Path $root 'resources\drawables\bg_dither.png'
Assert (Test-Path $png) 'bg_dither.png missing'
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($png)
Assert ($bmp.Width -eq 390 -and $bmp.Height -eq 8) 'tile must be 390x8'
$bmp.Dispose()

Write-Output 'UI refresh checks PASS'
```

- [ ] **Step 2: Run it and verify it fails**

Run from `FR165ResourceWatch/`: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL with `G_LEFT not deepened`.

- [ ] **Step 3: Make the generator reproducible and update its palette**

Copy the temp generator to `tools/makebg.ps1`, then change only:
- `$L = @(0x03,0x09,0x12)`
- `$M = @(0x08,0x2B,0x3D)`
- `$R = @(0x0C,0x60,0x76)`
- `$out = Join-Path $PSScriptRoot '..\resources\drawables\bg_dither.png'`

Keep the Bayer matrix, 390 × 8 size, and column-mean verification loop unchanged.

- [ ] **Step 4: Regenerate the tile**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\makebg.ps1`
Expected: writes `resources\drawables\bg_dither.png`; reports worst column mean error `< 1.0`.

- [ ] **Step 5: Update the three source constants**

In `source/FR165WatchView.mc`, set `G_LEFT = 0x030912`, `G_MID = 0x082B3D`, `G_RIGHT = 0x0C6076`. Leave `C_INK = 0xF2FAFC` and all comments describing the ramp intent intact.

- [ ] **Step 6: Re-run the harness**

Run the Step 2 command.
Expected: PASS with `UI refresh checks PASS`.

---

### Task 2: Softer gauge bands

**Files:**
- Modify: `source/FR165WatchView.mc` (drawOuterGauges, drawArcTrack replacement)
- Modify: `tools/check-ui-refresh.ps1` (add assertions)

**Interfaces:**
- Consumes: `inkOver(bg as Number, a as Float) as Number`, `bgAtX(x as Number) as Number`, `drawRingArc(dc, radius, color, startDeg, endDeg)`.
- Produces: `drawArcBand(dc as Graphics.Dc, radius as Number, startDeg as Number, endDeg as Number, width as Number, alpha as Float) as Void`.

- [ ] **Step 1: Add failing assertions**

Append before the final `Write-Output`:

```powershell
Assert ($src -match 'drawArcBand\s*\(\s*dc\s+as\s+Graphics\.Dc.*width\s+as\s+Number.*alpha\s+as\s+Float') 'drawArcBand signature missing'
Assert ($src -match 'drawArcBand\s*\(\s*dc,\s*RING_RADIUS,\s*leftStart,\s*leftEnd,\s*6,\s*0\.22\s*\)') 'HR track missing'
Assert ($src -match 'drawArcBand\s*\(\s*dc,\s*RING_RADIUS,\s*leftStart,\s*endDeg,\s*12,\s*0\.10\s*\)') 'HR halo missing'
Assert ($src -match 'drawArcBand\s*\(\s*dc,\s*RING_RADIUS,\s*rightStart,\s*rightEnd,\s*6,\s*0\.22\s*\)') 'battery track missing'
Assert ($src -match 'drawArcBand\s*\(\s*dc,\s*RING_RADIUS,\s*rightStart,\s*bEndDeg,\s*12,\s*0\.10\s*\)') 'battery halo missing'
Assert ($src -notmatch 'drawCap\s*\([^\r\n]*?,\s*4\s*\)') 'old cap radius still present'
```

Run the harness.

Expected: FAIL with `drawArcBand signature missing`.

- [ ] **Step 2: Replace `drawArcTrack` with `drawArcBand`**

Implement the signature above. Keep the existing 30-segment per-sample loop from `drawArcTrack`, but use the supplied `width` and `alpha`: set `dc.setPenWidth(width)`, sample `bgAtX(px.toNumber())`, draw with `inkOver(..., alpha)`, then reset `dc.setPenWidth(1)` before returning.

- [ ] **Step 3: Update `drawOuterGauges()` call sites**

Replace the two `drawArcTrack(...)` calls with the `width = 6, alpha = 0.22` calls shown in the assertions. For each active sweep, first call the width-12 alpha-0.10 band over the active degrees, then set `dc.setPenWidth(6)` before the existing solid `drawRingArc()` core. Change both `drawCap(..., 4)` calls to `drawCap(..., 3)`. Leave angles, fractions, and ordering of HR then battery unchanged.

- [ ] **Step 4: Re-run the harness**

Expected: PASS.

---

### Task 3: Quieter 15-degree tick ring

**Files:**
- Modify: `source/FR165WatchView.mc` (`drawTickRing()` only)
- Modify: `tools/check-ui-refresh.ps1` (add assertions)

**Interfaces:**
- Consumes: `arcPoint(radius as Number, deg as Float)`, `inkOver()`, `bgAtX()`.
- Produces: no new interface.

- [ ] **Step 1: Add failing assertions**

Append before the final `Write-Output`:

```powershell
Assert ($src -match 'd\s*\+=\s*15') 'tick step must be 15 degrees'
Assert ($src -match 'major\s*\?\s*188\s*:\s*189') 'medium tick inner radius missing'
Assert ($src -match 'major\s*\?\s*0\.24\s*:\s*\(medium\s*\?\s*0\.16\s*:\s*0\.10\)') 'tick alphas missing'
```

Run the harness. Expected: FAIL with `tick step must be 15 degrees`.

- [ ] **Step 2: Rewrite the tick loop**

Loop `d = 0; d < 360; d += 15`. Define `major = (d % 90 == 0)` and `medium = (d % 30 == 0)`. Use inner radius `major ? 188 : (medium ? 189 : 190)`, outer radius `192`, pen width `major ? 2 : 1`, and alpha `major ? 0.24 : (medium ? 0.16 : 0.10)`. Keep `arcPoint()`, `inkOver(bgAtX(p0[0]), alpha)`, and the final `dc.setPenWidth(1)`.

- [ ] **Step 3: Re-run the harness**

Expected: PASS.

---

### Task 4: Softer clock colon and card rail

**Files:**
- Modify: `source/FR165WatchView.mc` (`drawClock()`, `drawDataCard()`, new `drawCardRail()`)
- Modify: `tools/check-ui-refresh.ps1` (add assertions)

**Interfaces:**
- Consumes: `inkOver()`, `bgAtX()`.
- Produces: `drawCardRail(dc as Graphics.Dc, x as Number) as Void`.

- [ ] **Step 1: Add failing assertions**

Append before the final `Write-Output`:

```powershell
Assert ($src -match 'fillCircle\s*\(\s*dotX,\s*TIME_CY\s*-\s*16,\s*4\s*\)') 'colon glow radius not softened'
Assert ($src -match 'inkOver\s*\(\s*bgAtX\s*\(\s*dotX\s*\),\s*0\.24\s*\)') 'colon glow alpha not softened'
Assert ($src -match 'drawCardRail\s*\(\s*dc\s+as\s+Graphics\.Dc,\s*x\s+as\s+Number\s*\)\s+as\s+Void') 'drawCardRail signature missing'
Assert ($src -match 'drawCardRail\s*\(\s*dc,\s*x\s*\)') 'drawCardRail not called'
Assert ($src -match 'x\s*-\s*36,\s*222,\s*x\s*\+\s*36') 'card rail geometry missing'
Assert ($src -match 'inkOver\s*\(\s*bgAtX\s*\(\s*x\s*\),\s*0\.14\s*\)') 'card rail alpha missing'
```

Run the harness. Expected: FAIL with `colon glow radius not softened`.

- [ ] **Step 2: Soften the colon surround**

In `drawClock()`, change the two glow `fillCircle(..., 5)` calls to radius `4`, and the glow colour from `inkOver(bgAtX(dotX), 0.32)` to `inkOver(bgAtX(dotX), 0.24)`. Leave the solid radius-3 cores and all digit/tracking code unchanged.

- [ ] **Step 3: Add `drawCardRail()`**

Add the private method with the signature above. Draw one 1 px horizontal line from `x - 36` to `x + 36` at `y = 222`, coloured `inkOver(bgAtX(x), 0.14)`. Do not add a box or background fill.

- [ ] **Step 4: Call the rail for every visible card**

In `drawDataCard()`, after the `dc.drawText(... metricText(metric) ...)` call and before `if (!showFoot) { return; }`, add `drawCardRail(dc, x);`. Keep `METRIC_NONE` returning before any drawing.

- [ ] **Step 5: Re-run the harness**

Expected: PASS.

---

### Task 5: Softer seven-day bars

**Files:**
- Modify: `source/FR165WatchView.mc` (`drawWeekChart()` only)
- Modify: `tools/check-ui-refresh.ps1` (add assertions)

**Interfaces:**
- Consumes: `inkOver()`, `bgAtX()`, `_weekV`, `_weekCol`, `chartFloor()`.
- Produces: no new interface.

- [ ] **Step 1: Add failing assertions**

Append before the final `Write-Output`:

```powershell
Assert ($src -match 'inkOver\s*\(\s*bgAtX\s*\(\s*CX\s*\),\s*0\.16\s*\)') 'baseline alpha not softened'
Assert ($src -match 'inkOver\s*\(\s*bgAtX\s*\(\s*bx\s*\+\s*\(barW\s*/\s*2\)\s*\),\s*0\.32\s*\)') 'past bar alpha not softened'
Assert ($src -match 'inkOver\s*\(\s*bgAtX\s*\(\s*bx\s*\+\s*\(barW\s*/\s*2\)\s*\),\s*0\.14\s*\)') 'today halo missing'
Assert ($src -match 'fillRoundedRectangle\s*\(\s*bx\s*-\s*2,\s*by\s*-\s*2,\s*barW\s*\+\s*4,\s*h\s*\+\s*2,\s*4\s*\)') 'today halo geometry missing'
Assert ($src -match 'fillRoundedRectangle\s*\(\s*bx,\s*by,\s*barW,\s*h,\s*4\s*\)') 'bar corner radius not updated'
```

Run the harness. Expected: FAIL with `baseline alpha not softened`.

- [ ] **Step 2: Adjust baseline and past bars**

Change the baseline colour alpha `0.22 → 0.16` and the non-today bar alpha `0.38 → 0.32`. Leave geometry, `chartFloor()`, zero clamp, and persistence untouched.

- [ ] **Step 3: Add today-bar halo**

Inside the bar loop, when `isToday`, first draw `fillRoundedRectangle(bx - 2, by - 2, barW + 4, h + 2, 4)` in `inkOver(bgAtX(bx + (barW / 2)), 0.14)`, then set the solid `C_INK` colour and draw the normal bar with corner radius `4` instead of `3`.

- [ ] **Step 4: Re-run the harness**

Expected: PASS.

---

### Task 6: Full verification, preview and checkpoint

**Files:**
- Modify: `tools/check-ui-refresh.ps1` (add Review Focus regressions)
- Modify: `docs/preview.png`
- Read: `bin/FR165ResourceWatch.prg`, `bin/FR165ResourceWatch_fr165m.prg`

**Interfaces:**
- Consumes: all interfaces from Tasks 1–5.
- Produces: verified builds, refreshed preview, recorded hashes/sizes, checkpoint directory.

- [ ] **Step 1: Add Review Focus regression assertions**

Append before `Write-Output`:

```powershell
Assert ($src -match 'trackedWidth') 'clock centring helper missing'
Assert ($src -match 'x0\s*=\s*CX\s*-\s*\(totalW\s*/\s*2\)') 'clock centring missing'
Assert ($src -match 'km\s*>=\s*100\.0.*%.0f') 'distance 100km format missing'
Assert ($src -match 'km\s*>=\s*10\.0.*%.1f') 'distance 10km format missing'
Assert ($src -match 'km\.format\s*\(\s*"%\.2f"\s*\)') 'distance low format missing'
Assert ($src -match '_hrSeries\.size\s*\(\s*\)\s*<\s*2') 'HR sparkline fallback missing'
Assert ($src -match 'chartFloor\s*\(\s*\)') 'chart floor missing'
Assert ($src -match 'if\s*\(\s*h\s*<\s*3\s*\)\s*\{\s*h\s*=\s*3;\s*\}') 'zero-height clamp missing'
Assert ($src -match 'DATE_Y\s*=\s*350') 'date Y changed'
Assert ($src -match 'BAR_BASE_Y\s*=\s*330') 'bar baseline changed'
Assert ($src -match 'months\[info\.month\s*-\s*1\]\s*\+\s*"\s*"\s*\+\s*info\.day') 'compact date text changed'
```

- [ ] **Step 2: Run the full assertion harness**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: PASS with `UI refresh checks PASS`.

- [ ] **Step 3: Build both products**

Run from `FR165ResourceWatch/`:

```powershell
$sdk = "C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin"
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165  -o bin\FR165ResourceWatch.prg       -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165 build failed" }
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165m build failed" }
```

Expected: both commands exit 0; no Monkey C errors. Record the two `Length` values and SHA-256 hashes.

- [ ] **Step 4: Simulator visual check**

Run:

```powershell
$sdk = "C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin"
& "$sdk\simulator.exe" -t fr165
& "$sdk\monkeydo.bat" bin\FR165ResourceWatch.prg fr165
```

Wait for the face to render, then inspect `C:\Users\ASUS\AppData\Local\Temp\opencode\client.png` cropped from `(87, 231)` to 390 × 390. Expected:
- background reads dark and smooth, no visible banding;
- arc halos are soft but the solid strokes stay crisp;
- 24 ticks are visible but do not compete with the clock;
- card rail is visible on all three cards and clear of values/feet;
- today’s bar halo is subtle; compact date sits fully inside the safe area and clear of bars.

If the simulator must be restarted, allow about 16 seconds. Killing `java` from `monkeydo` is safe.

- [ ] **Step 5: Regenerate the preview**

Crop the same 390 × 390 region to `docs/preview.png` using System.Drawing, overwriting the old preview. Expected: file exists and opens.

- [ ] **Step 6: Record artifacts and checkpoint**

Record the PRG sizes/hashes from Step 3 in the project README or a short `docs/ui-refresh-verification.md`. Then create a verified checkpoint (no git repo exists):

```powershell
$dest = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-refresh-checkpoint"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item source\FR165WatchView.mc, tools\check-ui-refresh.ps1, tools\makebg.ps1, resources\drawables\bg_dither.png, bin\FR165ResourceWatch.prg, bin\FR165ResourceWatch_fr165m.prg, docs\preview.png -Destination $dest -Force
Get-ChildItem $dest | Select-Object Name,Length
```

Expected: all seven files listed with non-zero lengths.

- [ ] **Step 7: Final assertion re-run**

Re-run Step 2 after the checkpoint copy.
Expected: PASS.
