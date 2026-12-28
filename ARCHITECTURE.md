# Architecture

The current integration keeps application and persistence policy in POORIA. It uses the official language project's `Web` and `API` modules plus a POORIA `PooriaDB` module over the separately maintained SQL engine. PF-specific configuration and resource behavior are in `framework/`. The primary app is `examples/framework-api/server.pooria`.

## Current execution path

`tools/build.sh` fetches pinned language and PooriaDB sources into ignored `.build/`, builds PooriaDB's static library, copies PF's native extensions into the compiler checkout, patches its native registry/build list, and builds `bin/por-pf`. `bin/pooria` delegates to that POORIA CLI, with PF commands for build, serve, test, and doctor.

Current modules:

- `framework/Config.pooria`: typed environment-based settings and range/origin validation.
- `framework/Framework.pooria`: Web app creation, middleware, headers and serving.
- `framework/PooriaDB.pooria`: POORIA-facing SQL operations through the native PooriaDB binding.
- `framework/Store.pooria`: JSON resource records persisted in PooriaDB tables with bound values and transactions.
- `framework/Resources.pooria`: CRUD route registration and validation.
- `framework/Auth.pooria`: password-KDF wrapper only.

The `Web` server and API envelopes/error helpers remain upstream POORIA implementations. C supplies host integration, the legacy optional SQLite adapter, OpenSSL scrypt, and a narrow value/handle binding to PooriaDB. The language project's own `DB` remains a separate key-value module and is not the current framework Store backend.

## Compatibility path

The prior PF API under `src/`, its examples and SQLite query modules continue to use the previous compiler pin. `tools/build-legacy.sh` and `tests/legacy-run.sh` preserve that build/test path. Do not mix modules between compiler pins.

## Constraints

The current Web server is HTTP/1.1, synchronous, sequential, and connection-close only; no TLS or concurrency contract. PooriaDB's embedded handle is not thread-safe and assumes one writer process per file. Its durability, recovery, and security guarantees are not established. Sessions, CSRF, user/authz policy, rate limiting, and plugin ABI are absent. This is not a production-ready deployment stack.
