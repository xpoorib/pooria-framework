# CLI

`bin/pooria` starts `src/Cli.por`; the launcher only builds a delimited environment argument string and enters the real POORIA VM. Supported commands:

- `help` — usage and command list.
- `build` — rebuilds the pinned POORIA toolchain plus PF native boundary.
- `check FILE` — runs the pinned POORIA checker.
- `run FILE` / `serve FILE` — execute a `.por` program (`serve` is currently an alias).
- `test` — runs the repository test script.
- `doctor` — prints checkout/toolchain and runs `por version`.

Commands execute the official compiler/test infrastructure through an argument-vector subprocess call; no shell is used for user-supplied source paths. The shell `bash` invocation for fixed repository scripts is an infrastructure detail. Arguments containing newline characters and empty arguments are not representable in the current `PF_CLI_ARGS` transport. Generators, migration commands, package commands, optimize, and route listing are not implemented and are not advertised.