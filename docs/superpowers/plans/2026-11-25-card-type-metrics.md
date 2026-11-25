# Card Type Metrics And Spacing Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove measured HR/distance value collisions by using raster-derived glyph advances and a lower foot row, without changing the Mockup A design or adding font assets.

**Architecture:** Keep the existing Chrome-rendered PNG glyphs and Floyd–Steinberg diffusion. Replace the hand-guessed `valueAdv()` numbers with advances derived from the generated glyph ink boxes, keep value ink at `y263`, and move the card foot row from `y285` to `y289`. The PowerShell harness pins both the constants and the geometry derived from the PNGs.

**Tech Stack:** Monkey C / Connect IQ SDK 9.3.0, API 5.2, PowerShell harness, headless Chrome glyph generator, CIQ simulator.

**Spec:** `docs/superpowers/specs/2026-11-25-card-type-metrics-design.md`

## Global Constraints

- Version stays `1.1.0`; this is a same-version build revision.
- Keep the Mockup A layout, radial backgrounds, `BG_*` geometry, `RING_RADIUS` 183, angles `100/179/280/294/381`, 12-tick `d += 30`, bar width 15 / gap 11, compact `NOV 23`, data sources, settings keys, day rollover, cm→m conversion, HR sampling and AOD blank clear.
- Keep themes unchanged: Midnight Cyan, Sunset Amber, Aurora Green `0x123F35`/`0x0C2E29`/`0x071C1A`/`0x030B0B`; accent/colon/pulse `0x7EF7B0`; text ink `0xF2FAFC`.
- Keep clock runs `H0..H23` / `M00..M59` at 93×58, `RUN_CELL_W = 93`, `LARGE_ADVANCE = 12`, and all other cell sizes/advances unchanged.
- Keep pixel animation low-cost, awake-only, HR-only, 300 ms cadence.
- Keep Floyd–Steinberg binary diffusion unchanged; do not claim true greys on the FR165 panel.
- Both `fr165` and `fr165m` must report `BUILD SUCCESSFUL` with no warnings.
- No local Git repo and no `git`/`gh` binary: record task completion in `.superpowers/sdd/2026-11-25-card-type-metrics/progress.md` instead of committing.
- GitHub publish stays skipped unless the user explicitly asks; PATs stay in memory only and must be revoked after use.

## Review Focus

- A value glyph whose ink is wider than its advance still collides with the next glyph — harness derives each glyph's advance from its PNG ink box and requires at least 2 px from the rightmost ink pixel to the next cell start.
- The HR sparkline still touches a three-digit HR value — harness pins `CARD_FOOT_Y = 289` and computes the value/foot ink gap from `VALUE_INK_OFFSET`, glyph ink rows, and sparkline pen width.
- The distance unit `KM` still touches the value — harness applies the same gap computation to tiny glyph ink rows.
- A missing or renamed glyph PNG silently falls back to `drawText` and changes metrics — harness keeps the existing drawable declarations and binary-alpha checks for all value/tiny glyphs.
- The build succeeds but the simulator still shows the old layout — verification captures the simulator with the new PRG and measures that value and foot ink share no row.

---

### Task 1: RED harness for measured advances and foot geometry

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: `resources/drawables/Val*.png`, `resources/drawables/Gl*.png`, `source/FR165WatchView.mc`.
- Produces: assertions that fail until Task 2 changes the source constants.

- [ ] **Step 1: Add source-constant assertions**

Replace the old `Assert ($src -match 'CARD_FOOT_Y\s*=\s*285') ...` line with an assertion that `CARD_FOOT_Y` is `289`. Add assertions that `const VALUE_ADV_DIGITS` exists with exactly `[15, 12, 14, 14, 16, 14, 16, 15, 15, 15]`, and that `valueAdv()` returns `6` for comma, `7` for dot, `17` for `K` and `Y`, `14` for `E`, `15` for `S`, `10` for dash, `19` for `N`, `20` for `O`, and `22` for `%`.

- [ ] **Step 2: Add PNG-derived advance assertions**

Add a PowerShell map from each value character to its expected advance and to its `Val*` PNG name. For every entry, measure the PNG's rightmost opaque pixel `maxX` and assert `advance - maxX >= 2`. Use the exact characters `0..9, , . K - Y E S N O %`.

- [ ] **Step 3: Add value/foot gap assertions**

Measure `GlK` and `GlM` ink rows, then assert that the gap between `CARD_VALUE_Y - VALUE_INK_OFFSET + 19` and `CARD_FOOT_Y - 6 + measuredTinyInkMinY` is at least 3 rows. Assert the sparkline begin row `CARD_FOOT_Y - 5` is at least 3 rows below the value ink bottom, accounting for pen width 2.

- [ ] **Step 4: Run the harness to verify RED**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: FAIL on the first new assertion (`card foot Y not 289`); this is the correct missing-feature failure.

- [ ] **Step 5: Record RED in the ledger**

Create `.superpowers/sdd/2026-11-25-card-type-metrics/progress.md` with the failing command, observed failure, and the decision to use measured advances plus a lowered foot row.

### Task 2: Implement measured advances and footer spacing

**Files:**
- Modify: `source/FR165WatchView.mc:38-42`, `source/FR165WatchView.mc:909-916`
- Modify: `tools/makeglyphs.ps1:208-218` (measured-width report only)
- Test: `tools/check-ui-refresh.ps1`

**Interfaces:**
- Consumes: Task 1 assertions; existing `valueId(ch)`, `drawValueText()`, `drawTinyText()`, `drawSparkline()` signatures.
- Produces: `VALUE_ADV_DIGITS`, updated `valueAdv(ch) as Number`, `CARD_FOOT_Y = 289`.

- [ ] **Step 1: Change the foot row**

Set `const CARD_FOOT_Y = 289` and update its comment to state that the value ink ends at y280 and the foot ink starts at y284. Leave `CARD_ICON_Y = 242` and `CARD_VALUE_Y = 263` unchanged.

- [ ] **Step 2: Add the measured digit advance table**

Add `const VALUE_ADV_DIGITS = [15, 12, 14, 14, 16, 14, 16, 15, 15, 15];` next to `VALUE_IDS`. Do not change `VALUE_IDS` or the value cell size.

- [ ] **Step 3: Rewrite `valueAdv(ch as String) as Number`**

Keep the signature and call sites. Return the Task 1 constants for comma, dot, `K`, dash, `%`, and the extra letters `Y/E/S/N/O`; return `VALUE_ADV_DIGITS[d]` for digits after the existing `ch.toNumber()` check; keep a conservative `return 14;` fallback. Update the surrounding comment to say the advances are measured from the Chrome raster's ink boxes with at least 1 px clearance.

- [ ] **Step 4: Report generated glyph widths**

Immediately after the `Val*` generation loop in `tools/makeglyphs.ps1`, write one `Write-Host` line containing the measured ink width of each `Val*` sprite. Do not change glyph dimensions, rendering, or diffusion.

- [ ] **Step 5: Run the harness to verify GREEN**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [ ] **Step 6: Record GREEN in the ledger**

Append the passing command/output and the exact changed constants to `.superpowers/sdd/2026-11-25-card-type-metrics/progress.md`.

### Task 3: Build, simulator measurement and docs

**Files:**
- Modify: `README.md`, `docs/ui-refresh-verification.md`
- Test: `tools/check-ui-refresh.ps1`, simulator capture scripts in `%TEMP%\opencode\cap`

**Interfaces:**
- Consumes: Task 2 source and regenerated glyphs.
- Produces: final PRG hashes and documented install status.

- [ ] **Step 1: Rebuild both targets**

Run from the project root with the SDK 9.3.0 `bin` directory on PATH:
`monkeyc.bat -f monkey.jungle -d fr165 -o bin\FR165ResourceWatch.prg -y developer_key.der -w -l 1`
then the same command with `-d fr165m -o bin\FR165ResourceWatch_fr165m.prg`.
Expected: both `BUILD SUCCESSFUL`, no warnings.

- [ ] **Step 2: Capture the new PRG in the simulator**

Run `powershell -ExecutionPolicy Bypass -File "$env:TEMP\opencode\cap\capture_face.ps1"`, then `capture_frames.ps1 -Count 1 -OutDir "$env:TEMP\opencode\cap\cardmetrics"`. Expected: one frame captured with the new PRG loaded.

- [ ] **Step 3: Measure HR and distance rows**

Using the capture, measure bright ink rows in the HR card (`x70..155,y250..300`) and distance card (`x150..240,y250..300`), separating value rows from foot rows. Expected: value ink ends at `y280`; sparkline/KM ink begins at or below `y283`; no shared row.

- [ ] **Step 4: Hash the artifacts**

Run `Get-FileHash bin\FR165ResourceWatch.prg,bin\FR165ResourceWatch_fr165m.prg -Algorithm SHA256`. Record both sizes and hashes.

- [ ] **Step 5: Update user-facing docs**

In `README.md` and `docs/ui-refresh-verification.md`, replace the previous build hashes/sizes with the new ones, describe the measured value advances and `CARD_FOOT_Y = 289`, and keep the install status explicitly `BLOCKED — built but not installed` unless the watch is actually connected and hash-verified.

- [ ] **Step 6: Final harness and ledger**

Rerun `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`; expected `UI refresh checks PASS`. Append build results, hashes, simulator row measurements, and install status to `.superpowers/sdd/2026-11-25-card-type-metrics/progress.md`.
