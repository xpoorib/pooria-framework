# Installation

## Requirements

The current build targets Linux/POSIX and requires Git, a C11 compiler, Make, Python 3, and Bash. The optional SQLite/scrypt compatibility bridge additionally needs host SQLite 3 and OpenSSL `libcrypto` with `EVP_PBE_scrypt`. Native libraries are not bundled.

## Build from source

```sh
git clone https://github.com/xpoorib/pooria-framework.git
cd pooria-framework
./tools/build.sh
```

The build fetches POORIA language at the exact revision pinned in `tools/build.sh`, adds the small PF native registry hook, and writes `bin/por-pf`. The current framework modules are ordinary `.pooria` files under `framework/`. The upstream checkout and generated files live under ignored `.build/`.

To run the preserved prior framework/compiler integration only:

```sh
./tools/build-legacy.sh
./tests/legacy-run.sh
```

## Verify

```sh
./bin/pooria doctor
./bin/pooria check examples/framework-api/server.pooria
./tests/run.sh
```

`bin/pooria` delegates to the current language CLI, with small framework build, serve, test, and doctor commands. It is a checkout launcher, not a system-wide installer.

## Platform and deployment limitations

The current stack is locally verified on Linux/POSIX. The HTTP server is development-grade, synchronous, and sequential. It does not provide TLS; terminate TLS at a trusted reverse proxy. The framework is not production-ready; see `SECURITY.md` and `docs/FRAMEWORK_IMPLEMENTATION.md`.
