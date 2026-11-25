# FR165 Resource Watch Face

A procedurally drawn Connect IQ watch face for the **Garmin Forerunner 165** and
**Forerunner 165 Music** (390 x 390 AMOLED, Connect IQ API 5.2).

Marks are drawn procedurally in `onUpdate()` over one of three full-screen
390 x 390 pre-dithered radial backgrounds (Midnight Cyan, Sunset Amber or
Aurora Green), blitted once. The remaining assets are error-diffused alpha
clock runs, card values, large battery/date glyphs and pixel-heart frames.
Each background is stored near-raw in the PRG, so version `1.1.0` builds are
larger per target — a size trade accepted with the "exact mockup" design
choice; both targets still build and load in the simulator without a warning.

## Preview

Live 390 × 390 simulator captures of the default face:

| Midnight Cyan | Sunset Amber |
| --- | --- |
| ![Midnight Cyan watch face](docs/preview.png) | ![Sunset Amber watch face](docs/preview-sunset.png) |

The 1.1.0 release adds Aurora Green (`#123F35` → `#030B0B`, mint accents) and
error-diffused glyph edges; the default layout, type sizes and data are unchanged.

---

## What it shows

| Area | Content |
| --- | --- |
| Outer ring       | One continuous conic ring with two lit lanes — heart rate from 100° to 179° |
|                  | (lower left) and battery from 294° to 381° (upper right) — plus a single     |
|                  | gap at 280°–294°. Twelve index ticks sit just outside the band, every 30°.   |
|                  | Low battery (≤20%) shows a rule under the percentage instead of a warning    |
|                  | colour.                                                                      |
| Top              | Radial gradient glowing from 28% / 18% of the square, dithered so it reads    |
|                  | smooth on the 16-bit panel, with a soft inset vignette. Midnight Cyan uses    |
|                  | #0D3A4E → #0A2C3E → #071426 → #02070E; Sunset Amber uses #5A2438 → #3D192A → |
|                  | #1F0E1B → #0D0710; Aurora Green uses #123F35 → #0C2E29 → #071C1A → #030B0B. |
|                  | The battery icon and enlarged percentage sit up top in near-white ink.       |
| Centre           | Digital clock rasterised from Mockup A's **system-ui 800** via headless      |
|                  | Chrome as whole-hour/whole-minute PNG runs with a theme-coloured two-dot     |
|                  | separator; the hour is not zero padded, so 9:42 reads `9:42`. AM/PM is not   |
|                  | shown. An icon and the selected middle field sit below.                      |
| Mini lane        | A compact chip on each side of the pixel heart at y205. Defaults are Floors  |
|                  | (`FLR`) and Active minutes (`ACT`); both are configurable, including Off.    |
| Left card        | Icon-led data field at x111: heart rate by default, with a static heart icon |
|                  | and a 24-sample trend sparkline. The moving heart lives in the mini lane.    |
| Right card       | Icon-led data field at x279: today's distance by default, in km.             |
| Bottom           | Seven unlabelled bars for the selected metric, today solid and past days      |
|                  | washed back. The enlarged date sits underneath (`NOV 23`).                   |

The centre is deliberately quiet: the clock carries the face, the mini lane
uses the empty band below it, and the selected middle field sits under that at
roughly two-thirds of the clock's weight. An earlier revision drew a large
steps dial here; it was removed in favour of an icon and a number. All three
cards are icon-led: `HR`, `BPM`, `DIST`, `STEPS`, the day letters and the weekly
caption were dropped because the small type made the face look cluttered. The
side cards moved inward 14 px so their icons and values clear the ring without
changing the value type size.

### Changing the data

Connect IQ watch faces cannot receive normal button presses or taps; the watch
firmware owns those events. This face therefore uses the supported **on-device
settings** flow instead:

1. Long-press the watch face.
2. Choose **Settings** / the gear icon for **FR165 Resource Face**.
3. Press **MENU** (or START) and select a row. Each press advances that field to
   the next option; the current choice is shown under the row label.

The middle, left and right cards can each show Steps, Distance, Heart rate,
Calories, Floors, Active minutes, Battery or App check, or be turned **Off**.
The app check displays `YES` / `NO` for the app selected in the **App check**
row (Spotify, Readiness+, YouTube Music or Strava Relative Effort). Connect IQ can
test a known app ID but cannot list installed apps, so this is a fixed choice
rather than a live app browser. The seven day bars can show Distance, Steps,
Calories, Floors or Active minutes. The date row can be switched between
**Bottom** and **Off**. **Theme** cycles Midnight → Sunset → Aurora.
**Mini left** and **Mini right** use the same metric list as the cards (including
Off) and default to Floors and Active minutes. Choices are stored on the watch
and survive a restart; a theme change repaints the face immediately.

The always-on screen is intentionally blank: on entering low-power mode the face
clears to black instead of drawing a dim clock, so AOD has nothing to burn in.

### Differences from the supplied design

* The supplied `layout.xml` used drawable ids such as `BatteryGauge` that are not
  valid Connect IQ resources, so the XML layout was dropped and the whole face
  is drawn procedurally instead.
* The face follows Mockup A: a **radial gradient** glowing from 28% / 18% of the
  square, with a 34 px inset vignette. Midnight Cyan keeps the original
  #0D3A4E → #0A2C3E → #071426 → #02070E ramp, cyan accents (#7EE9F8 icons,
  #6CE6F5 separator) and cyan pulse. Sunset Amber uses #5A2438 → #3D192A →
  #1F0E1B → #0D0710 with #FFB86B accents, separator and pulse. Aurora Green
  uses #123F35 → #0C2E29 → #071C1A → #030B0B with #7EF7B0 accents, separator
  and pulse. Text ink stays near-white (#F2FAFC) in all three themes, so the
  typed glyph atlases are not duplicated. Every mark is blended with the
  background beneath it to fake transparency.
* The watch panel is **16-bit (RGB565)**, so a plain ramp bands badly. Each
  theme's gradient is baked into a full-screen 390 x 390 PNG with the same
  8-phase column-shifted ordered dither: every 8 x 8 block averages back to the
  exact intended radial colour, including the identical vignette geometry.
  `drawBackground()` blits the active theme once; generating both files is
  documented in the developer notes below.
* The Talina demo font has no numerals. Lilita One read too rough at watch size,
  Poppins SemiBold still felt soft, and an early GDI+ Montserrat Bold raster was
  measurably narrower than the mockup. The shipped clock therefore uses Mockup
  A's own CSS font: headless Chrome renders `system-ui` 800 at 57 px (scaled
  292 → 390) into 24 hour runs (`resources/drawables/H0.png` … `H23.png`) and
  60 minute runs (`M00.png` … `M59.png`). Each whole run is centred in one
  93 × 58 cell and diffused as a single image, so Chrome's letter spacing is
  baked in and no pair of digits can collide. The SDK's bitmap-font
  `antialias="true"` flag still compiles to a 1-bit mask here; Floyd–Steinberg
  diffusion spreads the intermediate coverage instead of a visible 4 × 4 grid.
* The date was moved out from between the clock and the middle card, where it
  crowded the face, to its own quiet row under the weekly bars. The header stays
  battery-only.
* The five pagination dots at the bottom are replaced by seven unlabelled day
  bars, which give a useful at-a-glance sense of the week without adding type.
* The centre steps dial is replaced by a footprint icon and a small step total,
  so the middle stays light while still showing today's steps.
* The clock's colon is drawn as two dots in the theme's separator colour between
  two equally wide run cells, so it sits exactly on the centre line. The hour is
  not zero padded (`9:42`, not `09:42`) and AM/PM is not shown.
* Pace is not available to a watch face (there is no active activity), so the
  right card shows today's distance instead.
* `ActivityMonitor.Info.distance` is documented in **centimetres**, not metres,
  so it is divided by 100 before use. Getting this wrong makes the distance card
  and the weekly bars read 100× too large.
* Visual polish: 12 ticks every 30° just outside the ring (rounded gauge ends
  were dropped), and a hairline baseline under the weekly bars.
* The weekly bar history is persisted with `Application.Storage` and shifted
  when the calendar day changes.

---

## Project layout

```
FR165ResourceWatch/
├── manifest.xml                     # app id, version 1.1.0, products, permissions
├── monkey.jungle                    # build config
├── developer_key.der                # signing key used by monkeyc -y
├── source/
│   ├── FR165WatchApp.mc             # AppBase entry point, settings view hook
│   ├── FR165WatchView.mc            # drawing, themes, mini lane, data, storage
│   └── FR165Settings.mc             # on-device settings menu (10 rows)
└── resources/
    ├── drawables/drawables.xml      # all declared drawables
    ├── drawables/launcher_icon.png  # 54 x 54 px
    ├── drawables/bg_radial.png      # Midnight 390 x 390 dithered background
    ├── drawables/bg_radial_sunset.png # Sunset 390 x 390 dithered background
    ├── drawables/bg_radial_aurora.png # Aurora 390 x 390 dithered background
    ├── drawables/H0.png … H23.png, M00.png … M59.png  # whole clock runs
    ├── drawables/Gl*.png, Lg*.png   # tiny and enlarged alpha glyph atlases
    ├── drawables/Pulse0..3.png      # cyan pixel-heart frames
    ├── drawables/PulseS0..3.png     # amber pixel-heart frames
    ├── drawables/PulseG0..3.png     # Aurora green pixel-heart frames
    └── strings/strings.xml
docs/
├── preview.png                      # Midnight live simulator capture
├── preview-sunset.png               # Sunset live simulator capture
└── Montserrat-OFL.txt               # historical GDI+ clock-font licence
```
Live 390 x 390 simulator crops are checked in at `docs/preview.png` and
`docs/preview-sunset.png`. They show the matching radial glow, theme accents,
enlarged battery/date, mini chips with the resting pixel heart, icon-led cards
clear of the ring, and the twelve outside index ticks.

---

## Build

You need the Garmin Connect IQ SDK (tested with **9.3.0**) and a Java runtime on
`PATH`.

### Option A - command line

From the project directory:

```bat
"%APPDATA%\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin\monkeyc.bat" ^
    -f monkey.jungle -d fr165 -o bin\FR165ResourceWatch.prg ^
    -y developer_key.der -w -l 1
```

Replace `-d fr165` with `-d fr165m` to build for the Forerunner 165 Music.
`-w` keeps warnings visible and `-l 1` enables optimisations.

### Option B - VS Code

1. Install the **Monkey C** extension by Garmin.
2. Open this folder and select the `fr165` device in the status bar.
3. Run **Monkey C: Build for Device**.

The output is `bin/FR165ResourceWatch.prg`.

> The bundled `developer_key.der` is a throwaway 4096-bit key generated for this
> project. Generate your own with `monkeyc -g` before publishing to the Connect IQ
> store.

---

## Install on the watch

1. Connect the watch by USB and open it in Explorer.
2. Copy `bin/FR165ResourceWatch.prg` into the `GARMIN\APPS` folder on the device.
3. Eject safely and disconnect.
4. On the watch: **Settings → Watch Face** (or long-press the face) and pick
   **FR165 Resource Face**. Long-press again and choose **Settings** to change
   the theme, mini slots, cards and week bars.

Status: this battery-percent revision of `1.1.0` is **installed and
hash-verified** on the Forerunner 165. The `fr165` PRG is 684,572 bytes with
SHA-256 `7F7E86C2D799B53E1AD5452D09A8B652154CA578EBB513196626D50F5D61F6A4`;
copying it back off the watch through MTP produced the same hash
(`VERIFIED: hashes match - install OK`). The previous installed build was
`CA26595B250280C61E0F0566852F0E7A63F00D8BC406AEA251ACB34BCF9DEF3A`.

The watch exposes MTP only (no drive letter), and Windows reports every file in
`GARMIN\APPS` as **0 bytes** — that is an MTP metadata quirk, not a failed copy.
To confirm an install, copy the `.prg` back off the watch and compare its
SHA-256 with the local build; a matching hash means the transfer was intact.

To install via Garmin Express instead, zip the `.prg` and use the Connect IQ
store's developer upload flow.

---

## Run in the simulator

```bat
"%APPDATA%\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin\simulator.exe" -t fr165
"%APPDATA%\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin\monkeydo.bat" bin\FR165ResourceWatch.prg fr165
```

`monkeydo` blocks while the app runs, so start it in a separate terminal.

---

## Notes for developers

* **Imports:** SDK 9.3 no longer resolves type names through `using`, so every
  file uses `import Toybox.X;`.
* **`getInitialView()`** must return `[WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates]`.
* **Angles:** `Dc.drawArc(x, y, r, attr, start, end)` measures degrees from
  3 o'clock, but its angles grow **counter-clockwise** (90 = 12 o'clock,
  270 = 6 o'clock). The code elsewhere thinks in screen angles (0 = 3 o'clock,
  growing clockwise), so `drawRingArc()` converts with `api = 360 - screen` and
  draws the mirrored range with `ARC_COUNTER_CLOCKWISE`. Passing the
  already-converted range with `ARC_CLOCKWISE` draws the complement of the arc.
* **Text metrics:** line heights are `FONT_XTINY` 30, `FONT_SMALL` 45,
  `FONT_MEDIUM` 53 and `FONT_NUMBER_MEDIUM` 109 px; the uppercase ink is about
  0.6 x the line height. The layout constants in `FR165WatchView.mc` are chosen
  so every box clears the ring (inner radius 179.5 px).
* **Permissions:** `SensorHistory` (heart-rate history for the sparkline) and
  `UserProfile` (max heart rate for the gauge scale).
* **Radial assets:** `bg_radial.png`, `bg_radial_sunset.png` and
  `bg_radial_aurora.png` are generated by `tools/makebg.ps1` from their four
  stops and the identical inset vignette. The 8-phase column-shifted ordered
  dither uses only levels exact on a 5/6/5 (RGB565) panel, and the script
  verifies every 8 x 8 block mean against the ideal radial colour. Regenerate
  them with the generator if a palette or the centre ever changes;
  `tools/check-ui-refresh.ps1` checks the rest of the UI invariants.
* **Type edges:** `Dc.setAntiAlias(true)` only affects primitives, and both the
  font converter and PNG alpha collapse to a 1-bit mask on the FR165 (measured:
  a 341-pixel grayscale-alpha digitis produced no extra on-screen grey levels).
  The atlases therefore use binary alpha masks whose intermediate coverage is
  spread with Floyd–Steinberg error diffusion by `tools/glyph-alpha.ps1`, called
  from `tools/makeglyphs.ps1`, with a small `+0.06` coverage bias tuning which
  binary edge pixels turn on. That avoids the visible 4 × 4 grid of the older
  ordered dither without claiming true anti-aliasing. The clock now uses
  whole-run PNGs in one 93 × 58 cell per run; the card, tiny and large atlases
  keep their unchanged cells and advances, except the battery `%`, which uses
  its own 18 px cell and advance (matching the wider `xadvance` in the reference
  font atlases) so its ink is no longer clipped into a digit-width cell.
* **Nullable members:** a typed member that can be null must be declared
  `as SomeType or Null`; `private var x as SomeType;` is rejected by the compiler
  even though it has no initialiser.
* **Storage keys:** `dataCenter`, `dataLeft`, `dataRight`, `dataChart` and
  `showDateBottom` hold the wearer's choices. Version `1.1.0` adds `colorTheme`
  (0 Midnight, 1 Sunset, 2 Aurora), `miniLeft`, `miniRight` and `appCheck`
  (0 Spotify, 1 Readiness+, 2 YouTube Music, 3 Strava Relative Effort); missing or
  hand-edited values fall back to Midnight / Floors / Active minutes / Spotify.
  Weekly history uses
  `weekM2` / `weekKey2` for distance (kept for compatibility with earlier
  builds) and `histV<n>` / `histK<n>` for the other chart metrics, where `<n>` is
  the metric id. The `2` suffix on the distance keys discards data written by an
  earlier build that stored centimetres as metres.
* **Theme sync:** the selected background bitmap is cached; SDK 9.3 calls
  `FR165WatchApp.onSettingsChanged()` (not a `WatchUi.View` callback), which
  reloads the retained view's stored choices before requesting a redraw.
  `syncTheme()` swaps the cached bitmap only when the theme index changes, so the
  300 ms animation ticks do not reload a resource.
  `currentBackgroundResource()` returns `Lang.ResourceId` so the `loadResource()`
  call type-checks under SDK 9.3.
