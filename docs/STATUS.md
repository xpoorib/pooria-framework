# POORIA Framework and language status

## Active toolchain and verification

- **Current language pin:** `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`, used by `tools/build.sh`.
- **Current framework modules:** `framework/{Config,Framework,Store,Resources,Auth}.por`; runnable app: `examples/framework-api/server.por`.
- **Language stack consumed by PF:** `Web` HTTP server, `API` JSON envelopes/validation, `DB` persistent key-value storage. These are upstream modules in the pinned language source, not PF reimplementations.
- **Compatibility surface:** the original PF modules and optional SQLite/scrypt native code remain covered with the earlier compiler pin through `tests/legacy-run.sh` and `tools/build-legacy.sh`.

## Current capability matrix

| Area | Status | Limits / evidence |
|---|---|---|
| POORIA compiler/VM | Implemented/tested upstream | Current pinned compiler, static typing, modules, runtime, GC, bytecode verifier; upstream suite runs in `./tests/run.sh`. |
| HTTP Web server | Implemented upstream, integrated | HTTP/1.1, sequential, synchronous, one request/connection, no TLS/keep-alive/concurrency. `Web` and latest language integration tests. |
| Framework bootstrap/config | Implemented in PF | Typed defaults, env input/bounds, CORS origin validation, response headers; live process integration covers environment and invalid settings. |
| Routing/middleware | Implemented upstream, configured in PF | Method/path routes, params, onion middleware; no advanced router groups or route generator in the current module. |
| JSON REST | Implemented upstream, exercised | `API` envelopes, structural validation, malformed JSON/error mapping; resource CRUD lives in `framework/Resources.por`. |
| Persistent data | Implemented upstream, integrated | `DB` key-value pages/index/WAL, transactions, process lock; PF adds namespaced JSON collections, stable numeric IDs, CRUD, ordering, and transactional writes. Not SQL, relational, or a multi-process DBMS. |
| SQLite | Optional compatibility adapter | Separate `src/Database.por`/`runtime/pf_database.c`; prepared statements and transactional SQL tests run under legacy pin. Not the current framework Store. |
| Password KDF | Optional compatibility helper | OpenSSL `EVP_PBE_scrypt`, OS entropy; exercised in current and legacy runtime. No user/auth/session system. |
| Templates / static assets | Partial/upstream | Web static mount plus legacy PF escaped interpolation; context-specific template engine not provided. |
| Filesystem | Partial/upstream | Whole-file and directory APIs; filesystem capability sandboxing and full portability policy absent. |
| Async/concurrency | Missing | Single-threaded VM/server. |
| Sessions/CSRF/authn/authz | Missing | No persistent sessions/cookies, CSRF framework, login, authorization policy, MFA, or rate limiting. |
| TLS/deployment hardening | External/partial | Place trusted TLS proxy in front; do not expose the dev-grade server directly. |
| CLI/tooling | Implemented/partial | `bin/pooria` delegates to current language CLI and provides `build`, `serve`, `test`, `doctor`; full scaffolding/generator workflow is not implemented. |

## Current test evidence

`make -C .build/pooria-language test PF_NATIVE_LIBS="$(tools/detect-native-libs.sh)"` passed with the current toolchain: 659 language unit checks, 149 package checks, 112 integration checks, 69 package-manager checks, 21 examples, 124 spec checks, and eight fuzz-smoke targets at 3,000 iterations each. `tests/framework_store.por` passed with GC stress, covering namespace isolation, server-assigned IDs, failed-write rollback and CRUD. `tests/framework_api_integration.py` passed against the actual POORIA server, covering multiple schema-defined resources, scalar validation, unknown-field rejection, numeric ID ordering, page-size bounds, envelopes, malformed input, route errors, configured body limits, security/CORS headers, durable restart, and invalid configuration. The full `./tests/run.sh` also runs the retained legacy PF suite against the old compiler pin.

The current upstream suite emitted the known package-test format-truncation warning and operand-stack-overflow diagnostic despite exit status 0. These are not represented as fixed. Only Linux/POSIX was exercised locally.

For exact architecture and reproduction steps see [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md), [`FRAMEWORK_READINESS_AUDIT.md`](FRAMEWORK_READINESS_AUDIT.md), and [`SECURITY_STATUS.md`](SECURITY_STATUS.md).
