use "../src/Http".
use "../src/Router".
use "../src/Response".

function hello(request as Any, params as Any) as Any
  return Response.text("Hello from POORIA Framework").
end

let routes be Router.create().
Router.get(routes, "/", hello).
let server be Http.listen("127.0.0.1", 8080, routes).
print("Listening on http://127.0.0.1:" + to_text(Http.port(server))).
Http.serve(server, 0).
