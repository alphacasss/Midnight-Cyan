# Regenerates the watch face's glyph bitmaps at Mockup A's 292 -> 390 scale.
#
# The Connect IQ font converter still emits a 1-bit mask on the FR165 panel, so
# every piece of type that has to match the mockup's small sizes is drawn as a
# supersampled, ordered-dithered alpha PNG. Four sets are produced:
#   digit0..digit9.png  52x58 clock numerals, Chrome system-ui 800 at 55px
#   val0..valDash.png   20x24 card values, Chrome system-ui 700 at 16px
#   Gl*.png             8x12 tiny glyphs (9 px ink) for date/battery/units
#   Pulse0..Pulse3.png  24x24 crisp HR heart frames (alpha 0 or 255 only)
#
# The clock and values are rendered by headless Chrome, the same rasteriser as
# Mockup A, because GDI+ Segoe UI 700 produced visibly narrower digits.
#
# Run from the project root: powershell -ExecutionPolicy Bypass -File tools\makeglyphs.ps1

Add-Type -AssemblyName System.Drawing

$out = Join-Path $PSScriptRoot '..\resources\drawables'
$out = [System.IO.Path]::GetFullPath($out)
$chromeCandidates = @(
    'C:\Program Files\Google\Chrome\Application\chrome.exe',
    'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
)
$chrome = $chromeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $chrome) { throw 'chrome.exe not found; Mockup A glyphs require Chrome rendering' }

$scale = 1.3369863
$clockFontCss = '800 55px system-ui'
$valueFontCss = '700 16px system-ui'
$LARGE_GLYPH_PREFIX = "Lg"
$PULSE_FRAME_COUNT = 4
$STRIP_WIDTH = 1500      # 20 value glyphs at 50 CSS px + margin, scaled to panel

# The FR165 bitmap path keeps only 1-bit alpha. Convert each antialiased edge to
# a 4x4 ordered dither of fully transparent / fully opaque pixels so the panel
# shows the intermediate coverage as a fine texture instead of a hard staircase.
$DITHER4 = @(
  0, 8, 2, 10,
  12, 4, 14, 6,
  3, 11, 1, 9,
  15, 7, 13, 5
)

function Get-BayerThreshold {
  param([int]$X, [int]$Y)
  $i = (($Y % 4) * 4) + ($X % 4)
  return (($DITHER4[$i] + 0.5) * 16.0)
}

function Convert-DitheredAlpha {
  param([System.Drawing.Bitmap]$Bitmap)
  for ($y = 0; $y -lt $Bitmap.Height; $y++) {
    for ($x = 0; $x -lt $Bitmap.Width; $x++) {
      $p = $Bitmap.GetPixel($x, $y)
      if ($p.A -le 0) { continue }
      $alpha = if ($p.A -gt (Get-BayerThreshold -X $x -Y $y)) { 255 } else { 0 }
      $Bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$alpha, 255, 255, 255))
    }
  }
}

function Render-ChromeStrip {
    param(
        [string[]]$Chars,
        [int]$StepCss,
        [string]$FontCss,
        [int]$TopCss,
        [string]$Png,
        [string]$TempDir
    )
    $htmlPath = Join-Path $TempDir ('glyphs_' + [guid]::NewGuid().ToString('N') + '.html')
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append("<!DOCTYPE html><html><head><meta charset='utf-8'><style>*{margin:0;padding:0;box-sizing:border-box}body{width:${STRIP_WIDTH}px;height:120px;overflow:hidden;background:#000}.wrap{width:${STRIP_WIDTH}px;height:120px;transform:scale($scale);transform-origin:top left}.g{position:absolute;top:${TopCss}px;font:$FontCss;letter-spacing:-3px;color:#fff;line-height:1}</style></head><body><div class='wrap'>")
    for ($i = 0; $i -lt $Chars.Count; $i++) {
        [void]$sb.AppendFormat("<div class='g' style='left:{0}px'>{1}</div>", (10 + $i * $StepCss), $Chars[$i])
    }
    [void]$sb.Append('</div></body></html>')
    [System.IO.File]::WriteAllText($htmlPath, $sb.ToString())

    $url = 'file:///' + ($htmlPath -replace '\\','/')
    & $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=$STRIP_WIDTH,120 --screenshot="$Png" $url 2>$null | Out-Null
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
                    $alpha = if ($lum -gt (Get-BayerThreshold -X $dx -Y $dy)) { 255 } else { 0 }
                    $sprite.SetPixel($dx, $dy, [System.Drawing.Color]::FromArgb($alpha,255,255,255))
                }
            }
        }
    }
    $sprite.Save((Join-Path $out "$Name.png"), [System.Drawing.Imaging.ImageFormat]::Png)
    $sprite.Dispose()
}

$temp = [System.IO.Path]::GetTempPath()
$clockChars = @('0','1','2','3','4','5','6','7','8','9')
$clockBmp = Render-ChromeStrip -Chars $clockChars -StepCss 80 -FontCss $clockFontCss -TopCss 10 -Png (Join-Path $temp 'fr165_clock_strip.png') -TempDir $temp
for ($d = 0; $d -le 9; $d++) {
    $penX = [int][Math]::Round((10 + $d*80) * $scale)
    $nextPenX = if ($d -lt 9) { [int][Math]::Round((10 + ($d+1)*80) * $scale) } else { $clockBmp.Width }
    Save-ChromeGlyph -Bitmap $clockBmp -Name "digit$d" -W 52 -H 58 -PenX $penX -NextPenX $nextPenX
}
$clockBmp.Dispose()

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

# Tiny glyphs: 8x12 cells, 9 px ink height. Used by the date, battery, and units.
# These are small enough that GDI+ antialiasing matches Mockup A's 10px type.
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
    Convert-DitheredAlpha -Bitmap $small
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
    New-Glyph -Char $g.c -Name $g.n -W 8 -H 12 -FontPx 12.0 -Bold $false -Supersample 8
}

# Enlarged battery/date glyphs: same character order as the tiny atlas, but a
# 12x14 Chrome-rendered cell with an 11 px ink height and a 12 px advance.
$largeFontCss = '700 12px system-ui'
$largeChars = @($chars | ForEach-Object { $_.c })
$largeNames = @($chars | ForEach-Object { $LARGE_GLYPH_PREFIX + $_.n.Substring(2) })
$largeBmp = Render-ChromeStrip -Chars $largeChars -StepCss 12 -FontCss $largeFontCss -TopCss 8 -Png (Join-Path $temp 'fr165_large_strip.png') -TempDir $temp
$largeBaseY = Get-ChromeInkTop -Bitmap $largeBmp -PenX ([int][Math]::Round(10*$scale)) -NextPenX ([int][Math]::Round(22*$scale))
for ($i = 0; $i -lt $largeChars.Count; $i++) {
    $penX = [int][Math]::Round((10 + $i*12) * $scale)
    $nextPenX = if ($i + 1 -lt $largeChars.Count) { [int][Math]::Round((10 + ($i+1)*12) * $scale) } else { $largeBmp.Width }
    Save-ChromeGlyph -Bitmap $largeBmp -Name $largeNames[$i] -W 12 -H 14 -PenX $penX -NextPenX $nextPenX -BaseY $largeBaseY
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

Write-Output "generated 10 Chrome clock digits, $($valueChars.Count) Chrome value glyphs, $($chars.Count) tiny glyphs, $($largeChars.Count) large glyphs and $($PULSE_FRAME_COUNT * 3) pixel heart frames in $out"

# Ink metrics of the generated clock digits (for the harness / visual checks).
foreach ($n in @('digit0','digit1','digit8')) {
    $b = [System.Drawing.Bitmap]::FromFile((Join-Path $out "$n.png"))
    $minX = 999; $maxX = -1; $minY = 999; $maxY = -1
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
