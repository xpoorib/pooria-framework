# Framework readiness audit

**Current framework checkout:** this repository integrates the upstream POORIA application stack and adds a small set of framework modules in `framework/`.

**Active language pin:** `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`, fetched by `tools/build.sh`.

**Scope distinction:** language-native `Web`, `API`, and `DB` modules live in the pinned language source and are consumed as-is; PF's policy/configuration/resource wiring is under `framework/`. A separate earlier PF API remains in `src/` and is tested using the prior compiler pin. This audit refers to the *current* integrated stack except where the legacy path is stated.

## Summary

The current language source supplies a test-backed HTTP/1.1 server and JSON REST helpers. This framework repository wires those into typed configuration, middleware, and CRUD resources, and now builds a native binding to the separately maintained PooriaDB SQL engine for persistence. This is a working experimental foundation, not a full production web framework. The server is sequential and has no TLS; PooriaDB is experimental and its durability claims remain unestablished; identity, sessions, CSRF, authorization, rate limiting and concurrency remain absent.

## Subsystem findings

| Area | Classification | Evidence / boundary |
|---|---|---|
| Compiler / VM / verifier / GC | Implemented/tested upstream | Pinned compiler sources and current upstream suite; see test summary below. |
| Standard library | Implemented/partial | Current `lib/` includes `Web`, `API`, `DB`, `Net`, `JSON`, `Binary`, `Files`, `Collections`, `Strings`, etc.; each guide documents unsupported behavior. |
| HTTP server | Implemented/partial | `Web` serves HTTP/1.1 requests with routing, params, middleware, response helpers and body/header limits. Sequential, connection-close only, no TLS or concurrency. |
| Framework app/config | Implemented/tested here | `framework/Config.pooria` validates environment values; `Framework.pooria` wires Web/API middleware; integration checks invalid ports, CORS injection strings and size limits. |
| REST/API layer | Implemented/partial | `API` JSON envelopes, validation and JSON error mapping; `Resources.pooria` registers CRUD handlers. No auth policy/OpenAPI. |
| Persistence | Implemented in PF, experimental backend | `Store` uses the pinned PooriaDB C engine through a POORIA wrapper/native bridge; tests cover bound values, transactions, typed reads, reopen and API persistence. The engine documents a limited SQL subset, non-thread-safe handles and one-writer process assumption; durability and production readiness are not established. Language `DB` is a separate KV module. |
| PF SQLite adapter | Implemented as optional legacy extension | `runtime/pf_database.c` uses actual SQLite prepared statements; `src/Database.pooria` and tests run against the previous compiler path. Not the primary current `Store`. |
| Password KDF | Implemented helper | `framework/Auth.pooria` delegates to OpenSSL EVP scrypt and OS entropy. This does not implement authentication/session management. |
| Filesystem | Partial | Upstream Files module has whole-file/directory access and locking; no capability sandbox or complete cross-platform policy. |
| Packages / tests / formatter | Implemented/partial upstream | Current language package manager and tests are part of the pinned source. PF test runner retains the older framework tests separately. |
| Async / concurrency | Missing | No async scheduler or VM thread-safety guarantee; Web processes requests sequentially. |
| TLS / secure deployment | Missing/external | Terminate TLS at a trusted reverse proxy; Web is not an internet-facing edge server. |
| Sessions / cookies / CSRF / authz / rate limits | Missing | No production authentication or session contract. |
| Platforms | Partially verified | This workspace exercised Linux/POSIX only. Do not infer Windows/macOS compatibility from language-repository CI or this build. |

## Current test evidence

The current pinned language suite passed locally: 659 unit checks, 149 package checks, 112 integration, 69 package-manager integration, 21 examples, 124 specification checks, and 8 fuzz targets at 3,000 iterations each. The POORIA Framework HTTP integration test passed live health/CRUD, 400/404/405/204 paths, invalid JSON and field types, size bounds, security/CORS headers, persistent restart, and configuration-rejection cases. The complete `./tests/run.sh` also executes the legacy PF checks against their original pinned toolchain.

The upstream suite still prints an existing `tests/pkg.c` format-truncation warning and an `operand stack overflow` diagnostic despite successful exit. These remain recorded observations, not claims of a clean test log. Local verification is Linux/POSIX only.

## Reproduction

```sh
./tools/build.sh
./bin/pooria check examples/framework-api/server.pooria
python3 tests/framework_api_integration.py
./tests/run.sh
```

See [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md) and [`STATUS.md`](STATUS.md) for the current capability contract. Historical baseline details for the original PF implementation are retained in the git history and `ENGINEERING_REPORT.md`.
