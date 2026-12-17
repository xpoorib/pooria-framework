# Stable POORIA-facing declarations for PF's small runtime host boundary.
# Application and framework policy stays in POORIA modules.
native pf_json_parse(raw as Text) as Any.
native pf_json_stringify(value as Any) as Text.
native pf_url_encode(raw as Text) as Text.
native pf_url_decode(raw as Text) as Text.
native pf_path_decode(raw as Text) as Text.
native pf_random_token(entropy_bytes as Int) as Text.
native pf_constant_time_equal(a as Text, b as Text) as Bool.
native pf_base64_encode(raw as Text) as Text.
native pf_base64_decode(raw as Text) as Text.
native pf_http_listen(host as Text, port as Int) as Int.
native pf_http_port(listener as Int) as Int.
native pf_http_accept(listener as Int) as Map[Text, Any].
native pf_http_send(client as Int, status as Int, headers as List[Text], body as Text).
native pf_http_close(fd as Int).
native pf_socket_close(fd as Int).
native pf_mkdir_p(path as Text).
native pf_remove_tree(path as Text).
native pf_copy_file(source as Text, destination as Text).
native pf_absolute(path as Text) as Text.
native pf_env(name as Text) as Any.
native pf_args() as List[Text].
native pf_exec(command as List[Text]) as Map[Text, Any].
native pf_db_open(path as Text, busy_timeout_ms as Int) as Int.
native pf_db_close(connection as Int).
native pf_db_execute(connection as Int, sql as Text, params as List[Any]) as Map[Text, Any].
native pf_db_query(connection as Int, sql as Text, params as List[Any]) as List[Any].
native pf_db_script(connection as Int, trusted_sql as Text).
native pf_db_version() as Int.
native pf_password_hash(password as Text) as Text.
native pf_password_verify(password as Text, encoded_hash as Text) as Bool.
