# Architecture

The current integration keeps application policy in POORIA and uses the official language project's `Web`, `API`, and `DB` modules. PF-specific configuration and resource behavior are in `framework/`. The primary app is `examples/framework-api/server.por`.

## Current execution path

`tools/build.sh` fetches the pinned language source into ignored `.build/pooria-language`, copies the small PF native bridge into it, patches the upstream native registry/build list, then builds `bin/por-pf`. `bin/pooria` delegates to that current POORIA CLI, with small PF commands for build, serve, test, and doctor.

Current modules:

- `framework/Config.por`: typed environment-based settings and range/origin validation.
- `framework/Framework.por`: Web app creation, middleware, headers and serving.
- `framework/Store.por`: JSON resource records persisted through upstream `DB` transactions.
- `framework/Resources.por`: CRUD route registration and validation.
- `framework/Auth.por`: password-KDF wrapper only.

The `Web` server, API envelopes/error helpers, and WAL-backed key/value DB are upstream POORIA implementations. C is limited to native host integration, including optional SQLite and OpenSSL scrypt compatibility functions. `DB` is not SQL.

## Compatibility path

The prior PF API under `src/`, its examples and SQLite query modules continue to use the previous compiler pin. `tools/build-legacy.sh` and `tests/legacy-run.sh` preserve that exact build/test path. Do not mix modules between compiler pins.

## Constraints

The current Web server is HTTP/1.1, synchronous, sequential, and connection-close only; no TLS or concurrency contract. The persistent KV DB is single-process/single-writer. Sessions, CSRF, user/authz policy, rate limiting, and plugin ABI are absent. This is not a production-ready deployment stack.
