# Application wiring for the POORIA Framework. HTTP, JSON envelopes, and
# transport limits come from the pinned official POORIA Web/API modules.
use Web.
use API.
use Conversion.
use Strings.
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

# Adapt the pinned language API middleware to the ecosystem API service's
# {ok,error:{code,message}} contract and status mapping. Keep this local so
# Web/API remain upstream modules rather than copied ecosystem modules.
function api_errors() as Func
  return function(req as Request, next as Func) as Map[Any, Any]
    attempt
      return Conversion.expect_map(next(req)).
    rescue problem as Error
      let message as Text be problem.message.
      if problem.kind == "json" then
        return API.bad_request("invalid JSON body: " + message).
      end
      if Strings.starts_with(message, "PF VALIDATION: ") then
        return API.fail(422, "validation", Strings.slice(message, 15, Strings.length(message))).
      end
      if Strings.starts_with(message, "API: ") then
        return API.bad_request(Strings.slice(message, 5, Strings.length(message))).
      end
      if problem.kind == "fault" then
        return API.bad_request(message).
      end
      if problem.kind == "validation" then
        return API.fail(422, "validation", message).
      end
      if problem.kind == "unauthorized" then
        return API.fail(401, "unauthorized", message).
      end
      if problem.kind == "forbidden" then
        return API.fail(403, "forbidden", message).
      end
      if problem.kind == "not_found" then
        return API.fail(404, "not_found", message).
      end
      if problem.kind == "conflict" then
        return API.fail(409, "conflict", message).
      end
      if problem.kind == "rate_limited" then
        return API.fail(429, "rate_limited", message).
      end
      if problem.kind == "unsupported" then
        return API.fail(501, "unsupported", message).
      end
      return API.fail(500, "internal", "internal server error").
    end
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
  Web.middleware(web, api_errors()).
  if config.cors_origin != "" then
    Web.middleware(web, Web.cors(config.cors_origin)).
  end
  return Application{web: web, config: config}.
end

function run(application as Application) as Void
  Web.serve(application.web, application.config.host, application.config.port).
end
