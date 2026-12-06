param([ValidateSet('echo','conduit')][string]$Service = 'echo')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$env:HTTP_PORT = if ($env:HTTP_PORT) { $env:HTTP_PORT } else { '8080' }
$env:BACKFLOW_PORT = if ($env:BACKFLOW_PORT) { $env:BACKFLOW_PORT } else { '9000' }
& (Join-Path $PSScriptRoot 'start-stack.ps1') -Service $Service | Out-Host
try {
  $base = "http://127.0.0.1:$($env:HTTP_PORT)"
  $ready = $false
  for ($i = 0; $i -lt 30 -and -not $ready; $i++) {
    try { $probe = (& curl.exe -sS --max-time 3 "$base/health" 2>$null) -join "`n"; if ($LASTEXITCODE -eq 0 -and $probe -match '^ok') { $ready = $true } } catch {}
    if (-not $ready) { Start-Sleep -Milliseconds 250 }
  }
  if (-not $ready) { throw 'backproxy did not become healthy' }
  if ($Service -eq 'echo') {
    $hello = $null
    for ($i = 0; $i -lt 30 -and -not $hello; $i++) {
      $candidate = (& curl.exe -sS --max-time 3 "$base/hello" 2>$null) -join "`n"
      if ($LASTEXITCODE -eq 0 -and $candidate -match 'echo service' -and $candidate -match 'path=/hello') { $hello = $candidate } else { Start-Sleep -Milliseconds 250 }
    }
    if (-not $hello) { throw 'echo tunnel request failed' }
  } else {
    $tags = $null
    for ($i = 0; $i -lt 30 -and -not $tags; $i++) {
      $candidate = (& curl.exe -sS --max-time 3 "$base/api/tags" 2>$null) -join "`n"
      if ($LASTEXITCODE -eq 0 -and $candidate -notmatch 'no backend workers') { $tags = $candidate } else { Start-Sleep -Milliseconds 250 }
    }
    if (-not $tags) { throw 'conduit tunnel request failed' }
  }
  Write-Output "PASS: Windows backproxy $Service stack health and worker tunnel"
} finally { & (Join-Path $PSScriptRoot 'stop-stack.ps1') | Out-Host }
