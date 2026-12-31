# POORIA Framework and language status

## Active toolchain and verification

- **Current and legacy source pins:** centralized in `tools/versions.env`; current compiler and PooriaDB revisions are held to the tested integration, with a separate compiler pin for `src/` compatibility tests.
- **Current framework modules:** `framework/{Config,Framework,Middleware,PooriaDB,PooriaDBNative,Store,Resources,Auth}.pooria`; runnable app: `examples/framework-api/server.pooria`.
- **Ownership boundary:** `pooria-api` owns its generic API service/client and `App`; `pooria-web` owns its full-stack web application, page/forms/session/browser layers. PF consumes the language `Web`/`API` modules and supplies its DB adapter and collection-specific resource policy; it does not copy their service/client or full-stack features.
- **Language stack consumed by PF:** upstream `Web` HTTP server and `API` JSON envelopes/validation, plus PF's POORIA `PooriaDB` wrapper and native binding to the pinned separate SQL engine. The language source's `DB` remains its distinct key-value store and is not the current Store backend.
- **Compatibility surface:** the original PF modules and optional SQLite/scrypt native code remain covered with the earlier compiler pin through `tests/legacy-run.sh` and `tools/build-legacy.sh`.

## Current capability matrix

| Area | Status | Limits / evidence |
|---|---|---|
| POORIA compiler/VM | Implemented/tested upstream | Current pinned compiler, static typing, modules, runtime, GC, bytecode verifier; upstream suite runs in `./tests/run.sh`. |
| HTTP Web server | Implemented upstream, integrated | HTTP/1.1, sequential, synchronous, one request/connection, no TLS/keep-alive/concurrency. `Web` and latest language integration tests. |
| Framework bootstrap/config | Implemented in PF | Typed defaults, env input/bounds, CORS origin validation, response headers; live process integration covers environment and invalid settings. |
| Routing/middleware | Implemented upstream, configured in PF | Method/path routes, params, onion middleware; no advanced router groups or route generator in the current module. |
| JSON REST | Implemented, exercised | Upstream `API` envelope constructors; PF schema/collection policy maps known bad input to 400 and validation to 422; unknown runtime/DB/IO errors are redacted 500. CRUD is in `framework/Resources.pooria`. |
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

**Verified on 2026-12-15:** `./tests/run.sh` completed with exit status 0 after final architecture changes. The current pinned toolchain reported 659 unit checks, 149 package checks, 112 integration checks, 69 package-manager checks, 21 examples, 124 spec checks, and eight fuzz-smoke targets at 3,000 iterations each. The legacy compiler suite reported 496 unit checks, 149 package checks, 49 integration checks, 69 package-manager checks, and 10 examples. The suite passed checks for all framework modules, the framework API example, configuration, middleware, Store and PooriaDB bindings; config/middleware/password/DB/Store runtime tests and live API integration passed. Both compilers passed the import-extension regression (extensionless `.pooria` load and `.por` precedence), and each package test passed again with an intentionally overlong `TMPDIR` to verify safe fallback. Independent reruns of framework config/middleware/Store/PooriaDB tests and `tests/framework_api_integration.py` also exited 0. `git diff --check`, shell syntax validation, and Python bytecode compilation passed.

The original `-Wformat-truncation` at the pinned upstream `tests/pkg.c` temporary-path construction was a genuine test-helper bounds defect: a 512-byte root and arbitrary tag could exceed the 512-byte output buffer. The pinned-checkout patch now bounds root/tag/number lengths and composes the path only after checking; no warning suppression is used, and the long-`TMPDIR` regression passed. Operand-stack-overflow traces still appear once in each compiler's C unit-test run. They are expected test-only diagnostics from upstream `tests/unit.c:test_runtime_hardening` (`fill_frame_stack_bomb` deliberately exhausts a large frame/operand reservation); the test asserts a graceful nonzero VM result with a stack-related error, and both suites report zero failures. They are not evidence of an application-request failure and were not hidden or suppressed. Only Linux/POSIX was exercised locally. The duplicated PF outbound ecosystem service client is no longer part of this repository; that client belongs to `pooria-api`. The compiler hook adds `.pooria` fallback after `.por` and a regression test confirms historic `.por` priority.

For exact architecture and reproduction steps see [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md), [`FRAMEWORK_READINESS_AUDIT.md`](FRAMEWORK_READINESS_AUDIT.md), and [`SECURITY_STATUS.md`](SECURITY_STATUS.md).
