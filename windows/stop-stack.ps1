$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$pidFile = Join-Path $Root '.tmp\backproxy-pids.json'
if (Test-Path -LiteralPath $pidFile) {
  $record = Get-Content -Raw $pidFile | ConvertFrom-Json
  foreach ($id in @([int]$record.dmz, [int]$record.worker)) { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue }
  Move-Item -LiteralPath $pidFile -Destination (Join-Path $Root ('.tmp\backproxy-pids.' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.stopped')) -Force
  Write-Output 'Stopped recorded backproxy processes.'
} else { Write-Output 'No recorded backproxy processes.' }
