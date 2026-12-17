# Developer tooling audit

The pinned language contains a compiler/CLI, formatter, test runner, package commands, and a separate VS Code extension. These must be distinguished from advertised but incomplete tools. Upstream `docs/STATUS.md` at the pinned checkout calls lint/doc/clean/LSP/debug commands stubs or missing (the VS Code extension is a separate implementation, not a compiler-native LSP server or debugger).

PF's own `bin/pooria` command is written in POORIA except for a small Bash argument/bootstrap launcher. It dispatches `help`, `build`, `check`, `run`, `serve`, `test`, and `doctor`; `serve` aliases `run`. It does not implement generators, database commands, linting, docs generation, LSP or DAP.

The local test runner uses upstream `make test` and a Python TCP test harness. No code coverage is collected. CI workflows in the language clone are configuration, not a result of this Linux-only local run. See the upstream pinned `docs/STATUS.md`, `src/cli.c`, `src/fmt.c`, `src/cmd_test.c`, and `vscode/` for source evidence.