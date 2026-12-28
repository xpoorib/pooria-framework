# POORIA Framework Engineering Report

> **Current integration update:** The active framework targets language commit `9260570e54ee33f0b5b4c603da2542628b23750c` for `Web`/`API` and PooriaDB commit `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7` for its experimental SQL-backed Store. The language project's own `DB` remains a separate key-value module. The original report below records the earlier baseline and is retained as historical evidence; current implementation details and test evidence are in `docs/FRAMEWORK_IMPLEMENTATION.md`, `DATABASE.md`, and `docs/STATUS.md`.

- **Report baseline date:** 2026-12-15 (UTC)
- **Current branch:** `arena/5db096a4-pooria-framework`
- **Project version:** `0.1.0-dev`
- **Overall status:** Runnable experimental framework foundation; not production-ready.

## 1. Implemented features

Implemented and exercised through the official POORIA compiler/VM:

- Reproducible toolchain integration pinned to upstream POORIA commit `b6845b72c8e83d46e68509623aea11453e0ee3f2`.
- A C host boundary for JSON conversion, URL and path decoding/encoding, strict Base64 conversion, OS-backed random token material, IPv4 sockets and bounded HTTP request parsing, response writing, selected filesystem/environment operations, and subprocess execution for CLI orchestration.
- POORIA modules for responses, synchronous HTTP serving, exact-method routing, path parameters, route prefixes, named GET URL generation, middleware, explicit dependency factory/instance bindings, synchronous events, required-field/text-length validation, HTML text escaping, and autoescaped text-template interpolation.
- A POORIA-side CLI dispatching `help`, `build`, `check FILE`, `run FILE`, `serve FILE`, `test`, and `doctor`. `serve` currently aliases `run`; `build` builds the pinned toolchain/bridge rather than producing an app-specific artifact.
- Ten runnable `.pooria` examples for implemented capabilities and a TCP integration test that runs an actual POORIA API process.
- Compatibility, architecture, installation, feature-status, security, subsystem, contribution, and repository policy documentation.

## 2. Repository structure

- `src/` — POORIA modules: `Native.pooria`, `Cli.pooria`, `Http.pooria`, `Response.pooria`, `Router.pooria`, `Middleware.pooria`, `Container.pooria`, `Events.pooria`, `Validation.pooria`, `Security.pooria`, and `Template.pooria`.
- `runtime/pf_native.c`, `runtime/pf_native.h` — native OS/runtime boundary; policy remains in POORIA.
- `tools/build.sh`, `tools/patch_language.py` — pinned build and native-registry integration.
- `bin/pooria` — shell argument/bootstrap launcher; command selection is in `src/Cli.pooria`.
- `examples/` — ten runnable POORIA source examples documented in `EXAMPLES.md`.
- `tests/smoke.pooria`, `tests/http_integration.py`, `tests/run.sh` — POORIA assertions, TCP harness, and combined upstream/PF runner.
- Root-level subsystem docs — including `LANGUAGE_COMPATIBILITY.md`, `DATABASE.md`, `SECURITY.md`, `ROADMAP.md`, and others.
- `.github/` — CI, tagged source-release workflow, issue forms, PR template; `LICENSE`, `CODEOWNERS`, `VERSION`.

The fetched compiler and compiled binaries live under ignored `.build/` and `bin/`; neither is committed as a vendored source tree or generated binary artifact.

## 3. Architecture decisions

- POORIA remains the application language: framework routing, response construction, middleware, DI, events, validation, templates, and CLI dispatch are `.pooria` source executed by the actual VM.
- C is restricted to the native registry boundary for transport, JSON/value conversion, operating-system entropy, filesystem and process edges.
- The compiler is fetched at an exact commit and patched deterministically rather than silently depending on an unpinned system `por`.
- The server is deliberately synchronous, single-process, one request per connection. The parser caps headers at 64 KiB and body size at 16 MiB, rejects transfer-encoding and duplicate/malformed content lengths, and emits a managed content length/connection-close response.
- Application callbacks use ordinary POORIA functions; the middleware continuation uses an explicit stack because continuation closures caused runtime behavior that was unsafe for captured state.
- No custom cryptographic hash/KDF is included. OS randomness is used only for token generation; no password or MAC API is claimed.
- Missing subsystem APIs are documented as missing instead of being represented by placeholder drivers or false “complete” claims.

## 4. Language compatibility findings

The official POORIA repository is a C11 compiler/VM at version `0.1.0`. The inspected implementation supports statically checked primitive and record types, `Any`, lists/maps, functions/closures, relative and standard-library modules, and catchable errors. It does not have classes, a general HTTP server/socket API, runtime JSON conversion, database bindings, async/concurrency facilities, or an FFI/plugin ABI. Syntax and compatibility notes are in `LANGUAGE_COMPATIBILITY.md`.

The separate `xpoorib/pooria-db` repository was investigated at commit `9e3e5793cf3610a41e6953a5b84272ea053ea0d4`; that revision contains only a two-line README and no source or real API. PF therefore does not invent a database integration.

## 5. Build results

- `./tools/build.sh` — **passed**; built the pinned toolchain and linked PF runtime boundary; reports `pooria 0.1.0`.
- The regular PF native-boundary build completed without warnings in the final normal build.
- `./bin/pooria doctor` — **passed**.

## 6. Actual test results

The final `./bin/pooria test` completed with exit status 0. Its runner rebuilt the toolchain, ran upstream POORIA tests, compiled every PF example/module, ran PF checks, and exercised the HTTP server over TCP.

Upstream POORIA suite at the pinned revision:

- Unit: **496 checks, 0 failures**.
- Package: **149 checks, 0 failures**.
- Integration: **49 passed, 0 failed**.
- Package integration: **69 passed, 0 failed**.
- Examples: **10 passed, 0 failed**.
- Fuzz smoke: **3,000 iterations each** for lexer, parser, sema, PBC, JSON, ZIP, and manifest (21,000 total).

PF suite:

- `tests/smoke.pooria`: **29 assertions**, passed with `POR_GC_STRESS=1`.
- All ten `.pooria` examples and the POORIA CLI module passed `por check`.
- Console examples executed successfully.
- TCP integration passed GET with route/query decoding, POST with JSON body, 404, duplicate/malformed content-length rejection, transfer-encoding rejection, and continued service after malformed requests.
- The POORIA CLI `help`, `check`, and full `test` commands were exercised successfully.
- Additional AddressSanitizer/UndefinedBehaviorSanitizer builds with leak detection ran the POORIA smoke suite, HTTP integration, CLI check, and the framework-readiness TCP proof without sanitizer reports.

The upstream `make test` exited 0 but emitted an upstream `tests/pkg.c` format-truncation warning and an operand-stack-overflow diagnostic to stderr during its test run. These upstream messages were not suppressed or changed; all reported upstream suite summaries were zero-failure.

## 7. Known limitations and security status

PF is not suitable for production or direct public exposure. It has no TLS, keep-alive, concurrent request handling, IPv6 listener, secure session system, CSRF protection, authentication/authorization, password hashing, MAC/signature APIs, rate limiting, security headers, upload handling, or hardened deployment profile. The parser is a small development implementation, not a replacement for a mature HTTP server.

The template utility only safely interpolates escaped values in HTML text context; it has no inheritance, includes, loops, cache, or contextual JS/CSS/URL escaping. The CLI argument bridge cannot represent empty arguments or newline-containing arguments. The filesystem/process natives are powerful host operations and must only be called with trusted application inputs.

## 8. Remaining blockers / unimplemented requested scope

Not implemented: application/service-provider lifecycle manager, full DI scopes, database adapter/drivers, query builder, ORM, migrations/seeders/transactions, REST versioning/OpenAPI/CORS/rate limiting, auth/session/cookie security, file uploads/storage, cache, jobs/queues/scheduler, logging/error reporting/debugger, native framework package manager, plugin ABI, full template engine, code generators, comprehensive test framework/coverage, performance benchmarks, and the requested database/auth/job/upload/full-stack example apps.

The separate database project has no implementation to integrate; the language runtime has no DB binding; vetted crypto development libraries were not available in the initial environment check. These features are not stubbed or advertised as complete.

## 9. Installation

```sh
./tools/build.sh
./bin/pooria doctor
./bin/pooria test
```

Requires Git, GCC or another C11 compiler, Make, Python 3, Bash, and POSIX sockets/`/dev/urandom`. The first build fetches the pinned official language repository. See `INSTALLATION.md`.

## 10. Example execution

```sh
./bin/pooria run examples/hello.pooria
./bin/pooria run examples/api.pooria
```

The hello app listens on `127.0.0.1:8080`; the JSON API listens on `127.0.0.1:18089`. Console examples include `core`, `json`, `named_routes`, `response`, `template`, and `validation`. `EXAMPLES.md` lists all ten and explicitly identifies the unsupported requested example categories.

## Follow-up language-readiness work

The latest request targeted the separate `pooria-language` repository, while Arena has this `pooria-framework` repository checked out on a fixed active branch. I did not switch branches or claim upstream language modifications. I re-audited the pinned source in `.build/pooria-language` and added a source-evidence audit and compatibility scorecard under `docs/`, plus a real POORIA-only proof at `examples/framework-readiness/server.pooria`. Its live TCP integration verifies initialization, env configuration, route setup, middleware mutation, JSON response serialization, and catchable application errors. The proof and docs are now part of the PF test runner. This is meaningful framework-side validation but does not satisfy modifying compiler/runtime sources in the language repository.

## Phase 2 implementation update (2026-12-15)

The following scope has since been implemented and exercised in this framework checkout; this supersedes earlier statements in this report that these specific items were absent:

- SQLite-only system driver through `runtime/pf_database.c` and POORIA module `src/Database.pooria`, using actual prepared SQLite statements and typed parameter/result conversion.
- Explicit transactions, idempotent transactional migration runner (`src/Migrations.pooria`), and a validated identifier/operator query builder (`src/QueryBuilder.pooria`).
- Password hash/verify wrappers in `src/Auth.pooria` use the system OpenSSL `EVP_PBE_scrypt` implementation and OS entropy. This is a KDF utility, not an authentication/session framework.
- `tests/sqlite.pooria`, `tests/query_builder.pooria`, and `tests/passwords.pooria` are POORIA-level integration tests; `examples/database.pooria` is run by the full test runner.

Build now requires host SQLite 3 and OpenSSL `libcrypto` with scrypt support. See `docs/DATABASE_CONNECTIVITY.md`, `docs/AUTHENTICATION.md`, and `docs/SECURITY_STATUS.md` for APIs, constraints and remaining blockers. Persistent/secure sessions, CSRF, authn/authz, rate limiting, alternate DB backends, ORM, pooling, and production readiness remain unimplemented. The repository still pins the same upstream compiler/VM and makes no claim that the upstream POORIA language now has a general DB or crypto API.

## Current language-stack and PooriaDB integration

The active `tools/build.sh` pins POORIA language commit `9260570e54ee33f0b5b4c603da2542628b23750c` and PooriaDB commit `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7`. The framework uses upstream `Web` and `API`, and adds the POORIA `framework/PooriaDB.pooria` module over a narrow C binding to the PooriaDB public API. `framework/Store.pooria` stores collection JSON in PooriaDB SQL tables with positional bound values, transactional monotonic IDs and ordered reads. The language project's built-in `DB` remains a distinct key-value module and is not used by the current Store. The older SQLite adapter remains compatibility-only. `examples/framework-api/server.pooria` is the runnable application; `DATABASE.md` and `docs/FRAMEWORK_IMPLEMENTATION.md` explain the persistence contract.

`./tests/run.sh` passed after this integration: current language suite (659 unit, 149 package, 112 integration, 69 package-manager, 21 example, 124 spec checks; eight fuzz targets × 3,000 iterations) and retained legacy suite (496 unit, 149 package, 49 integration, 69 package-manager, 10 example checks). PooriaDB's own `make test` passed, including 60 smoke checks plus recovery/server/backup/locking checks. The new `tests/framework_pooriadb.pooria` exercises typed SQL values, parameterized queries, wrong-API/multi-statement rejection, transactions, verification, single-open lock, close/reopen persistence, and GC stress. Store/API integration tests passed on the actual PooriaDB file. ASan/UBSan with leak detection passed for the binding, Store, and live API integration. None of these integration tests establishes PooriaDB production readiness.

PooriaDB is explicitly experimental. Its embedded handle is not thread-safe and assumes one writer process per file; durability, crash recovery, corruption handling, and security guarantees are not established. The language's key-value `DB` has separate capabilities and limitations. The overall framework still lacks TLS (deploy behind a trusted proxy), async/concurrency, secure sessions/cookies, CSRF, authn/authz, rate limiting, MFA and production certification. Known upstream test diagnostics are not claimed fixed.
