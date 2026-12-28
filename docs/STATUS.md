# POORIA Framework and language status

## Active toolchain and verification

- **Current language pin:** `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`, used by `tools/build.sh`.
- **Current database pin:** `xpoorib/pooria-db` commit `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7`, built as a static library by `tools/build.sh`.
- **Current framework modules:** `framework/{Config,Framework,EcosystemAPI,PooriaDB,PooriaDBNative,Store,Resources,Auth}.pooria`; runnable app: `examples/framework-api/server.pooria`.
- **Language stack consumed by PF:** upstream `Web` HTTP server and `API` JSON envelopes/validation, plus PF's POORIA `PooriaDB` wrapper and native binding to the pinned separate SQL engine. The language source's `DB` remains its distinct key-value store and is not the current Store backend.
- **Compatibility surface:** the original PF modules and optional SQLite/scrypt native code remain covered with the earlier compiler pin through `tests/legacy-run.sh` and `tools/build-legacy.sh`.

## Current capability matrix

| Area | Status | Limits / evidence |
|---|---|---|
| POORIA compiler/VM | Implemented/tested upstream | Current pinned compiler, static typing, modules, runtime, GC, bytecode verifier; upstream suite runs in `./tests/run.sh`. |
| HTTP Web server | Implemented upstream, integrated | HTTP/1.1, sequential, synchronous, one request/connection, no TLS/keep-alive/concurrency. `Web` and latest language integration tests. |
| Framework bootstrap/config | Implemented in PF | Typed defaults, env input/bounds, CORS origin validation, response headers; live process integration covers environment and invalid settings. |
| Routing/middleware | Implemented upstream, configured in PF | Method/path routes, params, onion middleware; no advanced router groups or route generator in the current module. |
| JSON REST | Implemented, exercised | Upstream `API` envelope constructors with PF error mapping aligned to the ecosystem API contract: 400 bad request, 422 validation, 404 resource errors, and generic 500; resource CRUD is in `framework/Resources.pooria`. |
| Outbound ecosystem API | Implemented/tested with live upstream service | `framework/EcosystemAPI.pooria` makes real HTTP calls to ecosystem service routes; cross-repository test covers CRUD, 404 and 501 envelopes. Optional system `curl` dependency; ecosystem API itself is unauthenticated/development-grade. |
| PooriaDB SQL binding | Implemented in PF, experimental | Pinned upstream C engine linked by `tools/build.sh`; POORIA wrapper/native bridge supports parameterized SELECT/execute, transactions, verification and typed values. GC-stress binding tests pass. Engine durability and production readiness are not established. |
| Framework persistence | Implemented in PF over PooriaDB | Named JSON collections, sequence-backed stable IDs, CRUD, numeric ordering, transaction/reopen behavior, and schema-driven API routes; 3400-byte document limit. Not a full ORM; one process/writer assumption comes from upstream engine. |
| Language `DB` key-value store | Implemented upstream, not current Store backend | Separate page-backed KV/WAL module in pinned language source; not SQL and not the PooriaDB engine. |
| SQLite | Optional compatibility adapter | Separate `src/Database.pooria`/`runtime/pf_database.c`; prepared statements and transactional SQL tests run under legacy pin. Not the current framework Store. |
| Password KDF | Optional compatibility helper | OpenSSL `EVP_PBE_scrypt`, OS entropy; exercised in current and legacy runtime. No user/auth/session system. |
| Templates / static assets | Partial/upstream | Web static mount plus legacy PF escaped interpolation; context-specific template engine not provided. |
| Filesystem | Partial/upstream | Whole-file and directory APIs; filesystem capability sandboxing and full portability policy absent. |
| Async/concurrency | Missing | Single-threaded VM/server. |
| Sessions/CSRF/authn/authz | Missing | No persistent sessions/cookies, CSRF framework, login, authorization policy, MFA, or rate limiting. |
| TLS/deployment hardening | External/partial | Place trusted TLS proxy in front; do not expose the dev-grade server directly. |
| CLI/tooling | Implemented/partial | `bin/pooria` delegates to current language CLI and provides `build`, `serve`, `test`, `doctor`; full scaffolding/generator workflow is not implemented. |

## Current test evidence

`./tests/run.sh` passed with the ecosystem checkout available. The pinned language suite passed 659 unit checks, 149 package checks, 112 integration checks, 69 package-manager checks, 21 examples, 124 spec checks, and eight fuzz-smoke targets at 3,000 iterations each; the retained legacy suite passed its 496 unit, 149 package, 49 integration, 69 package-manager, and 10 example checks. New `tests/framework_pooriadb.pooria` and `tests/framework_store.pooria` passed with GC stress; they cover typed parameter binding, query/execute guards, transactions, engine verification, single-open locking, collection isolation, persistent sequences, and close/reopen behavior. `tests/framework_api_integration.py` passed across CRUD, validation, ordering, bounds, headers, and process restart. `tests/framework_ecosystem_api_integration.py` started the actual ecosystem API service and verified PF's outbound HTTP client across create/list/read/update/delete, 404 and 501 responses.

The current upstream suite emitted the known package-test format-truncation warning and operand-stack-overflow diagnostic despite exit status 0. These are not represented as fixed. Only Linux/POSIX was exercised locally.

For exact architecture and reproduction steps see [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md), [`FRAMEWORK_READINESS_AUDIT.md`](FRAMEWORK_READINESS_AUDIT.md), and [`SECURITY_STATUS.md`](SECURITY_STATUS.md).
