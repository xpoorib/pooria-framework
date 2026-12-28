# Outbound client for the REST service in xpoorib/pooria-ecosystem/api/.
# This is a real HTTP client over the pinned language HTTP module; it is
# separate from this framework's own server and Store APIs.
use Collections.
use Conversion.
use HTTP.
use JSON.
use Strings.

type Client { base_url as Text }

function connect(base_url as Text) as Client
  let base as Text be Strings.trim(base_url).
  if not Strings.starts_with(base, "http://") and not Strings.starts_with(base, "https://") then
    raise "PF ecosystem API: base URL must use http:// or https://".
  end
  if Strings.contains(base, "?") or Strings.contains(base, "#") or Strings.contains(base, " ") then
    raise "PF ecosystem API: base URL cannot include a query, fragment, or whitespace".
  end
  while Strings.ends_with(base, "/") do
    set base to Strings.slice(base, 0, Strings.length(base) - 1).
  end
  if base == "http:" or base == "https:" then
    raise "PF ecosystem API: base URL must include a host".
  end
  return Client{base_url: base}.
end

# Normalize the ecosystem API response into the public client shape:
# {ok, status, data, error}. A network/transport error is intentionally
# allowed to propagate as an HTTP error instead of masquerading as an API reply.
function decode(response as Map[Any, Any]) as Map[Any, Any]
  let status as Int be Conversion.expect_int(response["status"]).
  let body as Text be Conversion.expect_text(response["body"]).
  if body == "" then
    if status >= 200 and status < 300 then
      return {"ok": true, "status": status, "data": nil, "error": nil}.
    end
    return {"ok": false, "status": status, "data": nil,
            "error": {"code": "empty", "message": "HTTP " + to_text(status)}}.
  end

  let parsed as Any be nil.
  let valid_json as Bool be true.
  attempt
    set parsed to JSON.parse(body).
  rescue parse_error as Error
    set valid_json to false.
  end
  if not valid_json or type_of(parsed) != "Map" then
    return {"ok": false, "status": status, "data": nil,
            "error": {"code": "bad_response", "message": Strings.slice(body, 0, 200)}}.
  end
  let envelope as Map[Any, Any] be Conversion.expect_map(parsed).
  if not Collections.has(envelope, "ok") then
    return {"ok": false, "status": status, "data": nil,
            "error": {"code": "bad_response", "message": "envelope without 'ok' field"}}.
  end
  let ok as Bool be envelope["ok"] == true.
  let data as Any be nil.
  let error as Any be nil.
  if Collections.has(envelope, "data") then
    set data to envelope["data"].
  end
  if Collections.has(envelope, "error") then
    set error to envelope["error"].
  end
  return {"ok": ok, "status": status, "data": data, "error": error}.
end

function call(client as Client, method as Text, path as Text, payload as Any, send_body as Bool) as Map[Any, Any]
  let headers as Map[Any, Any] be {"Accept": "application/json"}.
  let body as Text be "".
  if send_body then
    set headers["Content-Type"] to "application/json".
    set body to JSON.stringify(payload).
  end
  let response as Map[Any, Any] be Conversion.expect_map(
    HTTP.http_request(method, client.base_url + path, headers, body, 30000)).
  return decode(response).
end

# ---- service information --------------------------------------------------

function health(client as Client) as Map[Any, Any]
  return call(client, "GET", "/api/health", nil, false).
end

function version(client as Client) as Map[Any, Any]
  return call(client, "GET", "/api/version", nil, false).
end

function modules(client as Client) as Map[Any, Any]
  return call(client, "GET", "/api/modules", nil, false).
end

# ---- programs CRUD --------------------------------------------------------

function list_programs(client as Client) as Map[Any, Any]
  return call(client, "GET", "/api/programs", nil, false).
end

function save_program(client as Client, name as Text, source as Text) as Map[Any, Any]
  return call(client, "POST", "/api/programs", {"name": name, "source": source}, true).
end

function get_program(client as Client, id as Int) as Map[Any, Any]
  return call(client, "GET", "/api/programs/" + to_text(id), nil, false).
end

function update_program(client as Client, id as Int, fields as Map[Any, Any]) as Map[Any, Any]
  return call(client, "PUT", "/api/programs/" + to_text(id), fields, true).
end

function delete_program(client as Client, id as Int) as Map[Any, Any]
  return call(client, "DELETE", "/api/programs/" + to_text(id), nil, false).
end

# ---- compiler jobs --------------------------------------------------------

function check_source(client as Client, source as Text) as Map[Any, Any]
  return call(client, "POST", "/api/check", {"source": source}, true).
end

function run_program(client as Client, id as Int) as Map[Any, Any]
  return call(client, "POST", "/api/programs/" + to_text(id) + "/run", {}, true).
end

function run_program_opts(client as Client, id as Int, timeout_ms as Int) as Map[Any, Any]
  return call(client, "POST", "/api/programs/" + to_text(id) + "/run",
              {"timeout_ms": timeout_ms}, true).
end

function run_history(client as Client, id as Int) as Map[Any, Any]
  return call(client, "GET", "/api/programs/" + to_text(id) + "/runs", nil, false).
end
