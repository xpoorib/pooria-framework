# Transactional SQLite migration runner. Migration up/down scripts are trusted,
# application-owned schema text; values are never interpolated into SQL.
use Collections.
use "Database".

type MigrationResult { applied as Int }
type RollbackResult { rolled_back as Int }

function ensure_table(connection as Connection) as Void
  Database.execute_trusted_script(connection,
    "CREATE TABLE IF NOT EXISTS pf_migrations (name TEXT PRIMARY KEY NOT NULL, applied_at INTEGER NOT NULL DEFAULT (CAST(strftime('%s','now') AS INTEGER)))").
end

function applied(connection as Connection) as List[Any]
  ensure_table(connection).
  return Database.query(connection, "SELECT name FROM pf_migrations ORDER BY applied_at, rowid", []).
end

function rollback_safely(connection as Connection) as Void
  attempt
    Database.rollback(connection).
  rescue ignored as Error
    return.
  end
end

function migrate(connection as Connection, migrations as List[Any]) as MigrationResult
  ensure_table(connection).
  let existing be applied(connection).
  let done be {}.
  for row_value in existing do
    let row as Map[Text, Any] be row_value.
    set done[row["name"]] to true.
  end
  let count as Int be 0.
  for migration_value in migrations do
    let migration as Map[Text, Any] be migration_value.
    let name as Text be migration["name"].
    if len(name) == 0 or len(name) > 200 then
      raise "Migrations.migrate: migration name must be 1..200 characters.".
    end
    if not Collections.has(done, name) then
      let up as Text be migration["up"].
      Database.begin(connection).
      attempt
        Database.execute_trusted_script(connection, up).
        Database.execute(connection, "INSERT INTO pf_migrations(name) VALUES (?)", [name]).
        Database.commit(connection).
        set done[name] to true.
        set count to count + 1.
      rescue problem as Error
        rollback_safely(connection).
        raise problem.
      end
    end
  end
  return MigrationResult{applied: count}.
end

function rollback(connection as Connection, migrations as List[Any], count as Int) as RollbackResult
  if count < 0 then
    raise "Migrations.rollback: count must be non-negative.".
  end
  ensure_table(connection).
  let rolled as Int be 0.
  while rolled < count do
    let last_value as Any be Database.fetch_one(connection,
      "SELECT name FROM pf_migrations ORDER BY applied_at DESC, rowid DESC LIMIT 1", []).
    if last_value == nil then
      return RollbackResult{rolled_back: rolled}.
    end
    let last as Map[Text, Any] be last_value.
    let last_name as Text be last["name"].
    let found as Bool be false.
    let down as Text be "".
    for migration_value in migrations do
      let migration as Map[Text, Any] be migration_value.
      if migration["name"] == last_name then
        set found to true.
        set down to migration["down"].
      end
    end
    if not found then
      raise "Migrations.rollback: no down migration registered for '" + last_name + "'.".
    end
    Database.begin(connection).
    attempt
      if down != "" then
        Database.execute_trusted_script(connection, down).
      end
      Database.execute(connection, "DELETE FROM pf_migrations WHERE name = ?", [last_name]).
      Database.commit(connection).
      set rolled to rolled + 1.
    rescue problem as Error
      rollback_safely(connection).
      raise problem.
    end
  end
  return RollbackResult{rolled_back: rolled}.
end
