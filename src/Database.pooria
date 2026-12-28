# SQLite adapter backed by the actual system SQLite library through PF's
# prepared-statement native boundary. All user values remain bound parameters.
use "Native".

type Connection { handle as Int }
type Execution { changes as Int, last_insert_id as Int }

function connect(path as Text) as Connection
  return Connection{handle: Native.pf_db_open(path, 5000)}.
end

function connect_with_timeout(path as Text, busy_timeout_ms as Int) as Connection
  return Connection{handle: Native.pf_db_open(path, busy_timeout_ms)}.
end

function close(connection as Connection) as Void
  Native.pf_db_close(connection.handle).
  set connection.handle to 0.
end

function execute(connection as Connection, sql as Text, params as List[Any]) as Execution
  let result as Map[Text, Any] be Native.pf_db_execute(connection.handle, sql, params).
  return Execution{changes: result["changes"], last_insert_id: result["last_insert_id"]}.
end

function query(connection as Connection, sql as Text, params as List[Any]) as List[Any]
  return Native.pf_db_query(connection.handle, sql, params).
end

function fetch_one(connection as Connection, sql as Text, params as List[Any]) as Any
  let rows be query(connection, sql, params).
  if len(rows) == 0 then
    return nil.
  end
  return rows[0].
end

function begin(connection as Connection) as Void
  Native.pf_db_script(connection.handle, "BEGIN IMMEDIATE").
end

function commit(connection as Connection) as Void
  Native.pf_db_script(connection.handle, "COMMIT").
end

function rollback(connection as Connection) as Void
  Native.pf_db_script(connection.handle, "ROLLBACK").
end

# Only use this for trusted application-owned schema/migration SQL. It accepts
# multiple statements and has no parameter-binding API; never pass user input.
function execute_trusted_script(connection as Connection, sql as Text) as Void
  Native.pf_db_script(connection.handle, sql).
end

function sqlite_version_number() as Int
  return Native.pf_db_version().
end
