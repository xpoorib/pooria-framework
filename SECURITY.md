# Security

**PF is experimental and is not suitable for production or sensitive data.** The current server is a minimal synchronous development server, not a hardened HTTP implementation.

## Present controls

- `pf_random_token(n)` reads entropy from `/dev/urandom` and returns unpadded base64url, with a minimum of 16 entropy bytes. Availability depends on the host OS.
- HTTP parser bounds request headers (64 KiB) and body content (16 MiB), uses receive/send timeouts, rejects `Transfer-Encoding`, duplicate `Content-Length`, unsupported `Expect`, and malformed content lengths, and closes each connection after one response.
- `pf_http_send` rejects carriage returns/newlines in supplied response header lines.
- `Security.escape_html` encodes ampersand, angle brackets, quotation mark, and apostrophe for HTML text interpolation. Templates autoescape variable values.
- Router path values are matched as literal segments; no regex evaluation or route expression evaluation is performed.

## Missing; do not assume protected

PF does not implement TLS, authentication, authorization, secure/persistent sessions, CSRF tokens/verification, password hashing, MAC/signature verification, a vetted hash/KDF binding, SQL, prepared statements, database access, upload validation, rate limiting, CORS, security headers, or secure configuration/secret stores. Do not store credentials or sensitive personal data. `pf_constant_time_equal` alone is not a MAC and must not be treated as authentication. Base64 is encoding, not encryption. HTML escaping is not appropriate for JavaScript, CSS, URL, SQL, or attribute-specific contexts.

No custom hash or password KDF is exposed. Adding cryptographic operations requires a vetted system/library dependency and test vectors; a handwritten implementation is expressly out of scope.

## Reporting

Please report suspected vulnerabilities privately through the repository's GitHub Security Advisories feature. Do not include secrets or exploit payloads in public issues.
