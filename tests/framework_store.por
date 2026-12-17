# Unit/integration checks for the framework's collection wrapper over POORIA DB.
use Conversion.
use Files.
use Strings.
use "../framework/Store".

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "Framework store test failed: " + message.
  end
end

let path as Text be Files.temp_file().
Files.remove(path).
let database be Store.open(path).
let documents be Store.collection(database, "documents_v1").
let invalid_name_rejected as Bool be false.
attempt
  Store.collection(database, "documents; DROP TABLE").
rescue problem as Error
  set invalid_name_rejected to true.
end
check(invalid_name_rejected, "collection names are validated").

let oversized as Map[Any, Any] be {"body": Strings.repeat("x", 5000)}.
let oversized_rejected as Bool be false.
attempt
  Store.create(documents, oversized).
rescue problem as Error
  set oversized_rejected to true.
end
check(oversized_rejected, "DB page overflow is reported").

let forged_id_rejected as Bool be false.
attempt
  Store.create(documents, {"id": 700, "body": "forged"}).
rescue problem as Error
  set forged_id_rejected to true.
end
check(forged_id_rejected, "IDs are server assigned").

let created as Map[Any, Any] be Conversion.expect_map(Store.create(documents, {"body": "safe"})).
check(created["id"] == 1, "failed writes roll back the sequence transactionally").
let other be Store.collection(database, "other").
let independent as Map[Any, Any] be Conversion.expect_map(Store.create(other, {"body": "other collection"})).
check(independent["id"] == 1, "each collection has an independent sequence").
check(len(Store.list(documents)) == 1 and len(Store.list(other)) == 1, "collection namespaces isolate data").

let updated as Map[Any, Any] be Conversion.expect_map(Store.replace(documents, 1, {"body": "updated"})).
check(updated["body"] == "updated", "replace persists a full document").
check(Store.delete(documents, 1), "delete removes existing record").
check(Store.get(documents, 1) == nil, "deleted record is absent").
Store.close(database).
print("POORIA Framework store tests passed").
