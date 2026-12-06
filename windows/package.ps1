param([string]$Output = 'lunet-backproxy-windows-amd64.zip')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Version = if ($env:LUNET_VERSION) { $env:LUNET_VERSION } else { 'v0.21.6' }
$ExpectedSha256 = 'fd6feaf292c610c7a426c1626af0cb5bb756a6ea79fab94146fd48075439073e'
$runtime = Join-Path $Root ".lunet\$Version"
if (-not (Test-Path -LiteralPath (Join-Path $runtime 'lunet-run.exe'))) {
  $archive = Join-Path $Root "lunet-windows-amd64-$Version.zip"
  Invoke-WebRequest -Uri "https://github.com/lua-lunet/lunet/releases/download/$Version/lunet-windows-amd64.zip" -OutFile $archive -TimeoutSec 60
  if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant() -ne $ExpectedSha256) { throw 'Lunet Windows archive SHA-256 mismatch' }
  New-Item -ItemType Directory -Force -Path $runtime | Out-Null
  Expand-Archive -LiteralPath $archive -DestinationPath $runtime -Force
}
$dist = Join-Path $Root '.tmp\dist-windows'
if (Test-Path -LiteralPath $dist) { Move-Item -LiteralPath $dist -Destination (Join-Path $Root ('.tmp\dist-windows-' + (Get-Date -Format 'yyyyMMdd_HHmmss'))) }
New-Item -ItemType Directory -Force -Path (Join-Path $dist ".lunet\$Version") | Out-Null
Copy-Item -Recurse -Force -Path (Join-Path $runtime '*') -Destination (Join-Path $dist ".lunet\$Version")
foreach ($name in @('app','scripts','test','windows','nginx','www')) { Copy-Item -Recurse -Force -LiteralPath (Join-Path $Root $name) -Destination (Join-Path $dist $name) }
foreach ($name in @('README.md','AGENTS.md','xmake.lua','docker-compose.yml','Dockerfile','.dockerignore')) { if (Test-Path (Join-Path $Root $name)) { Copy-Item -Force (Join-Path $Root $name) (Join-Path $dist $name) } }
$out = Join-Path $Root $Output
if (Test-Path -LiteralPath $out) { Move-Item -LiteralPath $out -Destination (Join-Path $Root ('.tmp\' + [IO.Path]::GetFileName($out) + '.' + (Get-Date -Format 'yyyyMMdd_HHmmss'))) }
Compress-Archive -Path (Join-Path $dist '*') -DestinationPath $out -Force
Write-Output $out
