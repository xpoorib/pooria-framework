# Changelog

## Unreleased — current POORIA framework stack

- Pinned the POORIA language toolchain at `9260570e54ee33f0b5b4c603da2542628b23750c` and integrated its `Web` and `API` modules.
- Pinned `pooria-db` at `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7`; added a POORIA wrapper/native bridge and moved framework collection persistence to its SQL engine. The upstream engine is experimental and is not production-certified.
- Added POORIA modules for typed environment configuration, app bootstrap/security headers, namespaced JSON collections with stable IDs/transactions, schema-driven CRUD routes, and optional scrypt password helpers.
- Added store/API tests for rollback, collection isolation, typed schemas, numeric ordering and bounded records, plus HTTP coverage for request limits, headers/CORS, restart persistence, config rejection and GC stress.
- Preserved and independently tested the earlier PF runtime/toolchain through `tools/build-legacy.sh` and `tests/legacy-run.sh`.
- Documented the distinct language key/value `DB`, current experimental PooriaDB integration, synchronous HTTP limits, missing TLS/sessions/CSRF/authz, and lack of production certification.

## Unreleased — language-readiness proof and audit

- Added a source-based audit of the pinned POORIA toolchain, a capability-by-capability framework compatibility contract, networking/filesystem/JSON/database/async/tooling status notes, and a security boundary summary.
- Added `examples/framework-readiness/`, a POORIA-only runnable application proving initialization, environment configuration, middleware, JSON responses, route registration, and catchable errors; included it in TCP tests.
- Clarified this work is in the framework repository and does not modify the separate language repository.

## Unreleased — initial framework foundation

- Added a reproducible build integration pinned to official POORIA commit `b6845b72c8e83d46e68509623aea11453e0ee3f2`.
- Added JSON/URL/base64/OS-token and HTTP socket native boundary, typed POORIA declarations, and a synchronous HTTP request/response flow.
- Added basic routes, route parameters/groups/named GET URL generation, middleware, DI instances/factories, events, validation helpers, HTML escaping, and autoescaped text interpolation.
- Added a small POORIA-side CLI, executable examples, smoke tests and a TCP integration test.
- Explicitly excluded unimplemented database, ORM, auth/session, upload, queue, plugin/package, and advanced template features from supported claims.