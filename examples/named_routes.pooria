use "../src/Router".

function show(request as Any, params as Map[Text, Any]) as Any
  return "user".
end

let routes be Router.create().
Router.named_get(routes, "users.show", "/users/:id", show).
print(Router.url_for(routes, "users.show", {"id": 42})).
