# Document collections over POORIA's persistent DB module.
# The language DB supplies page storage, WAL, transaction buffering, recovery,
# and exclusive process locks. This module adds namespaced JSON records, stable
# integer IDs, CRUD, and numeric-order listing; it is not SQL or an ORM.
use DB.
use Binary.
use Collections.
use Conversion.
use JSON.
use Strings.

type Store { db as Db }
type Collection { db as Db, name as Text }

function open(path as Text) as Store
  return Store{db: DB.open(path)}.
end

function close(store as Store) as Void
  DB.close(store.db).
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

function prefix(collection as Collection) as Text
  return "__pf/v1/" + collection.name + "/".
end

function sequence_key(collection as Collection) as Text
  return prefix(collection) + "sequence".
end

function record_prefix(collection as Collection) as Text
  return prefix(collection) + "records/".
end

function record_key(collection as Collection, id as Int) as Text
  return record_prefix(collection) + to_text(id).
end

function next_id(collection as Collection) as Int
  let stored as List[Any] be DB.get(collection.db, sequence_key(collection)).
  let status as Int be Conversion.expect_int(stored[0]).
  if status == 0 then
    return 1.
  end
  if status != 1 then
    raise "PF store: sequence record is corrupt".
  end
  let bytes as List[Any] be Conversion.expect_list(stored[1]).
  if len(bytes) != 4 then
    raise "PF store: sequence record has invalid length".
  end
  let previous as Int be Binary.decode_int(bytes, 0, 4, false, true).
  if previous < 1 or previous >= 2147483646 then
    raise "PF store: collection ID space is exhausted or corrupt".
  end
  return previous + 1.
end

function get(collection as Collection, id as Int) as Any
  if id < 1 then
    return nil.
  end
  let result as List[Any] be DB.get(collection.db, record_key(collection, id)).
  let status as Int be Conversion.expect_int(result[0]).
  if status == 0 then
    return nil.
  end
  if status != 1 then
    raise "PF store: record is corrupt".
  end
  return JSON.parse(Binary.bytes_str(Conversion.expect_list(result[1]))).
end

function list(collection as Collection) as List[Any]
  let ids as List[Any] be [].
  let namespaced as Text be record_prefix(collection).
  for candidate in DB.keys(collection.db) do
    let key as Text be Conversion.expect_text(candidate).
    if Strings.starts_with(key, namespaced) then
      let raw_id as Text be Strings.slice(key, Strings.length(namespaced), Strings.length(key)).
      let id as Int be 0.
      let valid as Bool be false.
      attempt
        set id to to_int(raw_id).
        set valid to true.
      rescue problem as Error
        set valid to false.
      end
      if valid and id > 0 and to_text(id) == raw_id then
        Collections.push(ids, id).
      end
    end
  end
  let ordered_ids as List[Any] be Collections.sort(ids).
  let documents as List[Any] be [].
  for id_value in ordered_ids do
    let id as Int be Conversion.expect_int(id_value).
    let document as Any be get(collection, id).
    if document == nil then
      raise "PF store: listed record disappeared or failed integrity validation".
    end
    Collections.push(documents, document).
  end
  return documents.
end

function create(collection as Collection, document as Map[Any, Any]) as Any
  if Collections.has(document, "id") then
    raise "PF store: id is server-assigned and cannot be supplied".
  end
  DB.begin(collection.db).
  attempt
    let id as Int be next_id(collection).
    let record as Map[Any, Any] be {"id": id}.
    for key in Collections.keys(document) do
      set record[key] to document[key].
    end
    let encoded as List[Any] be Binary.str_bytes(JSON.stringify(record)).
    if not DB.put(collection.db, record_key(collection, id), encoded) then
      raise "PF store: record is too large for a database page".
    end
    if not DB.put(collection.db, sequence_key(collection), Binary.encode_int(id, 4, false, true)) then
      raise "PF store: sequence record could not be written".
    end
    DB.commit(collection.db).
    return record.
  rescue problem as Error
    DB.rollback(collection.db).
    raise problem.
  end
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
  let encoded as List[Any] be Binary.str_bytes(JSON.stringify(record)).
  DB.begin(collection.db).
  attempt
    if not DB.put(collection.db, record_key(collection, id), encoded) then
      raise "PF store: record is too large for a database page".
    end
    DB.commit(collection.db).
    return record.
  rescue problem as Error
    DB.rollback(collection.db).
    raise problem.
  end
end

function delete(collection as Collection, id as Int) as Bool
  if id < 1 or get(collection, id) == nil then
    return false.
  end
  DB.begin(collection.db).
  attempt
    let removed as Bool be DB.delete(collection.db, record_key(collection, id)).
    DB.commit(collection.db).
    return removed.
  rescue problem as Error
    DB.rollback(collection.db).
    raise problem.
  end
end
