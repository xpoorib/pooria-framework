# POORIA Framework

POORIA Framework (PF) is a POORIA-first application framework in this repository. It now builds on the language project's own `Web`, `API`, and persistent `DB` standard-library stack, pinned to `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`. Framework-level config, collection/document storage, schema-defined resource routes, validation, and application wiring are POORIA modules under `framework/`.

> **Status:** runnable experimental foundation, not production-ready. The integrated stack provides a synchronous HTTP/1.1 server, routing/middleware, JSON API envelopes and validation, persistent key/value storage with WAL and transactions, plus PF config/bootstrap/resource modules and a tested CRUD application. It is not an SQL database/ORM and does not provide secure sessions, CSRF, authorization, login/account management, TLS, or concurrency.

## Requirements and build

Linux/POSIX, Git, a C11 compiler, Make, Python 3, SQLite 3 and OpenSSL `libcrypto` (for the optional password-KDF compatibility bridge). The framework's primary `Web`/`API`/`DB` stack is supplied by the pinned POORIA source; the native libraries are not vendored.

```sh
./tools/build.sh
./bin/pooria doctor
./tests/run.sh
```

`tools/build.sh` builds the current pinned POORIA toolchain plus PF's small native bridge as `bin/por-pf`. The test runner also builds/tests the prior PF API against its original compiler pin to keep compatibility coverage, then runs the current upstream suite and the current framework integration. For just the compatibility suite use `./tests/legacy-run.sh`.

## Run the framework API

```sh
PF_PORT=8080 PF_DATABASE=./items.db ./bin/pooria serve examples/framework-api/server.por
```

Defaults: `PF_HOST=127.0.0.1`, `PF_PORT=0` (OS-selected ephemeral port), `PF_DATABASE` in the system temp directory, `PF_MAX_BODY=1048576`, and no CORS. The server prints its actual listening URL. Do not bind to public interfaces without a suitable TLS-terminating proxy and deployment controls.

Endpoints:

- `GET /health`
- `GET /api/items`
- `POST /api/items` — JSON `{ "name": "...", "description": "..." }`
- `GET /api/items/:id`
- `PUT /api/items/:id`
- `DELETE /api/items/:id`
- `GET/POST/PUT/DELETE /api/notes[/:id]` — demonstrates independent typed schema fields

Application wiring and capabilities are documented in [`docs/FRAMEWORK_IMPLEMENTATION.md`](docs/FRAMEWORK_IMPLEMENTATION.md). This app uses the language project's persistent key/value `DB` module; it is **not SQL**. The distinct `pooria-ecosystem` project provides its own SQLite-backed `Database` and `App` modules, while `pooria-db` is a separate experimental C SQL engine; neither is currently a backend for this framework. See [`docs/UPSTREAM_INTEGRATION.md`](docs/UPSTREAM_INTEGRATION.md) for the source audit and integration boundary. A separate optional SQLite prepared-query adapter remains for the older PF API.

## POORIA example

```pooria
use "../../framework/Config".
use "../../framework/Framework".
use "../../framework/Resources".
use "../../framework/Store".

let config be Config.load().
let application be Framework.create(config).
let store be Store.open(config.database_path).
let items be Store.collection(store, "items").
let schema as Map[Text, Any] be {
  "name": Resources.field("text", true, 160),
  "description": Resources.field("text", false, 4000)
}.
Resources.register(application, items, "/api/items", schema).
Framework.run(application).
```

The actual complete server is [`examples/framework-api/server.por`](examples/framework-api/server.por), exercised over TCP by `tests/framework_api_integration.py`.

## Repository map

- `framework/` — current app configuration, application bootstrap, resource storage/routes, and password helper module, all in POORIA.
- `src/` — compatibility modules from the original PF API and the small native bridge declarations.
- `runtime/` — C boundary for OS/HTTP/JSON helpers and optional SQLite/OpenSSL operations.
- `tools/build.sh` — current pinned POORIA build; `tools/build-legacy.sh` preserves the older toolchain for compatibility tests.
- `tests/` — current black-box integration and retained legacy tests.
- `examples/` — framework and feature examples.
- `docs/` — implementation, compatibility, security, and subsystem reports.

## Security and deployment limits

The current stack is synchronous, sequential, HTTP/1.1 only, and connection-close based. The language Web guide documents request limits and unsupported protocol features. Use a trusted TLS reverse proxy for HTTPS. The key/value store is single-process/single-writer, not a relational DBMS. PF adds namespaced document collections with stable IDs and schema-driven CRUD routes, but does not add SQL or an ORM. PF does not implement sessions, secure cookies, CSRF, authentication flows, authorization, rate limiting, MFA, or secret rotation. Scrypt helpers are only a password KDF; they are not a complete authentication solution. Do not treat this experimental project as production-ready security infrastructure.

## Legacy API

The earlier PF API (`src/Http.por`, `Router.por`, middleware, DI, events, plus the SQLite adapter) remains in the repository and continues to have its own pinned-toolchain integration suite. New applications should start with the current `framework/` modules and the official `Web`/`API`/`DB` layers.

## License

MIT; see [`LICENSE`](LICENSE).
