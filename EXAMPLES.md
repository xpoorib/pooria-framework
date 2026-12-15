# Examples

All `.por` files below compile with the pinned POORIA compiler. Servers run synchronously until stopped; ports are listed in their source.

- `examples/hello.por` — minimal text HTTP response (`127.0.0.1:8080`).
- `examples/api.por` — JSON GET/POST API with route parameter, query decoding and JSON body (`127.0.0.1:18089`).
- `examples/http_methods.por` — GET/POST/PUT/DELETE response examples (`127.0.0.1:8082`).
- `examples/middleware.por` — middleware pipeline around a route (`127.0.0.1:8081`).
- `examples/core.por` — DI factory resolution and in-process events.
- `examples/named_routes.por` — named URL generation and parameter encoding.
- `examples/json.por` — JSON parse/stringify through the native boundary.
- `examples/validation.por` — required-field validation example.
- `examples/template.por` — safe autoescaped text interpolation.
- `examples/response.por` — response record and header helper.

Run a console example with `./bin/pooria run examples/core.por`; start one server with `./bin/pooria run examples/api.por` and use its documented URL. These examples cover only implemented features. They are not database-backed CRUD, authentication, uploads, jobs, plugins, or a full-stack application; those examples remain blocked by missing framework implementations and are not fabricated.
