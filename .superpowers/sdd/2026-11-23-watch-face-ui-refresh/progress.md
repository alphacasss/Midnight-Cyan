# SDD ledger — plan: docs/superpowers/plans/2026-11-23-watch-face-ui-refresh.md

Spec: docs/superpowers/specs/2026-11-23-watch-face-ui-refresh-design.md (read in full)
Environment: no git repository and no bash; `sdd-workspace` / `task-start` / `task-done` scripts cannot run. Manual workspace used.
Pre-flight: Task 6 consumes `drawArcBand` from Task 2 and `drawCardRail` from Task 4; signatures match. No conflict.
Ruling: no git/bash — use manual ledger and final checkpoint copy instead of per-task commits — cost: no fine-grained history, but all artifacts are preserved and verified at the end.
Ruling: source-text assertions are the RED gate because this Monkey C project has no unit-test runner; real verification is the dual `monkeyc` build plus simulator crop — cost: assertions are exact-value change detectors, while build/simulator catch actual breakage.
Task 1: Ruling: the inherited 8x8 Bayer matrix biased each 8-row tile column (worst mean error 2.69/255) because the tile repeats only vertically; replaced with an 8-phase column-shifted ordered dither so every column sees all phases — worst error now 0.50/255, matching the `< 1.0` intent and the spec's no-banding goal — cost: tiny change in dither texture, no extra asset or runtime cost.
Task 1: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; generator worst column mean error 0.50 < 1.0)
Task 2: Ruling: `endDeg`/`bEndDeg` are Floats but `drawArcBand` declares `endDeg as Number`; pass `.toNumber()` at the two halo call sites and update the guard assertions — cost: none, the solid stroke already used the same conversion.
Task 2: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; `monkeyc.bat -d fr165` → BUILD SUCCESSFUL)
Task 3: Ruling: the plan's inner-radius assertion expected a binary ternary, but the spec calls for three levels; corrected the assertion to the nested ternary used by the implementation — cost: none.
Task 3: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; `monkeyc.bat -d fr165` → BUILD SUCCESSFUL)
Task 4: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; `monkeyc.bat -d fr165` → BUILD SUCCESSFUL)
Task 5: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; `monkeyc.bat -d fr165` → BUILD SUCCESSFUL)
Task 6: Ruling: the Review Focus assertion for the HR fallback expected `_hrSeries.size() < 2` inline, but the code stores it in `n`; split into a size assertion plus `if (n < 2)` — cost: none.
Task 6: Ruling: the first simulator deployment was cancelled by a server restart; relaunched simulator and `monkeydo` with non-blocking `Start-Process`, then used the existing `cap.ps1` screen capture — cost: none.
Task 6: complete (tests: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; both `monkeyc.bat` builds → BUILD SUCCESSFUL; simulator crop → preview regenerated and opened; checkpoint copy → 7 files verified)
Final review: fresh general subagent completed; no Critical or Important findings; 5 Minor findings deferred.
Final: Ruling: 12/24-hour and AM/PM rules were set aside as unchanged by spec — a reasonable user gets the existing clock rules, which the spec explicitly preserved — cost: none; changing them would be scope creep.
Final: Ruling: AOD blank clear was set aside as unchanged — a reasonable user gets the same no-burn-in AOD behavior — cost: none.
Final: Ruling: settings menu, storage keys, weekly persistence and day rollover were set aside as out of scope — a reasonable user keeps existing on-device choices and history — cost: none.
Final: Ruling: distance cm→m conversion was set aside as unchanged — a reasonable user still sees metres/km — cost: none.
Final: Ruling: HR sampling, SensorHistory denial and max-HR source were set aside as pre-existing — a reasonable user gets the existing HR behavior — cost: none; no new sensor behavior was requested.
Final: Ruling: physical-device color fidelity, battery drain and RF/sensor behavior were set aside because no hardware is available — simulator crop is the only achievable gate — cost: a hardware-only issue could remain undetected until worn.
Final: Ruling: dither algorithm choice was set aside because it is already ledgered as a Task 1 ruling — cost: already accounted for.
Final: Ruling: font asset generation, licensing, signing and distribution were set aside as unchanged or out of scope — cost: no distribution change was requested.
Final: minor (deferred): README and source comment still describe the old palette and "Bayer" dither.
Final: minor (deferred): width-12 halo can overlap the inner ~1 px of major ticks.
Final: minor (deferred): assertion harness checks tile dimensions but not regenerated tile content.
Final: minor (deferred): makebg.ps1 has a dead debug loop that reopens the PNG per sample.
Final: minor (deferred): corner radius 4 on 3 px minimum-height bars may render oddly on some implementations.
Final: Ruling: keep this workspace instead of deleting it — no git repository exists, so this ledger is the only durable record of rulings and task results — cost: a small scratch directory remains in the project.
Final: Ruling: branch integration menu is not applicable — no git executable and no repository exist, so there is no base branch, merge, push, or PR — cost: none; the verified working tree is the deliverable.
Final verification: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → PASS; both `monkeyc.bat` builds → BUILD SUCCESSFUL; hashes unchanged after rebuild (`491E3E21...451`, `A7AF2FD7...C6190`)
