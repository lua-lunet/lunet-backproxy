# Lunet Backproxy

[![Lunet v0.21.6](https://img.shields.io/badge/Lunet-v0.21.6-blue?logo=lua&logoColor=white)](https://github.com/lua-lunet/lunet/releases/tag/v0.21.6)

Secure reverse outbound proxy for DMZ topologies.

This project demonstrates a security model where internal services never accept inbound network connections. Internal workers connect out to the DMZ broker, and HTTP requests are tunneled over those outbound connections.

## Design stance

This project intentionally follows the Unix way and the QMail security model:

- one process, one focused job
- strict process separation across trust boundaries
- use specialized perimeter software for perimeter threats

`lunet-backproxy` is intentionally barebones and fast. Its job is request brokering over outbound worker tunnels using Lunet/libuv.

`lunet-backproxy` is **not** intended to replace OpenResty/NGINX/WAF functionality.

By design, perimeter concerns belong in dedicated fronting components:

- TLS termination and certificate lifecycle
- DDoS and flood handling
- slow-client / slowloris mitigation
- request throttling and rate limiting
- edge authentication and access policy
- CVE-driven hardening cadence for perimeter software

This is why the backproxy itself does not implement TLS and does not try to become a full security gateway.

## Why this exists

Classic DMZ designs often leave an inbound path from DMZ to internal app servers. If DMZ is compromised, that path can be used to pivot deeper into the network.

`lunet-backproxy` removes that inbound path:

- Internal service opens outbound TCP to DMZ broker
- DMZ broker reuses those established connections for request dispatch
- Internal service still reaches local DB/resources, but does not listen on a public/internal inbound port

The secure deployment pattern is:

1. OpenResty or NGINX at the edge for transport and abuse controls.
2. Backproxy in DMZ for fast tunnel brokering only.
3. Internal workers behind outbound-only firewall policy.

## Architecture

### Component diagram

```mermaid
flowchart LR
    Client["Public client"] --> NGINX["OpenResty or NGINX edge"]
    NGINX --> DMZ["DMZ backproxy"]

    subgraph FW["Firewall policy"]
      Rule["Block inbound to secure zone"]
      Rule2["Allow outbound from secure zone"]
    end

    subgraph Secure["Secure zone"]
      Worker["Internal worker"]
      DB[(Local data store)]
    end

    Worker -. "outbound tcp tunnel" .-> DMZ
    Worker --> DB
```

### Request sequence

```mermaid
sequenceDiagram
    autonumber
    participant C as Client
    participant D as "DMZ backproxy"
    participant W as "Internal worker"
    participant S as "Local service data"

    Note over W,D: Startup
    W->>D: TCP connect outbound
    W->>D: HELLO service_name
    D-->>W: READY

    Note over C,W: Request
    C->>D: HTTP request
    D->>W: REQ frame
    W->>S: App logic or DB query
    S-->>W: Data
    W->>D: RES frame
    D-->>C: HTTP response
```

### Outbound-only security posture

This design reduces reachable attack surface and lateral-movement paths. The
internal service initiates the TCP connection to the DMZ backproxy; the
firewall denies new connections from the DMZ into the protected network. The
backproxy cannot create an arbitrary onward connection: it can only dispatch
requests over the narrow framed protocol on a tunnel deliberately established
by the internal worker.

That is different from direct DMZ-to-internal network access, which this
architecture removes. Application requests carried over an intentionally
established worker tunnel remain part of the internal service's defined
protocol and must be validated and processed by that service. A compromised
DMZ host therefore cannot pivot by opening a new connection to the internal
service, although compromise of the deployed worker or protocol endpoint still
requires the normal application security response.

Deployments should use managed interfaces, logically separated DMZ and internal
networks, deny-by-default firewall rules, and explicit service/protocol
authorization. The operational controls remain essential: authenticated and
integrity-protected tunnel traffic, least-privilege service execution, strict
input validation, logging, monitoring, and alerting.

The boundary-protection rationale maps to [NIST SP 800-53 Rev. 5 SC-7 Boundary
Protection](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-53r5.pdf#page=325),
[NIST SP 800-171 Rev. 3 03.13.01 Boundary
Protection](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/800-171r3/NIST.SP.800-171r3.html),
and [NIST SP 800-207 Zero Trust
Architecture](https://csrc.nist.gov/pubs/sp/800/207/final).

## Runtime policy

This repo is pinned to Lunet release tag `v0.21.6`, consumed as a verified binary release.

- `xmake run setup-lunet` fetches the official release via `scripts/lunet_fetch_release_v0.21.6.lua`
- The fetcher verifies the archive SHA-256 against GitHub release metadata before extraction and fails closed on mismatch
- The runtime is staged idempotently under `.lunet/v0.21.6/` (`lunet-run`, `lunet.so`, `lunet/*.so`, `types/`, docs)
- `lunet-run` self-resolves `require("lunet")` / `lunet.*` modules; no `LUA_CPATH` setup is needed for the fetched runtime
- `.lunet/v0.21.6/types/` ships LuaCATS (`*.lua`) and Teal (`*.d.tl`) declarations for editor/typed-Lua support; point your editor workspace library there (app code stays plain Lua by design)
- No local sibling `../lunet` checkout is required
- To intentionally use an instrumented or custom build, set `LUNET_BIN=/path/to/lunet-run` (add `LUA_CPATH` if that layout needs it); the `stress-compare` flow is unchanged (`INSTRUMENTED_LUNET_BIN` etc.)

Canonical Lunet build, tracing, and ASan workflows live upstream:

- [lua-lunet/lunet docs/XMAKE_INTEGRATION.md](https://github.com/lua-lunet/lunet/blob/main/docs/XMAKE_INTEGRATION.md)

## Boundary of responsibility

Backproxy responsibilities:

- maintain worker tunnel pool
- dispatch framed requests to available workers
- return responses with minimal overhead

Out-of-scope responsibilities (must be handled by OpenResty/NGINX/other security tooling):

- TLS, mTLS, certificate management
- WAF rules and request filtering
- DDoS/flood controls and connection shaping
- rate limits and abuse throttling
- public authentication and edge authorization

## Demos

The backproxy is the core solution. Demos are for validation and integration examples.

- `echo` demo: minimal internal service for tunnel validation
- `conduit` demo: larger RealWorld-style example showing DB and request handler integration

`conduit` exists as a realistic test app, not as the product itself.
It is optional and can be disabled in test runs with `ENABLE_CONDUIT_DEMO=0`.

## Build your own internal service

You do not need the conduit demo architecture. A custom internal service only needs:

1. A handler function that accepts raw HTTP request bytes and returns raw HTTP response bytes.
2. A worker loop that connects outbound to DMZ using `app/internal/worker.lua`.

Minimal pattern:

```lua
local worker = require("app.internal.worker")
local http_rebuild = require("app.common.http_rebuild")

local function my_handler(raw_http_request)
    return http_rebuild.build_response(
        "200 OK",
        { ["Content-Type"] = "text/plain" },
        "hello from custom service\n"
    )
end

while true do
    worker.run_one_worker("dmz-host-or-ip", 9000, "myservice", my_handler)
end
```

Then run DMZ with matching service name:

```bash
SERVICE_NAME=myservice xmake run run-dmz
```

## Local quick start

Host prerequisites: the fetched runtime dynamically links libuv (Linux: the
`libuv1` package; macOS: Homebrew `luajit`, `libuv`, `zlib` at the standard
`/opt/homebrew` paths), plus a Lua 5.1+ interpreter (or xmake) to run the
fetcher.

### 1) Prepare runtime

```bash
xmake run setup-lunet
```

### 2) Run DMZ broker

```bash
SERVICE_NAME=echo xmake run run-dmz
```

### 3) Run internal service

Echo demo:

```bash
SERVICE_NAME=echo xmake run run-echo
```

Conduit demo:

```bash
SERVICE_NAME=conduit xmake run run-internal
```

### 4) Verify

```bash
curl -s http://127.0.0.1:8080/health
curl -s http://127.0.0.1:8080/hello
```

### Windows

The Windows release bundles the matching Lunet runtime, DLLs, DMZ broker, and
echo worker. See [`windows/README.md`](windows/README.md) for the PowerShell
scripts. From an extracted release directory:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\windows\test.ps1
```

`windows\package.ps1` creates the same release-shaped bundle locally. The
Windows stack uses loopback TCP for the HTTP and backflow listeners; NGINX is
optional and only needed when testing an external fronting configuration.

## Test

```bash
xmake test
```

This runs Lua-only unit tests plus conduit integration by default.
To run core backproxy tests without conduit demo integration:

```bash
ENABLE_CONDUIT_DEMO=0 xmake test
```

## Stress and throughput

Run real end-to-end stress on DMZ + internal Conduit path:

```bash
xmake run stress-e2e
```

Useful knobs:

```bash
REQUESTS=1500 ROUNDS=6 CONCURRENCY=24 MAX_TIME=5 xmake run stress-e2e
WORKERS=1 DB_POOL_SIZE=1 REQUESTS=5000 CONCURRENCY=128 xmake run stress-e2e
```

Compare non-instrumented vs instrumented runtime overhead:

```bash
xmake run stress-compare
```

`stress-compare` auto-detects an instrumented Lunet runtime in this order:

- `INSTRUMENTED_LUNET_BIN` (explicit, recommended)
- `LUNET_SRC_DIR/build/<os>/<arch>/debug/lunet-run`
- `.tmp/src/lunet-*/build/<os>/<arch>/debug/lunet-run`
- fallback (developer workstation convenience): `/Users/Shared/lua-lunet/lunet/build/<os>/<arch>/debug/lunet-run`

You can pass explicit instrumented runtime paths:

```bash
INSTRUMENTED_LUNET_BIN=/abs/path/to/lunet-run \
INSTRUMENTED_LUA_CPATH='/abs/path/to/?.so;/abs/path/to/?/?.so;;' \
xmake run stress-compare
```

The compare script prints:

- baseline requests/sec
- instrumented requests/sec
- overhead percentage

## Gentle load test

Example against conduit path with low worker count:

```bash
WORKERS=2 SERVICE_NAME=conduit xmake run run-internal
SERVICE_NAME=conduit xmake run run-dmz
./scripts/docker/load-gentle.sh /api/tags
```

Defaults for `scripts/docker/load-gentle.sh` are intentionally conservative:
- `REQUESTS=10`
- `CONCURRENCY=1`
- `MAX_TIME=5`

For stronger stress, raise values explicitly (for example `CONCURRENCY=4 REQUESTS=100`).
Keep this separate from normal smoke checks.

## Docker compose topology

`docker-compose.yml` simulates separate DMZ and internal zones on one host.

Start echo profile:

```bash
docker compose --profile echo up --build
```

Start conduit profile:

```bash
SERVICE_NAME=conduit docker compose --profile conduit up --build
```

Run load test from host:

```bash
./scripts/docker/load-gentle.sh /health
./scripts/docker/load-gentle.sh /api/tags
```

## Configuration

### DMZ backproxy

- `DMZ_HTTP_TRANSPORT` default `tcp` (`tcp` or `unix`)
- `HTTP_HOST` default `127.0.0.1`
- `HTTP_PORT` default `8080`
- `BACKFLOW_HOST` default `127.0.0.1`
- `BACKFLOW_PORT` default `9000`
- `SERVICE_NAME` default `conduit`
- `UNIX_SOCKET` default `/tmp/backproxy.sock`
- `BROKER_MAX_WORKERS_PER_SERVICE` default `1024`
- `HTTP_MAX_HEADER_LINES` default `256`
- `HTTP_MAX_HEADER_BYTES` default `65536`
- `HTTP_MAX_LINE_BYTES` default `8192`
- `HTTP_MAX_BODY_BYTES` default `1048576`
- `HTTP_PEER_VERIFY_MODE` default `off` (`off`, `log`, `enforce`)
- `HTTP_PEER_EXPECT_TRANSPORT` optional expected client transport (`unix` or `tcp`)
- `HTTP_PEER_ALLOWED_UIDS` optional CSV allowlist (example `33,101`)
- `HTTP_PEER_ALLOWED_GIDS` optional CSV allowlist
- `HTTP_PEER_EXE_PREFIXES` optional CSV prefix list for `/proc/<pid>/exe` (Linux)
- `HTTP_PEER_CMDLINE_PREFIXES` optional CSV prefix list for `/proc/<pid>/cmdline` (Linux)
- `HTTP_PEER_SELECTOR_POLICY_FILE` optional Lua file path returning `{ mode = "...", selectors = {...} }`

SPIRE-like selector format is supported in `HTTP_PEER_SELECTOR_POLICY_FILE`:

- selector shape: `unix:key:value`
- selectors are ANDed, similar to SPIRE registration entry matching
- supported keys: `uid`, `gid`, `transport`, `path`, `path_prefix`, `cmdline_prefix`, `sha256`
- `unix:sha256:<hex>` hashes the executable file resolved from `/proc/<pid>/exe` and compares digests

Example policy file:

```lua
return {
    mode = "enforce",
    selectors = {
        "unix:transport:unix",
        "unix:uid:33",
        "unix:gid:33",
        "unix:path_prefix:/usr/sbin/nginx",
        "unix:cmdline_prefix:nginx: worker process",
        "unix:sha256:<hex digest>",
    },
}
```

Digest helper:

```bash
sha256sum /usr/sbin/nginx | awk '{print $1}'
```

Example startup:

```bash
DMZ_HTTP_TRANSPORT=unix \
HTTP_PEER_VERIFY_MODE=enforce \
HTTP_PEER_SELECTOR_POLICY_FILE=/opt/lunet-backproxy/peer-policy.lua \
xmake run run-dmz
```

### Internal workers

- `DMZ_HOST` default `127.0.0.1`
- `BACKFLOW_PORT` default `9000`
- `SERVICE_NAME` default `conduit`
- `WORKERS` default `2 x CPU cores` (minimum `2`)

### Conduit demo only

- `DB_PATH` default `.tmp/conduit.sqlite3`
- `JWT_SECRET`
- `JWT_EXPIRY`
- `ENABLE_CONDUIT_DEMO` default `1` (set `0` to skip conduit integration in tests)

### Runtime selection

- `LUNET_BIN` optional explicit runtime binary path (instrumented or custom builds)
- `LUA_CPATH` optional explicit module path when using custom `LUNET_BIN`

## Notes

- Testing and runtime scripts use only Lua, xmake, and shell tooling in this repo
- The `conduit` demo uses SQLite bind parameters; `db.escape` was removed upstream in Lunet and is not used here
- Peer identity checks are a host-trust control for Unix sockets. They are not a perimeter replacement and can be bypassed by host root.
- Linux `/proc` checks require a runtime that can supply peer PID/UID/GID (`socket.getpeercred`). If unavailable, `enforce` mode rejects and `log` mode records the mismatch.
