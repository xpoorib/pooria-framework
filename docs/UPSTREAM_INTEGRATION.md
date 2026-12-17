# Upstream project boundaries and integration decision

**Audit snapshot:** 2026-12-15. This is a source-level compatibility assessment, not a claim that the three upstream projects are interchangeable or that cross-project integration has been tested.

## Projects and responsibilities

| Project | Audited source | What it supplies | What it does not mean here |
|---|---|---|---|
| [`pooria-language`](https://github.com/xpoorib/pooria-language) | Pinned by this repository at `9260570e54ee33f0b5b4c603da2542628b23750c` | POORIA compiler/runtime and standard-library `Web`, `API`, and `DB` modules. `DB` is persistent page-backed key/value storage with transactions and locking. | `DB` is not SQL, SQLite, or the separately maintained PooriaDB engine. Its own database guide explicitly describes it as not a production DBMS. |
| [`pooria-ecosystem`](https://github.com/xpoorib/pooria-ecosystem) | Audited HEAD `cd843e7a8989e8cdd5afe5d57338befd2a2b2b91` | A separate POORIA distribution with its own `App`, `Web`, `Database`, and native extensions. Its `Database` module offers SQL, prepared statements, transactions, and migrations over SQLite; `App` composes that stack with Web and Crypto. | Ecosystem `App`/`Web`/`Database` are not the language project's `API` module or its built-in `DB`. The ecosystem's Database is not currently backed by PooriaDB. |
| [`pooria-db`](https://github.com/xpoorib/pooria-db) | Audited HEAD `d0640e66e06a90c3f00e75f7cc6b3b77adc702b7` | Experimental native C SQL engine with a public C API, page storage, B+ trees, WAL, and a documented subset of SQL. | It is not the language `DB`, not ecosystem SQLite, and does not currently provide the POORIA binding this framework would need. Its own README says it is not production-ready. |
| This framework | Current branch source | POORIA modules that add configuration/bootstrap, named JSON document collections, and schema-driven CRUD resources over the language project's `Web`/`API`/`DB`. | It does not claim to implement SQL, a relational ORM, or a PooriaDB binding. |

## Compatibility findings

### Language stack → this framework: current, tested integration

`framework/Store.por` uses the language `DB` module directly. It adds namespaced JSON records, stable integer IDs, collection CRUD, and ordered listing. `framework/Resources.por` builds routes with the language `Web`/`API` modules. This is the supported execution path for the current framework API; see [`FRAMEWORK_IMPLEMENTATION.md`](FRAMEWORK_IMPLEMENTATION.md) and the framework integration tests.

### Ecosystem → this framework: related, but not a drop-in dependency

The ecosystem contains an overlapping application framework and a SQL API, but its modules are part of a different compiler/runtime distribution. This repository's build pins the language project, and no cross-build or module-compatibility test establishes that ecosystem modules can be imported here. In addition, ecosystem's `Database` native extension currently selects `db_backend_sqlite()` directly throughout `ext/db_ext.c`; `ext/db_backend.h` is an internal backend interface, not an already available external driver hook. Treating ecosystem `App` as a replacement for the language `API`, or assuming its SQL `Database` is present in the language runtime, would be inaccurate.

If a supported SQL application path is later required, first choose and pin one execution distribution. Then integrate through that distribution's public POORIA modules and exercise build, API, and storage tests together. Do not copy ecosystem modules into this repository or describe their features as current framework capabilities without that compatibility work.

### PooriaDB → language/ecosystem: no direct framework adapter yet

PooriaDB exposes a C API (`pdb_open`, parameterized `pdb_exec_params`/`pdb_query_params`, transactions, result values), but there is no POORIA native bridge in its repository or in this framework. A binding must own handle lifetime, map POORIA values/results, translate errors, and be wired into an actual POORIA build. The ecosystem backend contract also has SQLite-specific assumptions in its extension implementation and query helpers; plugging PooriaDB into the current framework is not just a DSN change.

There are semantic questions to settle before treating PooriaDB as a backend: the engine documents a limited SQL subset, embedded handles are not thread-safe, one writer process per file is assumed, and some operations/catalog behavior must match what the ecosystem's SQLite-oriented migrations and schema helpers expect. The engine is explicitly experimental. Do not expose it as a production or drop-in replacement based only on the existence of a C API.

## Decision for this repository

1. Keep the current framework's primary path on the pinned language `Web`/`API`/`DB` modules. Preserve the explicit key/value-versus-SQL wording in user-facing docs.
2. Keep the optional SQLite code under `src/` labeled as the older PF compatibility adapter. It is neither the ecosystem's `Database` module nor a PooriaDB adapter.
3. Do not add PooriaDB C glue or claim ecosystem integration until a concrete supported host distribution, value/error/lifecycle contract, and end-to-end test target are selected. This avoids duplicating an upstream app/database stack and avoids silently changing persistence semantics.
4. Revisit a PooriaDB adapter only as a separately scoped experimental integration after an upstream POORIA binding or a deliberate native-extension target exists, and only after its compatibility, failure, and durability limits are tested and documented.

## Validation performed for this audit

- Inspected the pinned language modules and their database/API guides, the ecosystem `lib/Database.por`, `lib/App.por`, backend interface and `ext/db_ext.c`, and PooriaDB's public header and transaction implementation.
- Built the ecosystem repository successfully with its default SQLite/TLS configuration. This was a build check, not its full test suite.
- Ran PooriaDB's `make test`: smoke reported **60 checks, 0 failures**; recovery, server authentication/permissions, backup, and locking tests passed.
- The framework's own current and compatibility test results are recorded in [`STATUS.md`](STATUS.md); this assessment does not extend those results to either separate upstream project.
