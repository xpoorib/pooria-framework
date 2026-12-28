# Security

**PF is experimental and not production-ready.** The integrated server is a sequential HTTP/1.1 application server, not a hardened edge proxy.

## Present controls and evidence

- Current HTTP/Web application bounds request headers and bodies, rejects unsupported/ambiguous framing, closes connections, and reports errors through the JSON API layer; upstream `docs/FRAMEWORK.md` records precise limits.
- Current application configuration validates port and body-size ranges and restricts CORS origin syntax before response generation; live negative tests cover invalid values.
- The framework adds `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, and `Referrer-Policy: no-referrer` to handled routes.
- `framework/Auth.pooria` delegates password hashing to OpenSSL `EVP_PBE_scrypt`, with system-provided entropy and bounded parameters in the C extension. It is a KDF helper only; see `docs/AUTHENTICATION.md`.
- The current framework Store uses the experimental PooriaDB SQL engine through a narrow POORIA binding. The upstream engine documents non-thread-safe embedded handles and a one-writer-process-per-file assumption; durability/security guarantees are not established. The framework also caps JSON documents at 3400 bytes and uses bound SQL values. The older optional SQLite adapter remains a separate compatibility component, and the language's key-value `DB` is not the current Store backend.
- The original PF HTML escaping/legacy HTTP implementation remains tested by the legacy suite.

## Missing; do not assume protected

PF does not implement TLS termination, persistent sessions, secure cookies, CSRF protection, a login/account system, authorization policy, rate limiting, MFA, secrets management/rotation, or a comprehensive security-header policy. The upstream HTTP server is synchronous and sequential. The DB is single-process/single-writer. The framework has no production security certification or threat-model review. Do not use it for sensitive or public-facing production workloads without independent hardening and review.

Scrypt does not by itself provide authentication or account security. Base64 is encoding, not encryption. HTML escaping applies only to HTML text contexts and is not appropriate for JavaScript, CSS, URLs, SQL, or all HTML attributes. Do not execute untrusted POORIA source or packages in a privileged process; the language runtime is not a sandbox.

## Runtime and dependencies

The current build fetches a pinned upstream compiler/VM and integrates PF host calls. The native bridge includes filesystem/process/socket operations from both current upstream and legacy framework APIs. Runtime capability isolation is not provided. SQLite and OpenSSL are host libraries, not vendored dependencies.

See `docs/FRAMEWORK_IMPLEMENTATION.md`, `docs/SECURITY_STATUS.md`, and upstream `docs/FRAMEWORK.md` / `docs/DATABASE.md` from the pinned language checkout for full boundaries and test evidence.

## Reporting

Please report suspected vulnerabilities privately through the repository's GitHub Security Advisories feature. Do not include secrets or exploit payloads in public issues.
