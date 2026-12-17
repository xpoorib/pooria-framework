# Database and persistence

The current framework integrates POORIA's official `DB` module through `framework/Store.por`. It is a persistent key/value store implemented in POORIA with page storage, hash index, write-ahead log, transactions, recovery and exclusive file locking. Framework resource documents are JSON-encoded values under namespaced keys. See [`docs/FRAMEWORK_IMPLEMENTATION.md`](docs/FRAMEWORK_IMPLEMENTATION.md) and the pinned language repository's `docs/DATABASE.md` for detailed format and limits.

**Important: this is not a relational DBMS.** There is no SQL, query planner, cursors, secondary indexes, ORM, or multi-writer concurrency. The current resource demo retrieves records by key and enumerates keys for its list route. The DB module holds an exclusive lock while open.

## Optional SQLite compatibility adapter

The earlier PF API remains in `src/Database.por`, `src/Migrations.por`, and `src/QueryBuilder.por`, backed by the actual host SQLite library through prepared statements in `runtime/pf_database.c`. Its integration tests run via `tests/legacy-run.sh` against the legacy compiler pin. This adapter is separate from the current `framework/Store.por` and should not be confused with the language's official key/value `DB` module. It requires host SQLite 3 and is not bundled.

The current framework example is `examples/framework-api/server.por`; it persists item records in the official KV DB and verifies restart persistence in `tests/framework_api_integration.py`.
