# FR165 Resource Watch Face

A procedurally drawn Connect IQ watch face for the **Garmin Forerunner 165** and
**Forerunner 165 Music** (390 x 390 AMOLED, Connect IQ API 5.2).

Marks are drawn procedurally in `onUpdate()` over a full-screen 390 x 390
pre-dithered radial background (`bg_radial.png`), blitted once. The remaining
assets are ten alpha-matted clock digits. That full-screen asset is stored
near-raw in the PRG, so the build is about 301 KB per target — a size trade
accepted with the "exact mockup" design choice; both targets still build and
load in the simulator without a warning.

---

## What it shows

| Area | Content |
| --- | --- |
| Outer ring       | One continuous conic ring with two lit lanes — heart rate from 100° to 179° |
|                  | (lower left) and battery from 294° to 381° (upper right) — plus a single     |
|                  | gap at 280°–294°. Twelve index ticks sit just outside the band, every 30°.   |
|                  | Low battery (≤20%) shows a rule under the percentage instead of a warning    |
|                  | colour.                                                                      |
| Top              | Radial gradient glowing from 28% / 18% of the square (#0D3A4E → #0A2C3E →    |
|                  | #071426 → #02070E), dithered so it reads smooth on the 16-bit panel, with a  |
|                  | soft inset vignette. Only the battery icon + percentage sit up top, in       |
|                  | near-white ink.                                                              |
| Centre           | Digital clock in **Montserrat Bold** (clean, tabular numerals) with a        |
|                  | cyan two-dot separator; the hour is not zero padded, so 9:42 reads `9.42`.   |
|                  | AM/PM is not shown. An icon and the selected middle data field sit below.    |
| Left card        | Icon-led data field: heart rate by default, with a 24-sample trend sparkline.|
| Right card       | Icon-led data field: today's distance by default, in km.                      |
| Bottom           | Seven unlabelled bars for the selected metric, today solid and past days      |
|                  | washed back. The date sits underneath (`NOV 23`).                            |

The centre is deliberately quiet: the clock carries the face, and the selected
middle field sits under it at roughly two-thirds of the clock's weight. An
earlier revision drew a large steps dial here; it was removed in favour of an
icon and a number. All three cards are icon-led: `HR`, `BPM`, `DIST`, `STEPS`, the
day letters and the weekly caption were dropped because the small type made the
face look cluttered.

### Changing the data

Connect IQ watch faces cannot receive normal button presses or taps; the watch
firmware owns those events. This face therefore uses the supported **on-device
settings** flow instead:

1. Long-press the watch face.
2. Choose **Settings** / the gear icon for **FR165 Resource Face**.
3. Press **MENU** (or START) and select a row. Each press advances that field to
   the next option; the current choice is shown under the row label.

The middle, left and right cards can each show Steps, Distance, Heart rate,
Calories, Floors or Active minutes, or be turned **Off**. The seven day bars can
show Distance, Steps, Calories, Floors or Active minutes. The date row can be
switched between **Bottom** and **Off**. Choices are stored on the watch and
survive a restart.

The always-on screen is intentionally blank: on entering low-power mode the face
clears to black instead of drawing a dim clock, so AOD has nothing to burn in.

### Differences from the supplied design

* The supplied `layout.xml` used drawable ids such as `BatteryGauge` that are not
  valid Connect IQ resources, so the XML layout was dropped and the whole face
  is drawn procedurally instead.
* The face follows Mockup A: a **radial gradient** glowing from 28% / 18% of the
  square through #0D3A4E → #0A2C3E → #071426 → #02070E, with a 34 px inset
  vignette. Marks use one near-white ink (#F2FAFC) plus two cyan accents
  (#7EE9F8 for the metric icons, #6CE6F5 for the clock separator), each blended
  with the background beneath it to fake transparency. The ramp is deliberately
  dark at its bright end so every mark keeps at least 4.5:1 contrast.
* The watch panel is **16-bit (RGB565)**, so a plain ramp bands badly. The
  gradient is baked into one full-screen 390 x 390 PNG with an 8-phase
  column-shifted ordered dither: every 8 x 8 block averages back to the exact
  intended radial colour, including the vignette. `drawBackground()` blits it
  once; generating it is documented in the developer notes below.
* The Talina demo font has no numerals. Lilita One read too rough at watch size,
  and Poppins SemiBold still felt soft, so the clock now uses **Montserrat Bold**
  (SIL Open Font License, see `docs/Montserrat-OFL.txt`). The SDK's bitmap-font
  `antialias="true"` flag still compiles to a 1-bit mask on this device, so the
  clock is drawn from ten alpha PNG glyphs (`resources/drawables/digit0.png` …
  `digit9.png`) instead: each is rasterised 8x from the TTF with grayscale
  antialiasing, downsampled to a 71 px ink height, and placed on a 67 px tabular
  advance. That keeps the curves smooth and the time centred as the hour changes.
* The date was moved out from between the clock and the middle card, where it
  crowded the face, to its own quiet row under the weekly bars. The header stays
  battery-only.
* The five pagination dots at the bottom are replaced by seven unlabelled day
  bars, which give a useful at-a-glance sense of the week without adding type.
* The centre steps dial is replaced by a footprint icon and a small step total,
  so the middle stays light while still showing today's steps.
* The clock's colon is drawn as two dots, the hours and minutes are drawn as
  separate runs with a little extra tracking, and the hour is not zero padded
  (`9.42`, not `09.42`) with the whole clock kept centred. AM/PM is not shown.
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
├── manifest.xml                     # app id, products (fr165 / fr165m), permissions
├── monkey.jungle                    # build config
├── developer_key.der                # signing key used by monkeyc -y
├── source/
│   ├── FR165WatchApp.mc             # AppBase entry point, settings view hook
│   ├── FR165WatchView.mc            # all drawing, data collection, persistence
│   └── FR165Settings.mc             # on-device data-field settings menu
└── resources/
    ├── drawables/drawables.xml      # launcher icon, radial asset, clock digits
    ├── drawables/launcher_icon.png  # 54 x 54 px
    ├── drawables/bg_radial.png      # 390 x 390 ordered-dithered radial asset
    ├── drawables/digit0.png         # alpha-matted Montserrat Bold clock glyphs
    │   … digit9.png                 # (8x supersampled from the TTF)
    └── strings/strings.xml
docs/
├── preview.png                      # live simulator capture
└── Montserrat-OFL.txt               # clock font licence
```
A live-capture preview is checked in at `docs/preview.png` (390 x 390 simulator
crop, with the radial glow and vignette, cyan accents, smooth alpha-matted clock,
bare icon-led cards and the twelve outside index ticks).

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
   which data the cards and week bars show.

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
* **Radial asset:** `resources/drawables/bg_radial.png` is generated by
  `tools/makebg.ps1` from the four Mockup-A stops and the inset vignette. Its
  8-phase column-shifted ordered dither uses only levels exact on a 5/6/5
  (RGB565) panel, and the script verifies every 8 x 8 block mean against the
  ideal radial colour (currently 0.47 / 255). Regenerate it with the generator
  if the palette or centre ever changes; `tools/check-ui-refresh.ps1` checks the
  rest of the UI invariants.
* **Clock edges:** `Dc.setAntiAlias(true)` only affects primitives, and the font
  converter emits a 1-bit glyph mask on this device even with `antialias="true"`.
  The clock therefore uses PNG alpha bitmaps; `drawBitmap()` blends them through
  the device's `alphaBlendingSupport`, preserving the supersampled edge levels.
* **Nullable members:** a typed member that can be null must be declared
  `as SomeType or Null`; `private var x as SomeType;` is rejected by the compiler
  even though it has no initialiser.
* **Storage keys:** `dataCenter`, `dataLeft`, `dataRight`, `dataChart` and
  `showDateBottom` hold the wearer's choices. Weekly history uses `weekM2` /
  `weekKey2` for distance (kept for compatibility with earlier builds) and
  `histV<n>` / `histK<n>` for the other chart metrics, where `<n>` is the metric
  id. The `2` suffix on the distance keys discards data written by an earlier
  build that stored centimetres as metres.
