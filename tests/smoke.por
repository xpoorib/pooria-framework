# Executable POORIA integration checks for framework modules and native boundary.
use "../src/Native".
use "../src/Container".
use "../src/Events".
use "../src/Middleware".
use "../src/Router".
use "../src/Security".
use "../src/Template".
use "../src/Validation".
use Strings.

function check(condition as Bool, message as Text) as Void
  if not condition then
    raise "test failure: " + message.
  end
end

function greeting(request as Any, params as Map[Text, Any]) as Any
  return params["who"].
end

let json_value as Map[Text, Any] be Native.pf_json_parse("{\"answer\":42,\"items\":[true,\"x\"]}").
check(json_value["answer"] == 42, "JSON object number decoding").
let encoded as Text be Native.pf_json_stringify(json_value).
check(Strings.contains(encoded, "\"answer\":42") and Strings.contains(encoded, "\"items\":[true,\"x\"]"), "JSON round trip").
check(Native.pf_url_decode("a+b%20c") == "a b c", "URL decode").
check(Native.pf_url_encode("a b/c") == "a%20b%2Fc", "URL encode").
check(Native.pf_base64_encode("hello") == "aGVsbG8=", "base64 encoding").
check(Native.pf_base64_decode("aGVsbG8=") == "hello", "base64 decoding").
let bad_base64_rejected as Bool be false.
attempt
  Native.pf_base64_decode("AB==").
rescue problem as Error
  set bad_base64_rejected to true.
end
check(bad_base64_rejected, "non-canonical base64 rejected").
let token as Text be Native.pf_random_token(24).
check(Strings.length(token) == 32, "random token base64url length").
check(Strings.find(token, "=") == -1, "random token is unpadded").
let bad_json_key_rejected as Bool be false.
attempt
  Native.pf_json_stringify({1: "not-text-key"}).
rescue problem as Error
  set bad_json_key_rejected to true.
end
check(bad_json_key_rejected, "non-text JSON object keys rejected").
let bad_header_rejected as Bool be false.
attempt
  Native.pf_http_send(-1, 200, ["X-Test: ok\r\nInjected: yes"], "x").
rescue problem as Error
  set bad_header_rejected to true.
end
check(bad_header_rejected, "response header injection rejected").
check(Native.pf_constant_time_equal("same", "same"), "constant-time equality equal").
check(not Native.pf_constant_time_equal("same", "diff"), "constant-time equality different").

let router be Router.create().
Router.get(router, "/hello/:who", greeting).
let request be {"method": "GET", "path": "/hello/POORIA"}.
check(Router.dispatch(router, request) == "POORIA", "route parameter dispatch").
let encoded_path_request be {"method": "GET", "path": "/hello/Ada%20Lovelace+Plus"}.
check(Router.dispatch(router, encoded_path_request) == "Ada Lovelace+Plus", "path parameter decoding preserves plus").
check(len(Router.describe(router)) == 1, "route description").
Router.named_get(router, "hello.named", "/named/:who", greeting).
check(Router.url_for(router, "hello.named", {"who": "Ada"}) == "/named/Ada", "named route generation").
let grouped be Router.group(router, "/api/v2").
Router.group_get(grouped, "/hello/:who", greeting).
let grouped_request be {"method": "GET", "path": "/api/v2/hello/Grace"}.
check(Router.dispatch(router, grouped_request) == "Grace", "route group prefix").

let stack as List[Func] be [].
let middleware be function(request as Map[Text, Any], next as Func) as Any
  set request["seen"] to true.
  return next().
end.
let endpoint be function(request as Map[Text, Any]) as Any
  return request["seen"].
end.
Middleware.append(stack, middleware).
check(Middleware.run(stack, {}, endpoint), "middleware pipeline").

let container be Container.create().
Container.instance(container, "greeting", "hello").
check(Container.resolve(container, "greeting") == "hello", "container instance binding").
check(Container.has(container, "greeting"), "container binding lookup").
let factory be function() as Text
  return "created".
end.
Container.bind(container, "factory", factory).
check(Container.resolve(container, "factory") == "created", "container factory resolution").

let dispatcher be Events.create().
let seen as Int be 0.
let listener be function(payload as Any) as Void
  set seen to payload.
end.
Events.listen(dispatcher, "changed", listener).
Events.dispatch(dispatcher, "changed", 7).
check(seen == 7, "event listener invocation").

check(Security.escape_html("<&\"'") == "&lt;&amp;&quot;&#39;", "HTML text escaping").
check(Template.render("<p>{{name}}</p>", {"name": "<script>"}) == "<p>&lt;script&gt;</p>", "autoescaped template rendering").
check(Validation.text_length_valid("hello", 2, 8), "text length rules").
check(not Validation.text_length_valid("hello", 6, 8), "text length rejects short value").
let errors be Validation.required_errors({"name": ""}, ["name", "email"]).
check(len(errors) == 2, "required field validation").
print("PF smoke tests passed").
