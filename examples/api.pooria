# Minimal JSON API implemented entirely in POORIA application code.
use "../src/Http".
use "../src/Router".
use "../src/Response".
use Collections.

function hello(request as Map[Text, Any], params as Map[Text, Any]) as Any
  let query as Map[Text, Any] be request["query"].
  let source as Text be "unspecified".
  if Collections.has(query, "source") then
    set source to query["source"].
  end
  return Response.json({"message": "Hello, " + to_text(params["name"]), "version": "v1", "source": source}).
end

function echo(request as Map[Text, Any], params as Map[Text, Any]) as Any
  return Response.json(Http.json_body(request)).
end

let routes be Router.create().
Router.get(routes, "/v1/hello/:name", hello).
Router.post(routes, "/v1/echo", echo).
let server be Http.listen("127.0.0.1", 18089, routes).
print("POORIA API listening on http://127.0.0.1:" + to_text(Http.port(server))).
Http.serve(server, 0).
