# POORIA Framework implementation

The primary framework stack in this repository targets the language toolchain pinned in `tools/build.sh`, using POORIA's built-in `Web` and `API` modules plus PF's POORIA `PooriaDB` module. The latter binds the separately maintained PooriaDB C engine at the native boundary; it is distinct from the language's built-in key/value `DB`. Application and persistence policy stays in POORIA source; Python appears in black-box test drivers, while C bridges host I/O and database values/lifetimes.

## Current modules

- `framework/Config.pooria` — typed configuration from `PF_HOST`, `PF_PORT`, `PF_DATABASE`, `PF_MAX_BODY`, and `PF_CORS_ORIGIN`; validates bounds and restricts CORS origins to `*` or a simple HTTP(S) origin.
- `framework/Framework.pooria` — application bootstrap, configured body limits, error-envelope mapping for the ecosystem API contract, opt-in CORS, and response security headers.
- `framework/EcosystemAPI.pooria` — optional outbound POORIA HTTP client for the real ecosystem API service: health/version/modules, program CRUD, compile checks, run jobs, and run history.
- `framework/PooriaDB.pooria` / `PooriaDBNative.pooria` — typed POORIA SQL API and declarations for the pinned native bridge (connections, parameterized query/execute, transactions, verification).
- `framework/Store.pooria` — namespaced JSON document collections with stable numeric IDs, ordered listing, CRUD, and transactional sequence/record writes in PooriaDB tables.
- `framework/Resources.pooria` — schema-driven CRUD route registration, scalar-type/required-field/unknown-field checks, bounded record encoding, positive IDs, and consistent API envelopes.
- `framework/Auth.pooria` — optional password hashing/verification wrapper over OpenSSL scrypt from the small native bridge. This is a KDF utility only, not login, authorization, or session management.

The executable is built from the pinned upstream language compiler/VM plus PF's native registry hook and PooriaDB's static library. The upstream `Web`, `API`, and `HTTP` modules remain their real implementations. PF maps server-side errors to the ecosystem `{ok,data}` / `{ok,error:{code,message}}` contract and provides an opt-in `EcosystemAPI` client that performs real HTTP requests to `pooria-ecosystem/api/server.pooria`; the live integration test starts that upstream server and exercises CRUD and error responses. The client is separate from the framework's own server and Store: it does not import or replace ecosystem `App`, server, or database modules. The language `DB` remains available as a separate key/value facility but is not the framework Store backend.

## Run

```sh
./tools/build.sh
PF_PORT=8080 PF_DATABASE=./items.db ./bin/pooria serve examples/framework-api/server.pooria
```

The server defaults to `127.0.0.1` and port `0` (OS-selected ephemeral port). It prints its bound URL. Set `PF_HOST=0.0.0.0` only when deliberately exposing the service behind an appropriate network boundary. `PF_CORS_ORIGIN` is disabled by default; it can be set to `*` or one validated origin. `PF_MAX_BODY` defaults to 1 MiB and accepts 1 KiB through 16 MiB.

### Calling the ecosystem API service

The optional `EcosystemAPI` module is an outbound client, not a dependency of `Framework.create`. Set a service base URL in your POORIA app and pass it to `connect`:

```pooria
use Files.
use "../framework/EcosystemAPI".

let api be EcosystemAPI.connect(Files.env_or("PF_ECOSYSTEM_API_BASE", "http://127.0.0.1:8787")).
let health be EcosystemAPI.health(api).
let saved be EcosystemAPI.save_program(api, "hello", "print(42).").
```

Client calls use the language `HTTP.http_request` transport (system `curl` is required for `http(s)`), return `{ok,status,data,error}`, preserve non-2xx API error envelopes, and allow transport failures to raise HTTP errors. The module exposes `health`, `version`, `modules`, program list/create/read/update/delete, `check_source`, `run_program`/`run_program_opts`, and `run_history`. The API service is development-grade and has no authentication; follow the upstream service's security limits before connecting to an exposed instance.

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

## Database boundary

The current framework Store uses the distinct `pooria-db` engine through `framework/PooriaDB.pooria` and `runtime/pf_pooriadb.c`. The POORIA wrapper supports positional `?` parameters, typed query rows, single-statement execution, explicit transactions, and engine verification. The Store creates `pf_records` and `pf_sequences` tables; JSON records are namespaced by collection and keyed by monotonically increasing integer IDs. Data values are bound, never interpolated into SQL.

This is a thin document-store layer over an **experimental SQL engine**, not a full ORM or production-ready database. The current binding is embedded and synchronous; the upstream engine documents that handles are not thread-safe and assumes one writer process per file. PooriaDB's durability, concurrency, corruption recovery, and security guarantees are not established. The language project's built-in `DB` remains a separate page-backed key/value module and is not used by `Store`. The SQLite adapter under `src/Database.pooria` remains for the older PF API only.

## Verification

`tests/framework_pooriadb.pooria` exercises the native binding under GC stress, including typed values, parameter binding, transaction rollback, SQL misuse rejection, verification, and reopen persistence. `tests/framework_store.pooria` checks collection isolation, name validation, server-assigned/non-reused IDs, transactional writes, CRUD, and persistence across close/reopen. `tests/framework_api_integration.py` starts the real POORIA server and exercises health, schema-defined collections, validation, ordering, size bounds, errors, CORS/security headers, and persistence across process restart. The test runner also runs the full legacy PF suite against its original pinned compiler and the latest pinned language suite against the current stack. Run everything with `./tests/run.sh`.

## Known limits

The official server is HTTP/1.1, synchronous, sequential, and connection-close only; TLS must terminate at a trusted proxy. The official DB is single-process/single-writer and not a relational engine. This repository adds no session system, cookies, CSRF, user/account model, login endpoint, authorization policy, rate limiting, MFA, or secret/key rotation. Response hardening headers and scrypt password helpers do not make an application production-ready. See `SECURITY_STATUS.md` and upstream `docs/FRAMEWORK.md`, `docs/API.md`, and `docs/DATABASE.md` in the pinned language checkout for exact subsystem boundaries.
