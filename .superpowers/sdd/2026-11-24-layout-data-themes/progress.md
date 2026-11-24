# SDD ledger — plan: docs/superpowers/plans/2026-11-24-layout-data-themes.md

Setup: 2026-11-24. Spec read: `docs/superpowers/specs/2026-11-24-layout-data-themes-design.md`.
Baseline copies of all touched source/generator/record files are in `baseline/`.
No git repository exists, so SDD's git scripts are unavailable. Ruling: use this
manual ledger plus the plan's checkpoint directory
`C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint` instead of commits —
the plan's Global Constraints already name that replacement. Cost if wrong: no
git history exists to recover from, so every task must keep its own checkpoint.

Pre-flight: Task 1 produces `LARGE_GLYPH_IDS`/`drawLargeTinyText`; Tasks 2–5 keep
them by leaving existing glyph atlases and date/battery call sites intact. No conflict.

Pre-flight: Task 2 produces `_theme`, `syncTheme()`, theme arrays and theme-indexed
`PULSE_IDS`; Task 3 consumes the same 0/1 theme domain in `fr165Theme()` and
`loadSettings()`. No conflict.

Pre-flight: Task 2 produces `accentColor()`, `colonColor()`, `bgAt()` and `inkOver()`;
Task 4 consumes them in the mini lane and static HR icon. Ruling: every direct
`C_ACCENT`/`C_COLON` draw is replaced, not just the colon, so Sunset has no cyan
leftovers. Cost if wrong: a mixed-colour face would fail visual review.

Pre-flight: Task 3 produces `_miniLeft`/`_miniRight`; Task 4 consumes them. Both
default to Floors/Active and treat `METRIC_NONE` as no chip. No conflict.

Pre-flight: Task 4 produces B1 card positions and the moved frame advance; Task 5
verifies them with harness, builds and simulator frames. No conflict.

Pre-flight: the plan's Task 4 assertion regex requires `metric == METRIC_HR` inside
`drawMiniLane`, but the lane has no metric parameter. Ruling: replace that token
with an assertion that `_animationTick`, `_hr > 0`, the frame advance and the flag
clear all occur inside `drawMiniLane`. Cost if wrong: the animation could silently
stop advancing; the revised assertion still catches that.

Pre-flight: the spec supersedes fixed `BG_0..BG_3` and literal `C_ACCENT`/`C_COLON`
harness checks with palette arrays, and supersedes x97/x293 plus HR-pulse-in-card
checks with B1/static-heart checks. Ruling: remove the obsolete constants and
assertions rather than keep dead shims; the theme arrays still lock the Midnight
values. Cost if wrong: a future edit could change Midnight stops without a harness
failure, but the THEME_BG arrays preserve that protection.
Task 1: complete (tests: powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1 -> UI refresh checks PASS). RED was 'large glyph generator prefix missing'; GREEN after Lg atlas, declarations and enlarged battery/date. Existing glyph PNG hashes unchanged; Lg ink height 11 px. Checkpointed.
Task 2: complete (tests: powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1 -> UI refresh checks PASS). RED was 'sunset background generator missing'; GREEN after dual-theme dithered backgrounds, amber PulseS0..3, theme arrays, syncTheme/onSettingsChanged and theme-indexed palette. Debug finding: PowerShell variables are case-insensitive, so a local $ink colour overwrote the [int] pulse parameter; renamed to $inkColor. Midnight bg hash unchanged; both backgrounds have <0.5/255 block error. Checkpointed.
Task 3: complete (tests: powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1 -> UI refresh checks PASS). RED was 'theme setting key missing'; GREEN after colorTheme/miniLeft/miniRight keys and IDs, clamped fr165Theme, fr165ThemeName, validated fr165MiniMetric, three menu entries, toggling selection handling and view loading. Harness default check was widened to accept typed s Number field declarations. Checkpointed.
Task 4: complete (tests: powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1 -> UI refresh checks PASS). RED was 'mini lane not drawn'; GREEN after B1 x111/x279 cards, 205 mini lane with two configurable chips, theme pulse blit, once-per-tick advance/reset, and static HR card heart. Harness mini-text check was scoped to drawMiniChip because the drawTinyText call lives in that helper. Checkpointed.
Task 5: Ruling: simulator hardware-button clicks did not reach the on-device settings view (menu long-press and menu-key short press left the face unchanged), so Sunset evidence seeded the stored colorTheme key with a temporary build, then redeployed the final 1.0.4 PRG and captured the theme it reads back. Why: the setting path is already harness-verified and the final PRG still renders from stored settings. Cost if wrong: the screenshot proves stored-theme rendering rather than a manual menu interaction; it does not prove the physical menu gesture.
Task 5: complete (tests: powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1 -> UI refresh checks PASS; both monkeyc.bat builds -> BUILD SUCCESSFUL with no warnings). RED was 'manifest version not 1.0.4'; GREEN after the manifest bump and harness assertion. Post-review final PRGs: fr165 465,676 bytes SHA-256 FAD289308356B355A5549983BC421BB603FA42510FE3FE51EE7BB4A703A001D0; fr165m 465,676 bytes SHA-256 C444D0FCE3F60ECEACB91B4F4C9F876F63254210EB16381F2B6F4BC3CBDE2358. Pre-review 465,452-byte builds A07722F1.../18CBC4E6... are superseded.
Task 5 evidence: final post-review PRG redeployed to the simulator; 30 Midnight frames captured at 120 ms and cropped at (87,231) to 390x390. Every frame matched a Pulse mask with maskDiff=0, all four sprites appeared (capture window began P2, then P3/P0/P1 repeating), and full-face XOR equalled heart-region XOR in every frame. docs/preview.png is the resting P0 frame from that capture (66,165 bytes, SHA-256 75DBFED5C45492F3DDCC6F28BD063CD7C6A8F433B6F04B0EA05F1D53FCCD53CF). Final PRG was redeployed after the temporary Sunset seed; eight Sunset frames matched PulseS masks with maskDiff=0 and changed only the heart region. docs/preview-sunset.png is the P0 frame (69,270 bytes, SHA-256 6B46198032CFCAB8EE725D82863CBA6CA02A8E158FFBA3A7CFD23920570DFEC0).
Task 5 install: VERIFIED once the watch was connected. The install script resolved GARMIN\Apps, copied bin\FR165ResourceWatch.prg, read back 465,676 bytes with SHA-256 FAD289308356B355A5549983BC421BB603FA42510FE3FE51EE7BB4A703A001D0, and printed 'VERIFIED: hashes match - install OK'. The remote entry reported size 0, the known MTP metadata quirk; the copy-back hash is authoritative. The earlier 'Forerunner 165 not found in MTP' failure and the old 59A4C4F0... watch build are superseded. Manual watch-side selection may still be needed: Settings -> Watch Face -> FR165 Resource Face.
Task 5 records and checkpoint: README.md, docs/ui-refresh-verification.md, both previews and this ledger updated to 1.0.4. Final copies made to C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint including manifest, records, both PRGs, source, harness, plan and this active ledger. Plan Step 8 names the older 2026-11-23 ledger path; superseded by this 2026-11-24 ledger as the active record.
Task 5 follow-up: fresh harness failed with 'README does not disclose the accepted size trade' because the guard still accepted only 301 KB wording while the accurate 1.0.4 README says about 465 KB per target. First ruling: widen that harness regex to accept 465 KB / 465,452 while keeping the old tokens; the guard still fails if the size disclosure disappears. RED observed on the full harness; GREEN after the one-line regex change: UI refresh checks PASS. Final review later tightened the same guard to require 465 KB / 465,452 specifically, so a revert to 301 KB cannot pass. Cost if wrong: a future deliberate size change would require updating this disclosure and guard.

Final review (fresh whole-branch read-only pass): no Critical findings. Important 1 fixed — SDK 9.3 exposes onSettingsChanged() on Application.AppBase, not WatchUi.View; the view's old handler was dead code. FR165WatchApp now retains the view, calls its public reloadSettings(), then requests a redraw; the harness gates the null guard, reload call, requestUpdate call and view method. RED was 'AppBase.onSettingsChanged does not guard the retained view'; GREEN after wiring: UI refresh checks PASS. Cost if wrong: the physical settings gesture remains unproven on the simulator; this is the SDK-documented live-settings path and is source-gated.

Important 2 fixed — compactCount() used integer division in the 9500+ branch, so 9,500 rendered '9K' after 9,400 rendered '9.4K'. It now uses (v.toFloat() / 1000.0).format('%.0f') + 'K'; the harness rejects the old division and requires the float branch. RED was 'compactCount still uses integer division for K values'; GREEN after the change: UI refresh checks PASS. Cost if wrong: values from 9,500 to 9,999 now round to the nearest K, which is the intended compact display.

Important 3 addressed — the harness is still a source-text gate, but it now checks the AppBase wiring and compactCount branch instead of accepting method presence alone; the README size gate is 1.0.4-specific. Behavior-level evidence for themes comes from the final-PRG simulator captures above. Cost if wrong: compactCount output was not probed with a synthetic 9,500-step simulator state; the compiler accepted the Float format branch and the harness pins its source.

Minor fixes: README typography now documents the shipped Chrome system-ui 800 glyph pipeline and '9:42' instead of stale Montserrat/8x/67 px/'9.42' claims; the 301 KB class comment and the obsolete sparkline paint-order comment were corrected; bin\FR165ResourceWatch-sunset-seed.prg and its debug XML were deleted. The temporary theme-seed PRG used for the post-review Sunset capture was also deleted after capture.

Final verification after review: harness 'UI refresh checks PASS'; both monkeyc.bat builds 'BUILD SUCCESSFUL'; fr165 465,676 bytes FAD289308356B355A5549983BC421BB603FA42510FE3FE51EE7BB4A703A001D0; fr165m 465,676 bytes C444D0FCE3F60ECEACB91B4F4C9F876F63254210EB16381F2B6F4BC3CBDE2358; both previews 390x390 with hashes 75DBFED5... and 6B461980...; no seed artifacts; verification doc and checkpoint refreshed and hash-compared. Install retried with the final PRG after the watch was connected: source 465,676 bytes FAD28930..., read-back 465,676 bytes with the same hash, and the script printed 'VERIFIED: hashes match - install OK'. Installation is VERIFIED; README and ui-refresh-verification.md were updated from BLOCKED to installed.
