# Named JSON document collections over the dedicated PooriaDB SQL engine.
# SQL values are parameter-bound through framework/PooriaDB.por; identifiers
# are static framework schema names. The storage engine remains experimental.
use Binary.
use Collections.
use Conversion.
use JSON.
use Strings.
use "PooriaDB".

type Store { db as Int }
type Collection { db as Int, name as Text }

function open(path as Text) as Store
  let connection be PooriaDB.open(path).
  attempt
    PooriaDB.execute(connection,
      "CREATE TABLE IF NOT EXISTS pf_records (collection TEXT NOT NULL, id INTEGER NOT NULL, body TEXT NOT NULL, PRIMARY KEY (collection, id))", []).
    PooriaDB.execute(connection,
      "CREATE TABLE IF NOT EXISTS pf_sequences (collection TEXT PRIMARY KEY, last_id INTEGER NOT NULL)", []).
    return Store{db: connection}.
  rescue problem as Error
    PooriaDB.close(connection).
    raise problem.
  end
end

function close(store as Store) as Void
  PooriaDB.close(store.db).
end

function valid_name(name as Text) as Bool
  let n as Int be Strings.length(name).
  if n < 1 or n > 64 then
    return false.
  end
  let i as Int be 0.
  while i < n do
    let code as Int be Strings.ord(Strings.slice(name, i, i + 1)).
    let alpha as Bool be (code >= 65 and code <= 90) or (code >= 97 and code <= 122).
    let digit as Bool be code >= 48 and code <= 57.
    if i == 0 then
      if not alpha and code != 95 then
        return false.
      end
    else if not alpha and not digit and code != 95 and code != 45 then
      return false.
    end
    set i to i + 1.
  end
  return true.
end

function collection(store as Store, name as Text) as Collection
  if not valid_name(name) then
    raise "PF store: collection name must match [A-Za-z_][A-Za-z0-9_-]{0,63}".
  end
  return Collection{db: store.db, name: name}.
end

function next_id(collection as Collection) as Int
  let rows as List[Any] be PooriaDB.query(collection.db,
    "SELECT last_id FROM pf_sequences WHERE collection = ?", [collection.name]).
  let id as Int be 1.
  if len(rows) > 0 then
    let row as Map[Any, Any] be Conversion.expect_map(rows[0]).
    let previous as Int be Conversion.expect_int(row["last_id"]).
    if previous < 1 or previous >= 2147483646 then
      raise "PF store: collection ID space is exhausted or corrupt".
    end
    set id to previous + 1.
    PooriaDB.execute(collection.db,
      "UPDATE pf_sequences SET last_id = ? WHERE collection = ?", [id, collection.name]).
  else
    PooriaDB.execute(collection.db,
      "INSERT INTO pf_sequences (collection, last_id) VALUES (?, ?)", [collection.name, id]).
  end
  return id.
end

function get(collection as Collection, id as Int) as Any
  if id < 1 then
    return nil.
  end
  let rows as List[Any] be PooriaDB.query(collection.db,
    "SELECT body FROM pf_records WHERE collection = ? AND id = ?", [collection.name, id]).
  if len(rows) == 0 then
    return nil.
  end
  let row as Map[Any, Any] be Conversion.expect_map(rows[0]).
  return JSON.parse(Conversion.expect_text(row["body"])).
end

function list(collection as Collection) as List[Any]
  let rows as List[Any] be PooriaDB.query(collection.db,
    "SELECT id, body FROM pf_records WHERE collection = ? ORDER BY id ASC", [collection.name]).
  let documents as List[Any] be [].
  for row_value in rows do
    let row as Map[Any, Any] be Conversion.expect_map(row_value).
    let document as Any be JSON.parse(Conversion.expect_text(row["body"])).
    Collections.push(documents, document).
  end
  return documents.
end

function create(collection as Collection, document as Map[Any, Any]) as Any
  if Collections.has(document, "id") then
    raise "PF store: id is server-assigned and cannot be supplied".
  end
  return PooriaDB.transaction(collection.db, function() as Any
    let id as Int be next_id(collection).
    let record as Map[Any, Any] be {"id": id}.
    for key in Collections.keys(document) do
      set record[key] to document[key].
    end
    let body as Text be JSON.stringify(record).
    if len(Binary.str_bytes(body)) > 3400 then
      raise "PF store: encoded record exceeds the current 3400-byte document limit".
    end
    PooriaDB.execute(collection.db,
      "INSERT INTO pf_records (collection, id, body) VALUES (?, ?, ?)",
      [collection.name, id, body]).
    return record.
  end).
end

function replace(collection as Collection, id as Int, document as Map[Any, Any]) as Any
  if id < 1 or get(collection, id) == nil then
    return nil.
  end
  if Collections.has(document, "id") then
    raise "PF store: id is server-assigned and cannot be supplied".
  end
  let record as Map[Any, Any] be {"id": id}.
  for key in Collections.keys(document) do
    set record[key] to document[key].
  end
  let body as Text be JSON.stringify(record).
  if len(Binary.str_bytes(body)) > 3400 then
    raise "PF store: encoded record exceeds the current 3400-byte document limit".
  end
  PooriaDB.transaction(collection.db, function() as Any
    PooriaDB.execute(collection.db,
      "UPDATE pf_records SET body = ? WHERE collection = ? AND id = ?",
      [body, collection.name, id]).
    return nil.
  end).
  return record.
end

function delete(collection as Collection, id as Int) as Bool
  if id < 1 or get(collection, id) == nil then
    return false.
  end
  PooriaDB.transaction(collection.db, function() as Any
    PooriaDB.execute(collection.db,
      "DELETE FROM pf_records WHERE collection = ? AND id = ?",
      [collection.name, id]).
    return nil.
  end).
  return true.
end
