# Regenerates the watch face's glyph bitmaps at Mockup A's 292 -> 390 scale.
#
# The FR165 panel exposes only a 1-bit alpha channel, so every piece of type is
# drawn as a supersampled PNG whose coverage is reduced to a binary mask with
# Floyd-Steinberg error diffusion (tools/glyph-alpha.ps1). Four sets are produced:
#   H0..H23.png         93x58 whole-hour clock runs, Chrome system-ui 800 at 57px
#   M00..M59.png        93x58 whole-minute clock runs, same raster as the hours
#   val0..valDash.png   20x24 card values, Chrome system-ui 700 at 19px
#   Gl*.png             8x12 tiny glyphs for date/battery/units
#   Pulse0..Pulse3.png  24x24 crisp HR heart frames (alpha 0 or 255 only)
#
# The clock and values are rendered by headless Chrome, the same rasteriser as
# Mockup A, because GDI+ Segoe UI 700 produced visibly narrower digits.
#
# Run from the project root: powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1

Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'glyph-alpha.ps1')

$out = Join-Path $PSScriptRoot '..\resources\drawables'
$out = [System.IO.Path]::GetFullPath($out)
$chromeCandidates = @(
    'C:\Program Files\Google\Chrome\Application\chrome.exe',
    'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
)
$chrome = $chromeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $chrome) { throw 'chrome.exe not found; Mockup A glyphs require Chrome rendering' }

$scale = 1.3369863
$clockFontCss = '800 57px system-ui'
$valueFontCss = '700 19px system-ui'
$LARGE_GLYPH_PREFIX = "Lg"
$PULSE_FRAME_COUNT = 4
$STRIP_WIDTH = 1500      # 20 value glyphs at 50 CSS px + margin, scaled to panel

function Render-ChromeStrip {
    param(
        [string[]]$Chars,
        [int]$StepCss,
        [string]$FontCss,
        [int]$TopCss,
        [float]$ScaleX = 1.0,
        [string]$Png,
        [string]$TempDir,
        [int]$WidthPx = $STRIP_WIDTH
    )
    $htmlPath = Join-Path $TempDir ('glyphs_' + [guid]::NewGuid().ToString('N') + '.html')
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<!DOCTYPE html><html><head><meta charset='utf-8'><style>*{margin:0;padding:0;box-sizing:border-box}body{width:${WidthPx}px;height:120px;overflow:hidden;background:#000}.wrap{width:${WidthPx}px;height:120px;transform:scale($scale);transform-origin:top left}.g{position:absolute;top:${TopCss}px;font:$FontCss;letter-spacing:-3px;color:#fff;line-height:1;transform:scaleX($ScaleX);transform-origin:left top}</style></head><body><div class='wrap'>")
    for ($i = 0; $i -lt $Chars.Count; $i++) {
        [void]$sb.AppendFormat("<div class='g' style='left:{0}px'>{1}</div>", (10 + $i * $StepCss), $Chars[$i])
    }
    [void]$sb.Append('</div></body></html>')
    [System.IO.File]::WriteAllText($htmlPath, $sb.ToString())

    $url = 'file:///' + ($htmlPath -replace '\\','/')
    & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=$WidthPx,120 --screenshot="$Png" $url 2>$null | Out-Null
    Remove-Item $htmlPath -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $Png)) { throw "Chrome screenshot failed: $Png" }
    return [System.Drawing.Bitmap]::FromFile($Png)
}

function Get-ChromeInkTop {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [int]$PenX,
        [int]$NextPenX
    )
    $limitX = [Math]::Min($Bitmap.Width - 1, $NextPenX - 2)
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = [Math]::Max(0, $PenX - 3); $x -le $limitX; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.R -gt 8 -or $p.G -gt 8 -or $p.B -gt 8) { return $y }
        }
    }
    throw 'Chrome glyph strip is blank'
}

function Save-ChromeGlyph {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [string]$Name,
        [int]$W,
        [int]$H,
        [int]$PenX,
        [int]$NextPenX,
        [int]$BaseY = -1
    )
    $limitX = [Math]::Min($Bitmap.Width - 1, $NextPenX - 2)
    $minX = 999; $maxX = -1; $minY = 999; $maxY = -1
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = [Math]::Max(0, $PenX - 3); $x -le $limitX; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.R -gt 8 -or $p.G -gt 8 -or $p.B -gt 8) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    if ($maxX -lt 0) { throw "Chrome glyph not rendered: $Name" }

    $left = $minX - $PenX
    $sprite = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $referenceY = if ($BaseY -ge 0) { $BaseY } else { $minY }
    $dyBase = 2
    for ($y = $minY; $y -le $maxY; $y++) {
        for ($x = $minX; $x -le $maxX; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            $lum = [int][Math]::Round(0.299*$p.R + 0.587*$p.G + 0.114*$p.B)
            if ($lum -gt 0) {
                $dx = $left + ($x - $minX)
                $dy = $dyBase + ($y - $referenceY)
                if ($dx -ge 0 -and $dx -lt $W -and $dy -ge 0 -and $dy -lt $H) {
                    $sprite.SetPixel($dx, $dy, [System.Drawing.Color]::FromArgb($lum,255,255,255))
                }
            }
        }
    }
    Convert-ErrorDiffusedAlpha -Bitmap $sprite
    $sprite.Save((Join-Path $out "$Name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $sprite.Dispose()
}

# Whole clock runs. One sprite per hour (H0..H23) and per minute (M00..M59) is
# rasterised with Chrome's own letter-spacing and diffused as one image, so no
# digit-to-digit advance can collide and the diffusion does not restart at a
# digit boundary. The ink is centred in a shared 93x58 cell; measured maximum
# ink is 82 px for hours and 89 px for minutes, leaving >=2 px on each side.
function Save-ChromeRun {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [string]$Name,
        [int]$W,
        [int]$H,
        [int]$PenX,
        [int]$NextPenX
    )
    $limitX = [Math]::Min($Bitmap.Width - 1, $NextPenX - 2)
    $minX = [int]::MaxValue; $maxX = -1; $minY = [int]::MaxValue; $maxY = -1
    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = [Math]::Max(0, $PenX - 3); $x -le $limitX; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.R -gt 8 -or $p.G -gt 8 -or $p.B -gt 8) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    if ($maxX -lt 0) { throw "Chrome clock run not rendered: $Name" }

    $inkW = $maxX - $minX + 1
    $inkH = $maxY - $minY + 1
    if ($inkW -gt ($W - 4)) { throw "$Name ink $inkW px is too wide for a $W px cell" }
    if ($inkH -gt ($H - 2)) { throw "$Name ink $inkH px is too tall for a $H px cell" }

    $sprite = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $dxBase = [int][Math]::Floor(($W - $inkW) / 2.0)
    $dyBase = 2
    for ($y = $minY; $y -le $maxY; $y++) {
        for ($x = $minX; $x -le $maxX; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            $lum = [int][Math]::Round(0.299*$p.R + 0.587*$p.G + 0.114*$p.B)
            if ($lum -gt 0) {
                $dx = $dxBase + ($x - $minX)
                $dy = $dyBase + ($y - $minY)
                if ($dx -ge 0 -and $dx -lt $W -and $dy -ge 0 -and $dy -lt $H) {
                    $sprite.SetPixel($dx, $dy, [System.Drawing.Color]::FromArgb($lum,255,255,255))
                }
            }
        }
    }
    Convert-ErrorDiffusedAlpha -Bitmap $sprite
    $sprite.Save((Join-Path $out "$Name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $sprite.Dispose()
}

$temp = [System.IO.Path]::GetTempPath()
$RUN_CELL_W = 93
$RUN_CELL_H = 58
$RUN_STEP_CSS = 140

$hourStrings = @(); for ($h = 0; $h -le 23; $h++) { $hourStrings += "$h" }
$hourWidth = [int][Math]::Ceiling((10 + $hourStrings.Count * $RUN_STEP_CSS) * $scale) + 10
$hourBmp = Render-ChromeStrip -Chars $hourStrings -StepCss $RUN_STEP_CSS -FontCss $clockFontCss -TopCss 10 -Png (Join-Path $temp 'fr165_hour_runs.png') -TempDir $temp -WidthPx $hourWidth
for ($i = 0; $i -lt $hourStrings.Count; $i++) {
    $penX = [int][Math]::Round((10 + $i*$RUN_STEP_CSS) * $scale)
    $nextPenX = if ($i + 1 -lt $hourStrings.Count) { [int][Math]::Round((10 + ($i+1)*$RUN_STEP_CSS) * $scale) } else { $hourBmp.Width }
    $name = "H" + $hourStrings[$i]
    Save-ChromeRun -Bitmap $hourBmp -Name $name -W $RUN_CELL_W -H $RUN_CELL_H -PenX $penX -NextPenX $nextPenX # H0..H23
}
$hourBmp.Dispose()

$minStrings = @(); for ($m = 0; $m -le 59; $m++) { $minStrings += ('{0:D2}' -f $m) }
$minWidth = [int][Math]::Ceiling((10 + $minStrings.Count * $RUN_STEP_CSS) * $scale) + 10
$minBmp = Render-ChromeStrip -Chars $minStrings -StepCss $RUN_STEP_CSS -FontCss $clockFontCss -TopCss 10 -Png (Join-Path $temp 'fr165_minute_runs.png') -TempDir $temp -WidthPx $minWidth
for ($i = 0; $i -lt $minStrings.Count; $i++) {
    $penX = [int][Math]::Round((10 + $i*$RUN_STEP_CSS) * $scale)
    $nextPenX = if ($i + 1 -lt $minStrings.Count) { [int][Math]::Round((10 + ($i+1)*$RUN_STEP_CSS) * $scale) } else { $minBmp.Width }
    $name = "M" + $minStrings[$i]
    Save-ChromeRun -Bitmap $minBmp -Name $name -W $RUN_CELL_W -H $RUN_CELL_H -PenX $penX -NextPenX $nextPenX # M00..M59
}
$minBmp.Dispose()

# Card values: digits plus the punctuation used by metricText().
$valueChars = @('0','1','2','3','4','5','6','7','8','9',',','.','K','-','Y','E','S','N','O','%')
$valueBmp = Render-ChromeStrip -Chars $valueChars -StepCss 50 -FontCss $valueFontCss -TopCss 20 -Png (Join-Path $temp 'fr165_value_strip.png') -TempDir $temp
$valueNames = @('Val0','Val1','Val2','Val3','Val4','Val5','Val6','Val7','Val8','Val9','ValComma','ValDot','ValK','ValDash','ValY','ValE','ValS','ValN','ValO','ValPct')
$valueBaseY = Get-ChromeInkTop -Bitmap $valueBmp -PenX ([int][Math]::Round(10*$scale)) -NextPenX ([int][Math]::Round(60*$scale))
for ($i = 0; $i -lt $valueChars.Count; $i++) {
    $penX = [int][Math]::Round((10 + $i*50) * $scale)
    $nextPenX = if ($i + 1 -lt $valueChars.Count) { [int][Math]::Round((10 + ($i+1)*50) * $scale) } else { $valueBmp.Width }
    Save-ChromeGlyph -Bitmap $valueBmp -Name $valueNames[$i] -W 20 -H 24 -PenX $penX -NextPenX $nextPenX -BaseY $valueBaseY
}
$valueBmp.Dispose()

# Report the raster-derived ink widths so valueAdv() can be checked against the
# actual Chrome output instead of hand-guessed advances.
$valueWidthReport = @()
for ($i = 0; $i -lt $valueNames.Count; $i++) {
    $sprite = [System.Drawing.Bitmap]::FromFile((Join-Path $out ($valueNames[$i] + '.png')))
    $inkMinX = [int]::MaxValue; $inkMaxX = -1
    for ($y = 0; $y -lt $sprite.Height; $y++) {
        for ($x = 0; $x -lt $sprite.Width; $x++) {
            if ($sprite.GetPixel($x, $y).A -gt 0) {
                if ($x -lt $inkMinX) { $inkMinX = $x }
                if ($x -gt $inkMaxX) { $inkMaxX = $x }
            }
        }
    }
    $sprite.Dispose()
    $valueWidthReport += ('{0}={1}' -f $valueNames[$i], ($inkMaxX - $inkMinX + 1))
}
Write-Host ('Value ink widths: ' + ($valueWidthReport -join ' '))

# Tiny glyphs: 8x12 cells. Used by the date, battery, and units. GDI+ antialiasing
# is supersampled down and diffused into the panel's binary alpha mask.
function New-Glyph {
    param(
        [string]$Char,
        [string]$Name,
        [int]$W,
        [int]$H,
        [float]$FontPx,
        [bool]$Bold,
        [int]$Supersample
    )
    $hiW = $W * $Supersample
    $hiH = $H * $Supersample
    $hi = New-Object System.Drawing.Bitmap $hiW, $hiH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($hi)
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $style = [System.Drawing.FontStyle]::Regular
    if ($Bold) { $style = [System.Drawing.FontStyle]::Bold }
    $font = New-Object System.Drawing.Font('Segoe UI', ($FontPx * $Supersample), $style, [System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = [System.Drawing.StringAlignment]::Center
    $fmt.LineAlignment = [System.Drawing.StringAlignment]::Center
    $rect = New-Object System.Drawing.RectangleF 0, 0, $hiW, $hiH
    if ($Char -ne ' ') {
        $g.DrawString($Char, $font, [System.Drawing.Brushes]::White, $rect, $fmt)
    }
    $g.Dispose()
    $font.Dispose()
    $fmt.Dispose()

    $small = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g2 = [System.Drawing.Graphics]::FromImage($small)
    $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g2.DrawImage($hi, 0, 0, $W, $H)
    $g2.Dispose()
    Convert-ErrorDiffusedAlpha -Bitmap $small
    $small.Save((Join-Path $out "$Name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $small.Dispose()
    $hi.Dispose()
}

# HR heart pulse: four 24x24 alpha sprites in the mockup's cyan accent. Unlike
# the type glyphs these are deliberately hard-edged pixel art: alpha is only 0
# or 255, so the frame reads as a small animated icon rather than anti-aliased
# type. Frame 0 is the resting heart; 1-3 contract, flare and settle.
function New-PixelHeartFrame {
    param(
        [int]$Index,
        [string]$Name,
        [int]$Ink = 0x7EE9F8
    )

    # Inclusive x spans in a 24x24 cell centred on (12,12). A row with two
    # spans keeps the cleft between the heart's two lobes.
    switch ($Index) {
        0 { $rows = @(
            '9-11,13-15', '8-11,13-16', '7-16', '7-17', '6-17', '6-18',
            '5-18', '5-18', '5-18', '6-17', '6-17', '7-16',
            '7-16', '8-15', '9-14', '10-13', '12-12'
        ) }
        1 { $rows = @(
            '10-11,13-14', '9-11,13-15', '8-15', '8-15', '7-16', '7-16',
            '6-17', '6-17', '7-16', '7-16', '8-15', '9-14', '10-13',
            '11-12', '12-12'
        ) }
        2 { $rows = @(
            '9-11,13-15', '8-11,13-16', '7-11,13-17', '6-17', '6-18',
            '5-18', '5-19', '4-19', '4-19', '4-19', '4-19', '5-18',
            '5-18', '6-17', '7-16', '8-15', '9-14', '10-13', '12-12'
        ) }
        3 { $rows = @(
            '10-11,13-14', '9-11,13-15', '8-15', '8-16', '7-16', '6-17',
            '6-17', '5-18', '5-18', '6-17', '6-17', '7-16', '7-16',
            '8-15', '9-14', '10-13', '12-12'
        ) }
        default { throw "Unknown pulse frame index: $Index" }
    }

    $bmp = New-Object System.Drawing.Bitmap 24, 24, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $clear = [System.Drawing.Color]::FromArgb(0, 0, 0, 0)
    for ($yy = 0; $yy -lt 24; $yy++) {
        for ($xx = 0; $xx -lt 24; $xx++) {
            $bmp.SetPixel($xx, $yy, $clear)
        }
    }

    # Do not name this $ink: PowerShell variables are case-insensitive and that
    # would overwrite the [int]$Ink parameter with a Color.
    $ir = ($Ink -shr 16) -band 0xFF
    $ig = ($Ink -shr 8) -band 0xFF
    $ib = $Ink -band 0xFF
    $inkColor = [System.Drawing.Color]::FromArgb(255, $ir, $ig, $ib)
    $y = 12 - [int][Math]::Floor($rows.Count / 2.0)
    foreach ($row in $rows) {
        foreach ($span in $row.Split(',')) {
            $ends = $span.Split('-')
            $x0 = [int]$ends[0]
            $x1 = [int]$ends[1]
            for ($x = $x0; $x -le $x1; $x++) {
                if ($x -ge 0 -and $x -lt 24 -and $y -ge 0 -and $y -lt 24) {
                    $bmp.SetPixel($x, $y, $inkColor)
                }
            }
        }
        $y++
    }

    $bmp.Save((Join-Path $out "$Name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

$chars = @(
    @{c='A';n='GlA'}, @{c='B';n='GlB'}, @{c='C';n='GlC'}, @{c='D';n='GlD'},
    @{c='E';n='GlE'}, @{c='F';n='GlF'}, @{c='G';n='GlG'}, @{c='H';n='GlH'},
    @{c='I';n='GlI'}, @{c='J';n='GlJ'}, @{c='K';n='GlK'}, @{c='L';n='GlL'},
    @{c='M';n='GlM'}, @{c='N';n='GlN'}, @{c='O';n='GlO'}, @{c='P';n='GlP'},
    @{c='Q';n='GlQ'}, @{c='R';n='GlR'}, @{c='S';n='GlS'}, @{c='T';n='GlT'},
    @{c='U';n='GlU'}, @{c='V';n='GlV'}, @{c='W';n='GlW'}, @{c='X';n='GlX'},
    @{c='Y';n='GlY'}, @{c='Z';n='GlZ'},
    @{c='0';n='Gl0'}, @{c='1';n='Gl1'}, @{c='2';n='Gl2'}, @{c='3';n='Gl3'},
    @{c='4';n='Gl4'}, @{c='5';n='Gl5'}, @{c='6';n='Gl6'}, @{c='7';n='Gl7'},
    @{c='8';n='Gl8'}, @{c='9';n='Gl9'},
    @{c='%';n='GlPct'}, @{c=' ';n='GlSpace'}, @{c='.';n='GlDot'},
    @{c=',';n='GlComma'}, @{c='-';n='GlDash'}, @{c=':';n='GlColon'}
)
foreach ($g in $chars) {
    New-Glyph -Char $g.c -Name $g.n -W 8 -H 12 -FontPx 13.0 -Bold $true -Supersample 8
}

# Enlarged battery/date glyphs: same character order as the tiny atlas, but a
# 12x14 Chrome-rendered cell with a 12 px advance. '%' is the reference-atlas
# exception: victorpaul uses xadvance=18 and kago width=18/xadvance=19, so it
# gets an 18 px cell instead of being clipped into the digit cell.
$largeFontCss = '700 13px system-ui'
$largeChars = @($chars | ForEach-Object { $_.c })
$largeNames = @($chars | ForEach-Object { $LARGE_GLYPH_PREFIX + $_.n.Substring(2) })
$largeBmp = Render-ChromeStrip -Chars $largeChars -StepCss 12 -FontCss $largeFontCss -TopCss 8 -ScaleX 0.98 -Png (Join-Path $temp 'fr165_large_strip.png') -TempDir $temp
$largeBaseY = Get-ChromeInkTop -Bitmap $largeBmp -PenX ([int][Math]::Round(10*$scale)) -NextPenX ([int][Math]::Round(22*$scale))
for ($i = 0; $i -lt $largeChars.Count; $i++) {
    $penX = [int][Math]::Round((10 + $i*12) * $scale)
    $nextPenX = if ($i + 1 -lt $largeChars.Count) { [int][Math]::Round((10 + ($i+1)*12) * $scale) } else { $largeBmp.Width }
    $cellW = if ($largeChars[$i] -eq '%') { 18 } else { 12 }
    Save-ChromeGlyph -Bitmap $largeBmp -Name $largeNames[$i] -W $cellW -H 14 -PenX $penX -NextPenX $nextPenX -BaseY $largeBaseY
}
$largeBmp.Dispose()

for ($i = 0; $i -lt $PULSE_FRAME_COUNT; $i++) {
    New-PixelHeartFrame -Index $i -Name "Pulse$i"
}
New-PixelHeartFrame -Index 0 -Name "PulseS0" -Ink 0xFFB86B
New-PixelHeartFrame -Index 1 -Name "PulseS1" -Ink 0xFFB86B
New-PixelHeartFrame -Index 2 -Name "PulseS2" -Ink 0xFFB86B
New-PixelHeartFrame -Index 3 -Name "PulseS3" -Ink 0xFFB86B
New-PixelHeartFrame -Index 0 -Name "PulseG0" -Ink 0x7EF7B0
New-PixelHeartFrame -Index 1 -Name "PulseG1" -Ink 0x7EF7B0
New-PixelHeartFrame -Index 2 -Name "PulseG2" -Ink 0x7EF7B0
New-PixelHeartFrame -Index 3 -Name "PulseG3" -Ink 0x7EF7B0

Write-Output "generated $($hourStrings.Count) Chrome hour runs, $($minStrings.Count) Chrome minute runs, $($valueChars.Count) Chrome value glyphs, $($chars.Count) tiny glyphs, $($largeChars.Count) large glyphs and $($PULSE_FRAME_COUNT * 3) pixel heart frames in $out"

# Ink metrics of representative clock runs (for the harness / visual checks).
foreach ($n in @('H0','H12','H23','M00','M42','M59')) {
    $b = [System.Drawing.Bitmap]::FromFile((Join-Path $out "$n.png"))
    $minX = [int]::MaxValue; $maxX = -1; $minY = [int]::MaxValue; $maxY = -1
    for ($y = 0; $y -lt $b.Height; $y++) {
        for ($x = 0; $x -lt $b.Width; $x++) {
            if ($b.GetPixel($x, $y).A -gt 40) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    Write-Output ("{0}: ink x{1}..{2} y{3}..{4} ({5}x{6})" -f $n,$minX,$maxX,$minY,$maxY,($maxX-$minX+1),($maxY-$minY+1))
    $b.Dispose()
}
