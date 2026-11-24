# Mockup A Full Layout Match — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reposition every element of the FR165 watch face to Mockup A's top-to-bottom proportions on the 390×390 screen, and match the steps/distance icon glyphs, without touching data, settings, persistence, or AOD behaviour.

**Architecture:** All layout is driven by a small set of `const` Y/X values and a few draw-call arguments in `source/FR165WatchView.mc`. The fix is a coordinated constant remap (scale mockup 292→390 by 1.336) plus two icon-body replacements. The finish (radial asset, cyan accents, conic ring, 12 ticks) already matches and is left untouched. Verification is the existing PowerShell assertion harness (`tools/check-ui-refresh.ps1`), dual `monkeyc` builds, and a simulator row-band capture.

**Tech Stack:** Monkey C (Connect IQ SDK 9.3.0 / API 5.2), PowerShell harness, `monkeyc.bat` / `simulator.exe` / `monkeydo.bat`.

**Spec:** `docs/superpowers/specs/2026-11-23-mockup-layout-match-design.md`

## Global Constraints

- Target devices `fr165` and `fr165m`; both PRGs must build with no warnings.
- Do NOT change data sources, settings keys, storage/persistence, day rollover, cm→m distance conversion, HR sampling, AOD blank clear, or version `1.0.3`.
- Do NOT change the radial background asset, `BG_*` constants, ring lane angles (`RING_A0/A1/GAP0/GAP1/B1`), `RING_RADIUS` 183, or the 12-tick loop.
- Clock digit glyphs unchanged (`DIGIT_ADVANCE` 67, 71 px ink ≈ mockup 73 px).
- Bar width stays 15; compact date text stays `MON DD` form (`NOV 23`).
- No git repo / git executable exists: replace every "commit" step with a ledger entry in `.superpowers/sdd/2026-11-23-mockup-exact-match/progress.md` and a checkpoint copy to `C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint`.
- SDK bin: `C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin`.
- Build commands (run from `FR165ResourceWatch`):
  - `monkeyc.bat -f monkey.jungle -d fr165 -o bin\FR165ResourceWatch.prg -y developer_key.der -w -l 1`
  - `monkeyc.bat -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1`

## Review Focus

- One- vs two-digit hour at the new `TIME_CY`: clock must stay horizontally centred (existing `trackedWidth`/`totalW`/`x0` assertions stay green).
- Card values at `FONT_SMALL` with new x spacing 97/195/293: longest strings (`12.4K`, `9,999`, `5.24`) must not collide with neighbours or the ring.
- Compact date at `DATE_Y` 363 near the bezel: `NOV 23` must fit inside the safe area (existing compact-date assertion stays green).
- HR sparkline / unit foot repositioned to `CARD_FOOT_Y` 285 must remain inside the ring lane.
- AOD blank clear and seven-day persistence unchanged (existing harness + clean build prove no regression).

---

### Task 1: Remap vertical rhythm, card x, value font, and bar geometry

**Files:**
- Modify: `source/FR165WatchView.mc:28-38` (layout constants), `:157-159` (card x calls), `:643` (value font), `:807` (bar gap)
- Test: `tools/check-ui-refresh.ps1:89-91` (update invariants + add layout assertions)

**Interfaces:**
- Consumes: existing `drawDataCard(dc, x, metric, large, showFoot)`, `drawWeekChart(dc)`, `drawClock(dc)`, `drawHeader(dc)`, `drawDate(dc)` — signatures unchanged.
- Produces: new constant values consumed by Task 3's simulator row-band check: `BATTERY_Y=64`, `TIME_CY=142`, `CARD_ICON_Y=236`, `CARD_VALUE_Y=263`, `CARD_FOOT_Y=285`, `BAR_BASE_Y=339`, `BAR_MAX_H=56`, `DATE_Y=363`; card x `97 / CX / 293`; bar `gap=11`.

- [ ] **Step 1: Update the harness to expect the new layout (RED)**

In `tools/check-ui-refresh.ps1`, replace the two carried-invariant assertions (lines 90-91) and add the new layout block:

```powershell
# Layout match: Mockup A proportions scaled 292 -> 390.
Assert ($src -match 'BATTERY_Y\s*=\s*64') 'battery Y not 64'
Assert ($src -match 'TIME_CY\s*=\s*142') 'clock centre Y not 142'
Assert ($src -match 'CARD_ICON_Y\s*=\s*236') 'card icon Y not 236'
Assert ($src -match 'CARD_VALUE_Y\s*=\s*263') 'card value Y not 263'
Assert ($src -match 'CARD_FOOT_Y\s*=\s*285') 'card foot Y not 285'
Assert ($src -match 'BAR_BASE_Y\s*=\s*339') 'bar baseline not 339'
Assert ($src -match 'BAR_MAX_H\s*=\s*56') 'bar max height not 56'
Assert ($src -match 'DATE_Y\s*=\s*363') 'date Y not 363'
Assert ($src -match 'drawDataCard\(dc,\s*97,\s*_leftMetric') 'left card x not 97'
Assert ($src -match 'drawDataCard\(dc,\s*293,\s*_rightMetric') 'right card x not 293'
Assert ($src -match 'var\s+valueFont\s*=\s*Graphics\.FONT_SMALL') 'card value font not uniform FONT_SMALL'
Assert ($src -match 'var\s+gap\s*=\s*11') 'bar gap not 11'
```

- [ ] **Step 2: Run harness to verify it fails**

Run: `powershell -File tools\check-ui-refresh.ps1`
Expected: FAIL on `battery Y not 64` (source still has old values).

- [ ] **Step 3: Apply the constant remap and call changes**

In `source/FR165WatchView.mc` set:
- `TIME_CY = 142`, `BATTERY_Y = 64`, `BAR_BASE_Y = 339`, `BAR_MAX_H = 56`, `DATE_Y = 363`
- `CARD_ICON_Y = 236`, `CARD_VALUE_Y = 263`, `CARD_FOOT_Y = 285`
- `onUpdate` card calls: `drawDataCard(dc, 97, _leftMetric, true, true)`, `drawDataCard(dc, CX, _centerMetric, false, false)`, `drawDataCard(dc, 293, _rightMetric, true, true)`
- `drawDataCard`: `var valueFont = Graphics.FONT_SMALL;` (drop the `large ?` split; `large` param stays in the signature)
- `drawWeekChart`: `var gap = 11;`

Update the inline comments on these constants to state the Mockup-A scaled positions.

- [ ] **Step 4: Run harness to verify it passes**

Run: `powershell -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [ ] **Step 5: Dual build**

Run both build commands. Expected: `BUILD SUCCESSFUL` for `fr165` and `fr165m`, no warnings.

- [ ] **Step 6: Ledger + checkpoint**

Append a Task 1 entry to `progress.md`; copy `source/FR165WatchView.mc`, `tools/check-ui-refresh.ps1`, and both PRGs to the checkpoint dir.

---

### Task 2: Match steps and distance icon glyphs to the mockup

**Files:**
- Modify: `source/FR165WatchView.mc:293-310` (replace `drawFootprint`/`drawPin` bodies), `:665-667` (icon dispatch + heart size)
- Test: `tools/check-ui-refresh.ps1` (add glyph assertions)

**Interfaces:**
- Consumes: `drawMetricIcon(dc, cx, cy, metric)` dispatch; `C_ACCENT`, `bgAt(x,y)`, `Graphics.Dc` drawing primitives.
- Produces: `drawStepsGlyph(dc, cx, cy)` (half-filled disc ≈ ◒) and `drawDistGlyph(dc, cx, cy)` (crosshair/target ≈ ⌖); heart drawn at size 12 (~24 px). Task 3's visual check expects cyan icons ~24 px at `CARD_ICON_Y=236`.

- [ ] **Step 1: Add glyph assertions (RED)**

Append to `tools/check-ui-refresh.ps1`:

```powershell
# Icon glyphs match Mockup A: steps half-disc, distance crosshair, heart ~24px.
Assert ($src -match 'function\s+drawStepsGlyph\(dc as Graphics\.Dc') 'drawStepsGlyph missing'
Assert ($src -match 'function\s+drawDistGlyph\(dc as Graphics\.Dc') 'drawDistGlyph missing'
Assert ($src -match 'drawStepsGlyph\(dc,\s*cx,\s*cy\)') 'steps dispatch not updated'
Assert ($src -match 'drawDistGlyph\(dc,\s*cx,\s*cy\)') 'distance dispatch not updated'
Assert ($src -match 'drawHeart\(dc,\s*cx,\s*cy,\s*12\)') 'heart size not 12'
Assert ($src -notmatch 'function\s+drawFootprint') 'old drawFootprint still present'
Assert ($src -notmatch 'function\s+drawPin') 'old drawPin still present'
```

- [ ] **Step 2: Run harness to verify it fails**

Run: `powershell -File tools\check-ui-refresh.ps1`
Expected: FAIL on `drawStepsGlyph missing`.

- [ ] **Step 3: Replace the two icon bodies and dispatch**

Replace `drawFootprint` (293-300) with `drawStepsGlyph` — a left-half-filled disc (mockup ◒), radius 11:

```monkeyc
//! Steps: a half-filled disc (mockup ◒). Left half solid, full outline.
private function drawStepsGlyph(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
    dc.setColor(C_ACCENT, Graphics.COLOR_TRANSPARENT);
    dc.fillCircle(cx, cy, 11);
    dc.setColor(bgAt(cx + 5, cy), Graphics.COLOR_TRANSPARENT);
    dc.fillRectangle(cx, cy - 11, 11, 22);   // uncover the right half
    dc.setColor(C_ACCENT, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(2);
    dc.drawCircle(cx, cy, 11);
    dc.setPenWidth(1);
}
```

Replace `drawPin` (303-310) with `drawDistGlyph` — a crosshair/target (mockup ⌖), radius 10:

```monkeyc
//! Distance: a crosshair target (mockup ⌖). Ring, cross, centre dot.
private function drawDistGlyph(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
    dc.setColor(C_ACCENT, Graphics.COLOR_TRANSPARENT);
    dc.setPenWidth(2);
    dc.drawCircle(cx, cy, 10);
    dc.drawLine(cx - 13, cy, cx + 13, cy);
    dc.drawLine(cx, cy - 13, cx, cy + 13);
    dc.setPenWidth(1);
    dc.fillCircle(cx, cy, 2);
}
```

In `drawMetricIcon` (665-667): heart `drawHeart(dc, cx, cy, 12)`; steps `drawStepsGlyph(dc, cx, cy)`; distance `drawDistGlyph(dc, cx, cy)`. Leave CAL/FLOORS/ACTIVE dispatch unchanged.

- [ ] **Step 4: Run harness to verify it passes**

Run: `powershell -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [ ] **Step 5: Dual build**

Run both build commands. Expected: `BUILD SUCCESSFUL`, no warnings.

- [ ] **Step 6: Ledger + checkpoint**

Append a Task 2 entry; copy source, harness, and both PRGs to the checkpoint dir.

---

### Task 3: Visual verification, reinstall, and closeout

**Files:**
- Modify: `docs/preview.png` (regenerate), `docs/ui-refresh-verification.md`, `.superpowers/sdd/2026-11-23-mockup-exact-match/progress.md`
- Test: simulator row-band analysis (PowerShell + System.Drawing)

**Interfaces:**
- Consumes: final `bin/FR165ResourceWatch.prg` from Tasks 1-2; simulator capture flow `simulator.exe -t fr165` → `monkeydo.bat bin\FR165ResourceWatch.prg fr165` → crop `client.png` from `(87,231)` 390×390 via `C:\Users\ASUS\AppData\Local\Temp\opencode\cap.ps1`.
- Produces: updated `docs/preview.png`, verification record, reinstall hash proof.

- [ ] **Step 1: Capture the simulator and check row bands**

Deploy to simulator, crop to `docs/preview.png`. Run a row-band scan (bright/cyan pixel counts per row). Expected content bands near: battery y≈55-73, clock y≈102-182, card icons y≈224-248, card values y≈250-276, foot/spark y≈276-294, bars y≈283-339, date y≈354-372. Confirm nothing sits in the old top-crammed bands (y≈22-50 battery, y≈54-123 clock).

- [ ] **Step 2: Confirm icons and spacing visually**

Read `docs/preview.png`: heart left, half-disc steps centre, crosshair distance right, all cyan ~24 px; values uniform size; no overlap with ring/ticks; date inside bezel.

- [ ] **Step 3: Reinstall to the watch and hash-verify**

Copy `bin/FR165ResourceWatch.prg` to the connected `Forerunner 165` via MTP into `GARMIN\APPS`; copy back and compare SHA-256 to the local build. Expected: exact match. Record the hash.

- [ ] **Step 4: Update verification doc + ledger + checkpoint**

Record new hashes, build output, row-band evidence, and install proof in `docs/ui-refresh-verification.md` and `progress.md`. Copy final artifacts (source, harness, both PRGs, preview.png, verification doc) to the checkpoint dir.

- [ ] **Step 5: Tell the user to select the face**

Remind: on the watch, Settings → Watch Face → **FR165 Resource Face** to show the updated build.