# POORIA Framework implementation

The primary framework stack in this repository targets the language toolchain pinned in `tools/build.sh` and uses POORIA's built-in `Web`, `API`, and `DB` modules. The application-level policy added here remains POORIA source; Python appears only in black-box test drivers and C provides native host primitives.

## Current modules

- `framework/Config.por` — typed configuration from `PF_HOST`, `PF_PORT`, `PF_DATABASE`, `PF_MAX_BODY`, and `PF_CORS_ORIGIN`; validates bounds and restricts CORS origins to `*` or a simple HTTP(S) origin.
- `framework/Framework.por` — application bootstrap, configured body limits, generic API error mapping, opt-in CORS, and response security headers.
- `framework/Store.por` — JSON resource storage over the language's persistent `DB` key-value store; uses WAL-backed transactions for writes.
- `framework/Resources.por` — CRUD resource route registration, JSON body/type validation, positive IDs, and consistent API envelopes.
- `framework/Auth.por` — optional password hashing/verification wrapper over OpenSSL scrypt from the small native bridge. This is a KDF utility only, not login, authorization, or session management.

The current executable is built from the upstream language compiler/VM with the small PF native registry hook; the upstream `Web` transport, `API` envelope/validation helpers and `DB` page/WAL/index implementation remain their real implementations. PF does not fork or rewrite those components.

## Run

```sh
./tools/build.sh
PF_PORT=8080 PF_DATABASE=./items.db ./bin/pooria serve examples/framework-api/server.por
```

The server defaults to `127.0.0.1` and port `0` (OS-selected ephemeral port). It prints its bound URL. Set `PF_HOST=0.0.0.0` only when deliberately exposing the service behind an appropriate network boundary. `PF_CORS_ORIGIN` is disabled by default; it can be set to `*` or one validated origin. `PF_MAX_BODY` defaults to 1 MiB and accepts 1 KiB through 16 MiB.

Routes:

| Method | Path | Behavior |
|---|---|---|
| GET | `/health` | `{ok:true,data:{status:"up"}}` |
| GET | `/api/items` | List JSON records |
| POST | `/api/items` | Create `{name, description?}`; 201 response |
| GET | `/api/items/:id` | Read record |
| PUT | `/api/items/:id` | Replace name/description |
| DELETE | `/api/items/:id` | Delete; empty 204 response |

API responses use the standard `API` envelope. Invalid JSON and request validation become 400, absent records 404, unsupported methods 405, and bounded body parsing 413. `DB` persists records to disk and holds an exclusive lock while the process is running.

## Database boundary

The current framework uses official `DB`: a persistent key/value storage engine with pages, a hash index, WAL, a single transaction buffer and cross-process locking. It is **not SQL**, a relational database, or an ORM. Resource records are serialized JSON documents stored under framework-owned namespaced keys. The separate `src/Database.por` + native SQLite addition is a compatibility/optional SQL adapter from the older PF API; it is not used by the current framework's `Store`.

## Verification

`tests/framework_api_integration.py` starts the real POORIA server and performs HTTP health, CRUD, invalid JSON/field/ID, 404/405/204, configured size-limit, security/CORS header, restart-persistence, and invalid-configuration checks. The test runner also runs the full legacy PF suite against its original pinned compiler and the latest pinned language suite against the current stack. Run everything with `./tests/run.sh`.

## Known limits

The official server is HTTP/1.1, synchronous, sequential, and connection-close only; TLS must terminate at a trusted proxy. The official DB is single-process/single-writer and not a relational engine. This repository adds no session system, cookies, CSRF, user/account model, login endpoint, authorization policy, rate limiting, MFA, or secret/key rotation. Response hardening headers and scrypt password helpers do not make an application production-ready. See `SECURITY_STATUS.md` and upstream `docs/FRAMEWORK.md`, `docs/API.md`, and `docs/DATABASE.md` in the pinned language checkout for exact subsystem boundaries.
