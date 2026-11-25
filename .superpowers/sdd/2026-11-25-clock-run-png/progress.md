# SDD ledger — plan: docs/superpowers/plans/2026-11-25-clock-run-png.md

Setup: Ruling: no local git repo or git binary exists; using the existing working tree and this manual ledger instead of worktree/commit scripts — cost: no per-task commits, recovery relies on the ledger and files.
Pre-flight: Task 1 ↔ Task 2: Task 1 asserts H0/H23/M00/M59 generator/XML/sprites that Task 2 produces; RED is expected until Task 2. Ruling: keep Task 1 RED until Task 2 lands, then complete it with Task 3.
Pre-flight: Task 2 ↔ Task 3: Task 2 produces `Rez.Drawables.H0`..`H23` and `M00`..`M59`; Task 3 consumes those exact IDs. Ruling: use the plan's exact names.
Pre-flight: Task 3 ↔ Task 1: Task 1 asserts `RUN_CELL_W`, `HOUR_IDS`, `MIN_IDS`, `drawClockRun`; Task 3 produces them. Ruling: use the plan's exact names.
Task 1: Ruling: the plan expected RED `hour run generator missing`, but source assertions were placed earlier, so the observed RED is `RUN_CELL_W not 93` — still the intended missing-feature failure, so continue rather than reordering the harness.
Task 1: RED observed: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → `RUN_CELL_W not 93`.
Task 2: Ruling: `Save-ChromeRun` measured ink with `minX = 999`, but 140 px steps put later windows beyond x999, producing a false 182 px ink for H6. Changed the seed to `[int]::MaxValue`; measured max ink is 89 px, so the 93 px cell leaves >=2 px per side — the plan's geometry is unchanged.
Task 2: Generator emitted 24 H runs + 60 M runs at 93x58, alpha 0/255; old digit0..digit9 PNGs deleted; drawables.xml declares the 84 new IDs. Harness RED moved to `RUN_CELL_W not 93` as planned.
Task 3: Ruling: two legacy harness assertions pinned `trackedWidth(hh, track)` and `hW + colon + mW`; replaced with fixed-cell invariants (`2 * RUN_CELL_W + COLON_SLOT` and unchanged `x0 = CX - totalW/2`). Existing `x0` centring assertion kept because the new geometry still uses it.
Task 3: GREEN: `UI refresh checks PASS` with 84 run IDs, `drawClockRun` bounds check, 12-hour midnight → H12, `%02d` minutes, and fallback drawText. Added explicit review-focus assertions for hour/minute run dispatch; harness still PASS.
Task 4: Both builds `BUILD SUCCESSFUL`, no warnings; fr165/fr165m 683,548 bytes, hashes E0BE46A9…/E56825F9…. Ruling: MTP install attempt printed `Forerunner 165 not found in MTP`; status is BLOCKED, not installed, and docs say the earlier CA26595B… build remains on the watch — cost: wearer must connect the watch and copy the new PRG to see the fix.
