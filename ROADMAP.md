# Roadmap

This roadmap is a list of unimplemented work, not a promise of support dates.

## Foundation follow-up

- Keep `docs/FRAMEWORK_READINESS_AUDIT.md` synchronized with the pinned language revision; upstream compiler/runtime improvements require a separately checked-out, authorized `pooria-language` branch.
- Promote a complete networking, portable filesystem, public JSON, and SQLite driver only after the language repository exposes tested, stable host interfaces; the current docs report blockers rather than simulating them.

- Harden HTTP parsing/response semantics, expose structured request types, add more parser fuzzing, and support configurable limits/timeouts.
- Expand tests for nested middleware, error unwinding, GC stress, headers and malformed requests.
- Add native filesystem/status primitives only as needed and provide a broader example set.

## Major blockers / future subsystems

- Investigate the separate POORIA Database project and available vetted drivers before defining any database/ORM API.
- Add a tested driver abstraction, prepared statements, migrations, and transactional semantics only after a real supported driver is available.
- Integrate a vetted crypto library for password KDF/MAC/signature use; never implement custom cryptography.
- Design secure sessions, CSRF, authn/authz, rate limiting, and uploads with threat models and tests.
- Add TLS deployment guidance, improved HTTP behavior, and concurrency only if supported safely by the VM/toolchain.
- Specify package/plugin formats against official POORIA package APIs; implement safe templates beyond escaped interpolation.
- Build a broader test/reporting/debugging/docs-generation system after core abstractions stabilize.

## Not done

No current milestone claims full framework parity or production readiness. See each subsystem document for current status.