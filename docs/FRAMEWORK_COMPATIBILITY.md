# Framework compatibility contract

The active build pins `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`. The framework-specific POORIA code is under `framework/`; its executable proof is `examples/framework-api/server.pooria`. The original PF framework/native API is retained as a separately tested compatibility layer under `src/` and `runtime/`.

| Capability | Current API / evidence | Status | Boundaries |
|---|---|---|---|
| HTTP server | `Web` module; `framework/Framework.pooria`; live test | Implemented/integrated | HTTP/1.1, synchronous, sequential, connection-close, no TLS or async. |
| Routing | `Web.get/post/put/del`; `framework/Resources.pooria` | Implemented/integrated | Exact method + path params; no advanced grouping/reverse routing in current layer. |
| Middleware | `Web.middleware`; PF response-header middleware and ecosystem-contract error adapter | Implemented/integrated | Order-sensitive synchronous onion chain; error responses follow the ecosystem `{ok,error}` envelope/status mapping while transport-generated 404/405/413 remain upstream Web responses. |
| Configuration | `Config.load()` from PF_* env variables | Implemented/tested | Validates port/body bounds and CORS origin; secrets manager absent. |
| REST/API | Upstream `API` envelope helpers plus PF's ecosystem-contract error adapter and `Resources.register`; `/health`, items and notes | Implemented/tested | 400 bad request, 422 validation, 404 resource errors, generic 500; required/optional scalar fields and allowlisted fields; no auth or OpenAPI generation. |
| Outbound ecosystem API | `framework/EcosystemAPI.pooria`; live HTTP test against `pooria-ecosystem/api/server.pooria` | Implemented/tested | Real HTTP client for service info, program CRUD, compile/run operations; system `curl` required, network failures propagate, upstream service has no authentication. |
| Persistent records | `Store.collection` CRUD over PooriaDB | Implemented/tested, experimental backend | Namespaced JSON documents in SQL tables, stable sequence-backed IDs, parameter binding, ordering, transactions and restart persistence; 3400-byte framework document limit; upstream engine is not production-ready. |
| PooriaDB SQL module | `framework/PooriaDB.pooria` and native bridge | Implemented/tested, experimental | Pinned `pooria-db` C engine, positional binding, typed result maps, transactions and verification; limited SQL subset and upstream durability/concurrency limits remain. |
| Optional SQLite | `Database`/`Migrations`/`QueryBuilder` in legacy API | Compatibility feature | Prepared SQL, transactions, migrations; host SQLite dependency and legacy compiler pin. Not used by current Store. |
| Password KDF | `framework/Auth.pooria` + `runtime/pf_security.c` | Implemented helper | OpenSSL scrypt + OS entropy; no account/auth/session lifecycle. |
| Security headers | middleware in `Framework.pooria` | Implemented | A few baseline headers only, not a complete policy or threat-model certification. |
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

The framework API integration starts the real POORIA executable and checks the HTTP interface, including invalid input and process-restart persistence. `./tests/run.sh` runs both the pinned language suite and retained legacy PF suite. It also runs the cross-repository live HTTP integration when `PF_ECOSYSTEM_POR` points to a built `pooria-ecosystem` executable; otherwise that opt-in check is skipped. To enable it, build the ecosystem repo and run `PF_ECOSYSTEM_POR=/path/to/pooria-ecosystem/por ./tests/run.sh`. See `FRAMEWORK_IMPLEMENTATION.md` for client usage and constraints.
