# POORIA Framework (PF)

POORIA Framework is an early, POORIA-first application framework built on a pinned integration of the official POORIA 0.1.0 compiler and VM. Framework policy and application examples are POORIA modules; the small C host boundary supplies HTTP sockets, JSON conversion, selected OS access, URL/base64 utilities, and OS-backed random tokens.

> **Status:** experimental foundation, not production-ready. Implemented and tested today: a synchronous HTTP/1.x development server, exact-method/path-parameter routes, route prefixes and named GET URL generation, response helpers, middleware, a small DI container, in-process events, JSON, basic validation, HTML escaping, safe autoescaped interpolation, CLI foundation, SQLite prepared queries/transactions/migrations, a validated query builder, OpenSSL scrypt password hashing, and automated integration tests. Persistent sessions, cookie security, CSRF, authorization, uploads, queues, alternate databases/ORM and most other requested subsystems are not implemented. See [ROADMAP.md](ROADMAP.md), [SECURITY.md](SECURITY.md), and the subsystem status docs.

## Quick start

Requirements: POSIX environment, Git, GCC/compatible C11 compiler, Make, Python 3, a linkable SQLite 3 shared library, and OpenSSL `libcrypto` with `EVP_PBE_scrypt`. The build downloads the official POORIA repository at pinned commit `b6845b72c8e83d46e68509623aea11453e0ee3f2`, applies the PF native-registry hook, builds `por`, and saves the executable as `bin/por-pf`. Native dependencies are provided by the host OS and are not bundled.

```sh
./tools/build.sh
./bin/pooria help
./bin/pooria test
```

Run the hello web example:

```sh
./bin/pooria run examples/hello.por
# In another terminal: curl -i http://127.0.0.1:8080/
```

Run the JSON API example:

```sh
./bin/pooria run examples/api.por
# GET  http://127.0.0.1:18089/v1/hello/Ada?source=docs
# POST http://127.0.0.1:18089/v1/echo with a JSON body
```

The `bin/pooria` launcher and command selection are intentionally small. Supported commands are `build`, `check FILE`, `run FILE`, `serve FILE`, `test`, `doctor`, and `help`; no generators or database commands are advertised. `serve FILE` currently aliases `run FILE`.

## Example application

```pooria
use "../src/Http".
use "../src/Router".
use "../src/Response".

function hello(request as Any, params as Map[Text, Any]) as Any
  return Response.json({"message": "Hello, " + to_text(params["name"])}).
end

let routes be Router.create().
Router.get(routes, "/hello/:name", hello).
let server be Http.listen("127.0.0.1", 8080, routes).
Http.serve(server, 0).
```

POORIA syntax is intentionally unlike C/Java/Python: declarations use `let x be ... .`, assignment uses `set x to ... .`, statements end in periods, and blocks close with `end`. See [GETTING_STARTED.md](GETTING_STARTED.md) and [LANGUAGE_COMPATIBILITY.md](LANGUAGE_COMPATIBILITY.md).

## Repository map

- `src/` — Framework modules written in POORIA.
- `runtime/` — Native C host boundary integrated into the upstream compiler at build time.
- `tools/build.sh` — reproducible pinned toolchain build and integration.
- `bin/pooria` — launcher; CLI dispatch is in `src/Cli.por`.
- `tests/` — POORIA smoke tests and Python TCP integration harness (Python is test infrastructure, not application execution).
- `examples/` — executable POORIA examples.
- `docs/` — compatibility, architecture, security, and subsystem documentation.

## Language readiness audit

This checkout is the **framework** repository; it does not change the separate `pooria-language` repository. It pins and tests upstream POORIA at a fixed commit. See [`docs/FRAMEWORK_READINESS_AUDIT.md`](docs/FRAMEWORK_READINESS_AUDIT.md) for source-based findings, [`docs/FRAMEWORK_COMPATIBILITY.md`](docs/FRAMEWORK_COMPATIBILITY.md) for an executable feature contract, and [`examples/framework-readiness/`](examples/framework-readiness/) for a real POORIA-only HTTP proof. Language-level networking, async, and database work remains upstream and is not claimed here.

## Documentation

Start with [GETTING_STARTED.md](GETTING_STARTED.md), then see [EXAMPLES.md](EXAMPLES.md), [ARCHITECTURE.md](ARCHITECTURE.md), [ROUTING.md](ROUTING.md), and [LANGUAGE_COMPATIBILITY.md](LANGUAGE_COMPATIBILITY.md). The [ENGINEERING_REPORT.md](ENGINEERING_REPORT.md) records verified builds/tests and blockers. Every subsystem document distinguishes implemented behavior from missing work.

## Database and security status

SQLite support is available through `src/Database.por`, `src/Migrations.por`, and `src/QueryBuilder.por`; password KDF wrappers are in `src/Auth.por`. See [`docs/DATABASE_CONNECTIVITY.md`](docs/DATABASE_CONNECTIVITY.md), [`docs/AUTHENTICATION.md`](docs/AUTHENTICATION.md), and [`docs/SECURITY_STATUS.md`](docs/SECURITY_STATUS.md) for precise boundaries and test evidence. The database uses real host SQLite prepared statements; password KDF uses OpenSSL scrypt, not a handwritten hash.

PF still lacks persistent sessions, signed cookies/tokens, CSRF protection, authorization policy, login rate limiting, and comprehensive production hardening. Do not use it for sensitive or internet-facing production services. `Security.escape_html` is for HTML text contexts only. `Native.pf_random_token` uses the host OS `/dev/urandom` interface and unpadded base64url encoding.

## License

MIT; see [LICENSE](LICENSE).
