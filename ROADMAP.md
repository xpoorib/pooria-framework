# Roadmap

This roadmap is a list of unimplemented work, not a promise of support dates.

## Foundation follow-up

- Keep `docs/FRAMEWORK_READINESS_AUDIT.md` synchronized with the pinned language revision; upstream compiler/runtime improvements require a separately checked-out, authorized `pooria-language` branch.
- Promote networking, portable filesystem, and public JSON APIs only after the language repository exposes tested, stable host interfaces. PF's current SQLite binding is a separate POSIX-oriented native integration and does not establish an upstream POORIA database contract.

- Harden HTTP parsing/response semantics, expose structured request types, add more parser fuzzing, and support configurable limits/timeouts.
- Expand tests for nested middleware, error unwinding, GC stress, headers and malformed requests.
- Add native filesystem/status primitives only as needed and provide a broader example set.

## Major blockers / future subsystems

- Extend the tested SQLite-only binding with connection lifetime management at VM shutdown, portability checks, and a broader database-driver abstraction only if real drivers are available.
- Add secure persistent sessions, cookie policy/signing, CSRF, authn/authz, rate limiting, and uploads with threat models and negative/integration tests.
- Review the PF scrypt encoding/parameter-upgrade policy and dependency support across target platforms; never implement custom cryptography.
- Add TLS deployment guidance, improved HTTP behavior, and concurrency only if supported safely by the VM/toolchain.
- Specify package/plugin formats against official POORIA package APIs; implement safe templates beyond escaped interpolation.
- Build a broader test/reporting/debugging/docs-generation system after core abstractions stabilize.

## Not done

No current milestone claims full framework parity or production readiness. See each subsystem document for current status.