# API development

The current app uses POORIA's `Web`/`API` standard modules and `framework/Resources.pooria`. API responses follow `{ok:true,data:...}` / `{ok:false,error:{code,message}}`; malformed JSON and validation faults are mapped to 400 responses. `examples/framework-api/server.pooria` registers health and JSON CRUD routes, backed by the persistent key/value store in `framework/Store.pooria`.

The live integration is `tests/framework_api_integration.py`. It covers CRUD and persistence across process restart, malformed JSON/field types/IDs, 404/405/204, configured request-body bounds, security headers, configured CORS, and invalid settings. Run `./tests/run.sh` for current plus legacy/upstream tests.

Not implemented: authentication/authorization, sessions/cookies, CSRF, rate limiting, OpenAPI, pagination/query framework, content negotiation or API version negotiation. The older `examples/api.pooria` is a compatibility example under the prior compiler pin; it is not the current starter app.
