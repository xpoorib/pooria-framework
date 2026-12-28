# Deployment

**Experimental only. The current POORIA server is not a hardened production edge server.** It is HTTP/1.1, sequential, synchronous, and closes each connection. TLS is not provided; use a maintained TLS-terminating reverse proxy on a trusted network boundary. The proxy does not supply missing application identity, authorization, sessions, CSRF or rate limiting.

## Local service

```sh
./tools/build.sh
PF_HOST=127.0.0.1 PF_PORT=8080 PF_DATABASE=/var/tmp/pf-items.db \
  ./bin/pooria serve examples/framework-api/server.pooria
```

For a reverse proxy, bind `PF_HOST` to the private interface reachable by that proxy. Binding `0.0.0.0` exposes the app on all interfaces and must be an explicit choice. Set `PF_MAX_BODY` within the enforced 1 KiB–16 MiB range. Configure CORS only when needed; do not use wildcard as a default.

The current Store uses embedded PooriaDB, which holds an exclusive advisory lock while open and assumes a single writer process per database file. Do not start multiple workers against the same file. PooriaDB is experimental; its durability/recovery guarantees are not independently established. Backups, crash/recovery validation, monitoring and operational rotation procedures remain application/deployment responsibilities.

## Not supplied

No TLS, process supervisor, container image, production web-server adapter, concurrent workers, zero-downtime migrations, secret manager, health-based orchestration, secure session/cookie system, authz policy, CSRF, rate limiting, or production security/load certification is included. The current examples demonstrate framework behavior only.
