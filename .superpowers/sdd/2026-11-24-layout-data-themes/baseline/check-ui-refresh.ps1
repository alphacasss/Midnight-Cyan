$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
$src = Get-Content (Join-Path $root 'source\FR165WatchView.mc') -Raw
$gen = Get-Content (Join-Path $root 'tools\makebg.ps1') -Raw
$glyphGen = Get-Content (Join-Path $root 'tools\makeglyphs.ps1') -Raw
$xml = Get-Content (Join-Path $root 'resources\drawables\drawables.xml') -Raw
$readme = Get-Content (Join-Path $root 'README.md') -Raw
function Assert($ok, $msg) { if (-not $ok) { throw $msg } }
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
Assert ($src -match 'const\s+BG_0\s*=\s*0x0D3A4E') 'BG_0 missing'
Assert ($src -match 'const\s+BG_1\s*=\s*0x0A2C3E') 'BG_1 missing'
Assert ($src -match 'const\s+BG_2\s*=\s*0x071426') 'BG_2 missing'
Assert ($src -match 'const\s+BG_3\s*=\s*0x02070E') 'BG_3 missing'
Assert ($src -match 'const\s+BG_VIGNETTE_PX\s*=\s*34') 'BG_VIGNETTE_PX missing'
Assert ($src -match 'const\s+BG_VIGNETTE_A\s*=\s*0\.55') 'BG_VIGNETTE_A missing'
Assert ($src -match 'dc\.drawBitmap\(0,\s*0,\s*tile\)') 'single full-screen blit missing'
Assert ($src -notmatch 'bgAtX\s*\(') 'bgAtX still present'

# Task 3: cyan accents and bare cards.
Assert ($src -match 'const\s+C_ACCENT\s*=\s*0x7EE9F8') 'C_ACCENT missing'
Assert ($src -match 'const\s+C_COLON\s*=\s*0x6CE6F5') 'C_COLON missing'
Assert ($src -match 'function\s+accentOver\(bg\s+as\s+Number,\s*a\s+as\s+Float\)\s+as\s+Number') 'accentOver signature missing'
Assert ($src -notmatch 'drawCardRail') 'card rail still present'
Assert ($src -match 'accentOver\(bgAt\(bx \+ \(barW / 2\), by \+ \(h / 2\)\), 0\.14\)') 'today bar halo not cyan'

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
Assert ($src -match 'var\s+hW\s*=\s*trackedWidth\(hh,\s*track\)') 'one/two-digit hour centring removed'
Assert ($src -match 'var\s+totalW\s*=\s*hW\s*\+\s*colon\s*\+\s*mW') 'clock total width removed'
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
Assert ($readme -match '301,?\s*772|301\s*KB|full-screen bitmap') 'README does not disclose the accepted size trade'

# Review finding (Minor): source comment must not claim the old memory budget.
Assert ($src -notmatch '128\s*KB') 'source still claims the 128 KB budget'

# Layout match: Mockup A proportions scaled 292 -> 390.
Assert ($src -match 'BATTERY_Y\s*=\s*68') 'battery Y not 68'
Assert ($src -match 'TIME_CY\s*=\s*146') 'clock centre Y not 146'
Assert ($src -match 'CARD_ICON_Y\s*=\s*242') 'card icon Y not 242'
Assert ($src -match 'CARD_VALUE_Y\s*=\s*263') 'card value Y not 263'
Assert ($src -match 'CARD_FOOT_Y\s*=\s*285') 'card foot Y not 285'
Assert ($src -match 'BAR_BASE_Y\s*=\s*339') 'bar baseline not 339'
Assert ($src -match 'BAR_MAX_H\s*=\s*56') 'bar max height not 56'
Assert ($src -match 'DATE_Y\s*=\s*356') 'date Y not 356'

# Typography scale: the old clock/date were ~2x Mockup A and collided with the
# ring and each other. Glyph sizes now match the mockup's 171x54 clock and 54x9
# date; FONT_XTINY cannot render a 9 px date on this panel.
# Clock digits are Chrome-rendered system-ui 800 glyphs from Mockup A, with the
# font's real per-digit advances. GDI+ Segoe UI Bold 700 was visibly narrower.
Assert ($src -match 'const\s+DIGIT_ADV\s*=\s*\[40,\s*32,\s*40,\s*40,\s*42,\s*40,\s*40,\s*40,\s*40,\s*40\]') 'per-digit clock advances missing'
Assert ($src -match 'const\s+COLON_SLOT\s*=\s*20') 'colon slot not 20'
Assert ($src -notmatch 'DIGIT_ADVANCE') 'old fixed clock advance still present'
Assert ($src -match 'const\s+DIGIT_CELL_H\s*=\s*58') 'clock cell height not 58'
Assert ($glyphGen -match 'chrome.exe') 'clock glyphs not generated from Chrome system-ui'
Assert ($glyphGen -match '800 55px system-ui') 'clock glyph weight/size not Mockup A'
Assert ($src -match 'const\s+TINY_ADVANCE\s*=\s*9') 'tiny glyph advance not 9'
Assert ($src -match 'function\s+drawTinyText\(dc as Graphics\.Dc') 'drawTinyText missing'
Assert ($src -match 'drawTinyText\(dc,\s*x \+ iconW \+ gap,\s*BATTERY_Y') 'battery label not tiny glyphs'
# The label truncates the raw battery float; the warning rule must use the same
# truncated integer, otherwise 20.1-20.9% reads "20%" with no warning rule.
Assert ($src -match 'batteryPct\s*=\s*_battery\.toNumber\(\)') 'battery label percentage not truncated once'
Assert ($src -match 'batteryPct\s*<=\s*20') 'low-battery rule threshold not tied to displayed percentage'
Assert ($src -match 'drawTinyText\(dc,\s*CX,\s*DATE_Y') 'date not tiny glyphs'
Assert ($src -match 'drawTinyText\(dc,\s*x,\s*CARD_FOOT_Y') 'unit not tiny glyphs'
Assert ($src -match 'return\s+"KM"') 'distance unit not uppercase (glyph atlas is uppercase-only)'
Assert ($src -notmatch 'drawText\([^\r\n]*FONT_XTINY') 'FONT_XTINY still drawn (too large for Mockup A)'
Assert ($glyphGen -match '\-Name "digit\$d".*\-W 52 \-H 58') 'clock glyph generator size wrong'
Assert ($glyphGen -match '-W 8 -H 12') 'tiny glyph generator size wrong'
Assert ($xml -match 'id="GlA"\s+filename="GlA\.png"') 'tiny glyph drawables missing'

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
Assert ($onUpdate -match 'if\s*\(_showDate\)\s*\{\s*drawDate\(dc\);\s*\}\s*_animationTick\s*=\s*false;') 'animation tick flag not cleared after the HR card consumes it'

Assert ($src -match 'drawDataCard\(dc,\s*97,\s*_leftMetric') 'left card x not 97'
Assert ($src -match 'drawDataCard\(dc,\s*293,\s*_rightMetric') 'right card x not 293'
# Card values are Chrome system-ui 700 glyphs, anchored at the mockup's value
# ink top y263. FONT_SMALL was ~27px tall and started at y250, touching the
# y249 icon ink; the new 15px ink leaves Mockup A's 13px clear gap.
Assert ($src -match 'drawValueText\(dc,\s*x,\s*CARD_VALUE_Y') 'card values not anchored at mockup ink top'
Assert ($src -match 'const\s+VALUE_INK_OFFSET\s*=\s*2') 'value glyph ink offset not 2'
Assert ($src -notmatch 'Graphics\.FONT_SMALL') 'FONT_SMALL still used for card values'
Assert ($glyphGen -match '700 16px system-ui') 'card value glyph font not Mockup A'
Assert ($glyphGen -match '-W 20 -H 24') 'card value glyph cell size wrong'
Assert ($xml -match 'id="Val0"\s+filename="Val0\.png"') 'card value glyph drawables missing'
Assert ($src -match 'var\s+gap\s*=\s*11') 'bar gap not 11'

# Week bars start at y=339-56=283; a centred card unit occupies y~280-289 and
# x168..220, which the full-height bars x162..228 cover. Bars must be painted
# before card feet so units and the HR sparkline stay legible in any card layout.
$chartAt = $src.IndexOf('drawWeekChart(dc);')
$cardsAt = $src.IndexOf('drawDataCard(dc, 97,')
Assert ($chartAt -ge 0 -and $cardsAt -ge 0 -and $chartAt -lt $cardsAt) 'week chart not painted before card feet (bars can overpaint units)'

# Icon glyphs match Mockup A: steps half-disc, distance crosshair, heart ~17px.
Assert ($src -match 'function\s+drawStepsGlyph\(dc as Graphics\.Dc') 'drawStepsGlyph missing'
Assert ($src -match 'function\s+drawDistGlyph\(dc as Graphics\.Dc') 'drawDistGlyph missing'
Assert ($src -match 'drawStepsGlyph\(dc,\s*cx,\s*cy\)') 'steps dispatch not updated'
Assert ($src -match 'drawDistGlyph\(dc,\s*cx,\s*cy\)') 'distance dispatch not updated'
$drawDataCard = Get-MethodBody $src 'drawDataCard'
$drawMetricIcon = Get-MethodBody $src 'drawMetricIcon'
$drawHeartPulse = Get-MethodBody $src 'drawHeartPulse'
Assert ($src -match 'const\s+PULSE_FRAME_COUNT\s*=\s*4') 'pulse frame count constant missing'
Assert ($src -match 'PULSE_IDS\s*=\s*\[') 'pulse id list missing'
Assert ($drawMetricIcon -match 'if\s*\(\s*metric\s*==\s*METRIC_HR\s*\)\s*\{\s*drawHeartPulse\(dc,\s*cx,\s*cy\)') 'pulse not limited to HR metric'
Assert ($drawHeartPulse -match 'drawBitmap\(cx\s*-\s*12,\s*cy\s*-\s*12') 'pulse frame not centred on 24x24 cell'
Assert ($drawHeartPulse -match '_hr\s*<=\s*0[\s\S]*?_animFrame\s*=\s*0;') 'missing HR frame reset to frame 0'
Assert ($drawDataCard -match 'metric\s*==\s*METRIC_HR[\s\S]*?_hr\s*>\s*0[\s\S]*?_animFrame\s*=\s*\(\s*_animFrame\s*\+\s*1\s*\)\s*%\s*PULSE_FRAME_COUNT[\s\S]*?_animationTick\s*=\s*false;') 'HR frame advance not guarded and consumed once per tick'
Assert ($src -notmatch 'function\s+drawFootprint') 'old drawFootprint still present'
Assert ($src -notmatch 'function\s+drawPin') 'old drawPin still present'

# Final review fix 1: sparkline narrowed + side-aware to clear the outer week bars.
Assert ($src -match 'var\s+sparkX\s*=\s*\(x\s*<\s*CX\)') 'sparkline not side-aware'
Assert ($src -match 'drawSparkline\(dc,\s*sparkX,\s*CARD_FOOT_Y\s*-\s*5,\s*38,\s*14\)') 'sparkline not clear of value text (must start at y280)'
# Final review fix 2: steps disc fills LOWER half (mockup ◒ U+25D2), not left.
Assert ($src -match 'fillRectangle\(cx\s*-\s*7,\s*cy\s*-\s*7,\s*14,\s*7\)') 'steps disc not lower-half filled'
# Icons scaled to Mockup A's ~17 px ink height.
Assert ($src -match 'fillCircle\(cx,\s*cy,\s*7\)') 'steps radius not 7'
Assert ($src -match 'drawCircle\(cx,\s*cy,\s*7\)') 'distance radius not 7'

Write-Output 'UI refresh checks PASS'
