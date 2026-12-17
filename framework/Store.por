# Small persistent JSON-record store over POORIA's real DB module.
# DB is a single-process key/value store with WAL, exclusive file locks,
# atomic transactions, and no SQL/query/secondary-index abstraction.
use DB.
use Binary.
use Collections.
use Conversion.
use JSON.
use Strings.

type Store { db as Db }

function open(path as Text) as Store
  return Store{db: DB.open(path)}.
end

function close(store as Store) as Void
  DB.close(store.db).
end

function next_id(store as Store) as Int
  let stored as List[Any] be DB.get(store.db, "__pf/items/sequence").
  if Conversion.expect_int(stored[0]) == 0 then
    return 1.
  end
  if Conversion.expect_int(stored[0]) != 1 then
    raise "PF store: sequence record is corrupt".
  end
  let bytes as List[Any] be Conversion.expect_list(stored[1]).
  if len(bytes) != 4 then
    raise "PF store: sequence record has invalid length".
  end
  return Binary.decode_int(bytes, 0, 4, false, true) + 1.
end

function get(store as Store, id as Int) as Any
  if id < 1 then
    return nil.
  end
  let result as List[Any] be DB.get(store.db, "__pf/items/" + to_text(id)).
  if Conversion.expect_int(result[0]) == 0 then
    return nil.
  end
  if Conversion.expect_int(result[0]) != 1 then
    raise "PF store: item record is corrupt".
  end
  return JSON.parse(Binary.bytes_str(Conversion.expect_list(result[1]))).
end

function list(store as Store) as List[Any]
  let items as List[Any] be [].
  for key_value in DB.keys(store.db) do
    let key as Text be Conversion.expect_text(key_value).
    if Strings.starts_with(key, "__pf/items/") and key != "__pf/items/sequence" then
      let record as List[Any] be DB.get(store.db, key).
      if Conversion.expect_int(record[0]) == 1 then
        Collections.push(items, JSON.parse(Binary.bytes_str(Conversion.expect_list(record[1])))).
      end
    end
  end
  return items.
end

function create(store as Store, document as Map[Any, Any]) as Any
  let id as Int be next_id(store).
  let record as Map[Any, Any] be {"id": id, "name": document["name"], "description": document["description"]}.
  let encoded as List[Any] be Binary.str_bytes(JSON.stringify(record)).
  DB.begin(store.db).
  attempt
    if not DB.put(store.db, "__pf/items/" + to_text(id), encoded) then
      raise "PF store: item is too large for a database page".
    end
    if not DB.put(store.db, "__pf/items/sequence", Binary.encode_int(id, 4, false, true)) then
      raise "PF store: sequence record could not be written".
    end
    DB.commit(store.db).
  rescue problem as Error
    DB.rollback(store.db).
    raise problem.
  end
  return record.
end

function replace(store as Store, id as Int, document as Map[Any, Any]) as Any
  if get(store, id) == nil then
    return nil.
  end
  let record as Map[Any, Any] be {"id": id, "name": document["name"], "description": document["description"]}.
  let encoded as List[Any] be Binary.str_bytes(JSON.stringify(record)).
  DB.begin(store.db).
  attempt
    if not DB.put(store.db, "__pf/items/" + to_text(id), encoded) then
      raise "PF store: item is too large for a database page".
    end
    DB.commit(store.db).
  rescue problem as Error
    DB.rollback(store.db).
    raise problem.
  end
  return record.
end

function delete(store as Store, id as Int) as Bool
  if id < 1 or get(store, id) == nil then
    return false.
  end
  DB.begin(store.db).
  attempt
    let removed as Bool be DB.delete(store.db, "__pf/items/" + to_text(id)).
    DB.commit(store.db).
    return removed.
  rescue problem as Error
    DB.rollback(store.db).
    raise problem.
  end
end
