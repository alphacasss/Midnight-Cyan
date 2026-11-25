# Floyd-Steinberg error diffusion for glyph alpha masks.
#
# The FR165 panel exposes only a binary alpha channel: any partially covered
# pixel is blended as either fully on or fully off. An ordered 4x4 Bayer mask
# made that obvious as a repeating grid on every diagonal edge. Error diffusion
# spreads the quantisation error to neighbouring pixels instead, so the same
# binary coverage reads as a smoother, irregular edge at 390 px.
#
# The bitmap is updated in place. Callers put the source coverage in the alpha
# channel (0..255) and leave RGB white; this writes alpha values of only 0 or
# 255 and preserves the RGB channels. Bias is a small coverage nudge before
# thresholding: it tunes which binary edge pixels turn on, not grey output.

function Convert-ErrorDiffusedAlpha {
    param([System.Drawing.Bitmap]$Bitmap, [double]$Bias = 0.06)

    $w = $Bitmap.Width
    $h = $Bitmap.Height
    $error = New-Object 'double[,]' ($w + 2), ($h + 1)

    for ($y = 0; $y -lt $h; $y++) {
        for ($x = 0; $x -lt $w; $x++) {
            $value = $Bitmap.GetPixel($x, $y).A / 255.0 + $error[($x + 1), $y]
            $newAlpha = if (($value + $Bias) -ge 0.5) { 255 } else { 0 }
            $quantError = $value - ($newAlpha / 255.0)
            $right = $x + 2
            $below = $y + 1
            $error[$right, $y] += $quantError * 7.0 / 16.0
            $error[$x, $below] += $quantError * 3.0 / 16.0
            $error[($x + 1), $below] += $quantError * 5.0 / 16.0
            $error[$right, $below] += $quantError * 1.0 / 16.0
            $old = $Bitmap.GetPixel($x, $y)
            $Bitmap.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($newAlpha, $old.R, $old.G, $old.B))
        }
    }
}
