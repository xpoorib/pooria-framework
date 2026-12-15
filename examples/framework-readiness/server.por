# A real readiness proof: POORIA owns initialization, routes, middleware,
# configuration choice, JSON responses, and application-level error handling.
use Collections.
use "../../src/Http".
use "../../src/Middleware".
use "../../src/Native".
use "../../src/Response".
use "../../src/Router".

type ReadinessConfig { mode as Text, greeting as Text }

let config as ReadinessConfig be ReadinessConfig{mode: "development", greeting: "Hello"}.
let routes as List[Any] be Router.create().
let middleware_stack as List[Func] be [].

function request_marker(request as Map[Text, Any], next as Func) as Any
  set request["middleware_ran"] to true.
  return next().
end

function readiness_endpoint(request as Map[Text, Any]) as Any
  let marker as Bool be request["middleware_ran"].
  let payload be {
    "ok": true,
    "message": config.greeting + ", " + to_text(request["path"]),
    "mode": config.mode,
    "middleware": marker
  }.
  return Response.json(payload).
end

function readiness_handler(request as Map[Text, Any], params as Map[Text, Any]) as Any
  return Middleware.run(middleware_stack, request, readiness_endpoint).
end

function failure_handler(request as Map[Text, Any], params as Map[Text, Any]) as Any
  attempt
    raise "intentional readiness error".
  rescue problem as Error
    return Response.status(422, "handled in POORIA: " + problem.message).
  end
  return Response.status(500, "unreachable").
end

function initialize() as Void
  let configured_mode as Any be Native.pf_env("PF_READINESS_MODE").
  if configured_mode != nil then
    set config.mode to configured_mode.
  end
  let configured_greeting as Any be Native.pf_env("PF_READINESS_GREETING").
  if configured_greeting != nil then
    set config.greeting to configured_greeting.
  end
  Middleware.append(middleware_stack, request_marker).
  Router.get(routes, "/ready/:name", readiness_handler).
  Router.get(routes, "/failure", failure_handler).
end

initialize().
let app be Http.listen("127.0.0.1", 18090, routes).
print("Framework readiness proof listening at http://127.0.0.1:18090").
Http.serve(app, 0).
