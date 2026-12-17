# End-to-end checks for the POORIA binding to the pinned PooriaDB engine.
use Collections.
use Conversion.
use Files.
use "../framework/PooriaDB".

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "PooriaDB binding test failed: " + message.
  end
end

let path as Text be Files.temp_file().
Files.remove(path).
let db as Int be PooriaDB.open(path).
let second_open_rejected as Bool be false.
attempt
  let competing as Int be PooriaDB.open(path).
  PooriaDB.close(competing).
rescue problem as Error
  set second_open_rejected to true.
end
check(second_open_rejected, "engine enforces its single-open file lock").
check(PooriaDB.version() != "", "engine version is exposed").
PooriaDB.execute(db,
  "CREATE TABLE sample (id INTEGER PRIMARY KEY, label TEXT NOT NULL, amount NUM, enabled BOOL, note TEXT)", []).
PooriaDB.execute(db,
  "INSERT INTO sample (id, label, amount, enabled, note) VALUES (?, ?, ?, ?, ?)",
  [1, "bound ' text ?", 12.5, true, "present note"]).
let rows as List[Any] be PooriaDB.query(db,
  "SELECT id, label, amount, enabled, note FROM sample WHERE id = ?", [1]).
check(len(rows) == 1, "parameterized SELECT returns one row").
let row as Map[Any, Any] be Conversion.expect_map(rows[0]).
check(row["id"] == 1 and row["label"] == "bound ' text ?", "Int and Text values round-trip bound").
check(row["amount"] == 12.5 and row["enabled"] == true and row["note"] == "present note", "Num, Bool and Text values round-trip").
let spaced_select as List[Any] be PooriaDB.query(db,
  "  SELECT id FROM sample WHERE id = ?", [1]).
check(len(spaced_select) == 1, "leading SQL whitespace is handled by the binding").
let null_rows as List[Any] be PooriaDB.query(db, "SELECT id FROM sample WHERE id = ?", [nil]).
check(len(null_rows) == 0, "Nil parameters are accepted by the binding").

let rolled_back as Bool be false.
attempt
  PooriaDB.transaction(db, function() as Any
    PooriaDB.execute(db,
      "INSERT INTO sample (id, label) VALUES (?, ?)", [2, "rolled back"]).
    raise "intentional transaction abort".
  end).
rescue problem as Error
  set rolled_back to true.
end
check(rolled_back, "transaction rethrows application errors").
check(not PooriaDB.in_transaction(db), "transaction error leaves no active transaction").
check(len(PooriaDB.query(db, "SELECT id FROM sample WHERE id = ?", [2])) == 0,
  "rollback removes partial writes").
let statement_error_handled as Bool be false.
attempt
  PooriaDB.transaction(db, function() as Any
    PooriaDB.execute(db,
      "INSERT INTO missing_table (id) VALUES (?)", [1]).
    return nil.
  end).
rescue problem as Error
  set statement_error_handled to true.
end
check(statement_error_handled and not PooriaDB.in_transaction(db),
  "engine-aborted statement errors are rethrown without a masking rollback error").
check(len(PooriaDB.query(db, "SELECT id FROM sample", [])) == 1,
  "failed constraint does not change committed data").

let bad_sql_rejected as Bool be false.
attempt
  PooriaDB.query(db, "SELECT id FROM sample; DELETE FROM sample", []).
rescue problem as Error
  set bad_sql_rejected to true.
end
check(bad_sql_rejected, "multiple statements are rejected by query API").
check(len(PooriaDB.query(db, "SELECT id FROM sample", [])) == 1,
  "rejected multi-statement input did not mutate the table").
let wrong_api_rejected as Bool be false.
attempt
  PooriaDB.query(db, "/* not a query */ INSERT INTO sample (id, label) VALUES (?, ?)", [3, "must not execute"]).
rescue problem as Error
  set wrong_api_rejected to true.
end
check(wrong_api_rejected and len(PooriaDB.query(db, "SELECT id FROM sample WHERE id = ?", [3])) == 0,
  "query rejects mutations before execution").
check(PooriaDB.verify(db), "engine structural verification passes").
PooriaDB.close(db).

let reopened as Int be PooriaDB.open(path).
check(len(PooriaDB.query(reopened, "SELECT id FROM sample WHERE id = ?", [1])) == 1,
  "committed rows survive close and reopen").
PooriaDB.close(reopened).
Files.remove(path).
print("POORIA PooriaDB binding tests passed").
