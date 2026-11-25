# Battery Percent Per-Glyph Advance Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stop clipping the battery `%` by giving it its own 18 px cell and advance, and slightly tune the binary edge diffusion, without changing the Mockup A layout or pretending the FR165 has true anti-aliasing.

**Architecture:** Three references agree that `%` is wider than a digit and must never be squeezed into a digit-width cell:

- `victorpaul/garmin-watchFace`: `eua20.fnt` has `%` `width=15`, `xadvance=18`.
- `krasimir/kago`: `Montserrat_22.fnt` has `%` `width=18`, `xadvance=19`; `KagoView.mc` positions text with `dc.getTextDimensions()`.
- `fevieira27/MoveToBeActive`: positions text with `dc.getTextWidthInPixels()` and explicit offsets.

Keep the existing Chrome PNG atlas and Floyd–Steinberg binary diffusion. Add one exception (`LgPct`, 18 px) and one measured-width helper used by both drawing and centring. The PowerShell harness pins the constants, the PNG geometry and the diffusion behaviour.

**Tech Stack:** Monkey C / Connect IQ SDK 9.3.0, API 5.2, PowerShell harness, headless Chrome glyph generator, CIQ simulator.

**Spec:** `docs/superpowers/specs/2026-11-25-battery-percent-per-glyph-advance-design.md` (approved; 16→18 px and kago reference approved by user).

## Global Constraints

- Version stays `1.1.0`; this is a same-version build revision.
- Keep Mockup A layout: `BG_*`, `RING_RADIUS` 183, angles `100/179/280/294/381`, 12 ticks (`d += 30`), bar width 15 / gap 11, `CARD_FOOT_Y = 289`, compact `NOV 23`, data sources, settings keys/storage, day rollover, cm→m conversion, HR sampling and AOD blank clear.
- Keep themes unchanged: Midnight Cyan, Sunset Amber, Aurora Green `0x123F35`/`0x0C2E29`/`0x071C1A`/`0x030B0B`; accent/colon/pulse `0x7EF7B0`; text ink `0xF2FAFC`.
- Keep clock runs `H0..H23` / `M00..M59` at 93×58, `RUN_CELL_W = 93`, `COLON_SLOT = 20`, `CX = 195`, `TINY_ADVANCE = 9`, `VALUE_ADV_DIGITS`, and every other `Lg*` cell at 12×14 with `LARGE_ADVANCE = 12`. Only `LgPct` becomes 18×14 with `LARGE_PCT_ADV = 18`.
- Keep pixel animation low-cost, awake-only, HR-only, 300 ms cadence.
- Keep alpha binary (0/255). The `+0.06` bias tunes thresholding only; it does **not** add grey levels. Never claim true anti-aliasing.
- Both `fr165` and `fr165m` must report `BUILD SUCCESSFUL` with no warnings.
- No local Git repo and no `git`/`gh` binary: record task completion in `.superpowers/sdd/2026-11-25-battery-percent/progress.md` instead of committing.
- GitHub publish stays skipped unless the user explicitly asks; PATs stay in memory only and must be revoked after use.

## Review Focus

- `LgPct.png` must contain the full 15 px source ink with at least 2 px clearance to the right edge of its 18 px cell; the old 12 px cell clipped ~3 px.
- The centring arithmetic and low-battery underline must use the same measured width as the glyph cursor, otherwise the label or rule drifts by 6 px.
- The diffusion bias must not push edge pixels into partial alpha or erase the transparent/opaque extremes.
- Neither target build may warn; a stale simulator PRG would hide the fix, so capture/measure after `monkeydo` deploys the new build.

---

### Task 1: RED harness for per-glyph advance and edge bias

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: `source/FR165WatchView.mc`, `tools/makeglyphs.ps1`, `tools/glyph-alpha.ps1`, `resources/drawables/LgPct.png`.
- Produces: assertions that fail until Task 2 changes source, generator and helper.

- [x] **Step 1: Add source assertions for the new metric API**

  Inside the existing enlarged-glyph block (after `Assert ($src -match 'iconW\s*=\s*19')`), add:

  - `Assert ($src -match 'const\s+LARGE_PCT_ADV\s*=\s*18') 'large percent advance not 18'`
  - `Assert ($src -match 'function\s+largeAdv\(ch\s+as\s+String\)\s+as\s+Number') 'largeAdv missing'`
  - `Assert ($src -match 'function\s+measureLargeText\(text\s+as\s+String\)\s+as\s+Number') 'measureLargeText missing'`
  - Extract both method bodies with the existing `Get-MethodBody` helper and assert:
    - `largeAdv` body matches `LARGE_PCT_ADV` and `LARGE_ADVANCE`.
    - `measureLargeText` body matches `largeAdv`.
    - `drawLargeTinyText` body matches `measureLargeText(text)` and `largeAdv(`, and does **not** match `n \* LARGE_ADVANCE`.
    - `drawHeader` body matches `measureLargeText(label)` and does **not** match `label\.length\(\) \* LARGE_ADVANCE`.

  Keep the existing `Assert ($src -match 'const\s+LARGE_ADVANCE\s*=\s*12')`; it must not be replaced by 18.

- [x] **Step 2: Add generator and PNG assertions for `LgPct`**

  Add:

  - `Assert ($glyphGen -match "largeChars\[\$i\] -eq '%'") 'large generator has no percent-width exception'`
  - `Assert-InkBox 'LgPct' 14 11 18 14` (reuse the existing helper; it checks the real PNG cell and binary alpha). Cell sizes for `LgA`/`Lg0` (12×14) and `LgPct` (18×14) are checked from the generated PNGs. Both source-text assertions for literal `-W 12 -H 14` and `-W 18 -H 14` were rejected because the implementation passes a `$cellW` variable; the generated PNG is the stronger contract.
  - Use `Get-InkBox 'LgPct'` and assert `($pctCellW - 1 - $pctBox.maxX) -ge 2` with `$pctCellW = 18` and message `LgPct ink touches the 18 px cell edge` (the `-1` accounts for zero-based pixel columns).
  - Keep `Assert-InkBox 'LgA' 11 12 12 14` and `Assert-InkBox 'Lg0' 9 12 12 14` unchanged.

- [x] **Step 3: Add diffusion-bias assertions**

  In `Assert-ErrorDiffusedAlpha`, read `tools/glyph-alpha.ps1` and assert:

  - It declares `[double]$Bias = 0.06` (a named parameter, not a magic literal in the threshold).
  - The threshold expression references `$Bias`.

  Keep the existing `partial -eq 0`, transparent-column and opaque-column checks. Widen the coverage range only if the observed biased gradient count falls outside 110..146; expected count is 130–132 out of 256. Do not change the binary-only requirement.

- [x] **Step 4: Run the harness to verify RED**

  Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`

  Expected: FAIL with `large percent advance not 18` (or the first new assertion reached). This is the correct missing-feature failure; do not implement Task 2 before seeing it.

- [x] **Step 5: Record RED in the ledger**

  Create `.superpowers/sdd/2026-11-25-battery-percent/progress.md` with the command, observed failure, and the reference finding: `%` is 15–18 px wide in both reference atlases and must not share the 12 px digit cell.

### Task 2: GREEN implementation of per-glyph advance and tuned diffusion

**Files:**
- Modify: `tools/glyph-alpha.ps1`
- Modify: `tools/makeglyphs.ps1`
- Modify: `source/FR165WatchView.mc`
- Modify: `resources/drawables/LgPct.png` (regenerated)
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: Task 1 assertions.
- Produces: `LARGE_PCT_ADV`, `largeAdv()`, `measureLargeText()`, 18×14 `LgPct.png`, biased binary diffusion.

- [x] **Step 1: Add the named diffusion bias**

  In `Convert-ErrorDiffusedAlpha`, change the signature to `param([System.Drawing.Bitmap]$Bitmap, [double]$Bias = 0.06)` and threshold on `($value + $Bias) -ge 0.5`. Keep the four Floyd–Steinberg fractions (7/16, 3/16, 5/16, 1/16) and the `0`/`255` write unchanged. Update the header comment to say this is a coverage bias, not grey output.

- [x] **Step 2: Give `LgPct` its own cell**

  In the large-glyph loop of `tools/makeglyphs.ps1`, set `$cellW = if ($largeChars[$i] -eq '%') { 18 } else { 12 }` and pass `-W $cellW -H 14` to `Save-ChromeGlyph`. Leave `$largeFontCss = '700 13px system-ui'`, `StepCss 12`, `TopCss 8`, `ScaleX 0.98`, `$largeBaseY` and `NextPenX` unchanged. Update the loop comment to cite the reference `xadvance` exception.

- [x] **Step 3: Regenerate glyphs**

  Run: `powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1`

  Expected: generation completes; `LgPct.png` is 18×14 and its ink box is ~15 px wide with right clearance ≥2 px. All other sprite sizes stay unchanged.

- [x] **Step 4: Add the measured-width helpers in the view**

  Next to `LARGE_ADVANCE`, add `const LARGE_PCT_ADV = 18` and update the atlas comment to say all large glyphs are 12×14 except `%`, which is 18×14.

  Add:

  - `private function largeAdv(ch as String) as Number` — return `LARGE_PCT_ADV` when `ch.equals("%")`, otherwise `LARGE_ADVANCE`.
  - `private function measureLargeText(text as String) as Number` — loop over characters, accumulate `largeAdv(ch)`, then return `total - 1` (preserving the existing `-1` trailing-gap convention).

  Rewrite `drawLargeTinyText()` to use `var totalW = measureLargeText(text)`, `var start = centered ? (x - (totalW / 2)) : x`, and a cursor that advances by `largeAdv(ch)` after each `drawBitmap`. Keep `cy - 7` and the missing-glyph `try/catch`.

  Rewrite `drawHeader()` to compute `var textW = measureLargeText(label)` so the low-battery rule still ends with the `%` ink. Leave `iconW = 19`, `gap = 4`, `batteryPct = _battery.toNumber()` and the `<= 20` threshold unchanged.

- [x] **Step 5: Run the harness GREEN and parser checks**

  Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`

  Expected: `UI refresh checks PASS`.

  Also parse-check both scripts (`[System.Management.Automation.Language.Parser]::ParseFile`) and require 0 errors for `tools\check-ui-refresh.ps1` and `tools\makeglyphs.ps1`.

- [x] **Step 6: Record GREEN in the ledger**

  Append the failing→passing transition and the measured `LgPct` ink box to `.superpowers/sdd/2026-11-25-battery-percent/progress.md`.

### Task 3: Rebuild both targets and verify the simulator

**Files:**
- Modify: `.superpowers/sdd/2026-11-25-battery-percent/progress.md`
- Modify: `docs/ui-refresh-verification.md`
- Test: two `monkeyc.bat` builds and a simulator capture

**Interfaces:**
- Consumes: GREEN glyph PNGs and view source.
- Produces: fresh PRGs, hashes, simulator evidence.

- [x] **Step 1: Build `fr165`**

  From the SDK bin directory, run:

  `monkeyc.bat -f monkey.jungle -d fr165 -o bin\FR165ResourceWatch.prg -y developer_key.der -w -l 1`

  Expected: `BUILD SUCCESSFUL`, no warnings. Record size and SHA-256.

- [x] **Step 2: Build `fr165m`**

  Run:

  `monkeyc.bat -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1`

  Expected: `BUILD SUCCESSFUL`, no warnings. Record size and SHA-256.

- [x] **Step 3: Deploy to the simulator and capture after it renders**

  Run `monkeydo.bat "$root\bin\FR165ResourceWatch.prg" fr165`, wait until the centre pixel shows the radial background (a fresh simulator can be white for ~20 s), then capture with the existing `capture_face.ps1` / `capture_frames.ps1` helper into `C:\Users\ASUS\AppData\Local\Temp\opencode\cap\battery-pct`.

  If the simulator process is not running, start it before `monkeydo` and do not claim verification from the PNG atlas alone.

- [x] **Step 4: Measure the rendered battery label**

  For a known battery value, compute the expected `%` cell origin from `CX = 195`, `iconW = 19`, `gap = 4`, `LARGE_ADVANCE = 12` and `LARGE_PCT_ADV = 18`. Measure the bright-ink box of that cell in the capture and confirm the rightmost ink is at least 2 px before the cell edge and that no ink is cut off at the cell boundary. Record the measured box; do not rely on visual judgement alone.

- [x] **Step 5: Record build/install status**

  Add a new section to `docs/ui-refresh-verification.md` with both hashes, sizes, harness output and simulator measurement. Keep install status `BLOCKED — built but not installed` unless MTP install prints `VERIFIED: hashes match - install OK`. The last known installed hash is `CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A`.

### Task 4: Final documentation sweep

**Files:**
- Modify: `README.md`
- Modify: `docs/ui-refresh-verification.md`
- Modify: `docs/superpowers/plans/2026-11-25-battery-percent-per-glyph-advance.md`
- Modify: `.superpowers/sdd/2026-11-25-battery-percent/progress.md`

- [x] **Step 1: Update user-facing status**

  In `README.md`, keep the `error diffusion` description but state explicitly that `%` uses its own 18 px advance and that edges are 1-bit tuned, not true anti-aliased. Keep the `version `1.1.0` builds are larger` sentence required by the harness.

- [x] **Step 2: Mark plan tasks complete**

  Change every `- [ ]` in this plan to `- [x]` only after the corresponding command output is recorded. Do not mark Task 3 complete if either build warns or the simulator was not captured.

- [x] **Step 3: Final harness re-run**

  Re-run `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` after all doc edits; expected `UI refresh checks PASS`. Report the final hashes, install status and any remaining blocker to the user in Bahasa Indonesia.

**Execution outcome:** all steps passed. The watch reappeared over MTP during
Task 4, so the `fr165` PRG was installed and copy-back verified:
`VERIFIED: hashes match - install OK` with hash
`7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4`. Publish
remains skipped because it was not explicitly requested.
