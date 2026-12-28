# Language compatibility

## Current integrated compiler

`tools/build.sh` pins the official POORIA language repository at commit `9260570e54ee33f0b5b4c603da2542628b23750c`. The PF application in `framework/` uses the real upstream standard-library `Web`, `API`, and `DB` modules. The end-to-end proof is `examples/framework-api/server.pooria`; the test runner builds the executable and drives it over TCP.

The current language stack is implemented in the language repository, not re-created by PF. `Web` is an HTTP/1.1 synchronous single-thread server, `API` supplies JSON envelopes/body validation/error mapping, and `DB` is persistent page-backed key/value storage with WAL/transactions/locking—not SQL. Separately, PF now binds the `pooria-db` C engine through `framework/PooriaDB.pooria`; this does not change or replace the language's built-in `DB`. See the pinned toolchain guides `docs/FRAMEWORK.md`, `docs/API.md`, and `docs/DATABASE.md`, plus the PF [database guide](DATABASE.md).

PF-specific application policy is POORIA code under `framework/`: configuration, bootstrap/middleware, a JSON resource store and CRUD routes. A small C native registry hook links optional SQLite and OpenSSL scrypt helpers, plus compatibility functions for the previous PF API. Application business logic remains POORIA.

## Legacy compatibility path

The earlier modules under `src/` and `examples/` target language commit `b6845b72c8e83d46e68509623aea11453e0ee3f2`. `tools/build-legacy.sh` and `tests/legacy-run.sh` retain this older runtime and full test coverage. Do not mix modules across compiler revisions; the current compiler has stricter module/type behavior and those old examples are not the current app API.

## Boundaries

The current POORIA VM is synchronous. Its server is sequential and does not provide TLS, HTTP/2, keep-alive, or async request execution. `DB` is not relational and is not a multi-worker database. PF does not add authentication/session/CSRF/authorization infrastructure. Only Linux/POSIX has been verified in this workspace.

For the current status matrix and exact commands, see [`docs/STATUS.md`](docs/STATUS.md) and [`docs/FRAMEWORK_IMPLEMENTATION.md`](docs/FRAMEWORK_IMPLEMENTATION.md). `./tests/run.sh` runs both current and compatibility suites.
