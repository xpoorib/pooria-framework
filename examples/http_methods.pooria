# Route a small, explicit set of HTTP methods. This is an HTTP example, not a database CRUD sample.
use "../src/Http".
use "../src/Router".
use "../src/Response".

function created(request as Any, params as Any) as Any
  return Response.status(201, "created").
end
function changed(request as Any, params as Any) as Any
  return Response.status(200, "updated").
end
function removed(request as Any, params as Any) as Any
  return Response.status(204, "").
end
function shown(request as Any, params as Map[Text, Any]) as Any
  return Response.json({"resource": "demo", "id": params["id"]}).
end

let routes be Router.create().
Router.get(routes, "/items/:id", shown).
Router.post(routes, "/items", created).
Router.put(routes, "/items/:id", changed).
Router.delete(routes, "/items/:id", removed).
let server be Http.listen("127.0.0.1", 8082, routes).
print("HTTP methods example listening on http://127.0.0.1:8082").
Http.serve(server, 0).
