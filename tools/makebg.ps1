Add-Type -AssemblyName System.Drawing

# Three fixed palettes: Mockup A, Sunset Amber and Aurora Green. The ramp is
# radial from 28%/18% of the square to the farthest corner, with the same inset
# vignette for all three. Each theme gets its own baked 390x390 dithered PNG.
$W = 390; $H = 390
$CX = 109.0; $CY = 70.0
$R = 426.0
$THEMES = @(
  @{
    file = 'bg_radial.png'
    stops = @(
      @{ p = 0.00; c = @(0x0d,0x3a,0x4e) },
      @{ p = 0.32; c = @(0x0a,0x2c,0x3e) },
      @{ p = 0.68; c = @(0x07,0x14,0x26) },
      @{ p = 1.00; c = @(0x02,0x07,0x0e) }
    )
  },
  @{
    file = 'bg_radial_sunset.png'
    stops = @(
      @{ p = 0.00; c = @(0x5a,0x24,0x38) },
      @{ p = 0.32; c = @(0x3d,0x19,0x2a) },
      @{ p = 0.68; c = @(0x1f,0x0e,0x1b) },
      @{ p = 1.00; c = @(0x0d,0x07,0x10) }
    )
  },
  @{
    file = 'bg_radial_aurora.png'
    stops = @(
      @{ p = 0.00; c = @(0x12,0x3f,0x35) },
      @{ p = 0.32; c = @(0x0c,0x2e,0x29) },
      @{ p = 0.68; c = @(0x07,0x1c,0x1a) },
      @{ p = 1.00; c = @(0x03,0x0b,0x0b) }
    )
  }
)
$VIG_PX = 34.0
$VIG_A = 0.55

# 8-phase ordered dither: every screen column must see all eight phases, so the
# phase is (x + y) mod 8 rather than a raw 8x8 Bayer column.
$steps = @(8,4,8)
$maxq  = @(248,252,248)

function Ideal([double]$dx, [double]$dy, $stops) {
  $d = [Math]::Sqrt(($dx * $dx) + ($dy * $dy)) / $R
  if ($d -gt 1.0) { $d = 1.0 }
  for ($i = 0; $i -lt $stops.Count - 1; $i++) {
    $a = $stops[$i]; $b = $stops[$i + 1]
    if ($d -le $b.p) {
      $f = ($d - $a.p) / ($b.p - $a.p)
      $o = @()
      for ($ch = 0; $ch -lt 3; $ch++) { $o += ($a.c[$ch] + ($b.c[$ch] - $a.c[$ch]) * $f) }
      return $o
    }
  }
  return $stops[-1].c
}

function Vignette([double]$x, [double]$y) {
  $edge = [Math]::Min([Math]::Min($x, ($W - 1) - $x), [Math]::Min($y, ($H - 1) - $y))
  if ($edge -ge $VIG_PX) { return 1.0 }
  $f = $edge / $VIG_PX
  return 1.0 - $VIG_A * (1.0 - $f) * (1.0 - $f)
}

foreach ($theme in $THEMES) {
  $stops = $theme.stops
  $bmp = New-Object System.Drawing.Bitmap $W, $H, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $v = Ideal ($x - $CX) ($y - $CY) $stops
      $vig = Vignette ([double]$x) ([double]$y)
      $t = ((($y + $x) % 8) + 0.5) / 8.0
      $c = @()
      for ($ch = 0; $ch -lt 3; $ch++) {
        $q = [Math]::Floor((($v[$ch] * $vig) / $steps[$ch]) + $t) * $steps[$ch]
        if ($q -lt 0) { $q = 0 }
        if ($q -gt $maxq[$ch]) { $q = $maxq[$ch] }
        $c += [int]$q
      }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($c[0], $c[1], $c[2]))
    }
  }

  $out = Join-Path $PSScriptRoot ('..\resources\drawables\' + $theme.file)
  $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()

  # Verify: average each 8x8 block and compare with the ideal radial colour at
  # that block's centre, including the vignette. This is the same check the face
  # relies on when it pre-blends ink against bgAt(x, y).
  $chk = [System.Drawing.Bitmap]::FromFile($out)
  $worst = 0.0; $worstAt = ''
  for ($by = 8; $by -lt ($H - 8); $by += 32) {
    for ($bx = 8; $bx -lt ($W - 8); $bx += 32) {
      $sum = @(0.0, 0.0, 0.0)
      $exp = @(0.0, 0.0, 0.0)
      for ($y = $by; $y -lt ($by + 8); $y++) {
        for ($x = $bx; $x -lt ($bx + 8); $x++) {
          $p = $chk.GetPixel($x, $y)
          $sum[0] += $p.R; $sum[1] += $p.G; $sum[2] += $p.B
          $v = Ideal ($x - $CX) ($y - $CY) $stops
          $vig = Vignette ([double]$x) ([double]$y)
          for ($ch = 0; $ch -lt 3; $ch++) { $exp[$ch] += $v[$ch] * $vig }
        }
      }
      for ($ch = 0; $ch -lt 3; $ch++) {
        $d = [Math]::Abs(($sum[$ch] / 64.0) - ($exp[$ch] / 64.0))
        if ($d -gt $worst) { $worst = $d; $worstAt = "$bx,$by ch$ch" }
      }
    }
  }
  $chk.Dispose()
  $bytes = (Get-Item $out).Length
  Write-Output ("wrote {0} ({1} bytes, {2}x{3})" -f $out, $bytes, $W, $H)
  Write-Output ("worst 8x8 block mean error vs ideal: {0:N2}/255 at {1} (want < 1.0)" -f $worst, $worstAt)
  if ($worst -ge 1.0) { throw 'radial dither error exceeds 1/255' }
}
