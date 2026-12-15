# Framework compatibility contract (executable status)

This contract describes the pinned official POORIA compiler/VM plus this framework repository's native extension. The language baseline is `b6845b72c8e83d46e68509623aea11453e0ee3f2`. A status of **partial** is not a promise that the listed area is complete or production-ready.

| Capability | Public API / proof | Implementation location | Status and coverage | Limits |
|---|---|---|---|---|
| HTTP networking | `Http.listen`, `Http.serve`, `Router.get`; `examples/framework-readiness/server.por` | PF `src/Http.por`, `runtime/pf_native.c` | Partial; TCP integration in `tests/http_integration.py` | POSIX IPv4, synchronous, one request/connection, no TLS, no keep-alive or concurrency. Not upstream std.net. |
| Filesystem | upstream `Files` module, PF `Native.pf_copy_file`, `pf_mkdir_p`, `pf_absolute` | upstream `lib/Files.por` / `src/natives.c`; PF `src/Native.por` | Partial; upstream suite and PF module compilation | No safe resource-handle API, no cross-platform verification of PF extensions, no full path traversal contract. |
| JSON | PF `Native.pf_json_parse`, `pf_json_stringify`, `Response.json` | upstream internal `src/json.c`; framework bridge `runtime/pf_native.c` | Partial; smoke and HTTP JSON integration | Bridge maps JSON null to POORIA nil; object keys must be Text; no upstream user-facing JSON stdlib. |
| Database connectivity | None | None | Missing; no DB test | `pooria-db` snapshot had only a README; no fictional adapter is provided. |
| Error handling | `attempt`/`rescue`, `raise`; HTTP wrapper returns generic 500 | POORIA VM `src/vm.c`; PF `src/Http.por` | Implemented for synchronous errors; PF HTTP integration verifies handler errors minimally | No finally/defer; errors after client handoff have limited logging; native boundary errors are catchable but parser failures close client. |
| Module system | `use Strings.` / `use "../src/Http".` | upstream `src/compile.c`, sema/module resolver | Implemented/partial; multiple modules compile in PF tests | Compile-time imports, no dynamic loader, visibility annotations, namespace aliasing or cycles. |
| Type system | `Int`, `Num`, `Bool`, `Text`, records, `List[T]`, `Map[K,V]`, `Any`, `Func` | upstream `src/type.c`, `sema.c` | Implemented/partial; upstream type/unit tests | No classes, no general user-defined generic declarations; `Any` and dynamic function signatures limit static guarantees. |
| Runtime reliability | checked bytecode, VM errors, tracing GC and stress mode | upstream `src/verify.c`, `vm.c`, `gc.c` | Implemented/partial; upstream suites and PF `POR_GC_STRESS=1` tests | Not formally verified or sandboxed; upstream stderr warnings noted in audit. |
| Package integration | upstream `por install` / lockfile/manifest APIs | upstream `src/pkgman.c`, `resolver.c`, `manifest.c`, `lockfile.c` | Implemented/partial; package unit/E2E suites | Framework plugin ABI/discovery is absent; remote registry trust policy remains upstream-defined. |
| Testing infrastructure | upstream `por test`, PF `./bin/pooria test` | upstream `src/cmd_test.c`; PF `tests/` | Implemented/partial; 496+149+49+69+10 upstream summaries and PF smoke/TCP checks | No coverage measurement; PF test harness uses Python only as external test driver. |
| Configuration | PF `Native.pf_env`; readiness demo reads `PF_READINESS_MODE` and `PF_READINESS_GREETING` | PF C bridge and POORIA demo | Partial; executable demo | No typed config package, `.env` parser or secrets vault. |
| Logging | upstream `print`; development server writes errors to stdout | `src/natives.c`; `src/Http.por` | Minimal only | No levels, structured records, rotation or sinks. |
| Resource management | explicit `pf_http_close`; server closes accepted client after response | PF `runtime/pf_native.c`, `src/Http.por` | Partial; HTTP integration exercises normal closure | No RAII/finally; process-global descriptors and cancellation need more work. |
| Concurrency | None | VM is synchronous | Missing; no tests | Do not use simultaneous requests/threads with a VM. |
| Security primitives | `Native.pf_random_token`, `pf_constant_time_equal`; HTML escaping | PF native boundary and `src/Security.por` | Partial; token format, equality, header and escaping smoke tests | Random token only is not password hashing or signed auth; no TLS, password KDF, MAC, CSRF or sandbox. |

## Executable integration sketch

The complete working proof is `examples/framework-readiness/server.por`. In brief, it loads configuration from environment variables, initializes routes and middleware in a POORIA function, returns JSON responses, and catches a route error:

```pooria
let configured_mode be Native.pf_env("PF_READINESS_MODE").
if configured_mode != nil then
  set config.mode to configured_mode.
end
Router.get(routes, "/ready/:name", readiness_handler).
let app be Http.listen("127.0.0.1", 18090, routes).
Http.serve(app, 0).
```

Run and test via `./bin/pooria run examples/framework-readiness/server.por`, then request `/ready/PF`. Database is deliberately marked **blocked**, not simulated. The CI/local integration test starts this exact POORIA program, requests it over TCP, verifies middleware/config/JSON/error paths, and stops it.
