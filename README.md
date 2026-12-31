# POORIA Framework

POORIA Framework (PF) is a POORIA-first application framework in this repository. It builds on the language project's `Web` and `API` standard-library modules, pinned to `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`, and uses the separately maintained `pooria-db` engine for framework persistence, pinned in `tools/build.sh`. Framework-level config, the POORIA database wrapper and document collections, schema-defined resource routes, validation, and application wiring are POORIA modules under `framework/`.

> **Status:** runnable experimental foundation, not production-ready. The integrated stack provides a synchronous HTTP/1.1 server, routing/middleware, JSON API envelopes and validation, plus PF configuration, schema-driven resources, and an embedded SQL adapter to the separately maintained PooriaDB engine. It does not provide secure sessions, CSRF, authorization, login/account management, TLS, or concurrency. PooriaDB itself is experimental; durability and production readiness are not established.

## Requirements and build

Linux/POSIX, Git, a C11 compiler, Make, Python 3, pthreads, SQLite 3, and OpenSSL `libcrypto` (SQLite and OpenSSL remain dependencies of the legacy compatibility bridge; OpenSSL also backs the current password-KDF helper). The build fetches the exact POORIA language and PooriaDB revisions in `tools/versions.env` into ignored `.build/`; it does not vendor their sources in this framework repository.

```sh
./tools/build.sh
./bin/pooria doctor
./tests/run.sh
```

`tools/build.sh` fetches the pinned POORIA language and PooriaDB revisions, builds PooriaDB's static C library, and builds the current toolchain with PF's narrow binding as `bin/por-pf`. The test runner also builds/tests the prior PF API against its original compiler pin to keep compatibility coverage, then runs the current upstream suite and the framework/database integrations. For just the compatibility suite use `./tests/legacy-run.sh`.

## Run the framework API

```sh
PF_PORT=8080 PF_DATABASE=./items.pdb ./bin/pooria serve examples/framework-api/server.pooria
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

Application wiring and capabilities are documented in [`docs/FRAMEWORK_IMPLEMENTATION.md`](docs/FRAMEWORK_IMPLEMENTATION.md). The current `Store` persists framework collections in PooriaDB tables through PF's narrow POORIA/native adapter; it is a thin document layer, not a full ORM. PooriaDB is separately maintained, pinned by the build, and experimental. The language project's built-in `DB` remains distinct key/value storage and is not used by this `Store`. The generic language API service/client and full-stack `pooria-web` framework remain separate products; this repository consumes upstream `Web`/`API` modules instead of copying those services or frameworks. A separate SQLite compatibility adapter remains under the retired PF API. See [`docs/UPSTREAM_INTEGRATION.md`](docs/UPSTREAM_INTEGRATION.md) for boundaries and [`tools/versions.env`](tools/versions.env) for exact build pins.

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

The actual complete server is [`examples/framework-api/server.pooria`](examples/framework-api/server.pooria), exercised over TCP by `tests/framework_api_integration.py`.

## Repository map

- `framework/` — current app configuration, bootstrap/middleware composition, PooriaDB adapter/collections, schema-defined resource routes, and password-KDF helper.
- `src/` — compatibility modules from the original PF API and the existing native bridge declarations.
- `runtime/` — C boundary for OS/HTTP/JSON helpers, optional legacy SQLite, OpenSSL, and the pinned PooriaDB binding.
- `tools/build.sh` — current pinned POORIA build; `tools/build-legacy.sh` preserves the older toolchain for compatibility tests.
- `tests/` — current black-box integration and retained legacy tests.
- `examples/` — framework and feature examples.
- `docs/` — implementation, compatibility, security, and subsystem reports.

## Security and deployment limits

The current stack is synchronous, sequential, HTTP/1.1 only, and connection-close based. The language Web guide documents request limits and unsupported protocol features. Use a trusted TLS reverse proxy for HTTPS. Framework collections use the embedded PooriaDB SQL engine through a POORIA binding; PooriaDB is experimental, handles are not thread-safe, it assumes one process and one writer per file, and its durability/security guarantees are not established. The collection layer stores JSON documents in relational rows but is not a full ORM. PF does not implement sessions, secure cookies, CSRF, authentication flows, authorization, rate limiting, MFA, or secret rotation. Scrypt helpers are only a password KDF; they are not a complete authentication solution. Do not treat this experimental project as production-ready security infrastructure.

## Legacy API

The earlier PF API (`src/Http.pooria`, `Router.pooria`, middleware, DI, events, plus the SQLite adapter) remains in the repository and continues to have its own pinned-toolchain integration suite. New applications should start with the current `framework/` modules, the language project's official `Web`/`API`, and PF's experimental PooriaDB-backed `Store`.

## License

MIT; see [`LICENSE`](LICENSE).
