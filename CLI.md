# CLI

`bin/pooria` is a checkout launcher for the current pinned POORIA command-line tool. Except for the framework-specific shims below, arguments are forwarded to the language CLI.

```sh
./bin/pooria help
./bin/pooria run examples/framework-api/server.pooria
./bin/pooria check framework/Store.pooria
./bin/pooria fmt --check framework
```

Framework shims:

- `pooria build` runs `tools/build.sh` to fetch/build the pinned compiler and host bridge.
- `pooria serve FILE` is an alias for `por run FILE` (the POORIA app owns its listener configuration).
- `pooria test` runs both current and retained compatibility suites via `tests/run.sh`.
- `pooria doctor` prints the language version and checks required native library linkability.

The old POORIA-based command dispatcher in `src/Cli.pooria` remains solely for the compatibility runtime and is selected by the legacy test harness. No app scaffolding, migration generator, or deployment packager is claimed.
