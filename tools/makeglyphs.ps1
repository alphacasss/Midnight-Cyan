# Regenerates every opaque, supersampled glyph/sprite asset and MoAssets.mc.
# Kept as a compatibility entry point; the real generator is gen_aa_assets.py.
$ErrorActionPreference = 'Stop'
& python (Join-Path $PSScriptRoot 'gen_aa_assets.py')
if ($LASTEXITCODE -ne 0) { throw "gen_aa_assets.py failed ($LASTEXITCODE)" }
