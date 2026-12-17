# Application wiring for the POORIA Framework. HTTP, JSON envelopes, and
# transport limits come from the pinned official POORIA Web/API modules.
use Web.
use API.
use Conversion.
use "Config".

type Application { web as Map[Any, Any], config as Config }

function security_headers() as Func
  return function(req as Request, next as Func) as Map[Any, Any]
    let response as Map[Any, Any] be Conversion.expect_map(next(req)).
    Web.add_header(response, "x-content-type-options", "nosniff").
    Web.add_header(response, "x-frame-options", "DENY").
    Web.add_header(response, "referrer-policy", "no-referrer").
    return response.
  end.
end

function create(config as Config) as Application
  let web as Map[Any, Any] be Web.app().
  let web_config as Map[Any, Any] be Conversion.expect_map(web["config"]).
  set web_config["max_body"] to config.max_body.
  set web_config["max_header"] to 16384.
  set web_config["log"] to true.
  Web.get(web, "/health", function(req as Request) as Map[Any, Any]
    return API.ok({"status": "up"}).
  end).
  # Middleware order is outermost first: headers must also wrap mapped errors.
  Web.middleware(web, security_headers()).
  Web.middleware(web, API.errors()).
  if config.cors_origin != "" then
    Web.middleware(web, Web.cors(config.cors_origin)).
  end
  return Application{web: web, config: config}.
end

function run(application as Application) as Void
  Web.serve(application.web, application.config.host, application.config.port).
end
