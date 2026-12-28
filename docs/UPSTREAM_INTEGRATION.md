# Upstream project boundaries and integration decision

**Audit snapshot:** language and PooriaDB refs remain pinned as listed below; ecosystem public `main` was inspected at `e9849f0c252f5f3933d72a98d185c80434c02004`. This distinguishes the upstream repositories and records the PF-to-PooriaDB integration tested here; it does not claim the upstream projects are interchangeable or that PooriaDB is production-ready. An outbound client is live-tested against the ecosystem REST service; direct source-module/runtime interchangeability is not claimed.

## Projects and responsibilities

| Project | Audited source | What it supplies | What it does not mean here |
|---|---|---|---|
| [`pooria-language`](https://github.com/xpoorib/pooria-language) | Pinned by this repository at `9260570e54ee33f0b5b4c603da2542628b23750c` | POORIA compiler/runtime and standard-library `Web`, `API`, and `DB` modules. `DB` is persistent page-backed key/value storage with transactions and locking. | `DB` is not SQL, SQLite, or the separately maintained PooriaDB engine. Its own database guide explicitly describes it as not a production DBMS. |
| [`pooria-ecosystem`](https://github.com/xpoorib/pooria-ecosystem) | Public `main` inspected at `e9849f0c252f5f3933d72a98d185c80434c02004`; API service merged in PR #3 (`6bfc857315c345537f791a6e1e0ecb49da8bfbfe`), PooriaDB module merged in PR #4 | A separate POORIA distribution with its own `App`, `Web`, `Database`, and native extensions. It now has a language REST service in `api/` with `{ok,data}` / `{ok,error:{code,message}}` envelopes, and a separate `PooriaDB` module alongside the unchanged SQLite-backed `Database`. | The ecosystem REST service is consumed over HTTP by `framework/EcosystemAPI.pooria`; ecosystem `App`/`Web`/`Database` and `api/envelope.pooria` are not imported as language-project modules or confused with the language's `API`/`DB`. |
| [`pooria-db`](https://github.com/xpoorib/pooria-db) | Audited HEAD `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7` | Experimental native C SQL engine with a public C API, page storage, B+ trees, WAL, and a documented subset of SQL. | It is not the language `DB` or ecosystem SQLite; the upstream engine itself does not ship a POORIA-language binding. This framework now supplies its own narrow experimental adapter. PooriaDB's README says the engine is not production-ready. |
| This framework | Current branch source | POORIA modules that add configuration/bootstrap and schema-driven CRUD resources over the language project's `Web`/`API`, an optional outbound client for the ecosystem REST service, and a POORIA native adapter to the pinned PooriaDB engine for persistent SQL-backed collections. | The binding and engine are experimental; the collection layer is a thin JSON document mapping, not a full ORM or production database. The ecosystem client depends on a reachable service and system `curl`. |

## Compatibility findings

### Language Web/API → this framework: current, tested integration

`framework/Resources.pooria` builds routes with the language `Web`/`API` modules. The language `DB` remains available upstream but is not used by the current `Store`.

### PooriaDB → framework: current, experimental integration

This repository now builds a native binding to the separately maintained PooriaDB C API and exposes a POORIA wrapper in `framework/PooriaDB.pooria`. `framework/Store.pooria` stores namespaced JSON records and monotonically increasing IDs in SQL tables using bound values and transactions. The exact PooriaDB source revision is pinned in `tools/build.sh`. The binding does not make PooriaDB production-ready, and it does not alter the language project's built-in `DB` or ecosystem's SQLite `Database`.

### Ecosystem API → this framework: live HTTP client plus matching envelopes

The ecosystem's `api/envelope.pooria` and `api/client.pooria` (service merged in PR #3, merge commit `6bfc857315c345537f791a6e1e0ecb49da8bfbfe`) define `{ok,data}` and `{ok,error:{code,message}}`, with 400 bad requests, 422 validation, 404 resource errors, and generic 5xx responses. PF's `framework/EcosystemAPI.pooria` is a real outbound POORIA HTTP client for those service routes: it calls health/version/modules, program CRUD, compile checks, run jobs, and run history using the pinned language `HTTP` module. A live integration driver starts the actual ecosystem `api/server.pooria` and verifies create/list/read/update/delete, 404 and 501 responses over HTTP. Separately, PF's own server maps its resource validation/errors to the same envelope contract.

This verifies the REST contract across the two built distributions, not source-module or runtime interchangeability. The ecosystem API service, `App`, and SQLite `Database` remain in their own repository. Its separate PooriaDB module (merged PR #4) is not used by this client. Transport errors (DNS, timeout, connection failures) propagate from `HTTP`; system `curl` is required by that upstream HTTP client. PF's own unhandled transport-generated 404/405/413 responses remain those of the pinned language Web server.

### PooriaDB integration limits

The framework binding owns a bounded set of embedded handles, maps Nil/Bool/Int/finite Num/Text values, returns bounded row maps, translates C errors to catchable POORIA database errors, and exposes transactions and verification. Before calling the engine, the `query` guard checks that the first keyword is `SELECT` (skipping leading whitespace/comments), so passing a mutation cannot execute before rejection; `execute` rejects SELECT. The engine's own SQL parser still determines which syntax is actually supported. The engine still has a limited SQL subset, embedded handles are not thread-safe, and one writer process per file is assumed. The framework's 3400-byte JSON document limit is deliberately retained for now. The binding is not a POORIA-language upstream API and is not an ecosystem SQLite backend. PooriaDB remains explicitly experimental; do not present it as production-ready.

## Integration decision and safeguards

1. Use the language project's `Web`/`API` for the HTTP/API layer and the framework's POORIA `PooriaDB` wrapper as its current SQL persistence backend. Keep the built-in language key-value `DB` accurately distinguished.
2. Keep the optional SQLite code under `src/` labeled as the older PF compatibility adapter. It is neither the ecosystem's `Database` module nor the PooriaDB binding.
3. Build PooriaDB from the pinned upstream source instead of copying/reimplementing its engine. The POORIA bridge is intentionally narrow and covered by native-to-POORIA and end-to-end API tests.
4. Keep capability and deployment statements experimental. Expand engine/durability claims only after independent compatibility, crash/recovery, concurrency, and security validation; this integration does not supply those guarantees.

## Validation performed for this audit

- Inspected the pinned language modules and their database/API guides, the ecosystem `lib/Database.pooria`, `lib/App.pooria`, backend interface and `ext/db_ext.c`, and PooriaDB's public header and transaction implementation.
- Built the ecosystem repository successfully with its default SQLite/TLS configuration. This was a build check, not its full test suite.
- Ran PooriaDB's `make test`: smoke reported **60 checks, 0 failures**; recovery, server authentication/permissions, backup, and locking tests passed.
- The framework pins and builds PooriaDB, runs native binding tests (including under GC stress), exercises SQL-backed Store rollback/reopen behavior, and drives its own HTTP CRUD integration across process restart. Separately, `tests/framework_ecosystem_api_integration.py` starts the built ecosystem service and verifies PF's outbound HTTP client against its live API. This does not validate ecosystem `App`/database module imports, the whole ecosystem test suite, or PooriaDB production readiness.
