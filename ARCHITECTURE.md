# Architecture

PF deliberately keeps framework policy in POORIA and confines host-specific operations to `runtime/pf_native.c`.

## Execution boundary

`tools/build.sh` fetches the pinned official POORIA commit into ignored `.build/pooria-language`, copies in the PF native boundary, applies `tools/patch_language.py` to include `pf_native_find()` in the runtime's native registry, and invokes the official Makefile. `bin/por-pf` is the resulting compiler/VM. POORIA source modules in `src/` are compiled and executed by that VM.

The native boundary provides OS/transport operations and value conversion only. It does not implement route matching, middleware policy, validation, response composition, container semantics, or HTML escaping. Those are POORIA code.

## Framework modules

- `Native.por`: typed declarations corresponding to native registry entries.
- `Response.por`: mutable response record and text/HTML/JSON constructors.
- `Router.por`: route records, exact method/path matching, colon parameters, route prefixes and named GET URLs.
- `Http.por`: synchronous listener loop, request dispatch, generic 404/500 responses.
- `Middleware.por`: synchronous callback pipeline. A context stack provides continuation behavior without relying on captured continuation closures.
- `Container.por`, `Events.por`: explicit factory/instance bindings and synchronous in-process events.
- `Validation.por`, `Security.por`, `Template.por`: basic request-field helpers, HTML text escaping, and safe interpolation.
- `Cli.por`: POORIA command dispatch; `bin/pooria` only transports argv/environment and starts the VM.

## Deliberate constraints

There is no event loop, thread pool, async API, keep-alive, TLS, router trie, database driver, session store, or plugin ABI. Requests are processed one at a time and each accepted client is closed after one response. Listener bind supports IPv4 addresses. The listener's address/port and body/header limits are fixed at the current C boundary. The implementation favors a small auditable foundation over an unsupported claim of production readiness.

## Error flow

Native I/O and parsing errors are raised as catchable POORIA errors. `Http.serve_one` catches request/handler failures, attempts a generic 500 response when it has a client descriptor, and logs a message to process stdout. A parse failure closes the client in C before it can be handed to POORIA. This is a development server, not a hardened edge proxy.
