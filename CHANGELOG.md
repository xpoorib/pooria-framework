# Changelog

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