# Plan — more data, smoother type, and a third theme

Spec: `docs/superpowers/specs/2026-11-25-more-data-themes-font-design.md`

## Global constraints

- Do not change any glyph cell size, advance, card x/y, ring angle, bar geometry,
  or date format.
- Keep Midnight Cyan and Sunset Amber assets and palette bytes stable.
- Keep the existing 300 ms awake-only HR pulse and blank AOD path.
- Version `1.1.0`; both targets build warning-free with SDK 9.3.0.
- Write tests first, watch them fail, then implement.

## Task 1 — Battery and installed-app data

**Interfaces:** Task 1 extends the value atlas; Task 3 changes the generator.
Agreement: Task 1 adds characters, Task 3 changes only alpha treatment, so both
operate on the same final generator without conflicting.

RED:

1. Add harness assertions for `METRIC_BATTERY = 6`, `METRIC_APP = 7`,
   `appCheck`/id `9`, app-name and URI helpers, metrics in the options list,
   `checkAppInstalled()`, card text `YES`/`NO`, mini text `APP Y`/`APP N`,
   battery icon, app icon, and `ValY/ValE/ValS/ValN/ValO/ValPct` resources.
2. Add generated-asset assertions that the six new value PNGs exist and carry
   opaque pixels.
3. Run `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`;
   expected: fail with a new-data assertion.

GREEN:

1. Update `FR165Settings.mc` with the two metrics, app target setting, names,
   URIs, option lists, and menu row.
2. Update `FR165WatchView.mc` with cached app-installed state, data dispatch,
   mini text, value IDs/advances, and the battery/app icons.
3. Update `tools/makeglyphs.ps1` and `drawables.xml` for the six extra value
   glyphs; regenerate glyphs.
4. Run the harness; expected: `UI refresh checks PASS` except for later tasks.

## Task 2 — Aurora Green theme

RED:

1. Add harness assertions for `THEME_AURORA = 2`, `SET_THEME_AURORA = 2`,
   Aurora stops in `makebg.ps1`, `bg_radial_aurora.png`, `BgRadialAurora`,
   all seven three-entry palette arrays, third pulse set, and PulseG pixel
   colour/alpha.
2. Run the harness; expected: fail with an Aurora assertion.

GREEN:

1. Add the third theme to `makebg.ps1` and regenerate backgrounds.
2. Add Aurora drawables and pulse frames to `makeglyphs.ps1`/`drawables.xml`.
3. Update theme cycling in `FR165Settings.mc` and palette/background/pulse
   dispatch in `FR165WatchView.mc`.
4. Run the harness; expected: theme assertions pass.

## Task 3 — Ordered-dithered type edges

RED:

1. Add harness assertions for a 4×4 Bayer threshold helper in
   `makeglyphs.ps1` and for generated `digit0`, `Val0`, `GlA`, `LgA`, `ValY`,
   `ValPct` PNGs having alpha values only `0` or `255` plus both transparent
   and opaque edge pixels.
2. Run the harness; expected: fail with an alpha/dither assertion.

GREEN:

1. Add the dither helper and apply it to Chrome glyphs and GDI tiny glyphs;
   regenerate all glyphs.
2. Confirm generated glyph cells and advances are unchanged.
3. Run the harness; expected: `UI refresh checks PASS`.

## Task 4 — Version, builds, docs, install, publish

1. Bump manifest/harness/README to `1.1.0`.
2. Update README and `docs/ui-refresh-verification.md` for new data, themes,
   dithered type, build hashes, and install status.
3. Run the full harness and both `monkeyc.bat` builds.
4. Hash artifacts; install `fr165` via MTP and verify copy-back hash if present.
5. Upload changed files to `alphacasss/Midnight-Cyan` via GitHub API and verify
   remote commit and key-file hashes. No local Git binary/repo exists.

## Status — 2026-11-25

- [x] Task 1 — Battery and installed-app data (harness RED→GREEN, build green).
- [x] Task 2 — Aurora Green theme (harness RED→GREEN, background worst error
  0.45/255, build green).
- [x] Task 3 — Ordered-dithered type edges (harness RED→GREEN; alpha 0/255 only,
  cell sizes and advances unchanged).
- [x] Task 4 steps 1–3 — version `1.1.0`, docs, harness and both builds green.
- [x] Task 4 step 4 — `fr165` PRG installed on the Forerunner 165 via MTP and
  verified by copy-back SHA-256; recorded in `docs/ui-refresh-verification.md`.
- [x] Task 4 step 5 — published to private `alphacasss/Midnight-Cyan` via GitHub
  API in commit `2e772db294099f1e34c237c23ec55afbdabbfda3`; 131 changed/new
  files uploaded, 13 key files verified byte-identical remotely.

## Follow-up — jagged/small text (same 2026-11-25)

- [x] Probe confirmed the FR165 collapses PNG alpha to a binary mask; the 4×4
  Bayer grid was causing the visible jaggedness.
- [x] RED→GREEN: replaced ordered dither with Floyd–Steinberg diffusion in
  `tools/glyph-alpha.ps1`, grew ink inside unchanged cells/advances, and kept
  alpha at 0/255. Harness: `UI refresh checks PASS`.
- [x] Both `monkeyc.bat` targets `BUILD SUCCESSFUL`, no warnings; fr165
  `CA26595B…`, fr165m `A4BCDD99…`, 624,188 bytes each.
- [x] Watch install: current PRG copied to `GARMIN\Apps`; copy-back SHA-256
  `CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A` matched,
  `VERIFIED: hashes match - install OK`.
- [x] GitHub publish: initially skipped; completed later on explicit user request
  (see "GitHub publish" below).

## Review focus

- New metrics must not overflow cards or mini chips. Cells and advances stayed
  fixed; the follow-up text fix intentionally grew ink inside those cells.
- App check must fail closed when the ID is absent or the API throws.
- Theme cycling and pulse indices must stay within 0..2 / 0..3.
- Dithered alpha must not alter glyph placement or cell dimensions.

## GitHub publish (explicit user request, 2026-11-25)

- Pushed directly to `main` of private `alphacasss/Midnight-Cyan` through the
  GitHub REST API (no local `git`/`gh`, no credential helper on this machine).
- Base `25941a97ed05da0149011314863824ef7db22f51` → commit
  `1124f90d90e52a9d6cb0337c200a96d5162d8c00`; 210 blobs uploaded, 10 stale
  `digit0..9.png` blobs deleted. The stale debug artifact
  `bin/FR165ResourceWatch_alphatest.prg.debug.xml` was intentionally excluded.
- Post-push recursive tree check compared all 274 tracked paths with locally
  computed Git blob SHAs: `mismatches=0`. The PAT lived only in the command
  environment and was not written to any repository file; the user should
  revoke it at `https://github.com/settings/tokens`.
- Scope of the commit: clock-run `H0..H23` / `M00..M59` atlas replacing
  `digit0..9`, card metric and theme work, per-glyph `%` advance with 18 px cell,
  0.06 diffusion bias, refreshed PRGs, harness and verification docs.
