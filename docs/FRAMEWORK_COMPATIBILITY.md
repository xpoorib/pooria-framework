# Framework compatibility contract

The build pins are centralized in `tools/versions.env`; current POORIA code is under `framework/`, exercised by `examples/framework-api/server.pooria`. `pooria-api` owns its language API service/client and generic `App`; `pooria-web` owns its full-stack web application framework; this repository does not vendor either product. Current PF composes the pinned language `Web`/`API` modules with its experimental PooriaDB Store. The older `src/` HTTP/router modules remain only as a separately pinned, tested compatibility layer.

| Capability | Current API / evidence | Status | Boundaries |
|---|---|---|---|
| HTTP server | `Web` module; `framework/Framework.pooria`; live test | Implemented/integrated | HTTP/1.1, synchronous, sequential, connection-close, no TLS or async. |
| Routing | `Web.get/post/put/del`; `framework/Resources.pooria` | Implemented/integrated | Exact method + path params; no advanced grouping/reverse routing in current layer. |
| Middleware | `Web.middleware`; PF `Middleware` only applies response headers and maps known app errors | Implemented/integrated | Order-sensitive upstream onion chain; generic runtime/DB/IO errors map to redacted 500, transport-generated 404/405/413 remain upstream Web responses. |
| Configuration | `Config.load()` from PF_* env variables | Implemented/tested | Validates bind-host bounds, DB path length, port/body bounds and CORS authority/port syntax; bracketed IPv6 accepts hexadecimal groups without zone IDs or embedded IPv4 tails; secrets manager absent. |
| REST/API | Upstream `API` constructors plus PF `Resources.register`; `/health`, items and notes | Implemented/tested | PF adds collection/schema policy only: 400 bad request, 422 validation, 404 resources, redacted 500; no duplicate API service/client, auth policy, or OpenAPI. |
| Persistent records | `Store.collection` CRUD over PooriaDB | Implemented/tested, experimental backend | Namespaced JSON documents in SQL tables, stable sequence-backed IDs, parameter binding, ordering, transactions and restart persistence; 3400-byte framework document limit; upstream engine is not production-ready. |
| PooriaDB SQL module | `framework/PooriaDB.pooria` and native bridge | Implemented/tested, experimental | Pinned `pooria-db` C engine, positional binding, typed result maps, transactions and verification; limited SQL subset and upstream durability/concurrency limits remain. |
| Optional SQLite | `Database`/`Migrations`/`QueryBuilder` in legacy API | Compatibility feature | Prepared SQL, transactions, migrations; host SQLite dependency and legacy compiler pin. Not used by current Store. |
| Password KDF | `framework/Auth.pooria` + `runtime/pf_security.c` | Implemented helper | OpenSSL scrypt + OS entropy; no account/auth/session lifecycle. |
| Security headers | `Middleware.security_headers()` composed by `Framework.create` | Implemented | A few baseline headers, including error responses, not a complete policy or threat-model certification. |
| CORS | Optional `PF_CORS_ORIGIN` | Implemented, opt-in | Single configured origin or `*`; wildcard is broad; no dynamic allowlist/credentials policy. |
| Static files/templates | upstream Web static + legacy `Template` | Partial | No comprehensive contextual templating/asset pipeline. |
| CLI | `bin/pooria` | Partial | Delegates to language CLI, with project build/test shims; no generators. |
| Sessions/CSRF/authn/authz | None | Missing | Do not infer authentication/security support from password hashing or headers. |
| TLS/concurrency | None in Web stack | Missing/external | TLS proxy required; no concurrent VM contract. |

## Reproduce

```sh
./tools/build.sh
./bin/pooria check examples/framework-api/server.pooria
python3 tests/framework_api_integration.py
```

The framework API integration starts the real POORIA executable and checks the HTTP interface, including invalid input and process-restart persistence. `./tests/run.sh` runs config/middleware regression tests, both pinned language suites, database binding/store checks, and the live framework API test. See `FRAMEWORK_IMPLEMENTATION.md` for architecture and constraints.
