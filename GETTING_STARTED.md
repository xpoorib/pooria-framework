# Getting Started

## Build and verify

```sh
./tools/build.sh
./bin/pooria doctor
./bin/pooria check examples/framework-api/server.pooria
./bin/pooria test
```

The build pins POORIA language commit `9260570e54ee33f0b5b4c603da2542628b23750c`; the full test runner also executes compatibility checks for the older PF modules against their original compiler pin.

## Run the POORIA Framework API

```sh
PF_HOST=127.0.0.1 PF_PORT=8080 PF_DATABASE=./items.db \
  ./bin/pooria serve examples/framework-api/server.pooria
```

The example prints its bound URL. It serves `/health` and JSON CRUD routes under `/api/items`. Create a record with:

```sh
curl -i -H 'Content-Type: application/json' \
  --data '{"name":"Ada","description":"first record"}' \
  http://127.0.0.1:8080/api/items
curl -i http://127.0.0.1:8080/api/items
```

By default the app binds to loopback and port 0, which asks the OS for an ephemeral port. Set `PF_PORT=8080` to select a fixed port. Framework collections persist through the pinned PooriaDB SQL engine using a POORIA wrapper; PooriaDB remains experimental and is not production-certified. The language's own `DB` is a separate key-value module. See [DATABASE.md](DATABASE.md) and [docs/FRAMEWORK_IMPLEMENTATION.md](docs/FRAMEWORK_IMPLEMENTATION.md) for storage details, config, routes, and limits.

## Framework wiring in POORIA

```pooria
use "../../framework/Config".
use "../../framework/Framework".
use "../../framework/Resources".
use "../../framework/Store".

let config be Config.load().
let application be Framework.create(config).
let store be Store.open(config.database_path).
Resources.register(application, store).
Framework.run(application).
```

The complete example is `examples/framework-api/server.pooria`. Handlers and policy are POORIA code; the HTTP/API/persistent-store primitives come from the pinned official language standard library.

## Compatibility modules

The older `src/Http.pooria`, `src/Router.pooria`, and SQLite modules target the previous language compiler revision. They remain preserved and tested by `./tests/legacy-run.sh`. New application development should start from the current `framework/` modules and the `Web`, `API`, and `DB` libraries.
