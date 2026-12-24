# UI refresh verification

Current release verification: version `1.1.0`. The sections below it are a
historical record of the `1.0.4` and earlier passes.

## 1.1.0 builds

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 624,188 bytes | `E49C32461407D63939CE91C3C86366F94B72306920179B8FD1B9449034DE15B6` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 624,188 bytes | `70D7CBD1544C1C502DC76FD8256AD1B9AD95E4AE2EB0400A75F3869CDDD11473` |

Both targets built with Connect IQ SDK 9.3.0 / API 5.2 using the project's
`monkeyc.bat` command and report `BUILD SUCCESSFUL` with no warnings. The size
increase over 1.0.4 comes from the third 390×390 dithered background, the six
extra card-value glyphs and the third pulse set. That is the explicit trade
accepted for three switchable themes, Battery / App check data and dithered type.

App-target revision (same `1.1.0` version; Komoot replaced by Readiness+ at the
wearer's request):

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 624,188 bytes | `3AB0D489CA5794693A20D6310DCB1812BE404E78A1ADBBC2668312B3A1655CB5` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 624,188 bytes | `17E23236371B45DFAD65FA21457FBBDD38FE2C91B2BA5030ABF4820B5B6BBD8C` |

Both revision builds also report `BUILD SUCCESSFUL` with no warnings; the size is
unchanged. Stored `appCheck` value `1` now selects Readiness+ instead of Komoot.

Type-ink revision (same `1.1.0` version; the wearer reported jagged, small text):

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 624,188 bytes | `CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 624,188 bytes | `A4BCDD990FA087C27E9CED16EFFDD06C0E366F2577B00BCBE68DBA346F6F643B` |

Both type-ink builds report `BUILD SUCCESSFUL` with no warnings and keep the same
size. Clock digits grew from 41×54 to 42×55 ink pixels in the unchanged 52×58
cell; card values from 12×15 to 13×18 in 20×24; large glyphs from 11×11 to
12×12 in 12×14. Cell sizes and all advances are unchanged.

Clock-run revision (same `1.1.0` version; the wearer reported colliding digits
and asked for a PNG clock with smoother edges):

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 683,548 bytes | `E0BE46A931B6E134B57E868BAD11EBCA3FEF28CFD19CE3C24A12927F9C28CA17` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 683,548 bytes | `E56825F986E420FB261BE75592455FB03A31AD61E3F012D4D54F51141B56DCF2` |

Both builds report `BUILD SUCCESSFUL` with no warnings. The ten per-digit clock
PNGs were replaced by 24 hour runs (`H0`…`H23`) and 60 minute runs (`M00`…`M59`),
each centred in a 93×58 cell; the colon stays on `CX` because both cells are
equal width. Measured maximum ink is 82 px for hours and 89 px for minutes,
leaving at least 2 px clearance on each side. Diffusion now spans the whole
run, and the old `DIGIT_ADV` table, `drawDigits` and `trackedWidth` are gone.

Harness: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
→ `UI refresh checks PASS`, including run sprite size/alpha/edge assertions and
12-hour midnight → `H12`, `%02d` minutes, index bounds and `drawText` fallback.

Install status: **BLOCKED — built but not installed.** The retry printed
`Forerunner 165 not found in MTP`; the `CA26595B…` build remains the installed
one. Copy back and compare the new hash when the watch is connected.

## 1.1.0 verification

- `tools/check-ui-refresh.ps1` → `UI refresh checks PASS`; the version assertion
  locks `manifest.xml` to `1.1.0`.
- Battery and App check join the card and mini-slot metric lists. App check uses
  `System.isAppInstalled("store-id://…")` for the app chosen in the customize
  menu (Spotify, Readiness+, YouTube Music, Strava Relative Effort) and fails closed
  on an invalid or missing target. Connect IQ cannot enumerate installed apps;
  the menu is a fixed ID picker, not a live app browser.
- Aurora Green adds stops `0x123F35`, `0x0C2E29`, `0x071C1A`, `0x030B0B` with
  `0x7EF7B0` accent/colon/pulse; text ink stays `0xF2FAFC` in all three themes.
  `tools/makebg.ps1` reports a worst 8×8 block mean error of `0.45 / 255` for
  Aurora (target `< 1.0`), with Midnight and Sunset byte-stable.
- `tools/glyph-alpha.ps1` applies Floyd–Steinberg error diffusion to every
  antialiased edge so the panel's 1-bit alpha path renders intermediate coverage
  without the old repeating 4×4 grid. A simulator probe with 341 partially
  transparent pixels in the earlier `digit0.png` produced no extra on-screen
  grey levels, confirming the binary-alpha limit: a whole-clock PNG cannot add
  true greys, but diffusing the whole run avoids a visible per-digit pattern.
  The clock now uses 93×58 whole-run cells; the card, tiny and large atlases
  keep their unchanged cells and advances. The harness checks alpha 0/255 and
  cell size everywhere, at least 2 px ink clearance on all four sides for the
  clock runs, and right-edge clearance for the battery `%`.
- Install status: that clock-run revision was **built but not installed**
  (**BLOCKED**: watch absent over MTP). The previous type-ink revision was
  installed and hash-verified: the script copied 624,188 bytes to `GARMIN\Apps`
  and read back SHA-256
  `CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A`, printing
  `VERIFIED: hashes match - install OK`. The watch's 0-byte remote size is the
  known MTP metadata quirk. The current build supersedes that one locally only.

## 1.0.4 builds

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 465,676 bytes | `FAD289308356B355A5549983BC421BB603FA42510FE3FE51EE7BB4A703A001D0` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 465,676 bytes | `C444D0FCE3F60ECEACB91B4F4C9F876F63254210EB16381F2B6F4BC3CBDE2358` |

Both targets built with Connect IQ SDK 9.3.0 / API 5.2 using the project's
`monkeyc.bat` command and report `BUILD SUCCESSFUL` with no warnings. The size
increase over 1.0.3 comes from the second 390×390 dithered background plus the
`Lg*` atlas and amber pulse frames. That is the explicit trade accepted for two
switchable themes and larger battery/date type.

## 1.0.4 verification

- `tools/check-ui-refresh.ps1` → `UI refresh checks PASS`; the version assertion
  locks `manifest.xml` to `1.0.4`.
- Post-review wiring fix: SDK 9.3 calls `onSettingsChanged()` on
  `Application.AppBase`, not `WatchUi.View`. The app now retains the view and
  calls the view's public `reloadSettings()` before `WatchUi.requestUpdate()`;
  the harness gates that exact wiring. This makes a theme change made while the
  face is visible apply on the next redraw.
- Post-review rounding fix: `compactCount()` used integer division for values
  from 9,500 to 9,999, so 9,500 read `9K` after 9,400 read `9.4K`. It now uses
  float division with `%.0f`, and the harness rejects a return to integer
  division. No other metric formatting changed.
- `tools/makebg.ps1` keeps Midnight byte-stable and adds Sunset with the same
  geometry. Worst 8×8 block mean error: Midnight `0.47 / 255`, Sunset
  `0.42 / 255` (target `< 1.0`); `radialColor()` uses the same locked stops.
- Sunset palette: stops `0x5A2438`, `0x3D192A`, `0x1F0E1B`, `0x0D0710`; accent,
  separator and pulse ink `0xFFB86B`. Text ink stays `0xF2FAFC` in both themes.
- Simulator: the final `fr165` PRG was deployed with `monkeydo.bat`. Thirty
  frames were captured at 120 ms and cropped from `client.png` at `(87, 231)`
  to 390×390. The mini-heart region matched the generated sprite masks with
  `maskDiff=0` in every frame, all four sprites appeared (`P1`, `P2`, `P3`, `P0`
  in order, repeating), and every full-face XOR against the first frame was
  exactly the heart-region XOR — no clock, card, bar, ring, date or mini-chip
  pixels changed during the capture. `docs/preview.png` is the resting `P0`
  frame from the post-review final build (`66,165` bytes, SHA-256
  `75DBFED5C45492F3DDCC6F28BD063CD7C6A8F433B6F04B0EA05F1D53FCCD53CF`).
- Sunset capture: the stored `colorTheme=1` value was seeded with a temporary
  build, then the final PRG was redeployed and captured reading that stored
  value. Four frames again matched `PulseS*` masks with `maskDiff=0` and changed
  only the heart region. The simulator's hardware-button clicks did not reach
  the on-device settings view, so this proves stored-theme rendering rather
  than the physical menu gesture; the setting path itself is harness-verified.
  `docs/preview-sunset.png` is `69,270` bytes, SHA-256
  `6B46198032CFCAB8EE725D82863CBA6CA02A8E158FFBA3A7CFD23920570DFEC0`.
- Install status: **installed and hash-verified on the Forerunner 165**. The
  install script resolved `GARMIN\Apps`, copied `bin\FR165ResourceWatch.prg`,
  read back 465,676 bytes with SHA-256
  `FAD289308356B355A5549983BC421BB603FA42510FE3FE51EE7BB4A703A001D0`, and
  printed `VERIFIED: hashes match - install OK`. The watch reported the remote
  entry as 0 bytes, which is the known MTP metadata quirk; the copy-back hash is
  authoritative. If it is not already active, select Settings → Watch Face →
  **FR165 Resource Face** on the watch.

## Historical builds through 1.0.3

| Product | File | Size | Delta from 151,980 bytes | SHA-256 |
|---|---|---:|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 300,428 bytes | +148,448 bytes | `26EFA32BA4954CBB67DBDF4E3D16E8BE371974BA57F1B5E8FF95086E512494FB` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 300,428 bytes | +148,448 bytes | `EB345839ED5040E8869BB42016CBB27130A6B030BE9A2B8E5FEEDBCC51C0B1A1` |

Both 1.0.3 targets built with Connect IQ SDK 9.3.0 using the project's existing
`monkeyc.bat` command, with no size or memory warning. The increase came from
the 390×390 dithered radial background asset `resources/drawables/bg_radial.png`
(30,864 bytes as PNG, stored near-raw in the PRG) plus the generated glyph and
animation sprites. This was the explicit trade accepted with the A1 "exact
mockup" choice.

## Historical 1.0.3 dither generator

`tools/makebg.ps1` regenerates `resources/drawables/bg_radial.png` with Mockup A's palette. Worst 8×8 block mean error against the ideal radial colour (including the vignette): `0.47 / 255` (target `< 1.0`).

## Visual check

Simulator capture cropped from `client.png` at `(87, 231)` to 390 × 390 and saved as `docs/preview.png`; the file was opened in the browser Review pane.

- Radial glow and vignette: `(109,70)` = `103852`, `(195,195)` = `102C41`; corners stay near black.
- Ring: bright battery lane sample `(353,104)` = `F6FAFF`; the lower-left HR lane is dimmer as expected from the current HR fraction; the upper-right gap and 12-tick index are present.
- Accents: cyan pixels detected in the clock separator (74 samples) and the three card icons (483 samples).
- Week chart: today's bar has a white core with a recessed halo; past bars stay dim. The compact date remains inside the lower safe area and clear of the bars.
- The 301,772-byte PRG loaded and rendered in the simulator with no memory warning.
- Fresh final verification after the review fixes: generator `0.47 / 255` at
  `(200,200)`, harness `UI refresh checks PASS`, both `monkeyc.bat` builds
  `BUILD SUCCESSFUL`, identical hashes on two consecutive build runs.

## Layout match (top to bottom) — 2026-11-23

The prior "exact mockup" pass matched only the finish and kept the old vertical
positions, so every element above the week bars sat 9–78 px higher than Mockup A.
This pass remaps the layout to Mockup A's 292→390 proportions (×1.336). Data,
settings, persistence, AOD, ring, ticks and the radial asset are unchanged.

New constants: `BATTERY_Y 64`, `TIME_CY 142`, `CARD_ICON_Y 236`,
`CARD_VALUE_Y 263`, `CARD_FOOT_Y 285`, `BAR_BASE_Y 339`, `BAR_MAX_H 56`,
`DATE_Y 363`; card x `97 / 195 / 293`; uniform `FONT_SMALL` card values; bar gap
`11`. Steps icon is now a half-filled disc (◒), distance a crosshair (⌖), heart
grown to ~24 px.

Simulator row-band evidence (10 px bands, bright/cyan pixel sums) confirms the
content now sits at the mockup's bands:

| Element | Target band | Observed |
|---|---|---|
| Battery row | ~55–73 | bright at 50–69 |
| Clock | ~102–182 | bright at 100–179 |
| Card icons | ~224–248 | cyan at 220–249 |
| Card values | ~250–276 | bright at 250–269 |
| Foot / spark | ~276–294 | bright/cyan at 270–299 |
| Bars baseline | 339 | bright at 330–339 |
| Date | ~354–372 | bright at 350–379 |

Targeted probes on the 390×390 crop (`face390.png`):
- Icons cyan `7BEAFF` at left `(97,236)` and right `(293,236)`; steps half-disc
  left half `(189,236)=7BEAFF`, right half `(201,236)=082031` (unfilled);
  distance crosshair arms `(280,236)` and `(293,224)` cyan.
- Date `NOV 23` glyph strokes span x152–236 (centred ~195), inside the lower
  safe area (bezel half-width 99 at y363 → x96–294). The lower-left bright blob
  at x115–130 is the lit HR ring lane at ~113°, not date overflow.
- Background centre `(195,195)=102C41`; ring/ticks intact.

Harness `UI refresh checks PASS` (layout + glyph assertions added RED→GREEN);
both `monkeyc.bat` builds `BUILD SUCCESSFUL`, no warnings.

Simulator note: a freshly launched simulator shows a white device screen until
the `monkeydo` shell handshake completes and the face renders (~20 s). Capture
only after the centre pixel reads the radial background, not white.

Install status (at the time of that pass): the 301,900-byte build was copied to
`GARMIN\Apps` and hash-verified. **Superseded by the typography fix below** — see
the final install status at the end of this document.

## Final review fix pass — 2026-11-23

Fresh-context review confirmed the spec mapping exact and protected behaviours
intact, and raised one Important finding plus an orientation note. Both fixed
RED→GREEN (harness assertions added, watched fail, then `UI refresh checks PASS`;
both builds `BUILD SUCCESSFUL`):

1. **Sparkline / week-bar collision (Important).** The full-width sparkline
   (x69–125 left, 265–321 right) was overpainted by a tall outer week bar (bar
   block x110–281, max bar top 283). Now narrow (width 38) and side-aware:
   `sparkX = (x < CX) ? (x - 28) : (x - 10)`. Simulator probe: left sparkline cyan
   max-x = 109, clear of the bar core at x110.
2. **Steps disc orientation (re-graded Important).** The mockup glyph ◒ (U+25D2)
   is *lower*-half-black; the first pass filled the left half. Now the top half is
   uncovered (`fillRectangle(cx-11, cy-11, 22, 11)`), leaving the lower half solid.
   Simulator probe: top `(195,230)=082431` (dark), bottom `(195,242)=7BEAFF` (cyan).

Deferred minors (ledger): harness lacks explicit AOD/persistence asserts (verified
by code reading instead); `large` parameter of `drawDataCard` is now unused but
kept to avoid touching call sites (no warning, no runtime effect).

## Typography scale fix — 2026-11-24 (the reported overlap)

The user reported that the clock, text and layout still overlapped. Root cause was
**not** the positions: the previous pass remapped positions only and left the
original large typography in place. A rendered Mockup A at 390 px placed beside a
390 px simulator capture made it measurable:

| Element | Mockup A ink | Before this fix | After this fix |
|---|---|---|---|
| Clock | 171 × 54 px | 324 × 83 px (ran into the ring, x=389) | 54 px tall, 131 px for a 3-digit hour ⇒ ~171 px for 4 digits |
| Battery | 48 × 11 px | 82 × 19 px | 47 × 10 px |
| Date | 54 × 9 px | 93 × 26 px | 51 × 8 px |
| Card icons | ~17 px tall | ~24 px | ~18 px |

Fix: `tools/makeglyphs.ps1` regenerates 10 clock numerals at 40 × 58 cells (54 px
ink) and 42 tiny alpha glyphs at 8 × 12 cells (9 px ink), declared in
`resources/drawables/drawables.xml`. The face now draws the clock with
`DIGIT_ADVANCE 40`, and the date, battery percentage and units with
`drawTinyText()` instead of `FONT_XTINY` (which renders ~19 px here and cannot
match a 9 px date). Icons scaled to heart `s=8`, steps `r=7`, crosshair `r=7`.
Ink centres: `TIME_CY 146`, `BATTERY_Y 68`, `DATE_Y 356`, `CARD_ICON_Y 242`.

Verified against the rendered mockup pixel-for-pixel (bright-pixel bounding boxes,
`finalcheck.ps1`): every element now occupies the mockup's band — battery
y63–72 vs y63–73, clock y119–172 vs y119–172, icons y234–251 vs y233–249, values
y249–279 vs y249–279, date y352–359 vs y352–360. No element overlaps another in
the default card configuration. Harness `UI refresh checks PASS`; both targets
`BUILD SUCCESSFUL`, no warnings.

Fresh review follow-up: a full-height week bar starts at y283 and can cover a
unit assigned to the left or centre card (x168–220) in a non-default layout. The
week chart is now painted before the cards so card feet (units and the HR
sparkline) stay on top; the default mockup capture is pixel-identical. The
low-battery rule now compares the same truncated percentage that is displayed,
so 20.1–20.9 % no longer reads "20 %" without the warning mark. Both fixes were
red/green tested in `tools/check-ui-refresh.ps1` before the code change.

Install status of this build: **pending** — the Forerunner 165 was not connected
when the typography build finished. The verified PRGs are
`bin/FR165ResourceWatch.prg` (296,956 bytes, SHA-256
`683209B192EAE41E97B4AFE2ADBE1A708E9E5B80D1F3F2869D7D3122D926CB6E`) and
`bin/FR165ResourceWatch_fr165m.prg` (SHA-256
`F0283FA6E6E444B109A0BF247129E85301A5B6922428106F272CC4D902A1991C`). Reconnect
the watch to copy the PRG to `GARMIN\Apps`, then select Settings → Watch Face →
**FR165 Resource Face**.

## Typography and card-spacing fix (2026-11-24)

User report: the card icons and values were touching, and the clock letterforms
did not match Mockup A. Pixel measurement confirmed both:

- Mockup clock digit `1` ink is 28 px wide; the old GDI+ Segoe UI Bold 700 atlas
  produced only 24 px. The mockup was rasterised by Chrome `system-ui` 800 at
  55 px (scaled 292→390), so the old atlas used the right font family but the
  wrong rasteriser, weight and advances.
- Mockup icon ink ends at y249 and value ink starts at y263 (13–14 px clear gap).
  `FONT_SMALL` started at y250 and was ~27 px tall, leaving **zero** gap.

Fixes:

- `tools/makeglyphs.ps1` now renders the clock digits and card values with
  headless Chrome using Mockup A's own CSS. Clock glyphs are 52×58 cells with
  per-digit advances `[40, 32, 40, 40, 42, 40, 40, 40, 40, 40]` and a 20 px
  colon slot; card value glyphs are 20×24 cells with 15 px digit ink. Both are
  antialiased alpha PNGs declared in `drawables.xml`.
- `drawValueText()` anchors value ink at `CARD_VALUE_Y` (y263) instead of using
  centred `FONT_SMALL`, restoring Mockup A's 13 px icon-to-value gap.
- The HR sparkline was moved from y276 to y280 and shortened to 14 px so it no
  longer draws through the HR number (digit ink ends y277).

Verification: harness `UI refresh checks PASS` with new red/green assertions for
Chrome glyph generation, per-digit advances, value glyph size, value anchoring
and sparkline clearance. Both `monkeyc.bat` builds `BUILD SUCCESSFUL`, no
warnings. Synthetic raster comparison of the generated clock against the mockup
clock at 10:42 gives 434 mismatched bright pixels out of ~5,200 (previous atlas:
1,759). Value ink measures y263–277, leaving a 3 px gap above the sparkline.

Install status of this build: **installed and hash-verified on the Forerunner
165**. The PRG was copied through MTP to `GARMIN\Apps`, read back at 298,172
bytes with SHA-256
`59A4C4F0F0D986D7B66B35F84C0E87E1EE48A54EAC717429960CE05B698B590A` (`fr165`),
matching the local build. The `fr165m` build has SHA-256
`0FB43805F1136921D43C5E6D7E5361B73E2FE4A88DEF93C6F73BFC2E29B8025B`. Select
Settings → Watch Face → **FR165 Resource Face** on the watch.

## Pixel heart animation — 2026-11-24

Plan: `docs/superpowers/plans/2026-11-24-pixel-heart-animation.md`; spec:
`docs/superpowers/specs/2026-11-24-pixel-heart-animation-design.md`.

The HR heart is now a four-frame pixel sprite rather than a static vector mark.
`tools/makeglyphs.ps1` generates `Pulse0.png` … `Pulse3.png` as 24×24 alpha
bitmaps with hard alpha 0/255 edges and Mockup A's cyan accent (`#7EE9F8`). Ink
heights are 17, 15, 19 and 17 px: resting heart, contraction, flare, settle.
Frame 0 uses the prior heart's cyan accent, 17 px ink height and icon centre;
the simulator identity comparison is recorded below.

Motion is deliberately small and cheap:

- a 300 ms repeating `Toybox.Timer.Timer` requests redraws only while the face is
  awake; it is started in `onShow()` / `onExitSleep()` and stopped in `onHide()` /
  `onEnterSleep()`;
- AOD remains blank because `_sleeping` still returns before any drawing;
- animation ticks skip `collectData()` and reuse the last sensor sample;
- the frame advances once per tick only when the HR card is visible and `_hr > 0`;
  with no HR reading the sprite resets to frame 0;
- no clock, card, bar, ring, date, setting or persistence behaviour changed.

The harness was extended with red/green assertions for the generated frames,
timer lifecycle, tick data skip, HR-only advance and frame-0 centring. Final run:
`UI refresh checks PASS`. Both `monkeyc.bat` builds report `BUILD SUCCESSFUL`
with no warnings; sizes and hashes are listed in the Builds table above.

Simulator frame capture: **passed**. Twelve client screenshots were captured at
120 ms intervals and cropped at `(87, 231)` to 390 × 390. The heart region at
`(85, 230)` 24 × 24 matched the generated sprite masks exactly (0 mismatched
pixels) in four distinct states; the full-face XOR against the first capture was
identical to the heart-region XOR, so no clock, card, bar, ring or date pixels
changed during the 1.4 s capture window.

| Representative capture | Sprite | Heart XOR vs base | Full-face XOR vs base |
|---|---|---:|---:|
| `face04.png` → `docs/preview.png` | `Pulse0` (resting) | 0 | 0 |
| `face01.png` | `Pulse1` (contract) | 41 | 41 |
| `face02.png` | `Pulse2` (flare) | 59 | 59 |
| `face00.png` | `Pulse3` (settle) | 13 | 13 |

The capture was taken from the simulator-deployed animation build. The final
rebuild after review differs only in `onHide()` stale-tick clearing and source
formatting; the draw path and sprite assets are unchanged.

Install status of this build: **not installed — watch not connected**. The MTP
install script reported `Forerunner 165 not found in MTP`; the final PRG is ready
at 300,428 bytes with SHA-256
`26EFA32BA4954CBB67DBDF4E3D16E8BE371974BA57F1B5E8FF95086E512494FB`. Connect the
watch, copy `bin\FR165ResourceWatch.prg` to `GARMIN\Apps`, verify the read-back
hash, then select Settings → Watch Face → **FR165 Resource Face**.

## Battery percent per-glyph advance — 2026-11-25

Harness `UI refresh checks PASS` with the new invariants: `LARGE_PCT_ADV = 18`,
`largeAdv()`/`measureLargeText()` used by both centring and the low-battery rule,
`LgPct.png` at 18×14 with ≥2 px right clearance, and a named `+0.06` diffusion
coverage bias that still emits only alpha 0/255.

| Target | Result | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `BUILD SUCCESSFUL`, no warnings | 684,572 | `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4` |
| `fr165m` | `BUILD SUCCESSFUL`, no warnings | 684,572 | `0FA58C09A0BD25810AD7D48AA9F3ED5CB6CB19CA60633804FAE15BE6F9DCD296` |

Generated `LgPct.png`: 18×14 cell, ink `x0..13`, `y2..13` (14×12), zero partial
alpha pixels, 4 px **right** clearance. The Chrome strip contains 15 source
columns for `%` (`x591..605`); the old 12 px cell dropped the last three, while
the 18 px cell keeps all 15. The faint final source column diffuses to alpha 0,
so 14 columns are opaque. Ink starting at `x0` and ending at `y13` is the atlas
convention shared by every 12×14 large glyph, not clipping.

Simulator verification used `simulator.exe -t fr165`, `monkeydo.bat` with the new
PRG, and a full-client capture because the window position changed between runs.
The face was located at client `(87,231)`; its radial bright stop at face
`(109,70)` reads `(90,36,57)`. The battery label rendered near-white runs
`187..194`, `198..206`, `210..223`: two digit cells at origins `186` and `198`
(exact digits not read from the capture), then a 14 px `%` ink ending at `x223`
from origin `210`. The `%` cell spans `210..227`, giving 4 px right clearance in
the rendered face as well. Capture:
`C:\Users\ASUS\AppData\Local\Temp\opencode\cap\battery-pct\face.png`.

Install status: **VERIFIED — installed on the Forerunner 165**. The watch
reappeared over MTP; `bin\FR165ResourceWatch.prg` was copied to `GARMIN\Apps` and
copied back through the shell. Both source and read-back hashes are
`7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4` (684,572
bytes), and the install script printed `VERIFIED: hashes match - install OK`.
The superseded installed hash was
`CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A`. Windows
still reports the MTP item as 0 bytes; that is the known metadata quirk, not a
failed copy.

On a later check the PRG was no longer listed in `GARMIN\Apps` — most likely the
earlier script's queued MTP delete completing after its own copy. It was copied
again **without deleting** any existing item and read back once more:
684,572 bytes, hash `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4`,
`VERIFIED: hashes match - install OK`.

## 1.1.2 theme switching fix - 2026-12-23

Issue: the wearer reported that the Midnight-Cyan theme could not be changed.
Root cause was the Customize hand-off: `getSettingsView()` returned an
intermediate `FR165SettingsView` that told the wearer to "Press MENU to choose",
but the Forerunner 165 has no MENU-labelled button. In addition, `syncTheme()`
used the cached `_theme` field, so a redraw after the settings view returned
could keep the old palette until `onShow()` ran.

Fix:
- `FR165WatchApp.getSettingsView()` now returns `FR165DataMenu` and
  `FR165DataMenuDelegate` directly, so Watch Face > Customize opens the data
  menu with the Theme row immediately.
- `FR165WatchView.syncTheme()` re-reads `fr165Theme()` from Storage before the
  cache check on every redraw. Returning from Customize applies Midnight,
  Sunset or Aurora even when the redraw does not pass through `onShow()` or
  `onSettingsChanged()`.
- Removed the obsolete `FR165SettingsView` / `FR165SettingsDelegate` landing
  screen; README instructions now describe the FR165 hold-UP > Watch Face >
  FR165 Resource Face > START > Customize path.
- Version bumped to `1.1.2`; generated sprites, `MoAssets.mc`, backgrounds and
  the opaque RGB binary-alpha architecture are unchanged.

Verification:
- `python tools/gen_aa_assets.py` was not rerun because no asset inputs changed.
- `monkeyc.bat -f monkey.jungle -o bin\FR165ResourceWatch.prg -d fr165 ...`:
  `BUILD SUCCESSFUL`, no warnings. PRG size 2,568,108 bytes, SHA-256
  `F2D2F339681405A754D405640B42120792203235AFF6E70E822AF52A3E7F5C2F`.
- `python tools/check_ui_refresh.py`: `UI refresh checks PASS` with new
  assertions for the direct menu hand-off, removal of the landing screen and
  the Storage re-read in `syncTheme()`.
- Simulator loaded the rebuilt PRG with `monkeydo.bat` on `fr165` and rendered
  the face without a runtime error.
- Watch install: **VERIFIED - installed on the Forerunner 165**. The watch
  appeared over MTP as `Forerunner 165`; `bin\FR165ResourceWatch.prg` was copied
  to `Internal Storage\GARMIN\Apps` and copied back to the PC. Both the local
  PRG and read-back were 2,568,108 bytes with SHA-256
  `F2D2F339681405A754D405640B42120792203235AFF6E70E822AF52A3E7F5C2F`;
  the install script printed `VERIFIED: hashes match - install OK`.

## 1.2.0 brilliant-design upgrade - 2026-12-24

Scope: Garmin Connect settings, thin AOD clock, four new data metrics, daily
goal ring and weekly chart goal line. The verified 1.1.2 theme-switch fix,
opaque RGB sprite pipeline, 390 x 390 radial backgrounds and core layout
constants are unchanged.

| Product | File | Size | SHA-256 |
|---|---|---:|---|
| `fr165` | `bin/FR165ResourceWatch.prg` | 2,618,060 bytes | `D882AF0F31C36E96C90003E507FD855303ED41088DD5958A31E3F96A649DCB70` |
| `fr165m` | `bin/FR165ResourceWatch_fr165m.prg` | 2,618,060 bytes | `C42498EBBDDDE144E153B480E03B9B138AA0B34BB2A0BBBE44BD0E149FA3B9BA` |

Both targets built with Connect IQ SDK 9.3.1 using `monkeyc.bat ... -w -l 1`
and reported `BUILD SUCCESSFUL` with no warnings. `python tools/check_ui_refresh.py`
passed with updated assertions for Properties settings, AOD, new metrics,
goal ring, weekly goal line and the 1,222 generated PNGs (1,218 opaque RGB
drawable references in `MoAssets.mc`, binary 0/255 alpha only).

API decisions verified against `fr165.api.debug.xml` and SDK 9.3.1 docs:

* `ComplicationSubscriber` added to `manifest.xml`. `COMPLICATION_TYPE_BODY_BATTERY`
  (23) and `COMPLICATION_TYPE_STRESS` (22) exist on FR165's API 5.2 device
  build. Body Battery falls back to `SensorHistory.getBodyBatteryHistory()`;
  Stress falls back to `ActivityMonitor.Info.stressScore`.
* `COMPLICATION_TYPE_SLEEP_SCORE` (42, API 6.0.2) is **not** exported on the
  FR165 API 5.2 build and caused a runtime `Symbol Not Found Error` when
  referenced. Sleep therefore uses `ActivityMonitor.Info.isSleepMode` and shows
  `YES` / `NO` (`SLP Y` / `SLP N` in the mini lane), avoiding a dead metric or
  compiler deprecation warning.
* `Toybox.Weather.getCurrentConditions()` needs no manifest permission for
  temperature; `Positioning` would only add the optional observation location.
* Settings use `resources/settings/properties.xml` + `settings.xml` with
  `Properties.getValue()` / `Properties.setValue()`. `fr165MigrateStorage()`
  copies 1.1.x Storage values once on first launch; `fr165SetNumber()` writes
  both stores so the on-device menu and Garmin Connect stay in sync.

Simulator verification (`fr165`, SDK 9.3.1):

* Default face: goal ring visible just inside the conic track at 70% progress
  (3,500 / 5,000 simulator steps); dashed weekly goal line and today's bar
  render in the chart; `UI refresh checks PASS`.
* Fresh-id test build with Properties defaults for the new fields: Sunset theme
  applied from `colorTheme=1`; mini chips `SLP N` and `STR 30`; Body Battery
  36% with pulse-battery icon; Stress 30 with lightning icon; Weather 16 with
  sun/cloud icon and generated `?C` unit strip; goal ring orange and steps
  chart goal line dashed.
* Forced-AOD test build (`_sleeping = true`): thin dim seven-segment `12:56`
  with theme-coloured colon on black, no background, rings, sprites or pulse
  timer. Test PRGs and temporary source/manifest edits were removed and the
  release PRGs rebuilt afterwards.

Install status: **VERIFIED - installed on the Forerunner 165**. The watch
appeared over MTP as `Forerunner 165`; `bin\FR165ResourceWatch.prg` was copied
to `Internal Storage\GARMIN\Apps` without deleting any existing item and copied
back to `C:\Users\HP\AppData\Local\Temp\opencode\verify120`. Both the local
PRG and read-back were 2,618,060 bytes with SHA-256
`D882AF0F31C36E96C90003E507FD855303ED41088DD5958A31E3F96A649DCB70`; the
install script printed `VERIFIED: hashes match - install OK`. The superseded
verified 1.1.2 install was
`F2D2F339681405A754D405640B42120792203235AFF6E70E822AF52A3E7F5C2F`.
