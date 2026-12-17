# Framework readiness audit

**Current framework checkout:** this repository integrates the upstream POORIA application stack and adds a small set of framework modules in `framework/`.

**Active language pin:** `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`, fetched by `tools/build.sh`.

**Scope distinction:** language-native `Web`, `API`, and `DB` modules live in the pinned language source and are consumed as-is; PF's policy/configuration/resource wiring is under `framework/`. A separate earlier PF API remains in `src/` and is tested using the prior compiler pin. This audit refers to the *current* integrated stack except where the legacy path is stated.

## Summary

The current language source supplies an executable, test-backed HTTP/1.1 server module, JSON REST helpers and a persistent key/value database. This framework repository now wires those capabilities into typed environment configuration, middleware, a JSON CRUD resource, and an end-to-end POORIA application. This is a working, experimental framework foundation, not a full production web framework. The server is sequential and has no TLS; the DB is key-value storage, not SQL; identity, sessions, CSRF, authorization, rate limiting and concurrency remain absent.

## Subsystem findings

| Area | Classification | Evidence / boundary |
|---|---|---|
| Compiler / VM / verifier / GC | Implemented/tested upstream | Pinned compiler sources and current upstream suite; see test summary below. |
| Standard library | Implemented/partial | Current `lib/` includes `Web`, `API`, `DB`, `Net`, `JSON`, `Binary`, `Files`, `Collections`, `Strings`, etc.; each guide documents unsupported behavior. |
| HTTP server | Implemented/partial | `Web` serves HTTP/1.1 requests with routing, params, middleware, response helpers and body/header limits. Sequential, connection-close only, no TLS or concurrency. |
| Framework app/config | Implemented/tested here | `framework/Config.por` validates environment values; `Framework.por` wires Web/API middleware; integration checks invalid ports, CORS injection strings and size limits. |
| REST/API layer | Implemented/partial | `API` JSON envelopes, validation and JSON error mapping; `Resources.por` registers CRUD handlers. No auth policy/OpenAPI. |
| Persistent DB | Implemented/partial upstream | `DB` implements page-backed KV, hash index, WAL, transactions and exclusive file locking. Not SQL, no conditional queries/secondary indexes, single writer/process model. See upstream `docs/DATABASE.md`. |
| PF SQLite adapter | Implemented as optional legacy extension | `runtime/pf_database.c` uses actual SQLite prepared statements; `src/Database.por` and tests run against the previous compiler path. Not the primary current `Store`. |
| Password KDF | Implemented helper | `framework/Auth.por` delegates to OpenSSL EVP scrypt and OS entropy. This does not implement authentication/session management. |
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
./bin/pooria check examples/framework-api/server.por
python3 tests/framework_api_integration.py
./tests/run.sh
```

See [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md) and [`STATUS.md`](STATUS.md) for the current capability contract. Historical baseline details for the original PF implementation are retained in the git history and `ENGINEERING_REPORT.md`.
