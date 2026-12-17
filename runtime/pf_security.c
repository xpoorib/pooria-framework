#define _POSIX_C_SOURCE 200809L
#include "common.h"
#include "vm.h"
#include "pf_sqlite_api.h"

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define PF_PASSWORD_MAX 4096
#define PF_SCRYPT_N 16384u
#define PF_SCRYPT_R 8u
#define PF_SCRYPT_P 1u
#define PF_SCRYPT_MAXMEM (64u * 1024u * 1024u)
#define PF_SCRYPT_SALT 16
#define PF_SCRYPT_KEY 32

static int sec_arg_text(VM *vm, Value *args, int argc, int index,
                        const char *name, Str **out) {
  if (index >= argc || !is_obj(args[index], OBJ_STR)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Text", name, index + 1);
    return 0;
  }
  *out = (Str *)args[index].o;
  return 1;
}

static int entropy_read(unsigned char *buf, size_t n) {
  int fd = open("/dev/urandom", O_RDONLY);
  if (fd < 0) return 0;
  size_t got = 0;
  while (got < n) {
    ssize_t r = read(fd, buf + got, n - got);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) { close(fd); return 0; }
    got += (size_t)r;
  }
  return close(fd) == 0;
}

static void wipe(void *memory, size_t n) {
  volatile unsigned char *p = (volatile unsigned char *)memory;
  while (n--) *p++ = 0;
}

static void to_hex(const unsigned char *src, size_t n, char *dst) {
  static const char digits[] = "0123456789abcdef";
  for (size_t i = 0; i < n; i++) {
    dst[2*i] = digits[src[i] >> 4];
    dst[2*i + 1] = digits[src[i] & 15];
  }
}

static int from_hex(const char *src, size_t n, unsigned char *dst) {
  for (size_t i = 0; i < n / 2; i++) {
    unsigned char a = (unsigned char)src[2*i], b = (unsigned char)src[2*i + 1];
    int hi = a >= '0' && a <= '9' ? a - '0' :
             a >= 'a' && a <= 'f' ? a - 'a' + 10 :
             a >= 'A' && a <= 'F' ? a - 'A' + 10 : -1;
    int lo = b >= '0' && b <= '9' ? b - '0' :
             b >= 'a' && b <= 'f' ? b - 'a' + 10 :
             b >= 'A' && b <= 'F' ? b - 'A' + 10 : -1;
    if (hi < 0 || lo < 0) return 0;
    dst[i] = (unsigned char)((hi << 4) | lo);
  }
  return 1;
}

static Value n_pf_password_hash(VM *vm, Value *args, int argc) {
  Str *password = NULL;
  if (!sec_arg_text(vm, args, argc, 0, "pf_password_hash", &password)) return val_nil();
  if (password->len < 1 || password->len > PF_PASSWORD_MAX) {
    vm_raise_msg(vm, "security", "pf_password_hash: password length must be 1..%d bytes", PF_PASSWORD_MAX);
    return val_nil();
  }
  unsigned char salt[PF_SCRYPT_SALT], key[PF_SCRYPT_KEY];
  if (!entropy_read(salt, sizeof salt)) {
    vm_raise_msg(vm, "io", "pf_password_hash: operating-system entropy unavailable");
    return val_nil();
  }
  if (!EVP_PBE_scrypt(password->bytes, (size_t)password->len, salt, sizeof salt,
                      PF_SCRYPT_N, PF_SCRYPT_R, PF_SCRYPT_P, PF_SCRYPT_MAXMEM,
                      key, sizeof key)) {
    wipe(salt, sizeof salt); wipe(key, sizeof key);
    vm_raise_msg(vm, "crypto", "pf_password_hash: OpenSSL scrypt operation failed");
    return val_nil();
  }
  char encoded[128];
  int prefix = snprintf(encoded, sizeof encoded, "$pf-scrypt$%u$%u$%u$",
                        PF_SCRYPT_N, PF_SCRYPT_R, PF_SCRYPT_P);
  if (prefix < 0 || (size_t)prefix + 2 * sizeof salt + 1 + 2 * sizeof key >= sizeof encoded) {
    wipe(salt, sizeof salt); wipe(key, sizeof key);
    vm_raise_msg(vm, "crypto", "pf_password_hash: internal encoding length error");
    return val_nil();
  }
  to_hex(salt, sizeof salt, encoded + prefix);
  encoded[prefix + 2 * sizeof salt] = '$';
  to_hex(key, sizeof key, encoded + prefix + 2 * sizeof salt + 1);
  size_t length = (size_t)prefix + 2 * sizeof salt + 1 + 2 * sizeof key;
  wipe(salt, sizeof salt); wipe(key, sizeof key);
  Value result = val_obj(str_new(vm, encoded, (int)length));
  wipe(encoded, sizeof encoded);
  return result;
}

static int constant_time_diff(const unsigned char *a, const unsigned char *b, size_t n) {
  volatile unsigned int diff = 0;
  for (size_t i = 0; i < n; i++) diff |= (unsigned int)(a[i] ^ b[i]);
  return (int)diff;
}

static Value n_pf_password_verify(VM *vm, Value *args, int argc) {
  Str *password = NULL, *stored = NULL;
  if (!sec_arg_text(vm, args, argc, 0, "pf_password_verify", &password) ||
      !sec_arg_text(vm, args, argc, 1, "pf_password_verify", &stored)) return val_nil();
  static const char prefix[] = "$pf-scrypt$16384$8$1$";
  const size_t prefix_len = sizeof prefix - 1;
  const size_t expected_len = prefix_len + PF_SCRYPT_SALT * 2 + 1 + PF_SCRYPT_KEY * 2;
  if (password->len < 1 || password->len > PF_PASSWORD_MAX ||
      (size_t)stored->len != expected_len ||
      memcmp(stored->bytes, prefix, prefix_len) != 0 ||
      stored->bytes[prefix_len + PF_SCRYPT_SALT * 2] != '$')
    return val_bool(0);
  unsigned char salt[PF_SCRYPT_SALT], actual[PF_SCRYPT_KEY], expected[PF_SCRYPT_KEY];
  if (!from_hex(stored->bytes + prefix_len, PF_SCRYPT_SALT * 2, salt) ||
      !from_hex(stored->bytes + prefix_len + PF_SCRYPT_SALT * 2 + 1,
                PF_SCRYPT_KEY * 2, expected)) {
    wipe(salt, sizeof salt); wipe(actual, sizeof actual); wipe(expected, sizeof expected);
    return val_bool(0);
  }
  if (!EVP_PBE_scrypt(password->bytes, (size_t)password->len, salt, sizeof salt,
                      PF_SCRYPT_N, PF_SCRYPT_R, PF_SCRYPT_P, PF_SCRYPT_MAXMEM,
                      actual, sizeof actual)) {
    wipe(salt, sizeof salt); wipe(actual, sizeof actual); wipe(expected, sizeof expected);
    vm_raise_msg(vm, "crypto", "pf_password_verify: OpenSSL scrypt operation failed");
    return val_nil();
  }
  int ok = constant_time_diff(actual, expected, sizeof actual) == 0;
  wipe(salt, sizeof salt); wipe(actual, sizeof actual); wipe(expected, sizeof expected);
  return val_bool(ok);
}

static const NativeEntry SECURITY_TABLE[] = {
  {"pf_password_hash", n_pf_password_hash, 1},
  {"pf_password_verify", n_pf_password_verify, 2},
  {NULL, NULL, 0}
};

const NativeEntry *pf_security_find(const char *name) {
  for (int i = 0; SECURITY_TABLE[i].name; i++)
    if (strcmp(SECURITY_TABLE[i].name, name) == 0) return &SECURITY_TABLE[i];
  return NULL;
}
