# Native bridge declarations for the separately maintained PooriaDB engine.
native pf_pooriadb_open(path as Text) as Int.
native pf_pooriadb_close(connection as Int) as Void.
native pf_pooriadb_query(connection as Int, sql as Text, params as List[Any]) as List[Any].
native pf_pooriadb_execute(connection as Int, sql as Text, params as List[Any]) as Map[Text, Any].
native pf_pooriadb_begin(connection as Int) as Void.
native pf_pooriadb_commit(connection as Int) as Void.
native pf_pooriadb_rollback(connection as Int) as Void.
native pf_pooriadb_in_transaction(connection as Int) as Bool.
native pf_pooriadb_verify(connection as Int) as Bool.
native pf_pooriadb_version() as Text.
