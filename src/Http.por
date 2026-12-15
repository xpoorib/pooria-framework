# Synchronous, one-request-per-connection HTTP/1.1 server on PF's native socket edge.
use "Native".
use "Router".
use "Response".
use Strings.
use Collections.

type Server { listener as Int, routes as List[Any] }

function listen(host as Text, port as Int, routes as List[Any]) as Server
  let fd be Native.pf_http_listen(host, port).
  return Server{listener: fd, routes: routes}.
end

function port(server as Server) as Int
  return Native.pf_http_port(server.listener).
end

function header(request as Map[Text, Any], name as Text) as Any
  let headers as Map[Text, Any] be request["headers"].
  let key as Text be Strings.lower(name).
  if Collections.has(headers, key) then
    return headers[key].
  end
  return nil.
end

function json_body(request as Map[Text, Any]) as Any
  return Native.pf_json_parse(request["body"]).
end

function serve_one(server as Server) as Void
  let client as Int be -1.
  attempt
    let request as Map[Text, Any] be Native.pf_http_accept(server.listener).
    set client to request["client_fd"].
    let response as Response be Response.status(404, "Not Found").
    let result be Router.dispatch(server.routes, request).
    if result != nil then
      set response to result.
    end
    Native.pf_http_send(client, response.status, response.headers, response.body).
    Native.pf_http_close(client).
  rescue problem as Error
    if client >= 0 then
      let failure as Response be Response.status(500, "Internal Server Error").
      attempt
        Native.pf_http_send(client, failure.status, failure.headers, failure.body).
      rescue send_error as Error
        print("PF: failed to send error response").
      end
      Native.pf_http_close(client).
    end
    print("PF HTTP request error: " + problem.message).
  end
end

# A count of zero means serve until the process is stopped; positive counts are
# useful for scripts, smoke checks and bounded integration tests.
function serve(server as Server, max_requests as Int) as Void
  let handled as Int be 0.
  while max_requests == 0 or handled < max_requests do
    serve_one(server).
    set handled to handled + 1.
  end
end

function close(server as Server) as Void
  Native.pf_http_close(server.listener).
end
