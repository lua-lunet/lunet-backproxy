# Windows

The Windows release contains the Lunet `v0.21.6` runtime, the DMZ backproxy,
the echo worker, the Conduit worker, and the scripts needed to run the local
stack. Native Windows amd64 is supported.

## Prerequisites

PowerShell 7 or Windows PowerShell 5.1 and `curl.exe` from Windows 10 or
later. SQLite is bundled in the Lunet runtime for the Conduit demo. NGINX is
only needed when testing the optional fronting configuration; the included
stack tests exercise the backproxy directly on loopback.

## Scripts

- `package.ps1` downloads and verifies the pinned Lunet runtime and creates a
  release-shaped Windows ZIP.
- `start-stack.ps1` starts the DMZ and echo worker on `127.0.0.1`.
- `stop-stack.ps1` stops only the processes recorded by this checkout.
- `test.ps1` starts the stack and verifies `/health` and `/hello` through the
  real worker tunnel.

Run from the extracted repository directory:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
& .\windows\test.ps1
& .\windows\start-stack.ps1
```

The default ports are HTTP `8080` and backflow `9000`. Set `HTTP_PORT` or
`BACKFLOW_PORT` before starting if those ports are occupied. All native local
listeners default to `127.0.0.1`.
