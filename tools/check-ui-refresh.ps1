$ErrorActionPreference = 'Stop'
$check = Join-Path $PSScriptRoot 'check_ui_refresh.py'
& python $check
if ($LASTEXITCODE -ne 0) { throw "UI refresh checks failed ($LASTEXITCODE)" }
