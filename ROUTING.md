# Routing

`src/Router.pooria` provides `create`, `add`, `get`, `post`, `put`, `delete`, `named_get`, `group`, `group_get`, `dispatch`, `url_for`, and `describe`.

Routes use exact HTTP method matching (stored uppercase), literal path segments, and `:parameter` segments. Percent escapes in parameter segments are decoded while `+` remains literal; route groups prepend a path prefix. Named URL generation is currently exposed for any route created with `add_named` (the convenience helper is named GET); required placeholders must be present and generated values are URL-encoded. There are no wildcards, regexes, route constraints, host matching, automatic HEAD/OPTIONS, or method-not-allowed distinction yet. Unmatched requests receive a generic 404 from `Http.serve_one`.

Handlers are ordinary POORIA functions called as `(request, params)` and may return a `Response` record. Example: `examples/api.pooria`.