# Pixel Heart Animation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a 4-frame pixel-art heart pulse to the FR165 watch face, awake-only and HR-only, without changing the rest of the Mockup A layout.

**Architecture:** Generated alpha PNG frames replace the vector HR heart; a 300 ms repeating `Toybox.Timer.Timer` requests redraws, and the animation tick skips sensor collection and advances only when HR is present. The existing full-face draw pipeline then paints the current frame at the established icon centre.

**Tech Stack:** Monkey C / Connect IQ SDK 9.3.0, API 5.2, FR165 390×390 AMOLED; PowerShell 5.1 asset generation and assertion harness; Garmin simulator and MTP install.

**Spec:** `docs/superpowers/specs/2026-11-24-pixel-heart-animation-design.md`

## Global Constraints

- Product version stays `1.0.3`.
- Build targets `fr165` and `fr165m`; both must report `BUILD SUCCESSFUL` with no warnings.
- Use Connect IQ SDK `C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin`.
- Do not change data sources, settings keys, storage/persistence, day rollover, cm→m conversion, HR sampling, AOD blank clear, ring geometry, bars, date format, or typography.
- AOD remains blank; the animation timer must be stopped while sleeping.
- No new user setting or persisted state.
- No git repo: replace commit steps with a checkpoint copy to `C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint`.
- Harness command from project root: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`.

## Review Focus

- Sleep/AOD: if the timer keeps running while asleep, AOD stops being blank and battery is wasted. Task 2 pins `stop()` in `onEnterSleep()` and `onHide()` and keeps the `_sleeping` guard.
- HR unavailable: if `_hr <= 0`, the frame must not advance and frame 0 must remain. Task 3 pins the `_hr > 0` guard.
- Non-HR card layouts: only the HR metric may pulse. Task 3 pins the `METRIC_HR` dispatch.
- Tick cost: `collectData()` must not run on animation ticks. Task 2 pins the `_animationTick` skip.
- Frame-0 fidelity and install integrity: frame 0 must match the current heart's ~17 px ink, and the watch copy must hash-match the local PRG. Task 1 pins ink height; Task 4 pins copy-back hash verification.

---

### Task 1: Generate and declare the pulse frames

**Files:**
- Modify: `tools/makeglyphs.ps1`
- Modify: `resources/drawables/drawables.xml`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: existing `$out` drawables path and generator conventions in `makeglyphs.ps1`.
- Produces: `Pulse0.png` … `Pulse3.png`, each 24×24 alpha PNG; drawable IDs `Rez.Drawables.Pulse0` … `Rez.Drawables.Pulse3`.

- [x] **Step 1: Write the failing test**

Add to `tools/check-ui-refresh.ps1` after the existing tiny-glyph assertions:

```powershell
Assert ($glyphGen -match 'PULSE_FRAME_COUNT\s*=\s*4') 'pulse frame count not 4'
Assert ($glyphGen -match 'New-PixelHeartFrame') 'pixel heart frame generator missing'
Assert ($xml -match 'id="Pulse0"\s+filename="Pulse0\.png"') 'pulse frame drawables missing'
foreach ($i in 0..3) {
    $pulsePath = Join-Path $root "resources\drawables\Pulse$i.png"
    Assert (Test-Path $pulsePath) "Pulse$i.png missing"
    $pb = [System.Drawing.Bitmap]::FromFile($pulsePath)
    Assert ($pb.Width -eq 24 -and $pb.Height -eq 24) "Pulse$i.png must be 24x24"
    $pb.Dispose()
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL with `pulse frame count not 4`.

- [x] **Step 3: Implement the generator**

In `tools/makeglyphs.ps1`:
- define `const` or script variable `$PULSE_FRAME_COUNT = 4`;
- define `function New-PixelHeartFrame { param([int]$Index, [string]$Name) }`;
- emit four 24×24 `Format32bppArgb` PNGs named `Pulse0.png` … `Pulse3.png` into `$out`;
- use only alpha `0` or `255` (no antialias) and the mockup's cyan accent ink
  (`#7EE9F8`), so frame 0 matches the existing vector heart's colour;
- centre the heart ink at `(12,12)` with ink heights `[17,15,19,17]` for frames 0–3;
- call the function once per index in the existing generator flow.

- [x] **Step 4: Run the generator**

Run: `powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1`
Expected: output includes generation of 4 pulse frames; no exception.

- [x] **Step 5: Run test to verify it passes**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 6: Checkpoint**

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item tools\makeglyphs.ps1,tools\check-ui-refresh.ps1,resources\drawables\drawables.xml,resources\drawables\Pulse?.png -Destination $cp -Force
```

---

### Task 2: Add the animation timer and tick path

**Files:**
- Modify: `source/FR165WatchView.mc`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: no new production interfaces from Task 1 beyond the tick flag defined here.
- Produces: `_animTimer as Timer.Timer?`, `_animFrame as Number`, `_animationTick as Boolean`, and `onAnimationTick() as Void`.

- [x] **Step 1: Write the failing test**

Add to `tools/check-ui-refresh.ps1`:

```powershell
Assert ($src -match 'import\s+Toybox\.Timer;') 'Toybox.Timer not imported'
Assert ($src -match '_animTimer\.start\(method\(:onAnimationTick\),\s*300,\s*true\)') '300ms repeating animation timer missing'
Assert ($src -match 'function\s+onHide\(\)\s+as\s+Void') 'onHide missing'
Assert ($src -match '_animTimer\.stop\(\)') 'animation timer never stopped'
Assert ($src -match 'if\s*\(\s*!\s*_animationTick\s*\)\s*\{\s*collectData\(\);') 'animation tick does not skip sensor read'
```

- [x] **Step 2: Run test to verify it fails**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL with `Toybox.Timer not imported`.

- [x] **Step 3: Add the import and private state**

In `source/FR165WatchView.mc`, add `import Toybox.Timer;` and private vars `_animTimer as Timer.Timer? = null`, `_animFrame as Number = 0`, `_animationTick as Boolean = false`.

- [x] **Step 4: Implement the timer lifecycle**

In `source/FR165WatchView.mc`, in `onShow()` and `onExitSleep()`, create the timer if null and call `_animTimer.start(method(:onAnimationTick), 300, true)`. Add `onHide()` and call `_animTimer.stop()` there and in `onEnterSleep()`.

- [x] **Step 5: Implement the tick callback and update guard**

In `source/FR165WatchView.mc`, define `onAnimationTick() as Void` to set `_animationTick = true` and call `WatchUi.requestUpdate()`. In `onUpdate()`, capture and clear `_animationTick`, and call `collectData()` only when it was false.

- [x] **Step 6: Run test to verify it passes**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 7: Checkpoint**

```powershell
Copy-Item source\FR165WatchView.mc,tools\check-ui-refresh.ps1 -Destination "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint" -Force
```

---

### Task 3: Draw and advance the HR pulse frame

**Files:**
- Modify: `source/FR165WatchView.mc`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: `_animFrame`, `_animationTick`, `_hr`, `METRIC_HR`, and `Rez.Drawables.Pulse0..Pulse3` from Tasks 1–2.
- Produces: `PULSE_FRAME_COUNT = 4`, `PULSE_IDS`, `drawHeartPulse(dc as Graphics.Dc, cx as Number, cy as Number) as Void`.

- [x] **Step 1: Write the failing test**

Replace the old `drawHeart(dc, cx, cy, 8)` assertion with:

```powershell
Assert ($src -match 'const\s+PULSE_FRAME_COUNT\s*=\s*4') 'pulse frame count constant missing'
Assert ($src -match 'PULSE_IDS\s*=\s*\[') 'pulse id list missing'
Assert ($src -match 'drawHeartPulse\(dc,\s*cx,\s*cy\)') 'HR icon not using pulse frames'
Assert ($src -match 'drawBitmap\(cx\s*-\s*12,\s*cy\s*-\s*12') 'pulse frame not centred on 24x24 cell'
Assert ($src -match '_hr\s*>\s*0.*_animFrame|_animFrame.*_hr\s*>\s*0') 'frame advance not guarded by HR availability'
Assert ($src -match 'metric\s*==\s*METRIC_HR.*drawHeartPulse|drawHeartPulse.*METRIC_HR') 'pulse not limited to HR metric'
```

- [x] **Step 2: Run test to verify it fails**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL with `pulse frame count constant missing`.

- [x] **Step 3: Add the pulse constants and id list**

In `source/FR165WatchView.mc`, add `const PULSE_FRAME_COUNT = 4` and `PULSE_IDS` containing `Rez.Drawables.Pulse0` through `Rez.Drawables.Pulse3`.

- [x] **Step 4: Implement the pulse draw**

In `source/FR165WatchView.mc`, implement `drawHeartPulse(dc as Graphics.Dc, cx as Number, cy as Number) as Void` to draw `PULSE_IDS[_animFrame]` with `dc.drawBitmap(cx - 12, cy - 12, bmp)` and fall back to the existing vector heart on resource failure. Change the `METRIC_HR` branch of `drawMetricIcon()` to call it.

- [x] **Step 5: Implement the guarded frame advance**

In `source/FR165WatchView.mc`, advance `_animFrame = (_animFrame + 1) % PULSE_FRAME_COUNT` only when `_animationTick` is true, the metric is `METRIC_HR`, and `_hr > 0`.

- [x] **Step 6: Run test to verify it passes**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 7: Checkpoint**

```powershell
Copy-Item source\FR165WatchView.mc,tools\check-ui-refresh.ps1 -Destination "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint" -Force
```

---

### Task 4: Verify, document, and reinstall

**Files:**
- Modify: `docs/ui-refresh-verification.md`
- Modify: `.superpowers/sdd/2026-11-23-mockup-layout-match/progress.md`
- Generate: `docs/preview.png`
- Generate: `bin/FR165ResourceWatch.prg`, `bin/FR165ResourceWatch_fr165m.prg`

**Interfaces:**
- Consumes: completed implementation from Tasks 1–3.

- [x] **Step 1: Run the full harness**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 2: Build both products**

```powershell
$sdk = "C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin"
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165  -o bin\FR165ResourceWatch.prg       -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165 build failed" }
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165m build failed" }
```

Expected: two `BUILD SUCCESSFUL`, no warnings. Record sizes and SHA-256 hashes.

- [x] **Step 3: Capture four animation frames in the simulator**

Deploy `bin\FR165ResourceWatch.prg` to `fr165`, then capture 10 client screenshots at roughly 120 ms intervals. Crop the face from `client.png` at `(87, 231)` to 390×390. Compare the heart-icon region around `(97, 242)`; select four captures with distinct heart-region bitmaps and verify the rest of the face is unchanged apart from the 1 Hz clock. Save frame 0 as `docs/preview.png`.

Expected: four distinct heart frames; no change to values, icons, bars, date, or ring.

- [x] **Step 4: Update records**

In `docs/ui-refresh-verification.md`, add a `Pixel heart animation` section with the frame design, 300 ms cadence, awake/HR guards, simulator frame evidence, new PRG sizes and hashes, and install status. Append the same facts plus installation result to `.superpowers/sdd/2026-11-23-mockup-layout-match/progress.md`.

- [ ] **Step 5: Reinstall and verify the hash**

```powershell
powershell -ExecutionPolicy Bypass -File "$env:TEMP\opencode\watch-install2.ps1"
```

Expected: `VERIFIED: hashes match - install OK`. The watch must be connected as `Forerunner 165` in MTP first.

- [x] **Step 6: Final checkpoint**

```powershell
Copy-Item docs\ui-refresh-verification.md,docs\preview.png,bin\FR165ResourceWatch.prg,bin\FR165ResourceWatch_fr165m.prg -Destination "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint" -Force
```
