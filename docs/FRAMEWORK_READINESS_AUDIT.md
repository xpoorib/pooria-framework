# Framework-readiness audit of the pinned POORIA language

**Scope note:** The user-requested language repository is `xpoorib/pooria-language`, but this session's checked-out repository and permitted working branch are `xpoorib/pooria-framework` / `arena/5db096a4-pooria-framework`. Per session constraints, work remains on that branch. This audit examines the pinned source copied by `tools/build.sh`; it is not a claim that language-repository source has been changed.

**Inspected revision:** `b6845b72c8e83d46e68509623aea11453e0ee3f2` (2026-12-15).
**Canonical specification read:** upstream `spec/POORIA.md`.
**Local verification:** `./tests/run.sh` invokes upstream `make test` then PF compile, smoke, CLI, and TCP integration tests.

## Summary

POORIA at this revision is a real statically-typed compiler and bytecode VM, not a sketch. It has a substantial front end, verifier, GC, modules, records, closures, catchable errors, standard library, package manager, formatter, test runner, and fuzz smoke targets. It is **not yet a complete framework host runtime**: there is no upstream general networking/server API, async scheduler, database API, or comprehensive standard library. The framework bridges some host operations separately in its own C integration. That bridge does not turn the missing capabilities into upstream language features.

## Subsystem findings

| Area | Classification | Source evidence / findings |
|---|---|---|
| Build/compiler pipeline | Implemented/tested | Upstream `Makefile`; `source.c`, `lexer.c`, `parser.c`, `sema.c`, `lower.c`, `codegen.c`, `bc.c`, `verify.c`, `compile.c`. Compiler emits custom bytecode and checks it. |
| Lexer/parser/AST | Implemented/tested | `lexer.*`, `parser.*`, `ast.h`; statement terminators and block syntax defined in canonical spec. |
| Types/semantics | Partial | `type.c`, `sema.c`; primitives, records, list/map generic constructors, function signatures and dynamic `Any`. No classes, inheritance, traits, or arbitrary user-defined generic type constructors. |
| Runtime / errors | Implemented/tested | `vm.c`, `value.c`, `gc.c`; custom VM, bytecode dispatch, catchable Error, closure cells. Synchronous execution and explicit `attempt`/`rescue`; no `finally`. |
| GC / verifier | Implemented/tested at pinned snapshot | `gc.c`, `verify.c`, GC stress flag in `vm.c`; upstream status reports GC stress and verifier regression work. Runtime still requires careful native rooting. |
| Modules/visibility | Partial | `compile.c` resolves standard-library, quoted relative and installed package modules. Top-level declarations are module members; there is no separate access-control/export visibility system. Imports compile-time only. |
| Stdlib | Partial | Actual modules under `lib/`: `Math`, `Strings`, `Collections`, `IO`, `Files`, `Time`. This is useful but not the requested `std.net`, `std.http`, `std.path`, `std.crypto`, etc. |
| Filesystem | Partial | `natives.c` implements whole-file and directory operations; `Files.por` exposes wrappers. No general handle type, path normalization/joins contract, async I/O or portable secure temp-file API. |
| Networking | Partial, wrong abstraction for server use | `src/http.c` implements outbound HTTP for registry/package retrieval; not a public socket API or HTTP server. PF has its own POSIX-native listener/parser/response code in a separate repository boundary. |
| JSON | Internal/partial | `src/json.c` is a C JSON parser/DOM consumed internally by package tooling. Upstream public user programs do not get general runtime JSON-to-Value conversion from it. PF has independent conversion functions. |
| Database | Missing | No upstream connection/driver/prepared statement/result/transaction module was found. Separate `xpoorib/pooria-db` was inspected at `9e3e5793cf3610a41e6953a5b84272ea053ea0d4`, whose tree contains only README.md. |
| Async/concurrency | Missing | VM has no task object, scheduler, event loop, future/promise, cancellation or thread-safety contract. Do not introduce worker threads around a shared VM. |
| Package manager | Implemented, scope-limited | Manifest, semver, lockfile, archive, resolver, registry and CLI sources in `src/`; upstream tests exercise package workflows. It is a language package manager, not a framework plugin ABI. |
| CLI/tooling | Mixed | `cli.c`, `cmd_test.c`, `fmt.c`, `cmd_pkg.c` implement commands; upstream docs classify linter/docgen/clean/LSP/debugger commands as stubs/missing. Formatter/test command have actual tests. |
| VS Code | Separate extension, partial | `vscode/` contains a TypeScript extension and tests. Its presence does not imply compiler-native LSP/DAP. |
| CI/platforms | External evidence required | Upstream `.github/workflows` include configured platform jobs. This local audit only executed Linux/POSIX; PF's native bridge uses POSIX calls. Do not infer passing Windows/macOS from a local Linux run. |
| Security | Partial | Verifier, package validation/integrity, parser bounds, error checks exist, but no sandbox, runtime capability model, general networking security policy, TLS or audited crypto API for application code. |

## Baseline result (actual)

`./tests/run.sh` exited 0 on this Linux checkout. Upstream reported 496 unit checks / 0 failures, 149 package checks / 0 failures, 49 integration passed / 0 failed, 69 package tests passed / 0 failed, 10 examples passed / 0 failed, and seven fuzz smoke targets at 3,000 iterations each. The command also emitted an upstream format-truncation compiler warning and a runtime operand-stack-overflow diagnostic on stderr; the suite still reported success. PF smoke and socket-level integration passed separately. This does not certify other OSes or project security.

## Classification definitions

- **Implemented:** source is present and actual tests or executable usage demonstrate it.
- **Partial:** a bounded implementation exists but doesn't meet the full requested contract.
- **Missing:** no implementation in this revision.
- **External/integration-only:** PF's native additions, host libraries, or CI configuration are not upstream language APIs.
- **Broken:** a verified failure; none is promoted as fixed by this audit. The stderr messages above are observations requiring investigation, not proof of a failing test.

## Maintainer handoff

Changes to language compiler/runtime semantics must happen in the language repository on an authorized language branch, with the canonical spec, source, tests, docs, and language CI changed together. This framework repository can maintain an executable compatibility example and pin a toolchain revision, but cannot substitute its status for a language-repository implementation or release.
