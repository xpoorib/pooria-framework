# Roadmap

This is a list of unimplemented work, not a support promise. The current delivered scope is a POORIA-first experimental app stack over the pinned language `Web`/`API` modules and the pinned PooriaDB SQL engine, with a tested CRUD example. The language project's built-in `DB` is distinct and not the current Store backend. See `docs/FRAMEWORK_IMPLEMENTATION.md` and `DATABASE.md` for what exists today.

## Near-term framework work

- Add framework-owned migration/version policy and admin-safe backup/restore around the upstream KV store; preserve its documented single-writer model.
- Improve structured logging, request correlation, configurable timeouts, and failure reporting without claiming concurrent request safety.
- Add property/negative testing for user-controlled path/header values and middleware error unwinding.
- Publish package layout/documented install workflow only after validating POORIA module packaging against the current language package manager.

## Security / deployment

- Design persistent sessions, cookie settings, CSRF, authorization, rate limiting and account flows from an explicit threat model; do not improvise cryptographic protocols.
- Add TLS deployment examples and a hardened reverse-proxy recipe; the built-in Web server remains development-grade.
- Review password-KDF parameter upgrades and OpenSSL portability for the optional legacy scrypt helper.
- Test backup, recovery, locking and crash behavior of the KV DB with reproducible destructive test fixtures before operational durability claims.

## Platform and tooling

- Verify the full native bridge and framework on Windows and macOS; this workspace only verifies Linux/POSIX.
- Add generator/scaffolding commands and structured documentation only when their package/project contracts are stable.
- Keep the old PF API isolated under `tests/legacy-run.sh` until a deliberate compatibility removal decision; never silently mix its compiler pin with current modules.

No current milestone claims complete framework parity, a general relational DB/ORM, or production readiness.
