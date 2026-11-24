# Bigger Type, Mini Data Lane, and Themes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Enlarge the battery/date, move the HR pulse into a new configurable mini data lane, shift HR/distance cards inward to clear the ring, and add a switchable Sunset Amber theme.

**Architecture:** Keep the existing procedural watch face and Chrome-rendered alpha glyph pipeline. Add one dedicated large glyph atlas, one second dithered background, four amber pulse frames, three new stored settings, and a theme-indexed palette layer. The harness in `tools/check-ui-refresh.ps1` is the red/green gate for every task.

**Tech Stack:** Connect IQ Monkey C, SDK 9.3.0 / API 5.2, `monkeyc.bat`, `monkeydo.bat`, PowerShell generators/harness, headless Chrome glyph rendering, System.Drawing PNG generation.

**Spec:** `docs/superpowers/specs/2026-11-24-layout-data-themes-design.md`

## Global Constraints

- Version must be `1.0.4`.
- Products: `fr165` and `fr165m`; both must build `BUILD SUCCESSFUL` with no warnings.
- SDK path: `C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin`.
- Keep `RING_RADIUS = 183`, ring angles `100/179/280/294/381`, 12-tick loop `d += 30`, bar width 15, gap 11, compact `NOV 23` date form.
- Keep all existing data sources, settings keys, storage keys, day rollover, cmâ†’m conversion, HR sampling, AOD blank clear, and 300 ms awake-only animation cadence.
- No new permission, setting library, or runtime recolouring of the background bitmap.
- Text ink stays `0xF2FAFC` in both themes; only background, accent, colon, and pulse ink change.
- No git repository exists; use the checkpoint directory `C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint` instead of commits.
- Watch install is external: requires MTP device `Forerunner 165` and copy-back SHA-256 verification.

## Review Focus

- Theme changed while the face is visible â†’ new background/accent must apply without a restart. Owned by Task 2, tested by harness assertions for `onSettingsChanged()`, `syncTheme()`, and both background resources.
- HR unavailable or HR assigned to multiple cards â†’ pulse must reset to frame 0 and advance at most once per animation tick. Owned by Task 4, tested by moved frame-advance assertions in `drawMiniLane()` and absence from `drawDataCard()`.
- Low battery with the enlarged label â†’ warning rule must use the same truncated integer and new glyph width. Owned by Task 1, tested by `batteryPct <= 20` and enlarged battery draw assertions.
- Mini slot set to Off â†’ no stale chip text or outline. Owned by Task 4, tested by `miniText(METRIC_NONE) == ""` and guarded chip drawing assertions.
- Both themes must keep pre-blend parity â†’ `makebg.ps1` and `radialColor()` must use the same four stops. Owned by Task 2, tested by exact palette-value assertions in generator and source.

---

## File structure

- `tools/check-ui-refresh.ps1` â€” single red/green harness; extended in every task.
- `tools/makebg.ps1` â€” generates both 390Ã—390 dithered backgrounds.
- `tools/makeglyphs.ps1` â€” generates clock, value, tiny, large tiny, and pulse sprites for both themes.
- `resources/drawables/bg_radial.png` â€” unchanged Midnight background.
- `resources/drawables/bg_radial_sunset.png` â€” new Sunset background.
- `resources/drawables/Lg*.png` â€” new enlarged battery/date glyphs.
- `resources/drawables/PulseS0.png` â€¦ `PulseS3.png` â€” new amber pulse frames.
- `resources/drawables/drawables.xml` â€” declarations for all new resources.
- `source/FR165Settings.mc` â€” new setting keys, IDs, defaults, menu labels, helpers.
- `source/FR165WatchView.mc` â€” theme state/palette, enlarged text, mini lane, B1 card positions, moved pulse.
- `source/FR165WatchApp.mc` â€” unchanged except version-driven rebuild; settings view already registered.
- `manifest.xml` â€” version bump only.
- `README.md`, `docs/ui-refresh-verification.md`, `.superpowers/sdd/2026-11-24-layout-data-themes/progress.md`, `docs/preview.png`, `docs/preview-sunset.png` â€” records and evidence.
- `bin/FR165ResourceWatch.prg`, `bin/FR165ResourceWatch_fr165m.prg` â€” build outputs.

---

### Task 1: Enlarged battery and date glyphs

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Modify: `tools/makeglyphs.ps1`
- Modify: `resources/drawables/drawables.xml`
- Create: `resources/drawables/Lg*.png`
- Modify: `source/FR165WatchView.mc`

**Interfaces:**
- Consumes: `GLYPH_CHARS`, `glyphIndex(ch as String) as Number`, Chrome glyph renderer in `tools/makeglyphs.ps1`.
- Produces: `LARGE_ADVANCE = 12`, `LARGE_GLYPH_IDS`, `drawLargeTinyText(dc as Graphics.Dc, x as Number, cy as Number, text as String, centered as Boolean) as Void`; battery and date call it.

- [x] **Step 1: Write the failing assertions**

In `tools/check-ui-refresh.ps1`, replace the existing battery-label and date
`drawTinyText` assertions with the large-glyph assertions below, then add the
remaining checks after the tiny-glyph section:

```powershell
Assert ($glyphGen -match 'LARGE_GLYPH_PREFIX\s*=\s*"Lg"') 'large glyph generator prefix missing'
Assert ($glyphGen -match '-W 12 -H 14') 'large glyph generator size wrong'
Assert ($xml -match 'id="LgA"\s+filename="LgA\.png"') 'large glyph drawables missing'
Assert ($xml -match 'id="LgPct"\s+filename="LgPct\.png"') 'large percent glyph missing'
Assert ($src -match 'const\s+LARGE_ADVANCE\s*=\s*12') 'large glyph advance not 12'
Assert ($src -match 'function\s+drawLargeTinyText\(dc as Graphics\.Dc') 'drawLargeTinyText missing'
Assert ($src -match 'drawLargeTinyText\(dc,\s*x \+ iconW \+ gap,\s*BATTERY_Y') 'battery label not using large glyphs'
Assert ($src -match 'drawLargeTinyText\(dc,\s*CX,\s*DATE_Y') 'date not using large glyphs'
Assert ($src -match 'iconW\s*=\s*19') 'battery icon not enlarged'
Assert ($src -match 'batteryPct\s*<=\s*20') 'low-battery rule threshold not retained'
```

- [x] **Step 2: Run the harness and watch it fail**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: failure naming the first missing large-glyph generator/assertion.

- [x] **Step 3: Generate the `Lg*` atlas**

In `tools/makeglyphs.ps1`:
- Add `$LARGE_GLYPH_PREFIX = "Lg"`.
- Reuse `Render-ChromeStrip` with `-W 12 -H 14`, a 12 px CSS step, and a font size scaled so ink height is 11 px.
- Emit the same character order as `GLYPH_CHARS`, saving `LgA.png` â€¦ `Lg9.png`, `LgPct.png`, `LgSpace.png`, `LgDot.png`, `LgComma.png`, `LgDash.png`, `LgColon.png`.
- Leave all existing glyph files unchanged.

- [x] **Step 4: Declare the new drawables**

Add every `Lg*` PNG to `resources/drawables/drawables.xml` beside the existing `Gl*` declarations. Use IDs `LgA` â€¦ `LgColon`.

- [x] **Step 5: Render battery and date with the large atlas**

In `source/FR165WatchView.mc`:
- Add `const LARGE_ADVANCE = 12;` and `LARGE_GLYPH_IDS` in the same order as `GLYPH_CHARS`.
- Add `drawLargeTinyText(...)` mirroring `drawTinyText(...)` but using `LARGE_ADVANCE` and `LARGE_GLYPH_IDS`.
- In `drawHeader()`, set `iconW = 19`, keep `BATTERY_Y`, and call `drawLargeTinyText(...)` for the percentage.
- Move the low-battery underline down to `BATTERY_Y + 10` and size it from the large label width.
- In `drawDate()`, replace `drawTinyText(...)` with `drawLargeTinyText(...)`; keep the `NOV 23` string construction unchanged.

- [x] **Step 6: Run the harness and confirm green**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 7: Checkpoint**

Run:

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item tools\check-ui-refresh.ps1,tools\makeglyphs.ps1,resources\drawables\drawables.xml,resources\drawables\Lg*.png,source\FR165WatchView.mc -Destination $cp -Force
```

---

### Task 2: Sunset background, palette, and theme sync

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Modify: `tools/makebg.ps1`
- Modify: `tools/makeglyphs.ps1`
- Create: `resources/drawables/bg_radial_sunset.png`
- Create: `resources/drawables/PulseS0.png` â€¦ `PulseS3.png`
- Modify: `resources/drawables/drawables.xml`
- Modify: `source/FR165WatchView.mc`

**Interfaces:**
- Consumes: existing ordered-dither algorithm, `New-PixelHeartFrame`, `bgAt(x as Number, y as Number) as Number`.
- Produces: `THEME_MIDNIGHT = 0`, `THEME_SUNSET = 1`, theme arrays `THEME_BG0..THEME_BG3`, `THEME_ACCENT`, `THEME_COLON`, `currentBackgroundResource() as Number`, `syncTheme() as Void`, `accentColor() as Number`, `colonColor() as Number`, nested `PULSE_IDS[theme][frame]`.

- [x] **Step 1: Write the failing assertions**

Add to `tools/check-ui-refresh.ps1`:

```powershell
Assert ($gen -match 'bg_radial_sunset\.png') 'sunset background generator missing'
foreach ($v in @('0x5a,0x24,0x38','0x3d,0x19,0x2a','0x1f,0x0e,0x1b','0x0d,0x07,0x10')) {
  Assert ($gen -match [regex]::Escape($v)) "sunset stop $v missing"
}
$sunsetBg = Join-Path $root 'resources\drawables\bg_radial_sunset.png'
Assert (Test-Path $sunsetBg) 'sunset background missing'
Assert ((Get-Item $sunsetBg).Length -gt 10000) 'sunset background missing dithered content'
Assert ($xml -match 'id="BgRadialSunset"\s+filename="bg_radial_sunset\.png"') 'sunset background drawable missing'
Assert ($src -match 'const\s+THEME_BG0\s*=\s*\[0x0D3A4E,\s*0x5A2438\]') 'theme background stops missing'
Assert ($src -match 'const\s+THEME_ACCENT\s*=\s*\[0x7EE9F8,\s*0xFFB86B\]') 'theme accent palette missing'
Assert ($src -match 'const\s+THEME_COLON\s*=\s*\[0x6CE6F5,\s*0xFFB86B\]') 'theme colon palette missing'
Assert ($src -match 'function\s+syncTheme\(\)\s+as\s+Void') 'theme sync missing'
Assert ($src -match 'function\s+onSettingsChanged\(\)\s+as\s+Void') 'view settings change handler missing'
Assert ($src -match 'PULSE_IDS\s*=\s*\[\[') 'pulse ids not theme indexed'
Assert ($src -match 'BgRadialSunset') 'sunset background not loaded by view'
Assert ($glyphGen -match 'PulseS0') 'amber pulse generator missing'
foreach ($i in 0..3) {
  Assert ($xml -match ('id="PulseS' + $i + '"\s+filename="PulseS' + $i + '\.png"')) "PulseS$i drawable declaration missing"
  $sp = Join-Path $root "resources\drawables\PulseS$i.png"
  Assert (Test-Path $sp) "PulseS$i.png missing"
  $sb = [System.Drawing.Bitmap]::FromFile($sp)
  Assert ($sb.Width -eq 24 -and $sb.Height -eq 24) "PulseS$i.png must be 24x24"
  $sb.Dispose()
}
```

- [x] **Step 2: Run the harness and watch it fail**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: failure naming the missing sunset generator/asset.

- [x] **Step 3: Generate both backgrounds**

In `tools/makebg.ps1`, replace the single `$STOPS` table with a `$THEMES` table containing:
- Midnight: file `bg_radial.png`, stops `0x0d,0x3a,0x4e`; `0x0a,0x2c,0x3e`; `0x07,0x14,0x26`; `0x02,0x07,0x0e`.
- Sunset: file `bg_radial_sunset.png`, stops `0x5a,0x24,0x38`; `0x3d,0x19,0x2a`; `0x1f,0x0e,0x1b`; `0x0d,0x07,0x10`.

Keep `CX`, `CY`, `R`, `VIG_PX`, `VIG_A`, dither phases, and the < 1.0/255 block-error check identical for both. Regenerate both files.

- [x] **Step 4: Generate amber pulse frames**

In `tools/makeglyphs.ps1`, add a `-Ink` parameter to `New-PixelHeartFrame` with default `0x7EE9F8`, and call it again with `0xFFB86B` to write `PulseS0.png` â€¦ `PulseS3.png`. Keep shapes and ink heights `[17,15,19,17]`.

- [x] **Step 5: Declare new drawables**

Add `BgRadialSunset` and `PulseS0` â€¦ `PulseS3` to `resources/drawables/drawables.xml`.

- [x] **Step 6: Add theme state and palette to the view**

In `source/FR165WatchView.mc`:
- Add `THEME_MIDNIGHT`/`THEME_SUNSET`, `THEME_BG0..THEME_BG3`, `THEME_ACCENT`, `THEME_COLON`.
- Add private `_theme as Number = THEME_MIDNIGHT` and `_loadedTheme as Number = -1`.
- Change `radialColor()` to read `THEME_BG0[_theme]` â€¦ `THEME_BG3[_theme]`.
- Change `inkOver()` to keep `C_INK`; change `accentOver()` to use `accentColor()`.
- Replace direct `C_ACCENT` / `C_COLON` draws with `accentColor()` / `colonColor()`.
- Change `PULSE_IDS` to `[[Rez.Drawables.Pulse0..3], [Rez.Drawables.PulseS0..3]]`.
- Add `currentBackgroundResource() as Number` returning the correct drawable ID.
- Add `syncTheme() as Void`; if `_loadedTheme != _theme`, load the bitmap with `WatchUi.loadResource(currentBackgroundResource())`, assign `_bgTile`, and set `_loadedTheme = _theme`.
- Call `syncTheme()` at the start of `onUpdate()` after the clear and before `drawBackground()`.
- Add `onSettingsChanged() as Void` on the view: reload settings, then `WatchUi.requestUpdate()`.

- [x] **Step 7: Run the harness and confirm green**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 8: Checkpoint**

Run:

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item tools\check-ui-refresh.ps1,tools\makebg.ps1,tools\makeglyphs.ps1,resources\drawables\drawables.xml,resources\drawables\bg_radial.png,resources\drawables\bg_radial_sunset.png,resources\drawables\Pulse?.png,resources\drawables\PulseS?.png,source\FR165WatchView.mc -Destination $cp -Force
```

---

### Task 3: Settings for theme and two mini slots

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Modify: `source/FR165Settings.mc`
- Modify: `source/FR165WatchView.mc`

**Interfaces:**
- Consumes: `fr165StoredNumber(key as String, fallback as Number) as Number`, `fr165Options(slot as Number) as Array<Number>`, `fr165MenuEntry(label as String, metric as Number, id as Number) as WatchUi.MenuItem`.
- Produces: `SET_KEY_THEME`, `SET_KEY_MINI_LEFT`, `SET_KEY_MINI_RIGHT`, `SET_ID_THEME = 6`, `SET_ID_MINI_LEFT = 7`, `SET_ID_MINI_RIGHT = 8`, `fr165Theme() as Number`, `fr165ThemeName(theme as Number) as String`.

- [x] **Step 1: Write the failing assertions**

Add to `tools/check-ui-refresh.ps1`:

```powershell
$set = Get-Content (Join-Path $root 'source\FR165Settings.mc') -Raw
Assert ($set -match 'SET_KEY_THEME\s*=\s*"colorTheme"') 'theme setting key missing'
Assert ($set -match 'SET_KEY_MINI_LEFT\s*=\s*"miniLeft"') 'mini left setting key missing'
Assert ($set -match 'SET_KEY_MINI_RIGHT\s*=\s*"miniRight"') 'mini right setting key missing'
Assert ($set -match 'SET_ID_THEME\s*=\s*6') 'theme setting id missing'
Assert ($set -match 'SET_ID_MINI_LEFT\s*=\s*7') 'mini left setting id missing'
Assert ($set -match 'SET_ID_MINI_RIGHT\s*=\s*8') 'mini right setting id missing'
Assert ($set -match 'function\s+fr165Theme\(\)\s+as\s+Number') 'fr165Theme missing'
Assert ($set -match 'function\s+fr165ThemeName\(theme as Number\)\s+as\s+String') 'fr165ThemeName missing'
Assert ($set -match 'function\s+fr165MiniMetric\(key as String,\s*fallback as Number\)\s+as\s+Number') 'fr165MiniMetric missing'
Assert ($set -match 'fr165MenuEntry\("Mini left"') 'mini left menu entry missing'
Assert ($set -match 'fr165MenuEntry\("Mini right"') 'mini right menu entry missing'
Assert ($src -match '_miniLeft\s*=\s*METRIC_FLOORS') 'mini left default not floors'
Assert ($src -match '_miniRight\s*=\s*METRIC_ACTIVE') 'mini right default not active minutes'
```

- [x] **Step 2: Run the harness and watch it fail**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: failure naming `SET_KEY_THEME`.

- [x] **Step 3: Add setting constants and helpers**

In `source/FR165Settings.mc`:
- Add the three keys, three IDs, and theme constants below the existing constants.
- Add `fr165Theme() as Number`, clamping the stored value to `THEME_MIDNIGHT` or `THEME_SUNSET`.
- Add `fr165ThemeName(theme as Number) as String` returning `Midnight` or `Sunset`.
- Add `fr165MiniMetric(key as String, fallback as Number) as Number`, reusing `fr165StoredNumber` and accepting only values from `fr165Options(SET_ID_CENTER)` plus `METRIC_NONE`.

- [x] **Step 4: Add the menu entries and selection handling**

In `FR165DataMenu.initialize()`, add:
- `new WatchUi.MenuItem("Theme", fr165ThemeName(fr165Theme()), SET_ID_THEME, null)`
- `fr165MenuEntry("Mini left", fr165MiniMetric(SET_KEY_MINI_LEFT, METRIC_FLOORS), SET_ID_MINI_LEFT)`
- `fr165MenuEntry("Mini right", fr165MiniMetric(SET_KEY_MINI_RIGHT, METRIC_ACTIVE), SET_ID_MINI_RIGHT)`

In `FR165DataMenuDelegate.onSelect()`:
- For `SET_ID_THEME`, toggle between the two themes, store it, and replace the item with the new label.
- For mini IDs, use the existing `fr165SlotKey()`/`fr165NextMetric()` path extended to return the new mini keys.
- Keep `WatchUi.requestUpdate()` after every change.

- [x] **Step 5: Load the new settings into the view**

In `loadSettings()`:
- `_theme = fr165Theme();`
- `_miniLeft = fr165MiniMetric(SET_KEY_MINI_LEFT, METRIC_FLOORS);`
- `_miniRight = fr165MiniMetric(SET_KEY_MINI_RIGHT, METRIC_ACTIVE);`

- [x] **Step 6: Run the harness and confirm green**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 7: Checkpoint**

Run:

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item tools\check-ui-refresh.ps1,source\FR165Settings.mc,source\FR165WatchView.mc -Destination $cp -Force
```

---

### Task 4: B1 card positions, mini lane, and moved pulse

**Files:**
- Modify: `tools/check-ui-refresh.ps1`
- Modify: `source/FR165WatchView.mc`

**Interfaces:**
- Consumes: `_miniLeft`, `_miniRight`, `_theme`, `PULSE_IDS[theme][frame]`, `drawTinyText()`, `accentColor()`, `bgAt()`, `inkOver()`.
- Produces: `CARD_LEFT_X = 111`, `CARD_RIGHT_X = 279`, `MINI_LANE_Y = 205`, `miniText(metric as Number) as String`, `drawMiniLane(dc as Graphics.Dc) as Void`, `drawStaticHeart(dc as Graphics.Dc, cx as Number, cy as Number) as Void`.

- [x] **Step 1: Replace superseded harness assertions**

In `tools/check-ui-refresh.ps1`, replace these old checks with the new ones in the same section:
- Replace x97/x293 checks with `drawDataCard(dc,\s*CARD_LEFT_X` / `CARD_RIGHT_X` and constants `111` / `279`.
- Change the `$cardsAt` paint-order lookup from `drawDataCard(dc, 97,` to `drawDataCard(dc, CARD_LEFT_X,`.
- Replace `drawMetricIcon` HR-pulse check with static-heart dispatch.
- Replace the `drawDataCard` frame-advance check with the `drawMiniLane` check.
- Keep the single-theme literal checks only as array-membership checks from Task 2.

Add:

```powershell
Assert ($src -match 'const\s+CARD_LEFT_X\s*=\s*111') 'B1 left card x missing'
Assert ($src -match 'const\s+CARD_RIGHT_X\s*=\s*279') 'B1 right card x missing'
Assert ($src -match 'const\s+MINI_LANE_Y\s*=\s*205') 'mini lane Y missing'
Assert ($src -match 'drawMiniLane\(dc\);') 'mini lane not drawn'
Assert ($src -match 'function\s+drawMiniLane\(dc as Graphics\.Dc\)\s+as\s+Void') 'drawMiniLane missing'
Assert ($src -match 'function\s+miniText\(metric as Number\)\s+as\s+String') 'miniText missing'
Assert ($src -match 'function\s+drawStaticHeart\(dc as Graphics\.Dc') 'static HR icon missing'
$miniLane = Get-MethodBody $src 'drawMiniLane'
Assert ($miniLane -match 'metric\s*==\s*METRIC_HR[\s\S]*?_animationTick[\s\S]*?_hr\s*>\s*0[\s\S]*?_animFrame\s*=\s*\(_animFrame\s*\+\s*1\)\s*%\s*PULSE_FRAME_COUNT[\s\S]*?_animationTick\s*=\s*false;') 'pulse advance not moved into mini lane once per tick'
Assert ($miniLane -match '_hr\s*<=\s*0[\s\S]*?_animFrame\s*=\s*0;') 'mini lane HR reset missing'
Assert ($src -match 'miniText\(METRIC_NONE\)\s*==\s*""|METRIC_NONE\s*\)\s*\{\s*return\s*"";') 'mini Off case not empty'
Assert ($chartAt -ge 0 -and $cardsAt -ge 0 -and $chartAt -lt $cardsAt) 'week chart paint order regressed'
```

- [x] **Step 2: Run the harness and watch it fail**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: failure naming the old x97 assertion or missing B1 constant.

- [x] **Step 3: Move the side cards inward**

In `source/FR165WatchView.mc`:
- Add `const CARD_LEFT_X = 111;` and `const CARD_RIGHT_X = 279;`.
- Change the `onUpdate()` calls from x97/x293 to those constants.
- Keep `CARD_ICON_Y`, `CARD_VALUE_Y`, `CARD_FOOT_Y`, and value glyph size unchanged.
- Update the paint-order assertion variable to find `drawDataCard(dc, CARD_LEFT_X,`.

- [x] **Step 4: Add mini text and drawing**

In `source/FR165WatchView.mc`:
- Add `const MINI_LANE_Y = 205;`, `MINI_LEFT_X = 132`, `MINI_RIGHT_X = 258`, `MINI_CHIP_W = 74`.
- Add `miniText(metric as Number) as String` using only existing glyph characters:
  - steps â†’ `STP ` + compact count, distance â†’ `DST ` + one-decimal km, HR â†’ `HR ` + bpm or `--`, calories â†’ `CAL ` + compact count, floors â†’ `FLR ` + value, active â†’ `ACT ` + value, `METRIC_NONE` â†’ `""`.
- Add `compactCount(v as Number) as String` producing `8.4K` style values with at most four characters.
- Add `drawMiniLane(dc)`:
  - draw subtle rounded chip backgrounds at `MINI_LEFT_X` and `MINI_RIGHT_X` using `inkOver(bgAt(...), 0.10)` and a 1 px border;
  - draw chip text with `drawTinyText(..., true)`;
  - draw the themeâ€™s current pulse frame centred at `(CX, MINI_LANE_Y)` using `PULSE_IDS[_theme][_animFrame]`;
  - advance `_animFrame` once per tick when `_hr > 0`, then set `_animationTick = false`;
  - reset `_animFrame = 0` when `_hr <= 0`;
  - skip chips entirely when `miniText(METRIC_NONE) == ""`.
- Call `drawMiniLane(dc)` in `onUpdate()` after `drawClock(dc)` and before `drawWeekChart(dc)`.

- [x] **Step 5: Make the HR card icon static**

Split the current `drawHeartPulse()` into:
- `drawStaticHeart(dc, cx, cy)` â€” the vector heart fallback, drawn in `accentColor()`;
- `drawMiniLane()` pulse blit â€” the only moving heart.

Change `drawMetricIcon()` so `METRIC_HR` calls `drawStaticHeart(dc, cx, cy)`. Remove the frame advance from `drawDataCard()`.

- [x] **Step 6: Run the harness and confirm green**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 7: Checkpoint**

Run:

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item tools\check-ui-refresh.ps1,source\FR165WatchView.mc -Destination $cp -Force
```

---

### Task 5: Version, records, builds, simulator, and install

**Files:**
- Modify: `manifest.xml`
- Modify: `README.md`
- Modify: `docs/ui-refresh-verification.md`
- Modify: `.superpowers/sdd/2026-11-23-mockup-layout-match/progress.md`
- Generate: `docs/preview.png`, `docs/preview-sunset.png`
- Generate: `bin/FR165ResourceWatch.prg`, `bin/FR165ResourceWatch_fr165m.prg`

**Interfaces:**
- Consumes: green harness from Tasks 1â€“4.
- Produces: final PRGs, recorded hashes, simulator evidence, install status.

- [x] **Step 1: Bump version and update the harness**

Set `manifest.xml` application version to `1.0.4`. Add a harness assertion:

```powershell
$manifest = Get-Content (Join-Path $root 'manifest.xml') -Raw
Assert ($manifest -match 'version="1\.0\.4"') 'manifest version not 1.0.4'
```

- [x] **Step 2: Run the full harness**

Run: `powershell -ExecutionPolicy Bypass -File tools\check-ui-refresh.ps1`
Expected: `UI refresh checks PASS`.

- [x] **Step 3: Build both products**

```powershell
$sdk = "C:\Users\ASUS\AppData\Roaming\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.3.0-2026-10-20-95888f262\bin"
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165  -o bin\FR165ResourceWatch.prg       -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165 build failed" }
& "$sdk\monkeyc.bat" -f monkey.jungle -d fr165m -o bin\FR165ResourceWatch_fr165m.prg -y developer_key.der -w -l 1
if ($LASTEXITCODE -ne 0) { throw "fr165m build failed" }
```

Expected: two `BUILD SUCCESSFUL` lines with no warnings.

- [x] **Step 4: Record sizes and hashes**

Run:

```powershell
Get-Item bin\FR165ResourceWatch.prg,bin\FR165ResourceWatch_fr165m.prg | ForEach-Object { "$($_.Name) $($_.Length)" }
Get-FileHash bin\FR165ResourceWatch.prg,bin\FR165ResourceWatch_fr165m.prg -Algorithm SHA256 | ForEach-Object { "$($_.Path.Split('\')[-1]) $($_.Hash)" }
```

Paste the exact values into the Builds table in `docs/ui-refresh-verification.md` and the ledger.

- [x] **Step 5: Capture simulator evidence**

Deploy `bin\FR165ResourceWatch.prg` to `fr165` with `monkeydo.bat`. Capture the face from `client.png` cropped at `(87, 231)` to 390Ã—390:
- one Midnight frame with enlarged battery/date, mini chips, and side cards clear of the ring â†’ `docs/preview.png`;
- one Sunset frame after changing the theme in settings â†’ `docs/preview-sunset.png`;
- at least 8 frames at 120 ms intervals in the default theme; verify four distinct pulse sprites in the mini lane and unchanged clock/cards/bars/date between adjacent captures.

- [x] **Step 6: Update records**

In `README.md`, document the two themes, two mini slots, enlarged battery/date, B1 card positions, and version `1.0.4`.
In `docs/ui-refresh-verification.md`, record harness, builds, hashes, simulator evidence, pre-blend parity, and install status.
In the SDD ledger, append Task 5 results, hashes, screenshot evidence, and install status.

- [x] **Step 7: Install when the watch is connected**

Run:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:TEMP\opencode\watch-install2.ps1"
```

Required output: `VERIFIED: hashes match - install OK`.
If the watch is absent, record `BLOCKED â€” Forerunner 165 not found in MTP`; do not claim installed.

- [x] **Step 8: Final checkpoint**

```powershell
$cp = "C:\Users\ASUS\AppData\Local\Temp\opencode\ui-mockup-checkpoint"
Copy-Item manifest.xml,README.md,docs\ui-refresh-verification.md,docs\preview.png,docs\preview-sunset.png,bin\FR165ResourceWatch.prg,bin\FR165ResourceWatch_fr165m.prg,source\FR165WatchView.mc,source\FR165Settings.mc,source\FR165WatchApp.mc,tools\check-ui-refresh.ps1,docs\superpowers\plans\2026-11-24-layout-data-themes.md,.superpowers\sdd\2026-11-24-layout-data-themes\progress.md -Destination $cp -Force
```
