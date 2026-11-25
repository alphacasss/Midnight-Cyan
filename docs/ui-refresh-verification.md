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

## 1.1.0 verification

- `tools/check-ui-refresh.ps1` → `UI refresh checks PASS`; the version assertion
  locks `manifest.xml` to `1.1.0`.
- Battery and App check join the card and mini-slot metric lists. App check uses
  `System.isAppInstalled("store-id://…")` for the app chosen in the customize
  menu (Spotify, Komoot, YouTube Music, Strava Relative Effort) and fails closed
  on an invalid or missing target. Connect IQ cannot enumerate installed apps;
  the menu is a fixed ID picker, not a live app browser.
- Aurora Green adds stops `0x123F35`, `0x0C2E29`, `0x071C1A`, `0x030B0B` with
  `0x7EF7B0` accent/colon/pulse; text ink stays `0xF2FAFC` in all three themes.
  `tools/makebg.ps1` reports a worst 8×8 block mean error of `0.45 / 255` for
  Aurora (target `< 1.0`), with Midnight and Sunset byte-stable.
- `tools/makeglyphs.ps1` applies a 4×4 Bayer dither to every antialiased edge so
  the panel's 1-bit alpha path renders intermediate coverage as a fine texture.
  Cell sizes and advances are unchanged; the harness checks alpha 0/255 only.
- Install status: **installed and hash-verified on the Forerunner 165**. The
  install script resolved `GARMIN\Apps`, copied `bin\FR165ResourceWatch.prg`,
  read back 624,188 bytes with SHA-256
  `E49C32461407D63939CE91C3C86366F94B72306920179B8FD1B9449034DE15B6`, and
  printed `VERIFIED: hashes match - install OK`. The watch reported the remote
  entry as 0 bytes, the known MTP metadata quirk; the copy-back hash is
  authoritative. If it is not already active, select Settings → Watch Face →
  **FR165 Resource Face** on the watch.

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

