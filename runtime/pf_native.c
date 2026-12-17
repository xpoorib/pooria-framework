#define _POSIX_C_SOURCE 200809L
#define _DEFAULT_SOURCE
/* POORIA Framework native host boundary.
 *
 * This file is linked into a pinned POORIA compiler/VM. It intentionally has
 * no framework policy: HTTP parsing, SQL, sessions, routing and security
 * policy live in framework POORIA modules. Keeping the boundary small makes the framework
 * auditable and keeps application code on the real POORIA toolchain.
 */
#include "pf_native.h"
#include "common.h"
#include "json.h"

#include <arpa/inet.h>
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#define PF_MAX_HEADER (64u * 1024u)
#define PF_MAX_BODY   (16u * 1024u * 1024u)
#define PF_MAX_LINE   (16u * 1024u * 1024u)

/* ---- small value helpers --------------------------------------------- */

static int arg_text(VM *vm, Value *a, int n, int i, const char *fn, Str **out) {
  if (i >= n || !is_obj(a[i], OBJ_STR)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Text", fn, i + 1);
    return 0;
  }
  *out = (Str *)a[i].o;
  return 1;
}

static int arg_int(VM *vm, Value *a, int n, int i, const char *fn, int64_t *out) {
  if (i >= n || a[i].tag != VAL_INT) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Int", fn, i + 1);
    return 0;
  }
  *out = a[i].i;
  return 1;
}

static int arg_list(VM *vm, Value *a, int n, int i, const char *fn, List **out) {
  if (i >= n || !is_obj(a[i], OBJ_LIST)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be List", fn, i + 1);
    return 0;
  }
  *out = (List *)a[i].o;
  return 1;
}

static Value text_value(VM *vm, const char *s) {
  return val_obj(str_new(vm, s ? s : "", (int)strlen(s ? s : "")));
}

static void set_cloexec(int fd) {
  int flags = fcntl(fd, F_GETFD);
  if (flags >= 0) (void)fcntl(fd, F_SETFD, flags | FD_CLOEXEC);
}

static Value text_value_n(VM *vm, const char *s, size_t n) {
  if (n > INT_MAX) {
    vm_raise_msg(vm, "fault", "pf: text result is too large");
    return val_nil();
  }
  return val_obj(str_new(vm, s, (int)n));
}

static void map_text(VM *vm, Map *m, const char *key, Value value) {
  /* The value may be a freshly allocated object passed by the caller. Root it
   * before allocating the key; the VM may collect on that allocation. */
  vm_push(vm, value);
  Str *k = str_new(vm, key, (int)strlen(key));
  map_set(vm, m, val_obj(k), value);
  vm_pop(vm);
}

static void map_text_str(VM *vm, Map *m, const char *key, const char *value) {
  map_text(vm, m, key, text_value(vm, value));
}

static void map_text_int(VM *vm, Map *m, const char *key, int64_t value) {
  map_text(vm, m, key, val_int(value));
}

/* ---- JSON bridge ------------------------------------------------------ */

static Value json_to_value(VM *vm, Json *j, int depth);

static Json *value_to_json(VM *vm, Value v, int depth);

static Value json_to_value(VM *vm, Json *j, int depth) {
  if (!j) return val_nil();
  if (depth > 64) {
    vm_raise_msg(vm, "fault", "pf_json_parse: nesting exceeds 64 levels");
    return val_nil();
  }
  switch (j->kind) {
    case JSON_NULL: return val_nil();
    case JSON_BOOL: return val_bool(j->u.b);
    case JSON_NUM:
      if (j->u.num == (double)(int64_t)j->u.num &&
          j->u.num >= -9007199254740991.0 && j->u.num <= 9007199254740991.0)
        return val_int((int64_t)j->u.num);
      return val_num(j->u.num);
    case JSON_STR: return text_value(vm, j->u.str);
    case JSON_ARR: {
      List *l = list_new(vm, j->u.arr.len);
      vm_push(vm, val_obj(l));
      for (int i = 0; i < j->u.arr.len; i++) {
        Value item = json_to_value(vm, j->u.arr.items[i], depth + 1);
        if (vm->has_error) { vm_pop(vm); return val_nil(); }
        list_push_value(vm, l, item);
      }
      vm_pop(vm);
      return val_obj(l);
    }
    case JSON_OBJ: {
      Map *m = map_new(vm, j->u.obj.len);
      vm_push(vm, val_obj(m));
      for (int i = 0; i < j->u.obj.len; i++) {
        Value item = json_to_value(vm, j->u.obj.vals[i], depth + 1);
        if (vm->has_error) { vm_pop(vm); return val_nil(); }
        map_text(vm, m, j->u.obj.keys[i], item);
        if (vm->has_error) { vm_pop(vm); return val_nil(); }
      }
      vm_pop(vm);
      return val_obj(m);
    }
  }
  return val_nil();
}

static Json *value_to_json(VM *vm, Value v, int depth) {
  if (depth > 64) {
    vm_raise_msg(vm, "fault", "pf_json_stringify: nesting exceeds 64 levels");
    return NULL;
  }
  switch (v.tag) {
    case VAL_NIL: return json_new(JSON_NULL);
    case VAL_BOOL: return json_bool(v.b);
    case VAL_INT: return json_num((double)v.i);
    case VAL_NUM: return json_num(v.n);
    case VAL_OBJ: break;
    default: return json_new(JSON_NULL);
  }
  if (is_obj(v, OBJ_STR)) {
    Str *s = (Str *)v.o;
    if (memchr(s->bytes, 0, (size_t)s->len)) {
      vm_raise_msg(vm, "fault", "pf_json_stringify: Text contains NUL");
      return NULL;
    }
    return json_str(s->bytes);
  }
  if (is_obj(v, OBJ_LIST)) {
    List *l = (List *)v.o;
    Json *a = json_arr();
    for (int i = 0; i < l->len; i++) {
      Json *item = value_to_json(vm, l->items[i], depth + 1);
      if (!item) { json_free(a); return NULL; }
      json_arr_push(a, item);
    }
    return a;
  }
  if (is_obj(v, OBJ_MAP)) {
    Map *m = (Map *)v.o;
    Json *o = json_obj();
    for (int i = 0; i < m->cap; i++) {
      if (m->state[i] != 1) continue;
      if (!is_obj(m->keys[i], OBJ_STR)) {
        vm_raise_msg(vm, "fault", "pf_json_stringify: object keys must be Text");
        json_free(o);
        return NULL;
      }
      char *key = vm_value_string(vm, m->keys[i]);
      Json *item = value_to_json(vm, m->vals[i], depth + 1);
      if (!item) { free(key); json_free(o); return NULL; }
      json_obj_set(o, key, item);
      free(key);
    }
    return o;
  }
  vm_raise_msg(vm, "fault", "pf_json_stringify: %s is not JSON data", vm_type_name(vm, v));
  return NULL;
}

static Value n_pf_json_parse(VM *vm, Value *args, int argc) {
  Str *s = NULL;
  if (!arg_text(vm, args, argc, 0, "pf_json_parse", &s)) return val_nil();
  char err[160];
  Json *j = json_parse(s->bytes, (size_t)s->len, err, sizeof err);
  if (!j) {
    vm_raise_msg(vm, "fault", "pf_json_parse: %s", err);
    return val_nil();
  }
  Value out = json_to_value(vm, j, 0);
  json_free(j);
  return out;
}

static Value n_pf_json_stringify(VM *vm, Value *args, int argc) {
  (void)argc;
  Json *j = value_to_json(vm, args[0], 0);
  if (!j) return val_nil();
  char *s = json_dump(j, 0);
  json_free(j);
  if (!s) {
    vm_raise_msg(vm, "io", "pf_json_stringify: cannot serialize");
    return val_nil();
  }
  Value out = text_value(vm, s);
  free(s);
  return out;
}

/* ---- operating-system entropy and comparison ------------------------ */

/* Tokens use the operating system CSPRNG; no framework cryptographic
 * algorithm is implemented here. The output is unpadded base64url. */
static Value n_pf_random_token(VM *vm, Value *args, int argc) {
  int64_t n = 0;
  if (!arg_int(vm, args, argc, 0, "pf_random_token", &n)) return val_nil();
  if (n < 16 || n > 4096) {
    vm_raise_msg(vm, "fault", "pf_random_token: entropy bytes must be 16..4096");
    return val_nil();
  }
  static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
  uint8_t *random = por_alloc((size_t)n);
  int fd = open("/dev/urandom", O_RDONLY);
  if (fd < 0) { free(random); vm_raise_msg(vm, "io", "pf_random_token: operating-system entropy unavailable"); return val_nil(); }
  size_t got = 0;
  while (got < (size_t)n) {
    ssize_t r = read(fd, random + got, (size_t)n - got);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) { close(fd); free(random); vm_raise_msg(vm, "io", "pf_random_token: entropy source failed"); return val_nil(); }
    got += (size_t)r;
  }
  close(fd);
  size_t out_len = ((size_t)n * 4 + 2) / 3;
  char *encoded = por_alloc(out_len + 1);
  size_t i = 0, o = 0;
  while (i + 3 <= (size_t)n) {
    uint32_t v = ((uint32_t)random[i] << 16) | ((uint32_t)random[i+1] << 8) | random[i+2];
    encoded[o++] = alphabet[(v >> 18) & 63]; encoded[o++] = alphabet[(v >> 12) & 63];
    encoded[o++] = alphabet[(v >> 6) & 63]; encoded[o++] = alphabet[v & 63]; i += 3;
  }
  if ((size_t)n - i == 1) {
    uint32_t v = (uint32_t)random[i] << 16;
    encoded[o++] = alphabet[(v >> 18) & 63]; encoded[o++] = alphabet[(v >> 12) & 63];
  } else if ((size_t)n - i == 2) {
    uint32_t v = ((uint32_t)random[i] << 16) | ((uint32_t)random[i+1] << 8);
    encoded[o++] = alphabet[(v >> 18) & 63]; encoded[o++] = alphabet[(v >> 12) & 63]; encoded[o++] = alphabet[(v >> 6) & 63];
  }
  free(random);
  Value out = text_value_n(vm, encoded, o);
  free(encoded);
  return out;
}

/* This avoids early exit on byte mismatches. Do not use it as a substitute
 * for a vetted MAC or hash implementation. */
static Value n_pf_constant_time_equal(VM *vm, Value *args, int argc) {
  Str *a = NULL, *b = NULL;
  if (!arg_text(vm, args, argc, 0, "pf_constant_time_equal", &a) ||
      !arg_text(vm, args, argc, 1, "pf_constant_time_equal", &b)) return val_nil();
  size_t n = (size_t)a->len > (size_t)b->len ? (size_t)a->len : (size_t)b->len;
  volatile unsigned char diff = (unsigned char)(a->len != b->len);
  for (size_t i = 0; i < n; i++) {
    unsigned char x = i < (size_t)a->len ? (unsigned char)a->bytes[i] : 0;
    unsigned char y = i < (size_t)b->len ? (unsigned char)b->bytes[i] : 0;
    diff |= (unsigned char)(x ^ y);
  }
  return val_bool(diff == 0);
}

/* ---- base64 and URL escaping ----------------------------------------- */

static const char b64tab[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static Value n_pf_base64_encode(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_base64_encode", &s)) return val_nil();
  size_t n = (size_t)s->len, outn = ((n + 2) / 3) * 4;
  char *out = por_alloc(outn + 1); size_t o = 0, i = 0;
  while (i + 3 <= n) {
    uint32_t v = ((uint32_t)(uint8_t)s->bytes[i] << 16) | ((uint32_t)(uint8_t)s->bytes[i+1] << 8) | (uint8_t)s->bytes[i+2];
    out[o++] = b64tab[(v >> 18) & 63]; out[o++] = b64tab[(v >> 12) & 63];
    out[o++] = b64tab[(v >> 6) & 63]; out[o++] = b64tab[v & 63]; i += 3;
  }
  if (i < n) {
    uint32_t v = (uint32_t)(uint8_t)s->bytes[i] << 16;
    if (i + 1 < n) v |= (uint32_t)(uint8_t)s->bytes[i+1] << 8;
    out[o++] = b64tab[(v >> 18) & 63]; out[o++] = b64tab[(v >> 12) & 63];
    out[o++] = i + 1 < n ? b64tab[(v >> 6) & 63] : '=';
    out[o++] = '=';
  }
  out[o] = 0; Value result = text_value(vm, out); free(out); return result;
}

static int b64val(unsigned char c) {
  if (c >= 'A' && c <= 'Z') return c - 'A';
  if (c >= 'a' && c <= 'z') return c - 'a' + 26;
  if (c >= '0' && c <= '9') return c - '0' + 52;
  if (c == '+') return 62;
  if (c == '/') return 63;
  return -1;
}

static Value n_pf_base64_decode(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_base64_decode", &s)) return val_nil();
  if (s->len % 4) { vm_raise_msg(vm, "fault", "pf_base64_decode: invalid length"); return val_nil(); }
  char *out = por_alloc((size_t)s->len / 4 * 3 + 1); size_t o = 0;
  for (int i = 0; i < s->len; i += 4) {
    int final = i + 4 == s->len;
    int a = b64val((unsigned char)s->bytes[i]);
    int b = b64val((unsigned char)s->bytes[i+1]);
    int pad2 = s->bytes[i+2] == '=', pad3 = s->bytes[i+3] == '=';
    int c = pad2 ? 0 : b64val((unsigned char)s->bytes[i+2]);
    int d = pad3 ? 0 : b64val((unsigned char)s->bytes[i+3]);
    if (a < 0 || b < 0 || (!pad2 && c < 0) || (!pad3 && d < 0) ||
        (pad2 && (!pad3 || !final || (b & 15) != 0)) ||
        (pad3 && (!final || pad2 || (c & 3) != 0))) {
      free(out); vm_raise_msg(vm, "fault", "pf_base64_decode: invalid encoding"); return val_nil();
    }
    uint32_t v = ((uint32_t)a << 18) | ((uint32_t)b << 12) | ((uint32_t)c << 6) | (uint32_t)d;
    out[o++] = (char)(v >> 16);
    if (!pad2) out[o++] = (char)(v >> 8);
    if (!pad3) out[o++] = (char)v;
  }
  Value result = text_value_n(vm, out, o); free(out); return result;
}

static int hexval(unsigned char c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return c - 'a' + 10;
  if (c >= 'A' && c <= 'F') return c - 'A' + 10;
  return -1;
}

static Value n_pf_url_decode(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_url_decode", &s)) return val_nil();
  char *out = por_alloc((size_t)s->len + 1); size_t o = 0;
  for (int i = 0; i < s->len; i++) {
    if (s->bytes[i] == '%') {
      if (i + 2 >= s->len || hexval((unsigned char)s->bytes[i+1]) < 0 || hexval((unsigned char)s->bytes[i+2]) < 0) {
        free(out); vm_raise_msg(vm, "fault", "pf_url_decode: invalid percent escape"); return val_nil();
      }
      out[o++] = (char)((hexval((unsigned char)s->bytes[i+1]) << 4) | hexval((unsigned char)s->bytes[i+2])); i += 2;
    } else if (s->bytes[i] == '+') out[o++] = ' ';
    else out[o++] = s->bytes[i];
  }
  Value result = text_value_n(vm, out, o); free(out); return result;
}

static Value n_pf_path_decode(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_path_decode", &s)) return val_nil();
  char *out = por_alloc((size_t)s->len + 1); size_t o = 0;
  for (int i = 0; i < s->len; i++) {
    if (s->bytes[i] == '%') {
      if (i + 2 >= s->len || hexval((unsigned char)s->bytes[i+1]) < 0 || hexval((unsigned char)s->bytes[i+2]) < 0) {
        free(out); vm_raise_msg(vm, "fault", "pf_path_decode: invalid percent escape"); return val_nil();
      }
      out[o++] = (char)((hexval((unsigned char)s->bytes[i+1]) << 4) | hexval((unsigned char)s->bytes[i+2])); i += 2;
    } else out[o++] = s->bytes[i];
  }
  Value result = text_value_n(vm, out, o); free(out); return result;
}

static Value n_pf_url_encode(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_url_encode", &s)) return val_nil();
  static const char h[] = "0123456789ABCDEF";
  char *out = por_alloc((size_t)s->len * 3 + 1); size_t o = 0;
  for (int i = 0; i < s->len; i++) {
    unsigned char c = (unsigned char)s->bytes[i];
    if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
        (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') out[o++] = (char)c;
    else { out[o++] = '%'; out[o++] = h[c >> 4]; out[o++] = h[c & 15]; }
  }
  out[o] = 0; Value result = text_value(vm, out); free(out); return result;
}

/* ---- process boundary (CLI orchestration and explicit subprocess use) --- */

static Value n_pf_process_start(VM *vm, Value *args, int argc) {
  List *cmd = NULL; if (!arg_list(vm, args, argc, 0, "pf_process_start", &cmd)) return val_nil();
  if (cmd->len < 1) { vm_raise_msg(vm, "fault", "pf_process_start: empty command"); return val_nil(); }
  char **argv = por_calloc((size_t)cmd->len + 1, sizeof(char *));
  for (int i = 0; i < cmd->len; i++) {
    if (!is_obj(cmd->items[i], OBJ_STR) ||
        memchr(((Str *)cmd->items[i].o)->bytes, 0, (size_t)((Str *)cmd->items[i].o)->len)) {
      for (int j = 0; j < i; j++) free(argv[j]);
      free(argv);
      vm_raise_msg(vm, "fault", "pf_process_start: command items must be Text"); return val_nil();
    }
    argv[i] = por_strdup(((Str *)cmd->items[i].o)->bytes);
  }
  int inpipe[2] = {-1, -1}, outpipe[2] = {-1, -1};
  if (pipe(inpipe) != 0 || pipe(outpipe) != 0) {
    int saved_errno = errno;
    if (inpipe[0] >= 0) close(inpipe[0]);
    if (inpipe[1] >= 0) close(inpipe[1]);
    if (outpipe[0] >= 0) close(outpipe[0]);
    if (outpipe[1] >= 0) close(outpipe[1]);
    for (int i = 0; i < cmd->len; i++) free(argv[i]);
    free(argv);
    vm_raise_msg(vm, "io", "pf_process_start: pipe: %s", strerror(saved_errno)); return val_nil();
  }
  set_cloexec(inpipe[0]); set_cloexec(inpipe[1]);
  set_cloexec(outpipe[0]); set_cloexec(outpipe[1]);
  pid_t pid = fork();
  if (pid < 0) {
    close(inpipe[0]); close(inpipe[1]); close(outpipe[0]); close(outpipe[1]);
    for (int i = 0; i < cmd->len; i++) free(argv[i]);
    free(argv);
    vm_raise_msg(vm, "io", "pf_process_start: fork: %s", strerror(errno)); return val_nil();
  }
  if (pid == 0) {
    dup2(inpipe[0], STDIN_FILENO); dup2(outpipe[1], STDOUT_FILENO);
    close(inpipe[0]); close(inpipe[1]); close(outpipe[0]); close(outpipe[1]);
    execvp(argv[0], argv);
    _exit(127);
  }
  close(inpipe[0]); close(outpipe[1]);
  for (int i = 0; i < cmd->len; i++) free(argv[i]);
  free(argv);
  Map *m = map_new(vm, 3); vm_push(vm, val_obj(m));
  map_text_int(vm, m, "pid", pid); map_text_int(vm, m, "stdin", inpipe[1]); map_text_int(vm, m, "stdout", outpipe[0]);
  vm_pop(vm); return val_obj(m);
}

static int write_all(int fd, const char *data, size_t n) {
  while (n) {
    ssize_t w = write(fd, data, n);
    if (w < 0 && errno == EINTR) continue;
    if (w <= 0) return 0;
    data += w; n -= (size_t)w;
  }
  return 1;
}

static Value n_pf_process_write(VM *vm, Value *args, int argc) {
  int64_t fd = 0; Str *s = NULL;
  if (!arg_int(vm, args, argc, 0, "pf_process_write", &fd) || !arg_text(vm, args, argc, 1, "pf_process_write", &s)) return val_nil();
  if (fd < 0 || !write_all((int)fd, s->bytes, (size_t)s->len)) {
    vm_raise_msg(vm, "io", "pf_process_write: broken pipe or invalid fd"); return val_nil();
  }
  return val_nil();
}

static Value n_pf_process_read_line(VM *vm, Value *args, int argc) {
  int64_t fd = 0; if (!arg_int(vm, args, argc, 0, "pf_process_read_line", &fd)) return val_nil();
  Buf b; buf_init(&b); char c;
  for (;;) {
    ssize_t r = read((int)fd, &c, 1);
    if (r < 0 && errno == EINTR) continue;
    if (r <= 0) {
      if (b.len) break;
      buf_free(&b); vm_raise_msg(vm, "io", "pf_process_read_line: child closed output"); return val_nil();
    }
    if (c == '\n') break;
    if (b.len >= PF_MAX_LINE) { buf_free(&b); vm_raise_msg(vm, "io", "pf_process_read_line: line too large"); return val_nil(); }
    buf_putc(&b, c);
  }
  if (b.len && b.data[b.len-1] == '\r') b.len--;
  Value out = text_value_n(vm, b.data ? b.data : "", b.len); buf_free(&b); return out;
}

static int wait_child(pid_t pid, int *status) {
  for (;;) {
    pid_t r = waitpid(pid, status, 0);
    if (r < 0 && errno == EINTR) continue;
    return r == pid;
  }
}

static Value n_pf_process_close(VM *vm, Value *args, int argc) {
  int64_t pid = 0, in = 0, out = 0;
  if (!arg_int(vm, args, argc, 0, "pf_process_close", &pid) ||
      !arg_int(vm, args, argc, 1, "pf_process_close", &in) ||
      !arg_int(vm, args, argc, 2, "pf_process_close", &out)) return val_nil();
  close((int)in); close((int)out); int status = 0;
  if (!wait_child((pid_t)pid, &status)) { vm_raise_msg(vm, "io", "pf_process_close: wait failed"); return val_nil(); }
  return val_int(WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status));
}

static Value n_pf_process_kill(VM *vm, Value *args, int argc) {
  int64_t pid = 0; if (!arg_int(vm, args, argc, 0, "pf_process_kill", &pid)) return val_nil();
  if (kill((pid_t)pid, SIGTERM) != 0) { vm_raise_msg(vm, "io", "pf_process_kill: %s", strerror(errno)); return val_nil(); }
  return val_nil();
}

static Value n_pf_process_poll(VM *vm, Value *args, int argc) {
  int64_t pid = 0; if (!arg_int(vm, args, argc, 0, "pf_process_poll", &pid)) return val_nil();
  siginfo_t info; memset(&info, 0, sizeof info);
  if (waitid(P_PID, (id_t)pid, &info, WEXITED | WNOHANG | WNOWAIT) != 0) {
    vm_raise_msg(vm, "io", "pf_process_poll: %s", strerror(errno)); return val_nil();
  }
  return val_bool(info.si_pid != 0);
}

static Value n_pf_exec(VM *vm, Value *args, int argc) {
  List *cmd = NULL; if (!arg_list(vm, args, argc, 0, "pf_exec", &cmd)) return val_nil();
  Value pv = n_pf_process_start(vm, args, argc);
  if (vm->has_error || !is_obj(pv, OBJ_MAP)) return val_nil();
  vm_push(vm, pv);
  Map *p = (Map *)pv.o;
  Value pid, in, out;
  map_get(p, text_value(vm, "pid"), &pid); map_get(p, text_value(vm, "stdin"), &in); map_get(p, text_value(vm, "stdout"), &out);
  close((int)in.i);
  Buf b; buf_init(&b); char buf[8192]; ssize_t n; int read_failed = 0, too_large = 0;
  for (;;) {
    n = read((int)out.i, buf, sizeof buf);
    if (n == 0) break;
    if (n < 0 && errno == EINTR) continue;
    if (n < 0) { read_failed = 1; break; }
    if (b.len + (size_t)n > PF_MAX_LINE) too_large = 1;
    if (!too_large) buf_write(&b, buf, (size_t)n);
  }
  close((int)out.i); int status = 0;
  if (!wait_child((pid_t)pid.i, &status)) read_failed = 1;
  if (read_failed) {
    buf_free(&b); vm_pop(vm);
    if (!vm->has_error) vm_raise_msg(vm, "io", "pf_exec: process output or wait failed");
    return val_nil();
  }
  if (too_large) {
    buf_free(&b); vm_pop(vm);
    vm_raise_msg(vm, "io", "pf_exec: output too large");
    return val_nil();
  }
  Map *m = map_new(vm, 2); vm_push(vm, val_obj(m));
  map_text_int(vm, m, "code", WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status));
  map_text(vm, m, "stdout", text_value_n(vm, b.data ? b.data : "", b.len));
  buf_free(&b); vm_pop(vm); vm_pop(vm); return val_obj(m);
}

/* ---- HTTP transport --------------------------------------------------- */

static int http_listen(const char *host, int port) {
  int fd = socket(AF_INET, SOCK_STREAM, 0);
  if (fd < 0) return -1;
  int one = 1; setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
  struct sockaddr_in addr; memset(&addr, 0, sizeof addr);
  addr.sin_family = AF_INET; addr.sin_port = htons((uint16_t)port);
  if (!host || !*host || strcmp(host, "0.0.0.0") == 0 || strcmp(host, "*") == 0) addr.sin_addr.s_addr = htonl(INADDR_ANY);
  else if (inet_pton(AF_INET, host, &addr.sin_addr) != 1) { close(fd); return -1; }
  if (bind(fd, (struct sockaddr *)&addr, sizeof addr) != 0 || listen(fd, 128) != 0) { close(fd); return -1; }
  set_cloexec(fd);
  return fd;
}

static Value n_pf_http_listen(VM *vm, Value *args, int argc) {
  Str *host = NULL; int64_t port = 0;
  if (!arg_text(vm, args, argc, 0, "pf_http_listen", &host) || !arg_int(vm, args, argc, 1, "pf_http_listen", &port)) return val_nil();
  if (port < 0 || port > 65535) { vm_raise_msg(vm, "fault", "pf_http_listen: port must be 0..65535"); return val_nil(); }
  int fd = http_listen(host->bytes, (int)port);
  if (fd < 0) { vm_raise_msg(vm, "io", "pf_http_listen: %s", strerror(errno)); return val_nil(); }
  return val_int(fd);
}

static Value n_pf_http_port(VM *vm, Value *args, int argc) {
  int64_t fd = 0; if (!arg_int(vm, args, argc, 0, "pf_http_port", &fd)) return val_nil();
  struct sockaddr_in addr; socklen_t n = sizeof addr;
  if (getsockname((int)fd, (struct sockaddr *)&addr, &n) != 0) { vm_raise_msg(vm, "io", "pf_http_port: %s", strerror(errno)); return val_nil(); }
  return val_int(ntohs(addr.sin_port));
}

static int recv_some(int fd, char *buf, size_t n) {
  for (;;) {
    ssize_t r = recv(fd, buf, n, 0);
    if (r < 0 && errno == EINTR) continue;
    return (int)r;
  }
}

static int send_some(int fd, const char *buf, size_t n) {
  while (n) {
    ssize_t w = send(fd, buf, n, MSG_NOSIGNAL);
    if (w < 0 && errno == EINTR) continue;
    if (w <= 0) return 0;
    buf += w; n -= (size_t)w;
  }
  return 1;
}

static char *str_istr(char *haystack, const char *needle) {
  size_t n = strlen(needle);
  if (!n) return haystack;
  for (; *haystack; haystack++) {
    if (strncasecmp(haystack, needle, n) == 0) return haystack;
  }
  return NULL;
}

static int http_token_char(unsigned char c) {
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
         (c >= '0' && c <= '9') || (c != 0 && strchr("!#$%&'*+-.^_`|~", c) != NULL);
}

static int valid_http_header(char *line) {
  char *colon = strchr(line, ':');
  if (!colon || colon == line) return 0;
  for (char *p = line; p < colon; p++) if (!http_token_char((unsigned char)*p)) return 0;
  for (char *p = colon + 1; *p; p++) {
    unsigned char c = (unsigned char)*p;
    if ((c < 0x20 && c != '\t') || c == 0x7f) return 0;
  }
  return 1;
}

static int valid_response_header(const char *line, size_t len) {
  const char *colon = memchr(line, ':', len);
  if (!colon || colon == line) return 0;
  for (const char *p = line; p < colon; p++) if (!http_token_char((unsigned char)*p)) return 0;
  for (const char *p = colon + 1; p < line + len; p++) {
    unsigned char c = (unsigned char)*p;
    if ((c < 0x20 && c != '\t') || c == 0x7f) return 0;
  }
  return 1;
}

static Value n_pf_http_accept(VM *vm, Value *args, int argc) {
  int64_t fd = 0; if (!arg_int(vm, args, argc, 0, "pf_http_accept", &fd)) return val_nil();
  int client = accept((int)fd, NULL, NULL);
  if (client < 0) { vm_raise_msg(vm, "io", "pf_http_accept: %s", strerror(errno)); return val_nil(); }
  set_cloexec(client);
  struct timeval tv = {10, 0}; setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof tv); setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
  Buf raw; buf_init(&raw);
  char *end = NULL;
  while (!(end = str_istr(raw.data ? raw.data : "", "\r\n\r\n"))) {
    if (raw.len >= PF_MAX_HEADER) { buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: headers too large"); return val_nil(); }
    char tmp[4096]; int r = recv_some(client, tmp, sizeof tmp);
    if (r <= 0) { buf_free(&raw); close(client); vm_raise_msg(vm, "io", "pf_http_accept: incomplete request"); return val_nil(); }
    buf_write(&raw, tmp, (size_t)r);
  }
  size_t header_len = (size_t)(end - (raw.data ? raw.data : "")) + 4;
  char *headers = por_strndup(raw.data, header_len);
  char *line_end = strstr(headers, "\r\n"); if (!line_end) line_end = strchr(headers, '\n');
  if (!line_end) { free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: malformed request line"); return val_nil(); }
  int first_line_crlf = line_end[0] == '\r' && line_end[1] == '\n';
  *line_end = 0;
  char method[32], target[8192], version[32];
  if (sscanf(headers, "%31s %8191s %31s", method, target, version) != 3) {
    free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: malformed request line"); return val_nil();
  }
  if (strcmp(version, "HTTP/1.0") != 0 && strcmp(version, "HTTP/1.1") != 0) {
    free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: unsupported HTTP version"); return val_nil();
  }
  size_t content_len = 0;
  int has_content_length = 0;
  char *scan = line_end + (first_line_crlf ? 2 : 1);
  while (*scan) {
    char *next = strstr(scan, "\r\n"); if (!next) next = strchr(scan, '\n');
    if (!next) break;
    int delimiter_crlf = next[0] == '\r' && next[1] == '\n';
    *next = 0;
    if (!*scan) break;
    if (!valid_http_header(scan)) {
      free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: malformed header field"); return val_nil();
    }
    if (strncasecmp(scan, "Transfer-Encoding:", 18) == 0) {
      free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: Transfer-Encoding is unsupported"); return val_nil();
    }
    if (strncasecmp(scan, "Expect:", 7) == 0) {
      free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: Expect is unsupported"); return val_nil();
    }
    if (strncasecmp(scan, "Content-Length:", 15) == 0) {
      if (has_content_length) { free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: duplicate Content-Length"); return val_nil(); }
      has_content_length = 1;
      char *p = scan + 15; while (*p == ' ' || *p == '\t') p++;
      errno = 0; char *ep = NULL; unsigned long long v = strtoull(p, &ep, 10);
      while (*ep == ' ' || *ep == '\t' || *ep == '\r') ep++;
      if (ep == p || *ep || errno == ERANGE || v > PF_MAX_BODY) { free(headers); buf_free(&raw); close(client); vm_raise_msg(vm, "fault", "pf_http_accept: invalid body size"); return val_nil(); }
      content_len = (size_t)v;
    }
    scan = next + (delimiter_crlf ? 2 : 1);
  }
  free(headers);
  size_t have = raw.len - header_len;
  while (have < content_len) {
    char tmp[8192]; size_t want = content_len - have; if (want > sizeof tmp) want = sizeof tmp;
    int r = recv_some(client, tmp, want);
    if (r <= 0) { buf_free(&raw); close(client); vm_raise_msg(vm, "io", "pf_http_accept: incomplete body"); return val_nil(); }
    buf_write(&raw, tmp, (size_t)r); have += (size_t)r;
  }
  char *body = por_strndup(raw.data + header_len, content_len);
  Map *m = map_new(vm, 8); vm_push(vm, val_obj(m));
  map_text_str(vm, m, "method", method); map_text_str(vm, m, "target", target);
  map_text_str(vm, m, "http_version", version);
  char *q = strchr(target, '?'); if (q) *q++ = 0;
  map_text(vm, m, "path", text_value_n(vm, target, strlen(target)));
  Map *query = map_new(vm, 8); vm_push(vm, val_obj(query));
  if (q && *q) {
    char *copy = por_strdup(q), *save = NULL, *part = strtok_r(copy, "&", &save);
    while (part) {
      char *eq = strchr(part, '='); if (eq) *eq++ = 0;
      Str *k = str_new(vm, part, (int)strlen(part));
      vm_push(vm, val_obj(k));
      Str *v = str_new(vm, eq ? eq : "", (int)strlen(eq ? eq : ""));
      vm_push(vm, val_obj(v));
      Value kv = vm->stack[vm->top - 2], vv = vm->stack[vm->top - 1];
      Value dk = n_pf_url_decode(vm, &kv, 1);
      vm_push(vm, dk);
      Value dv = n_pf_url_decode(vm, &vv, 1);
      if (!vm->has_error) map_set(vm, query, vm->stack[vm->top - 1], dv);
      vm_pop(vm); vm_pop(vm); vm_pop(vm);
      part = strtok_r(NULL, "&", &save);
    }
    free(copy);
  }
  vm_pop(vm); map_text(vm, m, "query", val_obj(query));
  Map *hm = map_new(vm, 16); vm_push(vm, val_obj(hm));
  scan = (char *)raw.data; char *header_end = strstr(scan, "\r\n\r\n"); if (header_end) *header_end = 0;
  scan = strstr(scan, "\r\n"); if (scan) scan += 2;
  while (scan && *scan) {
    char *next = strstr(scan, "\r\n"); if (!next) break; *next = 0;
    char *colon = strchr(scan, ':'); if (colon) {
      *colon++ = 0; while (*colon == ' ' || *colon == '\t') colon++;
      for (char *p = scan; *p; p++) *p = (char)tolower((unsigned char)*p);
      Value existing; char *keycopy = por_strdup(scan);
      if (map_get(hm, text_value(vm, keycopy), &existing) && is_obj(existing, OBJ_STR)) {
        Buf joined; buf_init(&joined); buf_write(&joined, ((Str *)existing.o)->bytes, (size_t)((Str *)existing.o)->len);
        buf_puts(&joined, ", "); buf_write(&joined, colon, strlen(colon));
        map_text(vm, hm, keycopy, text_value_n(vm, joined.data ? joined.data : "", joined.len)); buf_free(&joined);
      } else map_text_str(vm, hm, keycopy, colon);
      free(keycopy);
    }
    scan = next + 2;
  }
  vm_pop(vm); map_text(vm, m, "headers", val_obj(hm));
  map_text(vm, m, "body", text_value_n(vm, body, content_len));
  map_text_int(vm, m, "client_fd", client);
  map_text_str(vm, m, "remote_addr", "unknown");
  vm_pop(vm); free(body); buf_free(&raw); return val_obj(m);
}

static const char *reason_phrase(int status) {
  switch (status) {
    case 200: return "OK"; case 201: return "Created"; case 202: return "Accepted";
    case 204: return "No Content"; case 301: return "Moved Permanently"; case 302: return "Found";
    case 304: return "Not Modified"; case 400: return "Bad Request"; case 401: return "Unauthorized";
    case 403: return "Forbidden"; case 404: return "Not Found"; case 405: return "Method Not Allowed";
    case 409: return "Conflict"; case 413: return "Payload Too Large"; case 415: return "Unsupported Media Type";
    case 422: return "Unprocessable Entity"; case 429: return "Too Many Requests";
    case 500: return "Internal Server Error"; case 501: return "Not Implemented";
    case 503: return "Service Unavailable"; default: return "Response";
  }
}

static Value n_pf_http_send(VM *vm, Value *args, int argc) {
  int64_t fd = 0, status = 0; List *headers = NULL; Str *body = NULL;
  if (!arg_int(vm, args, argc, 0, "pf_http_send", &fd) || !arg_int(vm, args, argc, 1, "pf_http_send", &status) ||
      !arg_list(vm, args, argc, 2, "pf_http_send", &headers) || !arg_text(vm, args, argc, 3, "pf_http_send", &body)) return val_nil();
  if (status < 100 || status > 599) { vm_raise_msg(vm, "fault", "pf_http_send: invalid status"); return val_nil(); }
  Buf b; buf_init(&b);
  buf_printf(&b, "HTTP/1.1 %lld %s\r\n", (long long)status, reason_phrase((int)status));
  int has_type = 0;
  for (int i = 0; i < headers->len; i++) {
    if (!is_obj(headers->items[i], OBJ_STR)) { buf_free(&b); vm_raise_msg(vm, "fault", "pf_http_send: headers must be Text"); return val_nil(); }
    Str *h = (Str *)headers->items[i].o;
    if (!valid_response_header(h->bytes, (size_t)h->len)) {
      buf_free(&b); vm_raise_msg(vm, "security", "pf_http_send: malformed response header"); return val_nil();
    }
    const char *colon = memchr(h->bytes, ':', (size_t)h->len);
    size_t name_len = (size_t)(colon - h->bytes);
    if ((name_len == 14 && strncasecmp(h->bytes, "Content-Length", name_len) == 0) ||
        (name_len == 17 && strncasecmp(h->bytes, "Transfer-Encoding", name_len) == 0) ||
        (name_len == 10 && strncasecmp(h->bytes, "Connection", name_len) == 0)) {
      buf_free(&b); vm_raise_msg(vm, "security", "pf_http_send: framing headers are managed by PF"); return val_nil();
    }
    if (name_len == 12 && strncasecmp(h->bytes, "Content-Type", name_len) == 0) has_type = 1;
    buf_write(&b, h->bytes, (size_t)h->len); buf_puts(&b, "\r\n");
  }
  buf_printf(&b, "Content-Length: %zu\r\n", (size_t)body->len);
  if (!has_type) buf_puts(&b, "Content-Type: text/plain; charset=utf-8\r\n");
  buf_puts(&b, "Connection: close\r\n");
  buf_puts(&b, "\r\n"); buf_write(&b, body->bytes, (size_t)body->len);
  int ok = send_some((int)fd, b.data ? b.data : "", b.len); buf_free(&b);
  if (!ok) { vm_raise_msg(vm, "io", "pf_http_send: write failed"); return val_nil(); }
  return val_nil();
}

static Value n_pf_http_close(VM *vm, Value *args, int argc) {
  int64_t fd = 0; if (!arg_int(vm, args, argc, 0, "pf_http_close", &fd)) return val_nil();
  close((int)fd); return val_nil();
}

static Value n_pf_socket_close(VM *vm, Value *args, int argc) {
  return n_pf_http_close(vm, args, argc);
}

/* ---- filesystem helpers ---------------------------------------------- */

static Value n_pf_mkdir_p(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_mkdir_p", &s)) return val_nil();
  char *path = por_strdup(s->bytes); size_t n = strlen(path);
  for (size_t i = 1; i <= n; i++) {
    if (path[i] == '/' || path[i] == 0) {
      char save = path[i]; path[i] = 0;
      if (*path && mkdir(path, 0755) != 0) {
        struct stat st; if (stat(path, &st) != 0 || !S_ISDIR(st.st_mode)) {
          free(path); vm_raise_msg(vm, "io", "pf_mkdir_p: cannot create '%s'", s->bytes); return val_nil();
        }
      }
      path[i] = save;
    }
  }
  free(path); return val_nil();
}

static int remove_tree(const char *path) {
  struct stat st;
  if (lstat(path, &st) != 0) return errno == ENOENT ? 0 : -1;
  if (!S_ISDIR(st.st_mode) || S_ISLNK(st.st_mode)) return remove(path);
  DIR *d = opendir(path); if (!d) return -1;
  struct dirent *ent; int rc = 0;
  while ((ent = readdir(d)) != NULL) {
    if (strcmp(ent->d_name, ".") == 0 || strcmp(ent->d_name, "..") == 0) continue;
    size_t n = strlen(path) + strlen(ent->d_name) + 2; char *child = por_alloc(n);
    snprintf(child, n, "%s/%s", path, ent->d_name);
    if (remove_tree(child) != 0) rc = -1;
    free(child);
  }
  closedir(d); if (remove(path) != 0) rc = -1; return rc;
}

static Value n_pf_remove_tree(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_remove_tree", &s)) return val_nil();
  if (remove_tree(s->bytes) != 0) { vm_raise_msg(vm, "io", "pf_remove_tree: cannot remove '%s'", s->bytes); return val_nil(); }
  return val_nil();
}

static Value n_pf_copy_file(VM *vm, Value *args, int argc) {
  Str *src = NULL, *dst = NULL;
  if (!arg_text(vm, args, argc, 0, "pf_copy_file", &src) || !arg_text(vm, args, argc, 1, "pf_copy_file", &dst)) return val_nil();
  FILE *in = fopen(src->bytes, "rb"); if (!in) { vm_raise_msg(vm, "io", "pf_copy_file: cannot read '%s'", src->bytes); return val_nil(); }
  FILE *out = fopen(dst->bytes, "wb"); if (!out) { fclose(in); vm_raise_msg(vm, "io", "pf_copy_file: cannot write '%s'", dst->bytes); return val_nil(); }
  char buf[16384]; size_t n; int ok = 1;
  while ((n = fread(buf, 1, sizeof buf, in)) > 0) if (fwrite(buf, 1, n, out) != n) { ok = 0; break; }
  if (ferror(in)) ok = 0;
  fclose(in);
  if (fclose(out) != 0) ok = 0;
  if (!ok) { vm_raise_msg(vm, "io", "pf_copy_file: copy failed"); return val_nil(); }
  return val_nil();
}

static Value n_pf_absolute(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_absolute", &s)) return val_nil();
  char resolved[PATH_MAX];
  if (!realpath(s->bytes, resolved)) { vm_raise_msg(vm, "io", "pf_absolute: %s", strerror(errno)); return val_nil(); }
  return text_value(vm, resolved);
}

static Value n_pf_env(VM *vm, Value *args, int argc) {
  Str *s = NULL; if (!arg_text(vm, args, argc, 0, "pf_env", &s)) return val_nil();
  const char *v = getenv(s->bytes); return v ? text_value(vm, v) : val_nil();
}

static Value n_pf_args(VM *vm, Value *args, int argc) {
  (void)args; (void)argc;
  /* The launcher serializes argv as newline-delimited PF_CLI_ARGS. This
   * transport cannot represent empty arguments or arguments containing LF. */
  const char *env = getenv("PF_CLI_ARGS");
  if (env) {
    List *l = list_new(vm, 8); vm_push(vm, val_obj(l));
    char *copy = por_strdup(env), *save = NULL, *p = strtok_r(copy, "\n", &save);
    while (p) { list_push_value(vm, l, text_value(vm, p)); p = strtok_r(NULL, "\n", &save); }
    free(copy); vm_pop(vm); return val_obj(l);
  }
  return val_obj(list_new(vm, 0));
}

/* ---- registry --------------------------------------------------------- */

static const NativeEntry TABLE[] = {
  {"pf_json_parse", n_pf_json_parse, 1},
  {"pf_json_stringify", n_pf_json_stringify, 1},
  {"pf_random_token", n_pf_random_token, 1},
  {"pf_constant_time_equal", n_pf_constant_time_equal, 2},
  {"pf_base64_encode", n_pf_base64_encode, 1},
  {"pf_base64_decode", n_pf_base64_decode, 1},
  {"pf_url_encode", n_pf_url_encode, 1},
  {"pf_url_decode", n_pf_url_decode, 1},
  {"pf_path_decode", n_pf_path_decode, 1},
  {"pf_process_start", n_pf_process_start, 1},
  {"pf_process_write", n_pf_process_write, 2},
  {"pf_process_read_line", n_pf_process_read_line, 1},
  {"pf_process_close", n_pf_process_close, 3},
  {"pf_process_kill", n_pf_process_kill, 1},
  {"pf_process_poll", n_pf_process_poll, 1},
  {"pf_exec", n_pf_exec, 1},
  {"pf_http_listen", n_pf_http_listen, 2},
  {"pf_http_port", n_pf_http_port, 1},
  {"pf_http_accept", n_pf_http_accept, 1},
  {"pf_http_send", n_pf_http_send, 4},
  {"pf_http_close", n_pf_http_close, 1},
  {"pf_socket_close", n_pf_socket_close, 1},
  {"pf_mkdir_p", n_pf_mkdir_p, 1},
  {"pf_remove_tree", n_pf_remove_tree, 1},
  {"pf_copy_file", n_pf_copy_file, 2},
  {"pf_absolute", n_pf_absolute, 1},
  {"pf_env", n_pf_env, 1},
  {"pf_args", n_pf_args, 0},
  {NULL, NULL, 0}
};

const NativeEntry *pf_database_find(const char *name);
const NativeEntry *pf_security_find(const char *name);
#ifdef PF_WITH_POORIADB
const NativeEntry *pf_pooriadb_find(const char *name);
#endif

const NativeEntry *pf_native_find(const char *name) {
  for (int i = 0; TABLE[i].name; i++)
    if (strcmp(TABLE[i].name, name) == 0) return &TABLE[i];
  const NativeEntry *entry = pf_database_find(name);
  if (entry) return entry;
  entry = pf_security_find(name);
  if (entry) return entry;
#ifdef PF_WITH_POORIADB
  return pf_pooriadb_find(name);
#else
  return NULL;
#endif
}
