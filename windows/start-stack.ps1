param([ValidateSet('echo','conduit')][string]$Service = 'echo')
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Version = if ($env:LUNET_VERSION) { $env:LUNET_VERSION } else { 'v0.21.6' }
$HttpPort = if ($env:HTTP_PORT) { $env:HTTP_PORT } else { '8080' }
$BackflowPort = if ($env:BACKFLOW_PORT) { $env:BACKFLOW_PORT } else { '9000' }
$Bin = Join-Path $Root ".lunet\$Version\lunet-run.exe"
if (-not (Test-Path -LiteralPath $Bin)) { throw "Lunet runtime not found at $Bin. Run windows\package.ps1 or use a release ZIP." }
$env:PATH = (Join-Path $Root ".lunet\$Version") + ';' + $env:PATH
$logDir = Join-Path $Root '.tmp\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$runDir = Join-Path $logDir $stamp
New-Item -ItemType Directory -Force -Path $runDir | Out-Null
$env:HTTP_HOST = '127.0.0.1'; $env:HTTP_PORT = $HttpPort
$env:BACKFLOW_HOST = '127.0.0.1'; $env:BACKFLOW_PORT = $BackflowPort
$env:DMZ_HTTP_TRANSPORT = 'tcp'; $env:SERVICE_NAME = $Service
$dmz = Start-Process -FilePath $Bin -ArgumentList 'app\dmz\main.lua' -WorkingDirectory $Root -PassThru -RedirectStandardOutput (Join-Path $runDir 'dmz.out.log') -RedirectStandardError (Join-Path $runDir 'dmz.err.log') -WindowStyle Hidden
Start-Sleep -Milliseconds 300
if ($Service -eq 'echo') { $workerScript = 'app\echo\main.lua' } else { $workerScript = 'app\internal\main.lua'; $env:DB_PATH = Join-Path $Root '.tmp\conduit.sqlite3' }
$worker = Start-Process -FilePath $Bin -ArgumentList $workerScript -WorkingDirectory $Root -PassThru -RedirectStandardOutput (Join-Path $runDir 'worker.out.log') -RedirectStandardError (Join-Path $runDir 'worker.err.log') -WindowStyle Hidden
$record = [ordered]@{ dmz = $dmz.Id; worker = $worker.Id; service = $Service; httpPort = $HttpPort; backflowPort = $BackflowPort }
Set-Content -LiteralPath (Join-Path $Root '.tmp\backproxy-pids.json') -Value ($record | ConvertTo-Json)
Write-Output "backproxy $Service stack started (DMZ PID $($dmz.Id), worker PID $($worker.Id))"
