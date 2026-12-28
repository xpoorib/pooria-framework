# Networking status

The current build pins POORIA language commit `9260570e54ee33f0b5b4c603da2542628b23750c`. It includes `Net` primitives and the `Web` HTTP/1.1 server used by `framework/Framework.pooria` and `examples/framework-api/server.pooria`; the framework test starts a real listener and exercises CRUD over TCP.

`Web` is synchronous and processes one connection/request at a time, closes every connection, has no TLS/HTTP2/keep-alive, and is not a hardened public edge server. The networking guide at the pinned upstream `docs/FRAMEWORK.md` describes request limits and protocol behavior. Terminate TLS at a trusted reverse proxy and do not expose the development server directly.

The earlier PF native HTTP implementation remains in `runtime/pf_native.c` for the compatibility API and is covered by `tests/legacy-run.sh`. Neither interface defines an async scheduler or thread-safe VM contract.
