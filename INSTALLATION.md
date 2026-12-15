# Installation

## Requirements

The supported development build currently targets POSIX systems and requires:

- Git with access to `github.com`.
- GCC or another C11 compiler.
- GNU Make.
- Python 3 (used by upstream POORIA build/embed/test tooling).
- Bash for PF's launcher/test scripts.

## Build from source

```sh
git clone https://github.com/xpoorib/pooria-framework.git
cd pooria-framework
./tools/build.sh
```

The script fetches the exact official POORIA revision recorded in `tools/build.sh`, compiles it with PF's native registry hook, and creates `bin/por-pf`. The upstream checkout and compiled artifacts are kept under ignored `.build/` and are not vendored into the repository. Network access is needed on the first build.

## Verify

```sh
./bin/por-pf version
./bin/pooria doctor
./bin/pooria test
```

`bin/pooria` provides the commands documented in [CLI.md](CLI.md). Add the repository's `bin/` directory to PATH only if you want to invoke it outside the checkout; it is not installed system-wide.

## Limitations

The native HTTP and OS boundary currently uses POSIX sockets and `/dev/urandom`; Windows and TLS are not supported by PF's current implementation. The project does not currently define a published package or release artifact.
