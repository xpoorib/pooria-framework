# POORIA Language Compatibility

This report is based on the official `xpoorib/pooria-language` source and specification at commit `b6845b72c8e83d46e68509623aea11453e0ee3f2` (2026-12-15), built with `make -j2`. PF's build reuses that exact revision and adds `runtime/pf_native.c` through a small, reproducible patch. It does not translate application code into another language.

## Verified language capabilities

- C11 compiler and bytecode VM; the compiler pipeline includes lexer, parser, static analysis, lowering/code generation, bytecode verification, and VM execution.
- POORIA 0.1.0 syntax: sentence-ending `.`, `let`/`fix ... be`, `set ... to`, `if`/`while`/`for`, `function`, records (`type Name { field as Type }`), and `attempt`/`rescue`.
- Static primitive types `Int`, `Num`, `Bool`, `Text`, `Void`, `Nil`; records, closures/functions, `List[T]`, `Map[K,V]`, and `Any`.
- Module imports from the embedded standard library, relative `.por` files, and package modules.
- A mark-and-sweep VM heap, closures/cells, catchable runtime errors, filesystem and collection standard-library primitives, time support, JSON for package tooling, and a package manager.
- Official compiler commands include `run`, `build`, `check`, `test`, formatting, REPL, and package commands. The upstream test suite is distinct from PF's own test suite.

## Verified limitations relevant to PF

The upstream runtime does not provide a general HTTP server or socket API, runtime JSON-to-POORIA conversion, database bindings, class-based object model, reflection, FFI/plugin ABI, async/concurrency primitives, or a debugger/LSP. The language uses records, not classes. It has no `finally`, nullable types, type-safe general-purpose callbacks with arbitrary signatures, or general package-registry integration from application code. Compiler/runtime support is POSIX-focused for PF's native socket and process portions.

## PF native bridge

The C registry is linked only when building with `tools/build.sh`. POORIA declarations are kept in `src/Native.por`; a native name missing from the registry fails at runtime. The current boundary includes JSON conversion, URL/base64 helpers, OS random token generation, HTTP listen/accept/send/close, process execution for CLI orchestration, filesystem helpers, environment reads, and CLI argument transport. Its request parser limits headers to 64 KiB and bodies to 16 MiB and accepts one request per connection. It rejects transfer-encoding and duplicate content-length framing, and runs synchronously.

The VM is garbage-collected. Native code must root freshly allocated POORIA objects across further allocations. PF's native bridge explicitly roots map values and compound results; the smoke/integration suite is also run with the upstream `POR_GC_STRESS=1` mode.

## Compatibility policy

Only syntax exercised by real compiler runs is shown in examples. Database, ORM, authentication, sessions, uploads, background jobs, package-manifest support at PF level, and template inheritance are not implemented by this repository today. See [ROADMAP.md](ROADMAP.md); these are not implied by the directory layout.
