# POORIA Framework implementation

The current stack is deliberately a thin application/storage layer over the pinned language toolchain: upstream `Web` owns HTTP transport and routing primitives, upstream `API` owns JSON envelope/request helpers, and this repository supplies framework configuration, error-policy adaptation, schema-specific collection routes, and a narrow adapter to the separate PooriaDB engine. The language's built-in `DB` is a distinct key/value system and is not the `Store` backend. The standalone `pooria-api` service/client and the `pooria-web` full-stack framework are not vendored or replaced here. Application and persistence policy stays in POORIA source; Python is limited to black-box test drivers, while C bridges host/native DB values and lifetimes.

## Current modules

- `framework/Config.pooria` — typed configuration from `PF_HOST`, `PF_PORT`, `PF_DATABASE`, `PF_MAX_BODY`, and `PF_CORS_ORIGIN`; validates bounds and restricts CORS origins to `*` or a simple HTTP(S) origin.
- `framework/Framework.pooria` — application wiring and configured body limits; it composes upstream `Web` and `API` rather than owning an HTTP server implementation.
- `framework/Middleware.pooria` — PF-specific baseline response headers and narrow error-policy mapping. Request logging is the upstream Web server's configured logger; this module does not implement a second logger.
- `framework/PooriaDB.pooria` / `PooriaDBNative.pooria` — typed POORIA SQL API and declarations for the pinned native bridge (connections, parameterized query/execute, transactions, verification).
- `framework/Store.pooria` — namespaced JSON document collections with stable numeric IDs, ordered listing, CRUD, and transactional sequence/record writes in PooriaDB tables.
- `framework/Resources.pooria` — schema-driven CRUD route registration, scalar-type/required-field/unknown-field checks, bounded record encoding, positive IDs, and consistent API envelopes.
- `framework/Auth.pooria` — optional password hashing/verification wrapper over OpenSSL scrypt from the small native bridge. This is a KDF utility only, not login, authorization, or session management.

The executable is built from the pinned upstream language compiler/VM plus PF's native registry hook and the separately pinned PooriaDB static library. The upstream `Web` and `API` modules remain their real implementations. PF's error adapter uses the compatible `{ok,data}` / `{ok,error:{code,message}}` response form but does not host or call the generic `pooria-api` service; that service's own API client remains in its repository. The language `DB` remains available as separate key/value storage and is not the framework Store backend.

## Dependency and build policy

Exact compiler/database revisions live in `tools/versions.env`; both the current and legacy build scripts source that file. Current pins are intentionally held to the revisions already exercised by this adapter. Do not point the build at moving `main` branches: changing a pin requires reviewing native registry/VM hooks, module interfaces, and rerunning the full current and compatibility suites. The narrowly scoped `tools/patch_language.py` adds extensionless `.pooria` import fallback after the upstream `.por` lookup (and preserves `.por` priority), registers PF native functions, links the adapters, and makes the pinned upstream package-test temporary-path helper bounds-safe. Its hook touches private pinned compiler/build/test sources; pin upgrades must review all hook contexts. `pooria-api` and `pooria-web` are documented integration boundaries, not source dependencies or vendored modules in this build.

## Run

```sh
./tools/build.sh
PF_PORT=8080 PF_DATABASE=./items.db ./bin/pooria serve examples/framework-api/server.pooria
```

The server defaults to `127.0.0.1` and port `0` (OS-selected ephemeral port). It prints its bound URL. Set `PF_HOST=0.0.0.0` only when deliberately exposing the service behind an appropriate network boundary. `PF_CORS_ORIGIN` is disabled by default; it can be set to `*` or one validated origin. `PF_MAX_BODY` defaults to 1 MiB and accepts 1 KiB through 16 MiB.

### Upstream API and web ownership

Use the API service/client distributed by [`pooria-api`](https://github.com/xpoorib/pooria-api) when the application needs that language service. Use [`pooria-web`](https://github.com/xpoorib/pooria-web) for full-stack pages, forms, browser programs, sessions, and its associated web-app lifecycle. This repository does not copy those clients, form/auth/session stacks, or HTTP server/router implementations. Its resource module is intentionally limited to CRUD routes over PF's `Store` collections. These independent products do not currently share a declared package/ABI contract, so this build consumes only the pinned language's `Web`/`API` modules; direct cross-runtime imports are not claimed.

Routes:

| Method | Path | Behavior |
|---|---|---|
| GET | `/health` | `{ok:true,data:{status:"up"}}` |
| GET | `/api/items` | List JSON records |
| POST | `/api/items` | Create schema-validated `{name, description?}`; 201 response |
| GET | `/api/items/:id` | Read record |
| PUT | `/api/items/:id` | Replace fields permitted by the resource schema |
| DELETE | `/api/items/:id` | Delete; empty 204 response |
| GET/POST/PUT/DELETE | `/api/notes[/:id]` | A second resource showing text, integer, number, and boolean field descriptors |

Resource schemas are POORIA maps built with `Resources.field("text"|"integer"|"number"|"boolean", required, max_length)`. Registration is generic across collections:

```pooria
let documents be Store.collection(store, "documents").
let schema as Map[Text, Any] be {
  "title": Resources.field("text", true, 160),
  "views": Resources.field("integer", true, 0),
  "score": Resources.field("number", false, 0)
}.
Resources.register(application, documents, "/api/documents", schema).
```

Unknown body keys and client-supplied IDs are rejected. Each serialized document is currently capped at 3400 UTF-8 bytes by the framework Store; oversized requests receive a validation response rather than being silently truncated. API responses use the standard `{ok,data}` / `{ok,error:{code,message}}` envelope. Malformed JSON and bad requests become 400 `bad_request`; resource validation becomes 422 `validation`; absent resources become 404 `not_found`; unhandled exceptions become a generic 500 `internal` without leaking details. The upstream Web parser's unhandled 404/405/413 responses remain plain transport responses (the ecosystem API service likewise documents 405 as an exception, but its own server provides an explicit enveloped 404 fallback). PooriaDB holds an exclusive advisory file lock while an embedded handle is open.

## Configuration, errors, and lifecycle

`Config.load()` is the single environment boundary for the HTTP application. It validates port/body-size bounds, a non-empty bind host without whitespace/control characters, a bounded database path, and a CORS origin authority (DNS-style host or bracketed hexadecimal IPv6 plus an optional digits-only port). It rejects credentials, paths, queries, fragments, malformed host labels, out-of-range ports, zone IDs, and embedded-IPv4 IPv6 forms. Bind-host name/address resolution remains the responsibility of the upstream listen call. `framework/Middleware.pooria` distinguishes explicit API/body errors (400), schema validation (422), known domain error kinds, and unclassified runtime/DB/IO/crypto failures (generic 500 with no detail leak); arbitrary `fault` is not treated as a client error.

`Framework.create(config)` builds the Web app and registers the health route and middleware; the caller then registers resources and invokes `Framework.run(app)`. `Store.open` returns an explicit handle and tests/short-lived callers must use `Store.close`. The current `Web.serve` lifecycle is blocking and exposes no PF shutdown hook; PooriaDB's native bridge also registers process-exit handle cleanup, but that is a fallback and not graceful shutdown. Request access logging comes from upstream Web configuration (`log=true`); PF does not implement a second logger or request-ID subsystem.

## Database boundary

The current framework Store uses the distinct `pooria-db` engine through `framework/PooriaDB.pooria` and `runtime/pf_pooriadb.c`. The POORIA wrapper supports positional `?` parameters, typed query rows, single-statement execution, explicit transactions, and engine verification. The Store creates `pf_records` and `pf_sequences` tables; JSON records are namespaced by collection and keyed by monotonically increasing integer IDs. Data values are bound, never interpolated into SQL. Update/delete existence checks and writes are enclosed in the same transaction to avoid a check-then-mutate race.

This is a thin document-store layer over an **experimental SQL engine**, not a full ORM or production-ready database. The current binding is embedded and synchronous; the upstream engine documents that handles are not thread-safe and assumes one writer process per file. PooriaDB's durability, concurrency, corruption recovery, and security guarantees are not established. The language project's built-in `DB` remains a separate page-backed key/value module and is not used by `Store`. The SQLite adapter under `src/Database.pooria` remains for the older PF API only.

## Verification

`tests/framework_config.pooria` covers valid/invalid host and CORS input; `tests/framework_middleware.pooria` checks 400/422 mapping and verifies unknown runtime faults become redacted 500s. `tests/framework_pooriadb.pooria` exercises the native binding under GC stress, including typed values, parameter binding, transaction rollback, SQL misuse rejection, verification, and reopen persistence. `tests/framework_store.pooria` checks collection isolation, name validation, server-assigned/non-reused IDs, transactional writes, CRUD, and persistence across close/reopen. `tests/framework_api_integration.py` starts the real POORIA server and exercises health, schema-defined collections, validation, ordering, size bounds, errors, CORS/security headers, and persistence across process restart. The test runner also runs the retained legacy PF suite against its separate compiler pin and the pinned current language suite. Run everything with `./tests/run.sh`.

## Known limits

The official server is HTTP/1.1, synchronous, sequential, and connection-close only; TLS must terminate at a trusted proxy. The official DB is single-process/single-writer and not a relational engine. This repository adds no session system, cookies, CSRF, user/account model, login endpoint, authorization policy, rate limiting, MFA, or secret/key rotation. Response hardening headers and scrypt password helpers do not make an application production-ready. See `SECURITY_STATUS.md` and upstream `docs/FRAMEWORK.md`, `docs/API.md`, and `docs/DATABASE.md` in the pinned language checkout for exact subsystem boundaries.
