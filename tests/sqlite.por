# Actual SQLite integration tests through POORIA bindings, with no Python DB path.
use "../src/Database".
use "../src/Migrations".
use "../src/Native".
use Strings.

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "SQLite test failure: " + message.
  end
end

let db be Database.connect(":memory:").
check(Database.sqlite_version_number() >= 3000000, "linked SQLite version").
Database.execute(db, "CREATE TABLE users (id INTEGER PRIMARY KEY, email TEXT NOT NULL UNIQUE, age INTEGER); -- supported trailing comment", []).
let insert be Database.execute(db, "INSERT INTO users(email, age) VALUES (?, ?)", ["a@example.invalid", 37]).
check(insert.changes == 1, "INSERT changes").
check(insert.last_insert_id == 1, "insert ID").

let injection as Text be "x' OR 1=1 --".
Database.execute(db, "INSERT INTO users(email, age) VALUES (?, ?)", [injection, 9]).
let not_found as Any be Database.fetch_one(db, "SELECT id FROM users WHERE email = ?", ["x' OR 1=1 --' OR 1=1 --"]).
check(not_found == nil, "bound input is not executable SQL").
let row as Map[Text, Any] be Database.fetch_one(db, "SELECT id, email, age FROM users WHERE email = ?", [injection]).
check(row["email"] == injection and row["age"] == 9, "fetch-one typed result").
check(len(Database.query(db, "SELECT id FROM users ORDER BY id", [])) == 2, "fetch-all rows").
check(Native.pf_json_stringify(row) != "", "SQLite row is JSON data").
let typed as Map[Text, Any] be Database.fetch_one(db, "SELECT ? AS null_value, ? AS flag, ? AS decimal_value, ? AS nul_text", [nil, true, 3.5, "left" + Strings.chr(0) + "right"]).
check(typed["null_value"] == nil and typed["flag"] == 1, "Nil and Bool bind to SQLite values").
check(typed["decimal_value"] == 3.5 and typed["nul_text"] == "left" + Strings.chr(0) + "right", "Num and embedded-NUL Text round trip").
let blob_rejected as Bool be false.
attempt
  Database.query(db, "SELECT x'01' AS binary_value", []).
rescue problem as Error
  set blob_rejected to true.
end
check(blob_rejected, "unsupported BLOB result fails explicitly").
let nul_sql_rejected as Bool be false.
attempt
  Database.query(db, "SELECT 1" + Strings.chr(0) + " -- tail", []).
rescue problem as Error
  set nul_sql_rejected to true.
end
check(nul_sql_rejected, "embedded NUL in SQL is rejected").
let timeout_rejected as Bool be false.
attempt
  Native.pf_db_open(":memory:", 60001).
rescue problem as Error
  set timeout_rejected to true.
end
check(timeout_rejected, "invalid busy timeout is rejected").
let duplicate_rejected as Bool be false.
attempt
  Database.execute(db, "INSERT INTO users(email, age) VALUES (?, ?)", ["a@example.invalid", 37]).
rescue problem as Error
  set duplicate_rejected to true.
end
check(duplicate_rejected, "SQLite constraint errors propagate").

let mismatch_rejected as Bool be false.
attempt
  Database.query(db, "SELECT ?", []).
rescue problem as Error
  set mismatch_rejected to true.
end
check(mismatch_rejected, "binding count mismatch is an error").
let multiple_sql_rejected as Bool be false.
attempt
  Database.execute(db, "DELETE FROM users; DROP TABLE users", []).
rescue problem as Error
  set multiple_sql_rejected to true.
end
check(multiple_sql_rejected, "prepared calls reject multiple statements").
let query_as_execute_rejected as Bool be false.
attempt
  Database.execute(db, "SELECT 1", []).
rescue problem as Error
  set query_as_execute_rejected to true.
end
check(query_as_execute_rejected, "row-returning statement uses query API").

Database.begin(db).
Database.execute(db, "INSERT INTO users(email, age) VALUES (?, ?)", ["rollback@example.invalid", 12]).
Database.rollback(db).
check(Database.fetch_one(db, "SELECT id FROM users WHERE email = ?", ["rollback@example.invalid"]) == nil, "transaction rollback").
Database.begin(db).
Database.execute(db, "INSERT INTO users(email, age) VALUES (?, ?)", ["commit@example.invalid", 13]).
Database.commit(db).
check(Database.fetch_one(db, "SELECT id FROM users WHERE email = ?", ["commit@example.invalid"]) != nil, "transaction commit").

let migrations as List[Any] be [
  {"name": "001_create_notes", "up": "CREATE TABLE notes (id INTEGER PRIMARY KEY, body TEXT NOT NULL)", "down": "DROP TABLE notes"},
  {"name": "002_add_flag", "up": "ALTER TABLE notes ADD COLUMN active INTEGER NOT NULL DEFAULT 1", "down": "ALTER TABLE notes DROP COLUMN active"}
].
let migrated be Migrations.migrate(db, migrations).
check(migrated.applied == 2, "migrations apply exactly once").
check(Migrations.migrate(db, migrations).applied == 0, "migration idempotence").
Database.execute(db, "INSERT INTO notes(body) VALUES (?)", ["persisted safely"]).
let note as Map[Text, Any] be Database.fetch_one(db, "SELECT body FROM notes WHERE active = ?", [1]).
check(note["body"] == "persisted safely", "migrated schema query").
check(Migrations.rollback(db, migrations, 1).rolled_back == 1, "migration rollback count").
check(len(Database.query(db, "PRAGMA table_info(notes)", [])) == 2, "rollback removed latest column").

let failed_migration as Bool be false.
attempt
  Migrations.migrate(db, [{"name": "003_fail", "up": "CREATE TABLE partial_migration (x); THIS IS NOT SQL", "down": "DROP TABLE partial_migration"}]).
rescue problem as Error
  set failed_migration to true.
end
check(failed_migration, "migration SQL errors propagate").
check(Database.fetch_one(db, "SELECT name FROM sqlite_master WHERE type = ? AND name = ?", ["table", "partial_migration"]) == nil, "failed migration transaction rolled back DDL").

Database.close(db).
let closed_rejected as Bool be false.
attempt
  Database.query(db, "SELECT 1", []).
rescue problem as Error
  set closed_rejected to true.
end
check(closed_rejected, "closed connection handles are rejected").
print("SQLite integration tests passed").
