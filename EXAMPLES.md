# Examples

## Current framework app

- `examples/framework-api/server.pooria` — POORIA Framework application built from `Web`, `API`, and `DB`, with validated config, security headers, and persistent JSON CRUD.
- `tests/framework_api_integration.py` — black-box client harness for real HTTP behavior (test infrastructure only; app logic is POORIA).

Run the current app:

```sh
./tools/build.sh
PF_PORT=8080 PF_DATABASE=./items.db ./bin/pooria serve examples/framework-api/server.pooria
```

## Preserved compatibility examples

The original PF API is retained under `examples/*.pooria` and `examples/framework-readiness/`; these programs target the earlier compiler pin and can be run/checked with:

```sh
./tools/build-legacy.sh
PF_POR="$PWD/bin/por-pf-legacy" ./bin/pooria run examples/hello.pooria
```

The `legacy-run.sh` test suite verifies all supported legacy examples. New projects should use the current framework API and avoid mixing modules across compiler generations.
