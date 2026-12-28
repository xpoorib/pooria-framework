# Contributing

Thanks for helping improve PF. This repository is experimental; please keep claims and documentation aligned with tested behavior.

## Development loop

1. Use the active repository branch supplied by Arena; do not change branches as part of an agent task.
2. Build with `./tools/build.sh` and run `./tests/run.sh`.
3. Write application/framework behavior in POORIA (`.pooria`). Keep C limited to host boundaries; respect VM GC rooting and ownership.
4. Add tests that execute through the pinned `por` compiler/VM. Python may be used as test/build infrastructure, not as a substitute for application execution.
5. Never add handwritten cryptographic algorithms. Require a vetted dependency and known test vectors before exposing cryptographic APIs.
6. Update subsystem docs and state limitations honestly.

## Style and compatibility

Follow the upstream POORIA syntax and verify it with the real compiler. Native declarations belong in `src/Native.pooria` and must match the C registry. Keep the build revision pinned. Do not claim database, security, or production support without functional implementations and relevant tests.

## Pull requests

Include a concise summary, motivation, tests run, compatibility implications, and security/limitations notes. Avoid committing `.build/`, generated binaries, credentials, or unrelated vendored dependencies.