# Executable framework-readiness proof

This directory is a runnable, deliberately small POORIA application proving real integration of:

- POORIA application initialization and explicit route registration.
- Configuration reads from `PF_READINESS_MODE` and `PF_READINESS_GREETING`.
- A middleware stage mutating the request before dispatch.
- A JSON response built in POORIA and serialized by the PF runtime bridge.
- POORIA `attempt`/`rescue` handling an intentional route error.
- HTTP routing and request/response transport from the PF integration.

It does **not** claim a database: the upstream language and inspected `pooria-db` snapshot do not provide a working driver/API. Async, TLS and concurrency are also absent.

## Run

```sh
./tools/build.sh
PF_READINESS_MODE=demo PF_READINESS_GREETING=Welcome \
  ./bin/pooria run examples/framework-readiness/server.pooria
```

The service listens on loopback `127.0.0.1:18090`:

```sh
curl -i http://127.0.0.1:18090/ready/POORIA
curl -i http://127.0.0.1:18090/failure
```

The first route returns JSON including the configured mode, greeting and proof that middleware ran. The second returns status 422 with a handled POORIA error. This uses no Python/PHP/JavaScript to execute application logic. A Python test harness only sends TCP requests and checks responses.