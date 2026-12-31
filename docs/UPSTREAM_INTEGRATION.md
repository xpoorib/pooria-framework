# Upstream boundaries and integration decisions

## Responsibilities

| Project | Owns | PF relationship |
|---|---|---|
| [`pooria-api`](https://github.com/xpoorib/pooria-api) / [`pooria-language`](https://github.com/xpoorib/pooria-language) | POORIA compiler/runtime, standard modules including `Web` and `API`, generic `App`, and the language API service/client under `api/`. The two public repository refs inspected for this audit resolved to the same commit. | PF builds against an exact `pooria-language` commit recorded in `tools/versions.env` and composes its actual `Web`/`API` modules. PF does not copy the API service or its client, or replace `App`. |
| [`pooria-web`](https://github.com/xpoorib/pooria-web) | Full-stack web product: its own WebApp framework, pages/HTML, forms, sessions/auth, browser runtime, and web-app CLI/lifecycle. | A separate product/runtime. PF does not vendor its router, forms, sessions, or page stack. `pooria-web` itself pins and consumes parts of PF's database adapter; that direction does not make its runtime a PF dependency. |
| [`pooria-db`](https://github.com/xpoorib/pooria-db) | Experimental native SQL engine and C API. | PF pins this engine and provides a narrow native bridge plus POORIA wrapper. This integration is experimental; no durability/production claim is made. |
| `pooria-framework` (this repository) | PF-specific configuration, middleware policy, a JSON document collection abstraction over the pinned PooriaDB adapter, schema validation for those resources, and legacy compatibility modules/tests. | A thin application/storage layer, not another general HTTP server, API service, or full-stack page framework. |

## Dependency policy

The build pins the current language runtime, the PooriaDB engine, and a separate legacy compiler revision in [`tools/versions.env`](../tools/versions.env). Build scripts fetch these exact commits instead of tracking `main`. PF does not currently build against the standalone `pooria-api` service or `pooria-web` product, so their refs are intentionally not runtime pins here. Observed public heads at this audit were:

- `pooria-api`: `2ce1222c1a1d914084a2bb44d1a72ec1e248c0c5`
- `pooria-language`: `c346c1c121d65733a61b16bea3baedefc8c06f7f` (same public HEAD observed for `pooria-api`)
- `pooria-web`: `6e078d6813cb80e60f6b60bc7ad7d3bef6ee95a5`
- `pooria-db`: `83ab0fcf5d4c3dc734fc01d46340f03b3b44e080`

These observed heads are not silently substituted for the tested pins. A pin upgrade requires an explicit compatibility review of compiler/VM hooks, module signatures, engine behavior, and full test suite results. `tools/patch_language.py` applies private-ABI runtime hooks and a narrowly scoped test-helper fix to the pinned checkout; it is not a stable extension ABI. Its import resolver patch adds `.pooria` only after `.por`, with a regression test for both fallback and precedence. Its package-test patch replaces warning-prone temporary path formatting with explicit bounds checking; the long-`TMPDIR` test confirms fallback to another candidate root.

## Module and lifecycle boundaries

- `framework/Framework.pooria` composes `Web.app`, `Web.serve`, and `API` helpers. HTTP parsing, routing primitives, middleware execution, and response construction remain upstream.
- `framework/Middleware.pooria` owns only PF policy: security response headers and the mapping of recognized framework errors. Unknown runtime/database/IO/crypto errors return a generic 500. Request access logging is upstream `Web` logging, not a second PF logger.
- `framework/Resources.pooria` defines the specialized layer between HTTP handlers and PF `Store`: schema allowlists, scalar field checks, IDs, and CRUD routes for named collections. It is not a general forms/validation framework or API service.
- `framework/PooriaDB*.pooria`, `runtime/pf_pooriadb.c`, and `framework/Store.pooria` own the experimental embedded-engine bridge and collection representation. The language `DB` and the `pooria-api`/`pooria-web` database abstractions are separate products/backends.
- `src/` plus the legacy native SQLite path are retained for compatibility only; new current-stack features should not be added there by default.
- `Framework.run` is blocking and has no graceful stop hook. Callers that use `Store` outside the permanent server lifecycle must close handles explicitly. Native process-exit cleanup is only a final safety net.

## Overlap decisions

The previous PF branch contained `framework/EcosystemAPI`, which duplicated `pooria-api`'s own language client and copied its service endpoint surface. That client and its cross-repository test were removed in this audit: callers needing the language API should use the API project's client. PF retains only the envelope/status policy needed by PF's own resource handlers.

The older `src/Http.pooria` and `src/Router.pooria` remain because they are part of the retired API compatibility suite. They are not used by `framework/Framework.pooria`; new HTTP primitives belong in POORIA `Web`, and page/session/forms work belongs in `pooria-web`.

## Remaining gaps

- The current PF stack is synchronous and blocking; no graceful application shutdown callback or generic lifecycle hooks are provided.
- There is no first-party structured logger, request-ID middleware, auth/session/CSRF/authorization stack, or OpenAPI generator in the current PF stack. `framework/Auth.pooria` is only a password-KDF wrapper.
- PF's Store is a small JSON document mapping over an experimental SQL engine, not a full ORM or general migration/model system.
- Direct module/runtime interchangeability with `pooria-api` or `pooria-web` is not tested or claimed. Only the language modules named by the build pin are consumed.
- The build's native hook is coupled to private compiler/runtime internals. There is no stable upstream extension ABI; pin upgrades may require hook changes.

## Validation evidence

- `./tests/run.sh` is the complete local framework suite: legacy compatibility tests, pinned language tests, current framework source checks, POORIA database/store tests, configuration/error middleware regressions, and the live PF HTTP API integration.
- PooriaDB remains explicitly experimental. Passing PF tests validate this adapter path, not crash consistency, multi-process concurrency, or production readiness.
