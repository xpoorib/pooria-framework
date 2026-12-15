# POORIA language readiness — observed status

This page audits the upstream toolchain revision integrated by this framework build: `xpoorib/pooria-language` commit `b6845b72c8e83d46e68509623aea11453e0ee3f2` (2026-12-15). It is an independent integration note, **not** an authoritative update to the language repository. The current workspace/branch is `xpoorib/pooria-framework`; no source changes are being made to the separate language repository here.

## Status key

- **Implemented/tested**: source exists and the toolchain tests exercise it.
- **Partial**: real functionality exists but not the requested complete capability.
- **Missing**: not implemented in this upstream revision.
- **External/integration-only**: relies on host or third-party behavior; not a POORIA runtime contract.

## Observed subsystem matrix

| Subsystem | Status | Evidence / boundary |
|---|---|---|
| Lexer/parser/AST/sema | Implemented/tested | `src/lexer.c`, `parser.c`, `ast.h`, `sema.c`; upstream unit/integration tests and fuzz smoke. |
| Compiler/IR/bytecode | Implemented/tested | `src/lower.c`, `codegen.c`, `bc.c`, verifier in `verify.c`; `por check/build/dis`. |
| Type system | Partial | Statically checks primitives, records, `List[T]`, `Map[K,V]`, function and `Any` values; no general parametric user-defined types or classes. See `spec/POORIA.md`. |
| Functions/closures/errors | Implemented/tested | `src/vm.c`, `gc.c`, `value.c`; first-class functions, cells, try/rescue and VM faults. No `finally` or structured resource scope. |
| Modules | Partial | Compile-time standard-library, quoted file and installed-package imports in `src/compile.c`; module-level exports; no separate visibility/export declaration or namespace aliasing. |
| Standard library | Partial | `lib/{Math,Strings,Collections,IO,Files,Time}.por`, embedded by `tools/embed.py`; narrow system APIs, not a comprehensive `std.*` library. |
| JSON | Partial/internal | `src/json.c` and `.h` provide a C JSON parser/DOM for package metadata; not a standard POORIA runtime module in upstream baseline. PF adds a separate native bridge for its framework program. |
| Filesystem | Partial | Existing `Files.por`/`natives.c` support basic whole-file and directory operations. No safe handle abstraction, path library, temp-file API or general cross-platform resource model. |
| Networking | Partial/external | `src/http.c` is an outbound package/registry HTTP downloader. No general socket, listener, DNS, UDP, HTTP client/server public POORIA API in upstream runtime. PF's own POSIX-only native layer is outside the language repo. |
| Async/concurrency | Missing | No async task scheduler, futures, event loop, or thread-safe VM contract. VM executes synchronously. |
| Database | PF integration implemented (SQLite only) | `src/Database.por`, native `runtime/pf_database.c`, prepared parameters, transactions, migrations and query builder. No general upstream POORIA DB API; alternate backends/pools/async/ORM remain absent. See `DATABASE_CONNECTIVITY.md`. |
| Password KDF | Implemented/integration-tested | `src/Auth.por` wraps OpenSSL `EVP_PBE_scrypt`; no account/auth/session framework. See `AUTHENTICATION.md` and `SECURITY_STATUS.md`. |
| Package manager | Implemented/partial | `src/pkgman.c`, `resolver.c`, `registry.c`, `manifest.c`, `lockfile.c`, `zip.c`; local/registry workflows and integrity mechanisms have upstream tests. Does not create a PF plugin ABI. |
| CLI | Implemented/partial | `src/cli.c`, `cmd_test.c`, `cmd_pkg.c`; `run/check/build/dis/repl/version/test/fmt/pkg`; selected features remain incomplete/stubbed. |
| Formatter/testing | Implemented/partial | `src/fmt.c`, test command, upstream scripts. No coverage engine; do not infer from command names beyond verified CLI. |
| Linter/docgen/LSP/debugger | Missing/stubbed | Upstream status classifies `lint`, `doc`, `clean`, `lsp`, `dbg` as stubs or missing, not usable tools. |
| Platforms | Partial/external | Upstream Makefile and CI include POSIX and Windows/MinGW paths; this PF integration specifically uses POSIX sockets and `/dev/urandom`. Local run only verifies Linux. |

## Test evidence from this framework checkout

`./tests/run.sh` passed on the local Linux environment and ran the pinned upstream `make test` plus PF checks. Upstream reports: 496 unit checks, 149 package checks, 49 integration, 69 package-manager integration, 10 examples, and seven fuzz-smoke targets at 3,000 iterations each. It emitted a compiler format-truncation warning and an operand-stack-overflow diagnostic on stderr despite exit status 0. These are recorded, not hidden. This run is not evidence for Windows/macOS CI.

## Scope boundary

This report describes capabilities observed at the pinned revision and PF additions. It does not modify or certify `pooria-language` itself; maintainers should update the language source, specification, docs and CI in that repository before declaring those changes part of a language release.