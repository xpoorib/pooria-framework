# Framework compatibility contract

The active build pins `xpoorib/pooria-language` commit `9260570e54ee33f0b5b4c603da2542628b23750c`. The framework-specific POORIA code is under `framework/`; its executable proof is `examples/framework-api/server.por`. The original PF framework/native API is retained as a separately tested compatibility layer under `src/` and `runtime/`.

| Capability | Current API / evidence | Status | Boundaries |
|---|---|---|---|
| HTTP server | `Web` module; `framework/Framework.por`; live test | Implemented/integrated | HTTP/1.1, synchronous, sequential, connection-close, no TLS or async. |
| Routing | `Web.get/post/put/del`; `framework/Resources.por` | Implemented/integrated | Exact method + path params; no advanced grouping/reverse routing in current layer. |
| Middleware | `Web.middleware`; PF response header middleware and `API.errors()` | Implemented/integrated | Order-sensitive synchronous onion chain. |
| Configuration | `Config.load()` from PF_* env variables | Implemented/tested | Validates port/body bounds and CORS origin; secrets manager absent. |
| REST/API | `API` envelopes plus `Resources.register` schema descriptors; `/health`, items and notes | Implemented/tested | Required/optional scalar fields, allowlisted fields, ID checks; no auth or OpenAPI generation. |
| Persistent records | `Store.collection` CRUD over `DB` | Implemented/tested | Namespaced JSON collections, stable integer IDs, numeric ordering, WAL transactions and restart persistence; page-size bounded, not SQL/ORM or multi-process DBMS. |
| Optional SQLite | `Database`/`Migrations`/`QueryBuilder` in legacy API | Compatibility feature | Prepared SQL, transactions, migrations; host SQLite dependency and legacy compiler pin. Not used by current Store. |
| Password KDF | `framework/Auth.por` + `runtime/pf_security.c` | Implemented helper | OpenSSL scrypt + OS entropy; no account/auth/session lifecycle. |
| Security headers | middleware in `Framework.por` | Implemented | A few baseline headers only, not a complete policy or threat-model certification. |
| CORS | Optional `PF_CORS_ORIGIN` | Implemented, opt-in | Single configured origin or `*`; wildcard is broad; no dynamic allowlist/credentials policy. |
| Static files/templates | upstream Web static + legacy `Template` | Partial | No comprehensive contextual templating/asset pipeline. |
| CLI | `bin/pooria` | Partial | Delegates to language CLI, with project build/test shims; no generators. |
| Sessions/CSRF/authn/authz | None | Missing | Do not infer authentication/security support from password hashing or headers. |
| TLS/concurrency | None in Web stack | Missing/external | TLS proxy required; no concurrent VM contract. |

## Reproduce

```sh
./tools/build.sh
./bin/pooria check examples/framework-api/server.por
python3 tests/framework_api_integration.py
```

The integration starts the real POORIA executable and checks the HTTP interface, including invalid input and process-restart persistence. `./tests/run.sh` runs both the latest pinned language suite and retained legacy PF suite. See `FRAMEWORK_IMPLEMENTATION.md` for detailed endpoints and constraints.
