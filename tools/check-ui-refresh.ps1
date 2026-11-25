$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
$src = Get-Content (Join-Path $root 'source\FR165WatchView.mc') -Raw
$app = Get-Content (Join-Path $root 'source\FR165WatchApp.mc') -Raw
$gen = Get-Content (Join-Path $root 'tools\makebg.ps1') -Raw
$glyphGen = Get-Content (Join-Path $root 'tools\makeglyphs.ps1') -Raw
$xml = Get-Content (Join-Path $root 'resources\drawables\drawables.xml') -Raw
$readme = Get-Content (Join-Path $root 'README.md') -Raw
$manifest = Get-Content (Join-Path $root 'manifest.xml') -Raw
function Assert($ok, $msg) { if (-not $ok) { throw $msg } }
$alphaHelper = Join-Path $PSScriptRoot '..\tools\glyph-alpha.ps1'
Assert (Test-Path $alphaHelper) 'glyph alpha helper missing'
. $alphaHelper

function Assert-ErrorDiffusedAlpha {
  $bmp = New-Object System.Drawing.Bitmap 16, 16, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $a = $x * 17
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, 255, 255, 255))
    }
  }
  Convert-ErrorDiffusedAlpha -Bitmap $bmp
  $opaque = 0; $partial = 0
  for ($y = 0; $y -lt 16; $y++) {
    for ($x = 0; $x -lt 16; $x++) {
      $a = $bmp.GetPixel($x, $y).A
      if ($a -eq 255) { $opaque++ }
      elseif ($a -ne 0) { $partial++ }
    }
  }
  Assert ($partial -eq 0) "error diffusion left $partial partial-alpha pixels"
  Assert ($opaque -ge 130 -and $opaque -le 132) "error diffusion coverage is $opaque/256, expected 131 at bias 0.06"
  Assert ($bmp.GetPixel(0, 8).A -eq 0) 'fully transparent column became opaque'
  Assert ($bmp.GetPixel(15, 8).A -eq 255) 'fully opaque column became transparent'
  $bmp.Dispose()
}

function Assert-InkBox($name, $minW, $minH, $cellW, $cellH) {
  $path = Join-Path $PSScriptRoot "..\resources\drawables\$name.png"
  Assert (Test-Path $path) "$name.png missing for ink check"
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  Assert ($bmp.Width -eq $cellW -and $bmp.Height -eq $cellH) "$name.png cell changed from ${cellW}x${cellH}"
  $minX = 999; $maxX = -1; $minY = 999; $maxY = -1; $partial = 0
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $a = $bmp.GetPixel($x, $y).A
      if ($a -gt 0 -and $a -lt 255) { $partial++ }
      if ($a -gt 0) {
        if ($x -lt $minX) { $minX = $x }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  $bmp.Dispose()
  Assert ($partial -eq 0) "$name.png has $partial partial-alpha pixels; the panel needs a binary mask"
  Assert ($maxX -ge 0) "$name.png has no ink"
  $w = $maxX - $minX + 1
  $h = $maxY - $minY + 1
  Assert ($w -ge $minW) "$name.png ink width $w is below $minW"
  Assert ($h -ge $minH) "$name.png ink height $h is below $minH"
}

function Get-InkBox($name) {
  $path = Join-Path $PSScriptRoot "..\resources\drawables\$name.png"
  Assert (Test-Path $path) "$name.png missing for metrics check"
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  $minX = 999; $maxX = -1; $minY = 999; $maxY = -1; $partial = 0
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $a = $bmp.GetPixel($x, $y).A
      if ($a -gt 0 -and $a -lt 255) { $partial++ }
      if ($a -gt 0) {
        if ($x -lt $minX) { $minX = $x }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  $bmp.Dispose()
  Assert ($partial -eq 0) "$name.png has $partial partial-alpha pixels"
  return @{ minX = $minX; maxX = $maxX; minY = $minY; maxY = $maxY }
}

function Assert-ClockRunSprite($name) {
  $path = Join-Path $PSScriptRoot "..\resources\drawables\$name.png"
  Assert (Test-Path $path) "$name.png missing for clock run check"
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  Assert ($bmp.Width -eq 93 -and $bmp.Height -eq 58) "$name.png cell changed from 93x58"
  $minX = 999; $maxX = -1; $minY = 999; $maxY = -1; $partial = 0
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $a = $bmp.GetPixel($x, $y).A
      if ($a -gt 0 -and $a -lt 255) { $partial++ }
      if ($a -gt 0) {
        if ($x -lt $minX) { $minX = $x }
        if ($x -gt $maxX) { $maxX = $x }
        if ($y -lt $minY) { $minY = $y }
        if ($y -gt $maxY) { $maxY = $y }
      }
    }
  }
  $bmp.Dispose()
  Assert ($partial -eq 0) "$name.png has $partial partial-alpha pixels"
  Assert ($maxX -ge 0) "$name.png has no ink"
  Assert ($minX -ge 2 -and $maxX -le 90) "$name.png ink touches a cell edge: $minX..$maxX"
  Assert ($minY -ge 2 -and $maxY -le 56) "$name.png ink touches a cell edge: $minY..$maxY"
  Assert (($maxY - $minY + 1) -ge 54) "$name.png ink is too short"
}

Assert ($manifest -match 'version="1\.1\.0"') 'manifest version not 1.1.0'
function Get-MethodBody($text, $name) {
    $start = $text.IndexOf("function $name")
    if ($start -lt 0) { return '' }
    $brace = $text.IndexOf('{', $start)
    if ($brace -lt 0) { return '' }
    $depth = 0
    for ($i = $brace; $i -lt $text.Length; $i++) {
        if ($text[$i] -eq '{') { $depth++ }
        elseif ($text[$i] -eq '}') {
            $depth--
            if ($depth -eq 0) { return $text.Substring($start, ($i - $start + 1)) }
        }
    }
    return ''
}

# Task 1: radial asset must replace the 390x8 tile.
$png = Join-Path $root 'resources\drawables\bg_radial.png'
Assert (Test-Path $png) 'bg_radial.png missing'
$item = Get-Item $png
Assert ($item.Length -gt 10000) 'radial asset is missing its dithered content'
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($png)
Assert ($bmp.Width -eq 390 -and $bmp.Height -eq 390) 'radial asset must be 390x390'
$bmp.Dispose()
Assert ($xml -match 'id="BgRadial"\s+filename="bg_radial\.png"') 'BgRadial resource declaration missing'
Assert ($xml -notmatch 'bg_dither\.png') 'old tile declaration still present'
Assert (-not (Test-Path (Join-Path $root 'resources\drawables\bg_dither.png'))) 'old tile still present'
Assert ($gen -match '0x0d,0x3a,0x4e') 'radial generator missing bright stop'
Assert ($gen -match '0x0a,0x2c,0x3e') 'radial generator missing first middle stop'
Assert ($gen -match '0x07,0x14,0x26') 'radial generator missing second middle stop'
Assert ($gen -match '0x02,0x07,0x0e') 'radial generator missing dark stop'
Assert ($gen -match '\$VIG_PX\s*=\s*34\.0') 'radial generator missing vignette width'
Assert ($gen -match '\$VIG_A\s*=\s*0\.55') 'radial generator missing vignette strength'

# Task 2: 2D radial sampling must replace the horizontal sampler.
Assert ($src -match 'function\s+bgAt\(x\s+as\s+Number,\s*y\s+as\s+Number\)\s+as\s+Number') 'bgAt(x, y) signature missing'
Assert ($src -match 'function\s+radialColor\(d\s+as\s+Float\)\s+as\s+Number') 'radialColor signature missing'
Assert ($src -match 'function\s+scaleColor\(c\s+as\s+Number,\s*f\s+as\s+Float\)\s+as\s+Number') 'scaleColor signature missing'
Assert ($src -match 'const\s+BG_CX\s*=\s*109') 'BG_CX missing'
Assert ($src -match 'const\s+BG_CY\s*=\s*70') 'BG_CY missing'
Assert ($src -match 'const\s+BG_R\s*=\s*426') 'BG_R missing'
# Two themes: a second baked background plus theme-indexed palette arrays.
Assert ($gen -match 'bg_radial_sunset\.png') 'sunset background generator missing'
foreach ($v in @('0x5a,0x24,0x38','0x3d,0x19,0x2a','0x1f,0x0e,0x1b','0x0d,0x07,0x10')) {
  Assert ($gen -match [regex]::Escape($v)) "sunset stop $v missing"
}
$sunsetBg = Join-Path $root 'resources\drawables\bg_radial_sunset.png'
Assert (Test-Path $sunsetBg) 'sunset background missing'
Assert ((Get-Item $sunsetBg).Length -gt 10000) 'sunset background missing dithered content'
Assert ($xml -match 'id="BgRadialSunset"\s+filename="bg_radial_sunset\.png"') 'sunset background drawable missing'
foreach ($p in @(
  @{ name = 'THEME_BG0'; text = '0x0D3A4E, 0x5A2438, 0x123F35' },
  @{ name = 'THEME_BG1'; text = '0x0A2C3E, 0x3D192A, 0x0C2E29' },
  @{ name = 'THEME_BG2'; text = '0x071426, 0x1F0E1B, 0x071C1A' },
  @{ name = 'THEME_BG3'; text = '0x02070E, 0x0D0710, 0x030B0B' },
  @{ name = 'THEME_ACCENT'; text = '0x7EE9F8, 0xFFB86B, 0x7EF7B0' },
  @{ name = 'THEME_COLON'; text = '0x6CE6F5, 0xFFB86B, 0x7EF7B0' }
)) {
  $pattern = 'const\s+' + $p.name + '\s*=\s*\[' + [regex]::Escape($p.text) + '\]'
  Assert ($src -match $pattern) "palette $($p.name) missing or wrong"
}
Assert ($src -match 'const\s+C_INK\s*=\s*0xF2FAFC') 'theme changed shared ink colour'
Assert ($src -notmatch 'const\s+C_ACCENT\s*=') 'single-theme C_ACCENT constant still present'
Assert ($src -notmatch 'const\s+C_COLON\s*=') 'single-theme C_COLON constant still present'
Assert ($src -match 'function\s+syncTheme\(\)\s+as\s+Void') 'theme sync missing'
# WatchUi.View has no onSettingsChanged callback in SDK 9.3; AppBase does.
# Gate the documented wiring instead of a dead view method.
$appSettingsChanged = Get-MethodBody $app 'onSettingsChanged'
Assert ($appSettingsChanged -match '_view\s*!=\s*null') 'AppBase.onSettingsChanged does not guard the retained view'
Assert ($appSettingsChanged -match 'reloadSettings\(\);') 'AppBase.onSettingsChanged does not reload view settings'
Assert ($appSettingsChanged -match 'WatchUi\.requestUpdate\(\);') 'AppBase.onSettingsChanged does not request a redraw'
Assert ($src -match 'function\s+reloadSettings\(\)\s+as\s+Void') 'view reloadSettings method missing'
Assert ($src -match 'PULSE_IDS\s*=\s*\[\[') 'pulse ids not theme indexed'
Assert ($src -match 'BgRadialSunset') 'sunset background not loaded by view'
Assert ($glyphGen -match 'PulseS0') 'amber pulse generator missing'
foreach ($i in 0..3) {
  Assert ($xml -match ('id="PulseS' + $i + '"\s+filename="PulseS' + $i + '\.png"')) "PulseS$i drawable declaration missing"
  $sp = Join-Path $root "resources\drawables\PulseS$i.png"
  Assert (Test-Path $sp) "PulseS$i.png missing"
  $sb = [System.Drawing.Bitmap]::FromFile($sp)
  Assert ($sb.Width -eq 24 -and $sb.Height -eq 24) "PulseS$i.png must be 24x24"
  $inkOk = $false; $alphaOk = $true
  for ($py = 0; $py -lt $sb.Height; $py++) {
    for ($px = 0; $px -lt $sb.Width; $px++) {
      $p = $sb.GetPixel($px, $py)
      if ($p.A -ne 0 -and $p.A -ne 255) { $alphaOk = $false }
      if ($p.A -eq 255 -and $p.R -eq 0xFF -and $p.G -eq 0xB8 -and $p.B -eq 0x6B) {
        $inkOk = $true
      }
    }
  }
  Assert $alphaOk "PulseS$i alpha is not hard 0/255 pixel art"
  Assert $inkOk "PulseS$i ink is not Sunset amber FFB86B"
  $sb.Dispose()
}
Assert ($src -match 'const\s+BG_VIGNETTE_PX\s*=\s*34') 'BG_VIGNETTE_PX missing'
Assert ($src -match 'const\s+BG_VIGNETTE_A\s*=\s*0\.55') 'BG_VIGNETTE_A missing'
Assert ($src -match 'dc\.drawBitmap\(0,\s*0,\s*tile\)') 'single full-screen blit missing'
Assert ($src -notmatch 'bgAtX\s*\(') 'bgAtX still present'

# Task 3: theme-indexed accents and bare cards.
Assert ($src -match 'function\s+accentOver\(bg\s+as\s+Number,\s*a\s+as\s+Float\)\s+as\s+Number') 'accentOver signature missing'
Assert ($src -notmatch 'drawCardRail') 'card rail still present'
Assert ($src -match 'accentOver\(bgAt\(bx \+ \(barW / 2\), by \+ \(h / 2\)\), 0\.14\)') 'today bar halo not cyan'

# Task 3: settings for theme and the two mini slots.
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
Assert ($src -match '_miniLeft(?:\s+as\s+Number)?\s*=\s*METRIC_FLOORS') 'mini left default not floors'
Assert ($src -match '_miniRight(?:\s+as\s+Number)?\s*=\s*METRIC_ACTIVE') 'mini right default not active minutes'

# Task 4: conic ring and 12-tick index.
Assert ($src -match 'const\s+RING_A0\s*=\s*100') 'RING_A0 missing'
Assert ($src -match 'const\s+RING_A1\s*=\s*179') 'RING_A1 missing'
Assert ($src -match 'const\s+RING_GAP0\s*=\s*280') 'RING_GAP0 missing'
Assert ($src -match 'const\s+RING_GAP1\s*=\s*294') 'RING_GAP1 missing'
Assert ($src -match 'const\s+RING_B1\s*=\s*381') 'RING_B1 missing'
Assert ($src -match 'function\s+drawRingBand\(dc as Graphics\.Dc') 'drawRingBand signature missing'
Assert ($src -match 'for\s*\(\s*var\s+d\s*=\s*0;\s*d\s*<\s*360;\s*d\s*\+=\s*30\s*\)') '12-tick loop missing'
Assert ($src -notmatch 'drawCap\s*\(') 'drawCap still present'
Assert ($src -notmatch 'const\s+RING_GAP\s*=') 'old RING_GAP still present'
Assert ($src -notmatch 'drawArcBand\s*\(') 'drawArcBand still present'

# Task 5: Review Focus regressions.
Assert ($src -match 'var\s+totalW\s*=\s*2\s*\*\s*RUN_CELL_W\s*\+\s*COLON_SLOT') 'fixed clock run width removed'
Assert ($src -match 'var\s+x0\s*=\s*CX\s*-\s*\(totalW\s*/\s*2\)') 'clock centring removed'
Assert ($src -match 'km\s*>=\s*100\.0.*%.0f') 'distance 100km format missing'
Assert ($src -match 'km\s*>=\s*10\.0.*%.1f') 'distance 10km format missing'
Assert ($src -match 'km\.format\s*\(\s*"%\.2f"\s*\)') 'distance low format missing'
Assert ($src -match 'var\s+n\s*=\s*_hrSeries\.size\s*\(\s*\)') 'HR series size missing'
Assert ($src -match 'if\s*\(\s*n\s*<\s*2\s*\)') 'HR sparkline fallback missing'
Assert ($src -match 'chartFloor\s*\(\s*\)') 'chart floor missing'
Assert ($src -match 'if\s*\(\s*h\s*<\s*3\s*\)\s*\{\s*h\s*=\s*3;\s*\}') 'zero-height clamp missing'
Assert ($src -match 'months\[info\.month\s*-\s*1\]\s*\+\s*"\s*"\s*\+\s*info\.day') 'compact date text changed'

# Review finding (Important): README must document the shipped Mockup-A face.
Assert ($readme -match 'bg_radial\.png') 'README still omits the radial background asset'
Assert ($readme -notmatch 'bg_dither\.png') 'README still documents the removed tile'
Assert ($readme -notmatch '390\s*x\s*8|blitted\s+49\s+times') 'README still describes the 49-blit tile'
Assert ($readme -match 'radial') 'README does not describe the radial gradient'
Assert ($readme -match 'cyan') 'README does not describe the cyan accents'
Assert ($readme -match 'conic ring') 'README does not describe the conic ring'
Assert ($readme -match '12\s+ticks|twelve\s+ticks') 'README does not describe the 12-tick index'
Assert ($readme -match 'version\s+`1\.1\.0`\s+builds are\s+larger') 'README does not disclose the 1.1.0 accepted size trade'
Assert ($readme -match 'Aurora Green') 'README does not describe the Aurora Green theme'
Assert ($readme -match 'App check') 'README does not describe the installed-app option'
Assert ($readme -match 'error diffusion') 'README does not describe the error-diffused type edges'

# Review finding (Minor): source comment must not claim the old memory budget.
Assert ($src -notmatch '128\s*KB') 'source still claims the 128 KB budget'

# Layout match: Mockup A proportions scaled 292 -> 390.
Assert ($src -match 'BATTERY_Y\s*=\s*68') 'battery Y not 68'
Assert ($src -match 'TIME_CY\s*=\s*146') 'clock centre Y not 146'
Assert ($src -match 'CARD_ICON_Y\s*=\s*242') 'card icon Y not 242'
Assert ($src -match 'CARD_VALUE_Y\s*=\s*263') 'card value Y not 263'
Assert ($src -match 'CARD_FOOT_Y\s*=\s*289') 'card foot Y not 289'
Assert ($src -match 'BAR_BASE_Y\s*=\s*339') 'bar baseline not 339'
Assert ($src -match 'BAR_MAX_H\s*=\s*56') 'bar max height not 56'
Assert ($src -match 'DATE_Y\s*=\s*356') 'date Y not 356'

# Typography scale: the old clock/date were ~2x Mockup A and collided with the
# ring and each other. Glyph sizes now match the mockup's 171x54 clock and 54x9
# date; FONT_XTINY cannot render a 9 px date on this panel.
# Clock runs are whole-hour/whole-minute PNGs centred in a shared cell, so no
# per-digit advance can collide and the colon stays on CX.
Assert ($src -match 'const\s+COLON_SLOT\s*=\s*20') 'colon slot not 20'
Assert ($src -match 'const\s+RUN_CELL_W\s*=\s*93') 'RUN_CELL_W not 93'
Assert ($src -match 'const\s+RUN_CELL_H\s*=\s*58') 'RUN_CELL_H not 58'
Assert ($src -match 'const\s+HOUR_IDS\s*=\s*\[') 'HOUR_IDS missing'
Assert ($src -match 'const\s+MIN_IDS\s*=\s*\[') 'MIN_IDS missing'
Assert ($src -match 'function\s+drawClockRun\(dc as Graphics\.Dc') 'drawClockRun missing'
Assert ($src -match 'dc\.drawBitmap\(x,\s*cy\s*-\s*RUN_CELL_H\s*/\s*2') 'run bitmap not centred vertically'
Assert ($src -match 'Graphics\.FONT_NUMBER_MEDIUM') 'clock fallback drawText missing'
Assert ($src -notmatch 'const\s+DIGIT_ADV') 'old DIGIT_ADV still present'
Assert ($src -notmatch 'function\s+drawDigits') 'old drawDigits still present'
Assert ($src -notmatch 'function\s+trackedWidth') 'old trackedWidth still present'
Assert ($src -match 'hi\s*=\s*t\.hour\s*%\s*12') '12-hour conversion missing'
Assert ($src -match 'if\s*\(\s*hi\s*==\s*0\s*\)\s*\{\s*hi\s*=\s*12;\s*\}') '12-hour midnight not mapped to H12'
Assert ($src -match 'var\s+minText\s*=\s*mi\.format\("%02d"\)') 'minute text not zero padded for M00'
Assert ($src -match 'index\s*<\s*0\s*\|\|\s*index\s*>=\s*ids\.size\(\)') 'run index not bounds checked'
Assert ($src -match 'drawClockRun\(dc, x0, TIME_CY, HOUR_IDS, hi, hourText\)') 'hour run not drawn from HOUR_IDS'
Assert ($src -match 'drawClockRun\(dc, x0 \+ RUN_CELL_W \+ COLON_SLOT, TIME_CY, MIN_IDS, mi, minText\)') 'minute run not drawn from MIN_IDS'
Assert ($glyphGen -match 'chrome.exe') 'clock glyphs not generated from Chrome system-ui'
Assert ($glyphGen -match '800 57px system-ui') 'clock glyph not enlarged inside its unchanged cell'
Assert ($src -match 'const\s+TINY_ADVANCE\s*=\s*9') 'tiny glyph advance not 9'
Assert ($src -match 'function\s+drawTinyText\(dc as Graphics\.Dc') 'drawTinyText missing'
# The label truncates the raw battery float; the warning rule must use the same
# truncated integer, otherwise 20.1-20.9% reads "20%" with no warning rule.
Assert ($src -match 'batteryPct\s*=\s*_battery\.toNumber\(\)') 'battery label percentage not truncated once'
Assert ($src -match 'batteryPct\s*<=\s*20') 'low-battery rule threshold not tied to displayed percentage'
Assert ($src -match 'drawTinyText\(dc,\s*x,\s*CARD_FOOT_Y') 'unit not tiny glyphs'
Assert ($src -match 'return\s+"KM"') 'distance unit not uppercase (glyph atlas is uppercase-only)'
Assert ($src -notmatch 'drawText\([^\r\n]*FONT_XTINY') 'FONT_XTINY still drawn (too large for Mockup A)'
Assert ($glyphGen -match 'Save-ChromeRun.*H0') 'hour run generator missing'
Assert ($glyphGen -match 'Save-ChromeRun.*M00') 'minute run generator missing'
Assert ($xml -match 'id="H0"\s+filename="H0\.png"') 'H0 drawable missing'
Assert ($xml -match 'id="H23"\s+filename="H23\.png"') 'H23 drawable missing'
Assert ($xml -match 'id="M00"\s+filename="M00\.png"') 'M00 drawable missing'
Assert ($xml -match 'id="M59"\s+filename="M59\.png"') 'M59 drawable missing'
Assert ($xml -notmatch 'id="Digit0"') 'dead Digit0 drawable still declared'
Assert ($glyphGen -match '-W 8 -H 12') 'tiny glyph generator size wrong'
Assert ($xml -match 'id="GlA"\s+filename="GlA\.png"') 'tiny glyph drawables missing'

# Card value metrics: advances come from the Chrome raster's ink boxes, not
# hand guesses. Every sprite must end at least 2 px before the next cell starts.
$valueAdvBody = Get-MethodBody $src 'valueAdv'
Assert ($src -match 'const\s+VALUE_ADV_DIGITS\s*=\s*\[15,\s*12,\s*14,\s*14,\s*16,\s*14,\s*16,\s*15,\s*15,\s*15\]\s*;') 'VALUE_ADV_DIGITS table missing or wrong'
$expectedAdvances = @(
  @{ ch = '0'; png = 'Val0'; adv = 15 }, @{ ch = '1'; png = 'Val1'; adv = 12 },
  @{ ch = '2'; png = 'Val2'; adv = 14 }, @{ ch = '3'; png = 'Val3'; adv = 14 },
  @{ ch = '4'; png = 'Val4'; adv = 16 }, @{ ch = '5'; png = 'Val5'; adv = 14 },
  @{ ch = '6'; png = 'Val6'; adv = 16 }, @{ ch = '7'; png = 'Val7'; adv = 15 },
  @{ ch = '8'; png = 'Val8'; adv = 15 }, @{ ch = '9'; png = 'Val9'; adv = 15 },
  @{ ch = ','; png = 'ValComma'; adv = 6 }, @{ ch = '.'; png = 'ValDot'; adv = 7 },
  @{ ch = 'K'; png = 'ValK'; adv = 17 }, @{ ch = '-'; png = 'ValDash'; adv = 10 },
  @{ ch = 'Y'; png = 'ValY'; adv = 17 }, @{ ch = 'E'; png = 'ValE'; adv = 14 },
  @{ ch = 'S'; png = 'ValS'; adv = 15 }, @{ ch = 'N'; png = 'ValN'; adv = 19 },
  @{ ch = 'O'; png = 'ValO'; adv = 20 }, @{ ch = '%'; png = 'ValPct'; adv = 22 }
)
foreach ($entry in $expectedAdvances) {
  if ($entry.ch -match '^\d$') {
    Assert ($valueAdvBody -match 'VALUE_ADV_DIGITS\[d\]') 'valueAdv digits do not read VALUE_ADV_DIGITS'
  } else {
    $escapedCh = [regex]::Escape($entry.ch)
    Assert ($valueAdvBody -match ('ch\.equals\("' + $escapedCh + '"\)\)\s*\{\s*return\s+' + $entry.adv + '\s*;\s*\}')) "valueAdv($($entry.ch)) does not return $($entry.adv)"
  }
  $box = Get-InkBox $entry.png
  Assert (($entry.adv - $box.maxX) -ge 2) "$($entry.png) ink ends at x$($box.maxX), advance $($entry.adv) leaves no clearance"
}

# Foot row must clear the value ink: value cell y = 263-2, ink rows 2..19, so
# value ink ends at 280. Tiny cell y = foot-6 with GlK/GlM ink starting at 1.
$valueInkBottom = 263 - 2 + 19
$tinyInkTop = 289 - 6 + (Get-InkBox 'GlK').minY
Assert (($tinyInkTop - $valueInkBottom) -ge 3) "tiny foot ink starts at $tinyInkTop, only $($tinyInkTop - $valueInkBottom) rows below value ink"
$sparkInkTop = (289 - 5) - 1   # 2 px pen centred on the sparkline path
Assert (($sparkInkTop - $valueInkBottom) -ge 3) "sparkline ink starts at $sparkInkTop, only $($sparkInkTop - $valueInkBottom) rows below value ink"

# Enlarged battery/date glyphs: a dedicated atlas, not stretched 8x9 bitmaps.
Assert ($glyphGen -match 'LARGE_GLYPH_PREFIX\s*=\s*"Lg"') 'large glyph generator prefix missing'
# Cell sizes are verified from the generated PNGs below (LgA/Lg0 12x14,
# LgPct 18x14); a literal '-W 12 -H 14' source assert cannot cover the
# per-glyph width exception without coupling to variable spelling.
Assert ($xml -match 'id="LgA"\s+filename="LgA\.png"') 'large glyph drawables missing'
Assert ($xml -match 'id="LgPct"\s+filename="LgPct\.png"') 'large percent glyph missing'
Assert ($src -match 'const\s+LARGE_ADVANCE\s*=\s*12') 'large glyph advance not 12'
Assert ($src -match 'function\s+drawLargeTinyText\(dc as Graphics\.Dc') 'drawLargeTinyText missing'
Assert ($src -match 'drawLargeTinyText\(dc,\s*x \+ iconW \+ gap,\s*BATTERY_Y') 'battery label not using large glyphs'
Assert ($src -match 'drawLargeTinyText\(dc,\s*CX,\s*DATE_Y') 'date not using large glyphs'
Assert ($src -match 'iconW\s*=\s*19') 'battery icon not enlarged'

# Percent is wider than a digit in all three reference atlases
# (victorpaul xadvance=18, kago width=18/xadvance=19, MoveToBeActive measures
# text). It gets its own cell and advance; the 12 px digit cell must stay.
$largeAdvBody = Get-MethodBody $src 'largeAdv'
$measureLargeBody = Get-MethodBody $src 'measureLargeText'
$drawLargeBody = Get-MethodBody $src 'drawLargeTinyText'
$drawHeaderBody = Get-MethodBody $src 'drawHeader'
Assert ($src -match 'const\s+LARGE_PCT_ADV\s*=\s*18') 'large percent advance not 18'
Assert ($src -match 'function\s+largeAdv\(ch\s+as\s+String\)\s+as\s+Number') 'largeAdv missing'
Assert ($src -match 'function\s+measureLargeText\(text\s+as\s+String\)\s+as\s+Number') 'measureLargeText missing'
Assert ($largeAdvBody -match 'LARGE_PCT_ADV') 'largeAdv lacks the percent branch'
Assert ($largeAdvBody -match 'LARGE_ADVANCE') 'largeAdv lacks the digit advance'
Assert ($measureLargeBody -match 'largeAdv\(') 'measureLargeText does not sum per-glyph advances'
Assert ($drawLargeBody -match 'measureLargeText\(text\)') 'drawLargeTinyText does not measure text width'
Assert ($drawLargeBody -match 'largeAdv\(') 'drawLargeTinyText does not advance by glyph width'
Assert ($drawLargeBody -notmatch 'n\s*\*\s*LARGE_ADVANCE') 'drawLargeTinyText still uses a fixed count advance'
Assert ($drawHeaderBody -match 'measureLargeText\(label\)') 'battery textW does not use measured width'
Assert ($drawHeaderBody -notmatch 'label\.length\(\)\s*\*\s*LARGE_ADVANCE') 'battery textW still uses label length'
# Pin the exact arithmetic, not just token presence: a wrong return value, an
# un-summed total or an unused measured width must fail the harness.
Assert ($src -match 'const\s+CX\s*=\s*195') 'centre X changed from 195'
Assert ($drawHeaderBody -match 'var\s+gap\s*=\s*4') 'battery icon gap changed from 4'
Assert ($largeAdvBody -match 'return\s+LARGE_PCT_ADV') 'largeAdv does not return the percent advance'
Assert ($largeAdvBody -match 'return\s+LARGE_ADVANCE') 'largeAdv does not return the digit advance'
Assert ($measureLargeBody -match 'total\s*\+=\s*largeAdv\(') 'measureLargeText does not accumulate advances'
Assert ($measureLargeBody -match 'return\s+total\s*-\s*1') 'measureLargeText lost the trailing-gap correction'
Assert ($drawLargeBody -match 'var\s+totalW\s*=\s*measureLargeText\(text\)') 'drawLargeTinyText ignores the measured width'
Assert ($drawLargeBody -match 'x\s*-\s*\(totalW\s*/\s*2\)') 'large text centring no longer uses totalW'
Assert ($drawLargeBody -match 'pen\s*\+=\s*largeAdv\(ch\)') 'large text cursor does not advance per glyph'
Assert ($drawHeaderBody -match 'var\s+textW\s*=\s*measureLargeText\(label\)') 'battery textW is not the measured width'
Assert ($drawHeaderBody -match 'x\s*\+\s*iconW\s*\+\s*gap\s*\+\s*textW') 'battery rule no longer ends at the measured ink'
Assert ($glyphGen -match 'largeChars\[\$i\] -eq ''%''') 'large generator has no percent-width exception'
Assert-InkBox 'LgPct' 14 11 18 14
$pctBox = Get-InkBox 'LgPct'
$pctCellW = 18
Assert (($pctCellW - 1 - $pctBox.maxX) -ge 2) 'LgPct ink touches the 18 px cell edge'
# Every large cell except '%' must still be the untouched 12x14 digit atlas.
# LgSpace is intentionally blank and has no ink box.
foreach ($file in (Get-ChildItem (Join-Path $root 'resources\drawables\Lg*.png'))) {
  $name = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
  if ($name -eq 'LgSpace') { continue }
  $cellW = if ($name -eq 'LgPct') { 18 } else { 12 }
  Assert-InkBox $name 1 1 $cellW 14
}

# The 1-bit edge bias is a threshold tuning, never a claim of true greys.
$alphaHelperSrc = Get-Content $alphaHelper -Raw
Assert ($alphaHelperSrc -match '\[double\]\$Bias\s*=\s*0\.06') 'diffusion bias is not 0.06'
Assert ($alphaHelperSrc -match '\$value\s*\+\s*\$Bias') 'diffusion threshold does not use the bias'

# Pixel heart animation: four alpha sprites, generated and declared.
Assert ($glyphGen -match 'PULSE_FRAME_COUNT\s*=\s*4') 'pulse frame count not 4'
Assert ($glyphGen -match 'New-PixelHeartFrame') 'pixel heart frame generator missing'
$expectedPulseHeights = @(17, 15, 19, 17)
foreach ($i in 0..3) {
    Assert ($xml -match ('id="Pulse' + $i + '"\s+filename="Pulse' + $i + '\.png"')) "Pulse$i drawable declaration missing"
    $pulsePath = Join-Path $root "resources\drawables\Pulse$i.png"
    Assert (Test-Path $pulsePath) "Pulse$i.png missing"
    $pb = [System.Drawing.Bitmap]::FromFile($pulsePath)
    Assert ($pb.Width -eq 24 -and $pb.Height -eq 24) "Pulse$i.png must be 24x24"
    $minY = 999; $maxY = -1; $alphaOk = $true; $inkOk = $true
    for ($y = 0; $y -lt $pb.Height; $y++) {
        for ($x = 0; $x -lt $pb.Width; $x++) {
            $p = $pb.GetPixel($x, $y)
            if ($p.A -ne 0 -and $p.A -ne 255) { $alphaOk = $false }
            if ($p.A -eq 255 -and -not ($p.R -eq 0x7E -and $p.G -eq 0xE9 -and $p.B -eq 0xF8)) {
                $inkOk = $false
            }
            if ($p.A -gt 0) {
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    $inkH = if ($maxY -ge 0) { $maxY - $minY + 1 } else { 0 }
    Assert ($inkH -eq $expectedPulseHeights[$i]) "Pulse$i ink height not $($expectedPulseHeights[$i])"
    Assert $alphaOk "Pulse$i alpha is not hard 0/255 pixel art"
    Assert $inkOk "Pulse$i ink is not Mockup A cyan 7EE9F8"
    $pb.Dispose()
}

# Pixel heart animation: awake-only 300 ms timer, cheap animation ticks.
$onShow = Get-MethodBody $src 'onShow'
$onUpdate = Get-MethodBody $src 'onUpdate'
$onEnterSleep = Get-MethodBody $src 'onEnterSleep'
$onExitSleep = Get-MethodBody $src 'onExitSleep'
$onHide = Get-MethodBody $src 'onHide'
$startTimer = Get-MethodBody $src 'startAnimationTimer'
$animationTick = Get-MethodBody $src 'onAnimationTick'
Assert ($src -match 'import\s+Toybox\.Timer;') 'Toybox.Timer not imported'
Assert ($onShow -match 'startAnimationTimer\(\);') 'animation timer not started on show'
Assert ($onExitSleep -match 'startAnimationTimer\(\);') 'animation timer not started on wake'
Assert ($startTimer -match '_animTimer\.start\(method\(:onAnimationTick\),\s*300,\s*true\)') '300ms repeating animation timer missing'
Assert ($onEnterSleep -match '_animTimer\.stop\(\)') 'animation timer not stopped on sleep'
Assert ($onHide -match '_animTimer\.stop\(\)') 'animation timer not stopped on hide'
Assert ($onHide -match '_animationTick\s*=\s*false;') 'stale animation tick not cleared on hide'
Assert ($onEnterSleep -match '_sleeping\s*=\s*true;') 'onEnterSleep no longer marks AOD'
Assert ($onExitSleep -match '_sleeping\s*=\s*false;') 'onExitSleep no longer clears AOD'
Assert ($animationTick -match 'if \(_sleeping\) \{ return; \}') 'animation tick not guarded by AOD'
Assert ($onUpdate -match 'if \(_sleeping\)\s*\{\s*return;\s*\}') 'AOD blank clear guard removed'
Assert ($onUpdate -match 'if\s*\(\s*!\s*_animationTick\s*\)\s*\{\s*collectData\(\);') 'animation tick does not skip sensor read'
Assert ($onUpdate -match 'drawMiniLane\(dc\);') 'mini lane not drawn'
Assert ($onUpdate.IndexOf('drawMiniLane(dc);') -lt $onUpdate.IndexOf('drawWeekChart(dc);')) 'mini lane must sit between clock and week bars'
Assert ($onUpdate -notmatch '_animationTick\s*=\s*false;') 'animation tick flag cleared in onUpdate instead of mini lane'

Assert ($src -match 'const\s+CARD_LEFT_X\s*=\s*111') 'B1 left card x missing'
Assert ($src -match 'const\s+CARD_RIGHT_X\s*=\s*279') 'B1 right card x missing'
Assert ($src -match 'drawDataCard\(dc,\s*CARD_LEFT_X,\s*_leftMetric') 'left card not at B1 x'
Assert ($src -match 'drawDataCard\(dc,\s*CARD_RIGHT_X,\s*_rightMetric') 'right card not at B1 x'
# Card values are Chrome system-ui 700 glyphs, anchored at the mockup's value
# ink top y263. FONT_SMALL was ~27px tall and started at y250, touching the
# y249 icon ink; the new 15px ink leaves Mockup A's 13px clear gap.
Assert ($src -match 'drawValueText\(dc,\s*x,\s*CARD_VALUE_Y') 'card values not anchored at mockup ink top'
Assert ($src -match 'const\s+VALUE_INK_OFFSET\s*=\s*2') 'value glyph ink offset not 2'
Assert ($src -notmatch 'Graphics\.FONT_SMALL') 'FONT_SMALL still used for card values'
Assert ($glyphGen -match '700 19px system-ui') 'card value glyph not enlarged inside its unchanged cell'
Assert ($glyphGen -match '-W 20 -H 24') 'card value glyph cell size wrong'
Assert ($xml -match 'id="Val0"\s+filename="Val0\.png"') 'card value glyph drawables missing'
Assert ($src -match 'var\s+gap\s*=\s*11') 'bar gap not 11'

# Week bars start at y=339-56=283; a centred card unit occupies y~280-289 and
# x168..220, which the full-height bars x162..228 cover. Bars must be painted
# before card feet so units and the HR sparkline stay legible in any card layout.
$chartAt = $src.IndexOf('drawWeekChart(dc);')
$cardsAt = $src.IndexOf('drawDataCard(dc, CARD_LEFT_X,')
Assert ($chartAt -ge 0 -and $cardsAt -ge 0 -and $chartAt -lt $cardsAt) 'week chart not painted before card feet (bars can overpaint units)'

# Icon glyphs match Mockup A: steps half-disc, distance crosshair, heart ~17px.
Assert ($src -match 'function\s+drawStepsGlyph\(dc as Graphics\.Dc') 'drawStepsGlyph missing'
Assert ($src -match 'function\s+drawDistGlyph\(dc as Graphics\.Dc') 'drawDistGlyph missing'
Assert ($src -match 'drawStepsGlyph\(dc,\s*cx,\s*cy\)') 'steps dispatch not updated'
Assert ($src -match 'drawDistGlyph\(dc,\s*cx,\s*cy\)') 'distance dispatch not updated'
$drawDataCard = Get-MethodBody $src 'drawDataCard'
$drawMetricIcon = Get-MethodBody $src 'drawMetricIcon'
$drawMiniLane = Get-MethodBody $src 'drawMiniLane'
$drawMiniPulse = Get-MethodBody $src 'drawMiniPulse'
Assert ($src -match 'const\s+PULSE_FRAME_COUNT\s*=\s*4') 'pulse frame count constant missing'
Assert ($src -match 'PULSE_IDS\s*=\s*\[') 'pulse id list missing'
Assert ($src -match 'function\s+drawStaticHeart\(dc as Graphics\.Dc') 'static HR icon missing'
Assert ($drawMetricIcon -match 'if\s*\(\s*metric\s*==\s*METRIC_HR\s*\)\s*\{\s*drawStaticHeart\(dc,\s*cx,\s*cy\)') 'HR card icon not static'
Assert ($drawMiniPulse -match 'drawBitmap\(cx\s*-\s*12,\s*cy\s*-\s*12') 'pulse frame not centred on 24x24 cell'
Assert ($drawMiniPulse -match 'PULSE_IDS\[_theme\]\[_animFrame\]') 'pulse not using theme frame set'
Assert ($drawDataCard -notmatch '_animFrame') 'HR frame advance still in drawDataCard'
Assert ($drawMiniLane -match '_animationTick[\s\S]*?_hr\s*>\s*0[\s\S]*?_animFrame\s*=\s*\(\s*_animFrame\s*\+\s*1\s*\)\s*%\s*PULSE_FRAME_COUNT[\s\S]*?_animationTick\s*=\s*false;') 'pulse advance not moved into mini lane once per tick'
Assert ($drawMiniLane -match '_hr\s*<=\s*0[\s\S]*?_animFrame\s*=\s*0;') 'mini lane HR reset missing'
Assert ($src -notmatch 'function\s+drawFootprint') 'old drawFootprint still present'
Assert ($src -notmatch 'function\s+drawPin') 'old drawPin still present'

# Mini data lane: two compact configurable chips around the HR pulse.
Assert ($src -match 'const\s+MINI_LANE_Y\s*=\s*205') 'mini lane Y missing'
Assert ($src -match 'const\s+MINI_LEFT_X\s*=\s*132') 'mini left X missing'
Assert ($src -match 'const\s+MINI_RIGHT_X\s*=\s*258') 'mini right X missing'
Assert ($src -match 'const\s+MINI_CHIP_W\s*=\s*74') 'mini chip width missing'
Assert ($src -match 'function\s+drawMiniLane\(dc as Graphics\.Dc\)\s+as\s+Void') 'drawMiniLane missing'
Assert ($src -match 'function\s+miniText\(metric as Number\)\s+as\s+String') 'miniText missing'
Assert ($src -match 'if\s*\(\s*metric\s*==\s*METRIC_NONE\s*\)\s*\{\s*return\s*"";\s*\}') 'mini Off case not empty'
$drawMiniChip = Get-MethodBody $src 'drawMiniChip'
Assert ($drawMiniChip -match 'drawTinyText\(dc,\s*cx,\s*MINI_LANE_Y') 'mini chip text not tiny glyphs'
# 9,500 must round up to 10K; integer division made 9,500 read 9K after 9.4K.
$compactCount = Get-MethodBody $src 'compactCount'
Assert ($compactCount -notmatch '\(v\s*/\s*1000\)\.toNumber\(\)') 'compactCount still uses integer division for K values'
Assert ($compactCount -match 'v\.toFloat\(\)\s*/\s*1000\.0[\s\S]*?format\("%\.0f"\)') 'compactCount 9500 branch not float-rounded'
Assert ($chartAt -ge 0 -and $cardsAt -ge 0 -and $chartAt -lt $cardsAt) 'week chart paint order regressed'

# Final review fix 1: sparkline narrowed + side-aware to clear the outer week bars.
Assert ($src -match 'var\s+sparkX\s*=\s*\(x\s*<\s*CX\)') 'sparkline not side-aware'
Assert ($src -match 'drawSparkline\(dc,\s*sparkX,\s*CARD_FOOT_Y\s*-\s*5,\s*38,\s*14\)') 'sparkline not clear of value text (must start at y280)'
# Final review fix 2: steps disc fills LOWER half (mockup ◒ U+25D2), not left.
Assert ($src -match 'fillRectangle\(cx\s*-\s*7,\s*cy\s*-\s*7,\s*14,\s*7\)') 'steps disc not lower-half filled'
# Icons scaled to Mockup A's ~17 px ink height.
Assert ($src -match 'fillCircle\(cx,\s*cy,\s*7\)') 'steps radius not 7'
Assert ($src -match 'drawCircle\(cx,\s*cy,\s*7\)') 'distance radius not 7'

# Refinement: binary-alpha edges use error diffusion, not a visible 4x4 grid,
# and the ink fills more of each unchanged cell.
Assert ($glyphGen -match 'glyph-alpha\.ps1') 'glyph generator does not load the error diffusion helper'
Assert (-not ($glyphGen -match '\$DITHER4')) '4x4 Bayer type dither still present'
Assert-ErrorDiffusedAlpha
foreach ($runName in @('H0','H12','H23','M00','M42','M59')) {
  Assert-ClockRunSprite $runName
}
Assert-InkBox 'Val0' 13 17 20 24
Assert-InkBox 'ValY' 13 17 20 24
Assert-InkBox 'GlA' 8 10 8 12
Assert-InkBox 'Gl0' 6 10 8 12
Assert-InkBox 'LgA' 11 12 12 14
Assert-InkBox 'Lg0' 9 12 12 14

# Task 2: third theme — Aurora Green.
Assert ($set -match 'SET_THEME_AURORA\s*=\s*2') 'Aurora theme setting id missing'
$themeBody = Get-MethodBody $set 'fr165Theme'
Assert ($themeBody -match 'SET_THEME_AURORA') 'stored theme is not clamped to Aurora'
$themeNameBody = Get-MethodBody $set 'fr165ThemeName'
Assert ($themeNameBody -match '"Aurora"') 'Aurora theme label missing'
Assert ($set -match 'SET_THEME_AURORA[\s\S]*?SET_THEME_MIDNIGHT') 'theme cycle does not wrap from Aurora to Midnight'
Assert ($gen -match 'bg_radial_aurora\.png') 'Aurora background generator missing'
foreach ($v in @('0x12,0x3f,0x35','0x0c,0x2e,0x29','0x07,0x1c,0x1a','0x03,0x0b,0x0b')) {
  Assert ($gen -match [regex]::Escape($v)) "Aurora stop $v missing"
}
$auroraBg = Join-Path $root 'resources\drawables\bg_radial_aurora.png'
Assert (Test-Path $auroraBg) 'Aurora background missing'
Assert ((Get-Item $auroraBg).Length -gt 10000) 'Aurora background missing dithered content'
Assert ($xml -match 'id="BgRadialAurora"\s+filename="bg_radial_aurora\.png"') 'Aurora background drawable missing'
Assert ($src -match 'const\s+THEME_AURORA\s*=\s*2') 'Aurora theme index missing'
Assert ($src -match 'BgRadialAurora') 'Aurora background not loaded by view'
$themeIndexBody = Get-MethodBody $src 'themeIndex'
Assert ($themeIndexBody -match 'THEME_AURORA') 'view theme index not clamped to Aurora'
Assert ($glyphGen -match 'PulseG0') 'Aurora pulse generator missing'
Assert ($glyphGen -match '0x7EF7B0') 'Aurora pulse ink missing'
foreach ($i in 0..3) {
  Assert ($xml -match ('id="PulseG' + $i + '"\s+filename="PulseG' + $i + '\.png"')) "PulseG$i drawable declaration missing"
  $gp = Join-Path $root "resources\drawables\PulseG$i.png"
  Assert (Test-Path $gp) "PulseG$i.png missing"
  $gb = [System.Drawing.Bitmap]::FromFile($gp)
  $inkOk = $false; $alphaOk = $true
  for ($gy = 0; $gy -lt $gb.Height; $gy++) {
    for ($gx = 0; $gx -lt $gb.Width; $gx++) {
      $p = $gb.GetPixel($gx, $gy)
      if ($p.A -ne 0 -and $p.A -ne 255) { $alphaOk = $false }
      if ($p.A -eq 255 -and $p.R -eq 0x7E -and $p.G -eq 0xF7 -and $p.B -eq 0xB0) {
        $inkOk = $true
      }
    }
  }
  $gb.Dispose()
  Assert $alphaOk "PulseG$i alpha is not hard 0/255 pixel art"
  Assert $inkOk "PulseG$i ink is not Aurora 7EF7B0"
}

# Task 1: extra custom data — battery and installed-app check.
Assert ($set -match 'SET_KEY_APP\s*=\s*"appCheck"') 'app check setting key missing'
Assert ($set -match 'SET_ID_APP\s*=\s*9') 'app check setting id missing'
Assert ($set -match 'const\s+METRIC_BATTERY\s*=\s*6') 'battery metric id missing'
Assert ($set -match 'const\s+METRIC_APP\s*=\s*7') 'app check metric id missing'
Assert ($set -match 'function\s+fr165AppTarget\(\)\s+as\s+Number') 'app target reader missing'
Assert ($set -match 'function\s+fr165AppName\(target as Number\)\s+as\s+String') 'app target label missing'
Assert ($set -match 'function\s+fr165AppUri\(target as Number\)\s+as\s+String') 'app target URI helper missing'
foreach ($uri in @(
  'store-id://30c6c876-ba43-4cbb-b4c7-03583a7cb66b',
  'store-id://5a63426b-1c1e-4923-a287-97a02d7f1045',
  'store-id://b841615b-6b4c-4425-a912-377827866362',
  'store-id://6b53eedd-bf67-4c18-a2d6-af1d59518357'
)) {
  Assert ($set -match [regex]::Escape($uri)) "app check URI missing: $uri"
}
$appNameBody = Get-MethodBody $set 'fr165AppName'
Assert ($appNameBody -match '"Readiness\+"') 'Readiness+ not offered as an app check target'
Assert (-not ($appNameBody -match '"Komoot"')) 'Komoot still offered as an app check target'
$appUriBody = Get-MethodBody $set 'fr165AppUri'
Assert ($appUriBody -match '5a63426b-1c1e-4923-a287-97a02d7f1045') 'Readiness+ store ID not returned by app URI helper'
Assert (-not ($appUriBody -match 'd918ae1e-9e7b-4fdf-b336-46141a0ccd6a')) 'removed Komoot store ID still returned by app URI helper'
Assert ($set -match '\(fr165AppTarget\(\) \+ 1\) % 4') 'app check cycle must still offer four targets'
$optionsBody = Get-MethodBody $set 'fr165Options'
Assert ($optionsBody -match 'METRIC_BATTERY') 'battery not offered in custom data options'
Assert ($optionsBody -match 'METRIC_APP') 'app check not offered in custom data options'
Assert ($set -match 'MenuItem\("App check"') 'app check row missing from customize menu'
Assert ($src -match 'private\s+var\s+_appInstalled\s+as\s+Boolean') 'cached app installed state missing'
Assert ($src -match 'function\s+checkAppInstalled\(\)\s+as\s+Boolean') 'app installed check missing'
Assert ($src -match 'System\.isAppInstalled\(fr165AppUri\(_appTarget\)\)') 'app check does not use the selected store ID'
$metricTextBody = Get-MethodBody $src 'metricText'
Assert ($metricTextBody -match 'METRIC_BATTERY[\s\S]*?_battery\.toNumber\(\)\.format\("%d"\)') 'battery card value missing'
Assert ($metricTextBody -match 'METRIC_APP[\s\S]*?"YES"\s*:\s*"NO"') 'app check card value missing'
$miniTextBody = Get-MethodBody $src 'miniText'
Assert ($miniTextBody -match 'METRIC_BATTERY[\s\S]*?"BAT "') 'battery mini text missing'
Assert ($miniTextBody -match 'METRIC_APP[\s\S]*?"APP Y"[\s\S]*?"APP N"') 'app check mini text missing'
$drawMetricIcon = Get-MethodBody $src 'drawMetricIcon'
Assert ($drawMetricIcon -match 'METRIC_BATTERY[\s\S]*?drawCardBatteryIcon') 'battery card icon missing'
Assert ($drawMetricIcon -match 'METRIC_APP[\s\S]*?drawAppIcon') 'app check card icon missing'
Assert ($src -match 'function\s+drawCardBatteryIcon\(dc as Graphics\.Dc') 'battery card icon implementation missing'
Assert ($src -match 'function\s+drawAppIcon\(dc as Graphics\.Dc') 'app check card icon implementation missing'
foreach ($name in @('ValY','ValE','ValS','ValN','ValO','ValPct')) {
  Assert ($xml -match ('id="' + $name + '"')) "$name drawable declaration missing"
  $path = Join-Path $root "resources\drawables\$name.png"
  Assert (Test-Path $path) "$name.png missing"
  $vb = [System.Drawing.Bitmap]::FromFile($path)
  $opaque = $false
  for ($vy = 0; $vy -lt $vb.Height; $vy++) {
    for ($vx = 0; $vx -lt $vb.Width; $vx++) {
      if ($vb.GetPixel($vx, $vy).A -eq 255) { $opaque = $true }
    }
  }
  $vb.Dispose()
  Assert $opaque "$name.png has no opaque ink"
}

Write-Output 'UI refresh checks PASS'
