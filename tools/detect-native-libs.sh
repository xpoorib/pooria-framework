#!/usr/bin/env bash
set -euo pipefail
if [[ -n "${PF_NATIVE_LIBS:-}" ]]; then
  printf '%s\n' "$PF_NATIVE_LIBS"
  exit 0
fi
CC_BIN="${CC:-cc}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/probe.c" <<'C'
#include <stddef.h>
#include <stdint.h>
extern int sqlite3_libversion_number(void);
extern int EVP_PBE_scrypt(const char *, size_t, const unsigned char *, size_t,
                          uint64_t, uint64_t, uint64_t, uint64_t,
                          unsigned char *, size_t);
int main(void) {
  int (*db_version)(void) = sqlite3_libversion_number;
  int (*scrypt)(const char *, size_t, const unsigned char *, size_t,
                uint64_t, uint64_t, uint64_t, uint64_t, unsigned char *, size_t) = EVP_PBE_scrypt;
  return (!db_version || !scrypt);
}
C
try_link() {
  "$CC_BIN" "$TMP/probe.c" -o "$TMP/probe" "$@" >/dev/null 2>&1
}
if try_link -lsqlite3 -lcrypto; then
  printf '%s\n' '-lsqlite3 -lcrypto'
  exit 0
fi
if try_link -Wl,-l:libsqlite3.so.0 -Wl,-l:libcrypto.so.3; then
  printf '%s\n' '-Wl,-l:libsqlite3.so.0 -Wl,-l:libcrypto.so.3'
  exit 0
fi
printf '%s\n' 'PF requires SQLite 3 and OpenSSL libcrypto (EVP_PBE_scrypt); set PF_NATIVE_LIBS if installed with nonstandard linker names.' >&2
exit 1
