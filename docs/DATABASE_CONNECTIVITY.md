# Legacy SQLite database connectivity

This page documents the older PF `src/Database.pooria` compatibility adapter only. The current framework Store instead uses the pinned PooriaDB SQL engine through `framework/PooriaDB.pooria`; see [`../DATABASE.md`](../DATABASE.md).

## Capability status

- **SQLite connections: implemented and runtime-tested** through SQLite's C library via a small native boundary and `src/Database.pooria`.
- **Parameterized single-statement execution and typed row queries: implemented and integration-tested.** Supported values are Nil, Bool, Int, finite Num and Text; SQLite BLOBs are deliberately rejected on reads.
- **Transactions: implemented** (`begin` uses `BEGIN IMMEDIATE`; `commit` / `rollback` propagate SQLite errors).
- **Transactional migrations: implemented and integration-tested** in `src/Migrations.pooria`. `up` / `down` scripts are explicitly trusted application-owned SQL, executed as an atomic transaction with the version row.
- **Query builder: implemented and integration-tested** in `src/QueryBuilder.pooria`; identifiers and operators are validated and values remain bound.
- **Other SQL backends, connection pools, async queries, streaming cursors, BLOB values, ORM relations and automatic schema diffing: not implemented.**

## Example

```por
use "../src/Database".

let db be Database.connect("app.sqlite").
Database.execute(db, "CREATE TABLE IF NOT EXISTS users (id INTEGER PRIMARY KEY, email TEXT NOT NULL UNIQUE)", []).
Database.execute(db, "INSERT INTO users(email) VALUES (?)", ["ada@example.invalid"]).
let user as Map[Text, Any] be Database.fetch_one(db, "SELECT id, email FROM users WHERE email = ?", ["ada@example.invalid"]).
Database.close(db).
```

Never interpolate request/user values into SQL. `Database.execute` and `Database.query` accept exactly one prepared statement plus an explicit parameter list. `Database.execute_trusted_script` is for application-owned migrations/schema only; it intentionally has no binding interface and permits multiple SQL statements. The library's query and row-result sizes are bounded by native guards (SQL 1 MiB, 100,000 rows, 256 columns, 4 KiB per column name, 16 MiB per cell and 64 MiB total selected text/name bytes).

## Build dependencies

A usable SQLite shared library and OpenSSL `libcrypto` with `EVP_PBE_scrypt` are required to build the PF executable. `tools/detect-native-libs.sh` probes linkability and uses standard `-lsqlite3 -lcrypto` names where available; in this Linux environment it falls back to versioned system sonames. Set `PF_NATIVE_LIBS` when linking against nonstandard library names. The vendored-in-PF minimal declarations in `runtime/pf_sqlite_api.h` avoid depending on development headers, but **do not bundle either native library**. The system SQLite library is loaded dynamically by the operating system.

`tests/sqlite.pooria` exercises actual system SQLite in an in-memory database, including query binding, injection-shaped data, transactions, migrations, DDL rollback and failure cases. Run `./tests/run.sh` for the full suite.
