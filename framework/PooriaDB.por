# POORIA-language API for the separate PooriaDB SQL engine.
# This is an experimental embedded binding; see docs/DATABASE.md for limits.
use Conversion.
use "PooriaDBNative".

type Execution { statement_kind as Int, rows as Int }

function open(path as Text) as Int
  if path == "" then
    raise "PooriaDB: database path cannot be empty".
  end
  return PooriaDBNative.pf_pooriadb_open(path).
end

function close(connection as Int) as Void
  if connection > 0 then
    PooriaDBNative.pf_pooriadb_close(connection).
  end
end

# Execute exactly one SELECT with positional ? bindings; rows are maps keyed
# by column name. Supported values are Nil, Bool, Int, finite Num, and Text.
function query(connection as Int, sql as Text, params as List[Any]) as List[Any]
  return PooriaDBNative.pf_pooriadb_query(connection, sql, params).
end

# Execute exactly one non-SELECT statement with positional ? bindings.
# `rows` is the engine's result-row count, not a portable affected-row count.
function execute(connection as Int, sql as Text, params as List[Any]) as Execution
  let result as Map[Text, Any] be PooriaDBNative.pf_pooriadb_execute(connection, sql, params).
  return Execution{statement_kind: Conversion.expect_int(result["statement_kind"]), rows: Conversion.expect_int(result["rows"])}.
end

function begin(connection as Int) as Void
  PooriaDBNative.pf_pooriadb_begin(connection).
end

function commit(connection as Int) as Void
  PooriaDBNative.pf_pooriadb_commit(connection).
end

function rollback(connection as Int) as Void
  PooriaDBNative.pf_pooriadb_rollback(connection).
end

function in_transaction(connection as Int) as Bool
  return PooriaDBNative.pf_pooriadb_in_transaction(connection).
end

# Commits on normal return. Rolls back an active transaction on an error and
# re-raises the original error if the statement itself already aborted it.
function transaction(connection as Int, body as Func) as Any
  begin(connection).
  attempt
    let result be body().
    commit(connection).
    return result.
  rescue problem as Error
    if in_transaction(connection) then
      rollback(connection).
    end
    raise problem.
  end
end

function verify(connection as Int) as Bool
  return PooriaDBNative.pf_pooriadb_verify(connection).
end

function version() as Text
  return PooriaDBNative.pf_pooriadb_version().
end
