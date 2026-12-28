# Database and persistence

## Current framework database: PooriaDB

The current framework's `Store` uses the separately maintained [`pooria-db`](https://github.com/xpoorib/pooria-db) SQL engine through the POORIA module `framework/PooriaDB.pooria` and its native bridge `runtime/pf_pooriadb.c`. `tools/build.sh` fetches a pinned upstream revision and links the engine's static library; the native adapter does not copy or reimplement the database engine.

The API layer remains POORIA: application resource routes use POORIA `Web` and `API`, while collection operations are POORIA code using parameterized SQL through `PooriaDB`. Collection documents are JSON text rows in `pf_records`; per-collection monotonically increasing identifiers live in `pf_sequences`. `Store` rejects collection names outside its strict identifier pattern, keeps user values in `?` parameters, and bounds serialized documents at 3400 UTF-8 bytes. Schema names in the framework's own SQL statements are static.

The binding supports embedded open/close, `SELECT` returning maps, non-SELECT single-statement execution, positional bindings (Nil, Bool, Int, finite Num, Text), transactions, `in_transaction`, engine verification, and version reporting. A basic POORIA use looks like:

```pooria
use "./framework/PooriaDB".

let db as Int be PooriaDB.open("./demo.pdb").
PooriaDB.execute(db, "CREATE TABLE notes (id INTEGER PRIMARY KEY, body TEXT)", []).
PooriaDB.execute(db, "INSERT INTO notes (id, body) VALUES (?, ?)", [1, "hello"]).
let rows as List[Any] be PooriaDB.query(db, "SELECT id, body FROM notes WHERE id = ?", [1]).
PooriaDB.close(db).
```

It intentionally does not claim complete SQL-standard coverage, SQL migrations, an ORM, prepared-statement handles, multiple backend support, network access, or production readiness. Unsupported SQL is reported by the upstream engine. Query result rows/cells and SQL sizes also have native safety bounds; see the constants in `runtime/pf_pooriadb.c`.

**Experimental status and operational limits:** the upstream PooriaDB README explicitly says it is not production-ready. Its embedded handles are not thread-safe and an exclusive nonblocking advisory lock allows one cooperating writer process per database file. Durability/recovery, concurrency, corruption handling, and security guarantees have not been independently established by this framework. The framework's HTTP server is also synchronous and sequential. Keep the service on a trusted local boundary and do not claim production storage guarantees. The framework database file format is now PooriaDB; there is no automatic migration from files made by the language project's previous key-value `DB` Store.

For an example run `./tools/build.sh`, then:

```sh
PF_DATABASE=./items.pdb PF_PORT=8080 ./bin/pooria serve examples/framework-api/server.pooria
```

The end-to-end tests `tests/framework_pooriadb.pooria`, `tests/framework_store.pooria`, and `tests/framework_api_integration.py` exercise the bridge, collections, API routes, and persistence across restarts.

## Distinct upstream databases

- The language project's built-in `DB` is a separate persistent page-backed **key/value** module. It is not SQL and is no longer the current framework `Store` backend.
- `pooria-ecosystem` supplies its own SQLite-backed `Database` module within a separate compiler/runtime distribution. That module is not this binding, and PooriaDB has not been wired into its backend vtable.
- The older PF API under `src/Database.pooria`, `src/Migrations.pooria`, and `src/QueryBuilder.pooria` still uses a separate SQLite prepared-statement adapter in `runtime/pf_database.c` and is covered by the legacy compiler tests. It is not used by the current framework's `Store`.

See [`docs/UPSTREAM_INTEGRATION.md`](docs/UPSTREAM_INTEGRATION.md) for the project-by-project audit and [`docs/FRAMEWORK_IMPLEMENTATION.md`](docs/FRAMEWORK_IMPLEMENTATION.md) for framework behavior.
