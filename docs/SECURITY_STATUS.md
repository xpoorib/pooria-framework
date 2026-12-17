# Security capability status

## Implemented and exercised

- Password hashing/verifying through OpenSSL `EVP_PBE_scrypt`; system CSPRNG salt, bounded parameters, strict encoded-format check, constant-time derived-key compare. See `AUTHENTICATION.md`.
- SQL values bound through SQLite prepared statements; single statement APIs reject SQL tail content, types and resource limits are checked. Trusted migration scripts are a separate explicitly documented surface.
- Query-builder identifiers, operators and sort directions are allowlisted/validated at SQL construction time; values remain parameters.
- Existing HTTP protections and their tests are described in `FRAMEWORK_READINESS_AUDIT.md`.

## Partial or missing

Persistent sessions, cookie signing/encryption and lifecycle, CSRF tokens, rate limiting, MFA, authorization policy, secret management/rotation, security headers and a comprehensive threat-model-driven security review are **not implemented** by the database/auth additions. The KDF format and parameter-upgrade flow are PF-specific and need further review before adopting for long-lived production data. This repository has only been exercised in the Linux environment; do not infer portability or a production security certification.

Do not pass user data to trusted SQL scripts. Do not store passwords except as encoded results of `Auth.hash_password`, and do not log passwords or derived encodings unnecessarily.
