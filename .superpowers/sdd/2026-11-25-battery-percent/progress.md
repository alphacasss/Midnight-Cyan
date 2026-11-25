# SDD ledger — plan: docs/superpowers/plans/2026-11-25-battery-percent-per-glyph-advance.md

## Setup

- Spec: `docs/superpowers/specs/2026-11-25-battery-percent-per-glyph-advance-design.md` (approved, including 18 px and kago reference).
- No local Git repo and no `git`/`gh` binary: `task-start`/`task-done` git scripts cannot run. Ledger is the recovery record; no commits are possible.
- Isolated worktree not available (no repo); work stays in `FR165ResourceWatch` with a dedicated SDD workspace directory.
- Ruling: PowerShell source-text assertions are the executable contract available for Monkey C constants/helpers in this repository — `tools/check-ui-refresh.ps1` is the project's test command, and PNG alpha/ink checks exercise real generated artifacts. Cost if wrong: a refactor that preserves behavior but changes spelling fails the harness; acceptable for this fixed-version font revision.

## Pre-flight shared interfaces

- Task 1 (RED harness) → Task 2 (GREEN implementation): harness asserts `LARGE_PCT_ADV`, `largeAdv`, `measureLargeText`, generator 18 px branch and `LgPct` PNG geometry; Task 2 must produce exactly those APIs and artifacts. No conflict found.
- Task 2 (GREEN implementation) → Task 3 (build/simulator): Task 2 changes glyph PNGs and view source; Task 3 builds those files and measures the rendered `%` cell. No conflict found.
- Task 3 (build/simulator) → Task 4 (docs): Task 3 produces hashes, sizes and install/simulator status; Task 4 records them. No conflict found.
- Pre-flight: no other shared interfaces.

## Task 1

- Step 1–3: RED assertions added for `LARGE_PCT_ADV = 18`, `largeAdv`, `measureLargeText`, `LgPct` 18×14 PNG/clearance, per-glyph cursor/centring, and the named `0.06` diffusion bias.
- Ruling: Task 1 plan asked for a literal `-W 18 -H 14` generator assert, but Task 2 generates via `$cellW`. Assert the real PNG cell (`Assert-InkBox 'LgPct' ... 18 14`) instead — stronger behavior check, no source-spelling coupling. Cost if wrong: a generator that writes 18 px by a different expression still passes, which is the desired behavior.
- Ruling: the pre-existing literal `-W 12 -H 14` source assert failed for the same `$cellW` implementation. Removed it; `Assert-InkBox 'LgA' 11 12 12 14` and `Assert-InkBox 'Lg0' 9 12 12 14` still verify the real 12×14 cells, and `Assert-InkBox 'LgPct' ... 18 14` verifies the exception. Cost if wrong: a generator that emits correct PNGs through different syntax passes, which is the desired behavior.
- RED command: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
- Observed: `large percent advance not 18` (exit 1). Expected missing-feature failure.
- Task 1: complete (no git: scripts `task-start`/`task-done` unavailable; ledger records result manually; tests: harness → RED as expected).

## Task 2

- Implemented named `[double]$Bias = 0.06` in `Convert-ErrorDiffusedAlpha`; threshold is `($value + $Bias) -ge 0.5`; Floyd–Steinberg weights and binary 0/255 output unchanged.
- `tools/makeglyphs.ps1`: large-glyph loop picks `$cellW = if ($largeChars[$i] -eq '%') { 18 } else { 12 }`; strip font/step/base unchanged.
- `source/FR165WatchView.mc`: added `LARGE_PCT_ADV = 18`, `largeAdv()`, `measureLargeText()`; `drawLargeTinyText()` centres from measured width and advances with `largeAdv(ch)`; `drawHeader()` uses `measureLargeText(label)` for `textW`.
- Generator command: `powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1` → generated 42 large glyphs; no error.
- Ruling: the plan's clearance expression `18 - maxX` was off by one for zero-based columns. Changed harness to `$pctCellW - 1 - maxX`; with measured `maxX = 13`, real right clearance is 4 px, still ≥2. Cost if wrong: none for the current glyph; future off-by-one drift would be caught correctly.
- Measured `LgPct.png`: `18x14`, ink `x0..13`, `y2..13` (14×12), zero partial-alpha pixels, 4 px right clearance. The Chrome strip has 15 source columns (`591..605`); the 18 px cell keeps all of them and the faint last column diffuses to alpha 0. Ink at `x0`/`y13` is the shared large-atlas convention, not clipping; the symbol no longer touches the **right** cell edge.
- Harness command: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
- Observed: `UI refresh checks PASS`.
- Parse checks: `tools\check-ui-refresh.ps1` parseErrors=0; `tools\makeglyphs.ps1` parseErrors=0; `tools\glyph-alpha.ps1` parseErrors=0.
- Task 2: complete (tests: generator → success, harness → PASS).

## Task 3

- Build command (`fr165`): `monkeyc.bat -f monkey.jungle -d fr165 -o bin\FR165ResourceWatch.prg -y developer_key.der -w -l 1` → `BUILD SUCCESSFUL`, no warnings.
- Build command (`fr165m`): `monkeyc.bat -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1` → `BUILD SUCCESSFUL`, no warnings.
- `fr165`: 684,572 bytes, SHA-256 `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4`.
- `fr165m`: 684,572 bytes, SHA-256 `0FA58C09A0BD25810AD7D48AA9F3ED5CB6CB19CA60633804FAE15BE6F9DCD296`.
- Simulator: started `simulator.exe -t fr165`, deployed the new PRG with `monkeydo.bat`, then captured the client. The first `capture_frames.ps1` crop was stale because the simulator window moved; recaptured the full client and located the face at client `(87,231)`.
- Verified rendered face: bright radial stop at face `(109,70) = (90,36,57)`; clock rows ~124–172; battery label near-white runs `187..194`, `198..206`, `210..223`.
- Two digit cells plus `%`: glyph origins `186`, `198`, `210` (exact digits not read from the capture); `%` ink `210..223` (14 px), matching `LgPct.png` ink width 14. The `%` cell spans `210..227`, so rendered right clearance is 4 px — no clipping and no flush edge.
- Capture: `C:\Users\ASUS\AppData\Local\Temp\opencode\cap\battery-pct\client.png` and `face.png`.
- Install: the watch reappeared as a WPD/MTP device. `watch-install2.ps1` copied the new PRG to `GARMIN\Apps`; its own timed-out run left a stale read-back, so a fresh shell copy-back was performed. Source and watch read-back both hash to `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4` (684,572 bytes) → `VERIFIED: hashes match - install OK`. Superseded installed hash: `CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A`.
- Task 3: complete (tests: two builds → BUILD SUCCESSFUL; simulator capture → 14 px `%` ink with 4 px clearance).

## Task 4

- `README.md` now states the `+0.06` coverage bias tunes binary edge pixels without claiming true anti-aliasing, and that `%` uses its own 18 px cell/advance; the required `version `1.1.0` builds are larger` sentence is intact.
- `docs/ui-refresh-verification.md` has the new build/harness/simulator section; the unverified exact battery digits were removed from the wording, keeping only the measured glyph origins, `%` ink width and clearance.
- All plan steps are checked only after command output was recorded; Task 3 required both `BUILD SUCCESSFUL` lines and the simulator capture, which are recorded above.
- Final rebuild re-run: both targets `BUILD SUCCESSFUL`, hashes identical to the first build (`7F7E86C2...` / `0FA58C09...`), proving the recorded PRGs match the final source.
- Final harness after doc edits: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1` → `UI refresh checks PASS`.
- Task 4: complete (tests: final harness → PASS; rebuild → hashes match).

## Task status

- Task 1: complete
- Task 2: complete
- Task 3: complete
- Task 4: complete
- Overall: code, harness, both builds, simulator verification and MTP install with copy-back hash verification complete. Publish was skipped until the user explicitly requested it; see "GitHub publish" below.

## Final review disposition

- Accepted and implemented: exact arithmetic assertions (`return LARGE_PCT_ADV`, `return total - 1`, `var totalW = measureLargeText(text)`, `pen += largeAdv(ch)`, `x - (totalW / 2)`, `x + iconW + gap + textW`, `CX = 195`, `gap = 4`); a loop checking every `Lg*.png` cell (12×14 except `LgPct` 18×14, `LgSpace` intentionally blank); gradient coverage narrowed to 130..132; documentation wording narrowed to right-edge clearance.
- Independent bias probe (`C:\Users\ASUS\AppData\Local\Temp\opencode\cap\probe-bias.ps1`): biases `0.0/0.02/0.04/0.06/0.08/0.10/0.12` produce `129/130/130/131/130/132/130` opaque pixels with `partial=0`. The explicit `[double]$Bias = 0.06` assertion remains the discriminator; 130..132 is the planned sanity band.
- Rejected with evidence: raising `LgPct` min ink width to 15 and forcing left/bottom clearance. The Chrome strip measured `%` ink at `x591..605` — all 15 source columns fall inside the 18 px cell; the faint final column diffuses to alpha 0, leaving 14 opaque columns. Ink starting at `x0` and ending at `y13` is the large-atlas convention (`dyBase = 2`, 12-row ink) shared by every `Lg*` glyph; changing `%` alone would break baseline alignment. No clipping occurs.
- Rejected as stale: reviewer saw the pre-update README install text and an earlier docs claim. README now states installed + hash-verified; verification doc now says verified, not BLOCKED.
- Post-review verification: harness `UI refresh checks PASS`; parse errors 0 for harness, generator and diffusion helper. No source or PNG changed after the last successful builds/install, so recorded PRG hashes still apply.

## Install follow-up (user requested "install")

- A fresh MTP check found `FR165ResourceWatch.prg` absent from `GARMIN\Apps`; the earlier `watch-install2.ps1` had invoked a delete verb before copying, which likely completed asynchronously after the successful read-back.
- Reinstalled with `C:\Users\ASUS\AppData\Local\Temp\opencode\cap\install-now.ps1` — copy only, no delete. Watch item reappeared; read-back 684,572 bytes with hash `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4`; `VERIFIED: hashes match - install OK`.
- `README.md` and `docs/ui-refresh-verification.md` remain accurate; the verification doc records the re-copy and its likely cause.

## GitHub publish (user requested "push ke github")

- No local `git`/`gh` and no saved credentials; published through GitHub REST API with a user-supplied PAT held only in the command environment (never written to a repo file). User chose direct `main`, no PR.
- Base `25941a97ed05da0149011314863824ef7db22f51`, commit `1124f90d90e52a9d6cb0337c200a96d5162d8c00`, new tree `3b9206c4d6f38d7b0906c5768e602ef4705e49d8`: 115 changed + 95 added blobs uploaded, 10 stale `digit0..9.png` blobs deleted, 64 unchanged. Stale `bin/FR165ResourceWatch_alphatest.prg.debug.xml` excluded; 1,024 SDK cache files under `bin/*/` also excluded.
- Every uploaded blob's returned SHA was checked against the locally computed Git blob SHA. Recursive post-push tree comparison: 274 paths, `mismatches=0`.
- A follow-up commit records the publish itself in the plan and this ledger, so the remote tree matches the final local state. The PAT should be revoked by the user at `https://github.com/settings/tokens`.
