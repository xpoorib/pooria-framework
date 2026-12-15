# Getting Started

## Build and run

```sh
./tools/build.sh
./bin/pooria run examples/hello.por
```

The server listens at `127.0.0.1:8080`. In another terminal:

```sh
curl -i http://127.0.0.1:8080/
```

Stop the process with Ctrl-C. The JSON example listens at `127.0.0.1:18089`:

```sh
./bin/pooria run examples/api.por
curl -i 'http://127.0.0.1:18089/v1/hello/Ada?source=docs'
curl -i -X POST -H 'Content-Type: application/json' \
  --data '{"message":"hello"}' http://127.0.0.1:18089/v1/echo
```

## Add a route

```pooria
use "../src/Http".
use "../src/Router".
use "../src/Response".

function show(request as Any, params as Map[Text, Any]) as Any
  return Response.text("Welcome " + to_text(params["name"])).
end

let routes be Router.create().
Router.get(routes, "/users/:name", show).
let server be Http.listen("127.0.0.1", 8080, routes).
Http.serve(server, 0).
```

The example shows verified POORIA syntax; functions are callback values, records use `{ ... }`, statements end in periods, and updates use `set`. Current HTTP server processing is synchronous and one-request-per-connection.

## Test your change

```sh
./bin/pooria check path/to/program.por
./bin/pooria test
```

The PF suite compiles example modules, runs POORIA smoke tests with GC stress, and exercises the live HTTP API over TCP. See [TESTING.md](TESTING.md).
