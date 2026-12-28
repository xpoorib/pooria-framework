# Authentication and password hashing

## Implemented

`src/Auth.pooria` exposes password hash and verify helpers. They call the system OpenSSL `EVP_PBE_scrypt` implementation, with a random 16-byte salt read from `/dev/urandom`, scrypt parameters N=16384, r=8, p=1, 32-byte derived key, and a 64 MiB maximum memory budget. The self-describing `$pf-scrypt$16384$8$1$...` encoding is validated before work; derived keys are compared in constant time. The encoded string stores no plaintext password. `tests/passwords.pooria` and `examples/database.pooria` exercise the real OpenSSL-linked implementation.

This is a real KDF primitive, not a complete authentication system. The encoding is a PF-defined format, not a standardized PHC string. Applications should use TLS, rate-limit login attempts, and define account recovery/upgrade policy. Availability of system entropy and OpenSSL scrypt support is required.

## Not implemented / not claimed

- User/account lifecycle, login endpoints, authorization policy or MFA.
- Persistent sessions, cookie signing/encryption, CSRF protection, session rotation/revocation or secure cookie policy.
- A session store or key-management/rotation workflow.
- General-purpose password policy or KDF parameter-upgrade migration.

Do not treat the framework as production-ready authentication or session infrastructure. See `SECURITY_STATUS.md` for the remaining security boundary.
