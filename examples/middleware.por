# A route handler wrapped by a synchronous middleware pipeline.
use "../src/Http".
use "../src/Router".
use "../src/Response".
use "../src/Middleware".

let stack as List[Func] be [].

function mark_request(request as Map[Text, Any], next as Func) as Any
  set request["request_marked"] to true.
  return next().
end

function terminal(request as Map[Text, Any]) as Any
  return Response.text("middleware ran: " + to_text(request["request_marked"])).
end

function home(request as Map[Text, Any], params as Map[Text, Any]) as Any
  return Middleware.run(stack, request, terminal).
end

Middleware.append(stack, mark_request).
let routes be Router.create().
Router.get(routes, "/", home).
let server be Http.listen("127.0.0.1", 8081, routes).
print("Middleware example listening on http://127.0.0.1:8081").
Http.serve(server, 0).
