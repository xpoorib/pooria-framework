#define _POSIX_C_SOURCE 200809L
#include "common.h"
#include "vm.h"
#include "pdb.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

#define PF_PDB_MAX_HANDLES 64
#define PF_PDB_MAX_SQL (1024 * 1024)
#define PF_PDB_MAX_PARAMS 4096
#define PF_PDB_MAX_ROWS 100000
#define PF_PDB_MAX_COLUMNS 256
#define PF_PDB_MAX_CELL (16 * 1024 * 1024)
#define PF_PDB_MAX_RESULT_BYTES (64u * 1024u * 1024u)
#define PF_PDB_MAX_COLUMN_NAME 4096

typedef struct { int id; pdb_db *db; } PdbSlot;
static PdbSlot pdb_slots[PF_PDB_MAX_HANDLES];
static int pdb_next_id = 1;
static int pdb_cleanup_registered;

static void pdb_close_all_at_exit(void) {
  for (int i = 0; i < PF_PDB_MAX_HANDLES; i++) {
    if (!pdb_slots[i].db) continue;
    pdb_close(pdb_slots[i].db);
    pdb_slots[i].db = NULL;
    pdb_slots[i].id = 0;
  }
}

static int pdb_arg_text(VM *vm, Value *args, int argc, int i,
                        const char *fn, Str **out) {
  if (i >= argc || !is_obj(args[i], OBJ_STR)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Text", fn, i + 1);
    return 0;
  }
  *out = (Str *)args[i].o;
  return 1;
}

static int pdb_arg_int(VM *vm, Value *args, int argc, int i,
                       const char *fn, int64_t *out) {
  if (i >= argc || args[i].tag != VAL_INT) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Int", fn, i + 1);
    return 0;
  }
  *out = args[i].i;
  return 1;
}

static int pdb_arg_list(VM *vm, Value *args, int argc, int i,
                        const char *fn, List **out) {
  if (i >= argc || !is_obj(args[i], OBJ_LIST)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be List", fn, i + 1);
    return 0;
  }
  *out = (List *)args[i].o;
  return 1;
}

static void pdb_raise(VM *vm, const char *fn, const pdb_error *err) {
  const char *msg = err && err->msg[0] ? err->msg : "PooriaDB operation failed";
  vm_raise_msg(vm, "database", "%s: %s", fn, msg);
}

static PdbSlot *pdb_slot_find(int id) {
  for (int i = 0; i < PF_PDB_MAX_HANDLES; i++)
    if (pdb_slots[i].id == id && pdb_slots[i].db) return &pdb_slots[i];
  return NULL;
}

static PdbSlot *pdb_slot_allocate(pdb_db *db) {
  for (int i = 0; i < PF_PDB_MAX_HANDLES; i++) {
    if (pdb_slots[i].db) continue;
    if (pdb_next_id <= 0 || pdb_next_id == INT32_MAX) return NULL;
    int id = pdb_next_id++;
    pdb_slots[i].id = id;
    pdb_slots[i].db = db;
    return &pdb_slots[i];
  }
  return NULL;
}

static PdbSlot *pdb_get(VM *vm, Value *args, int argc, int i,
                        const char *fn) {
  int64_t id;
  if (!pdb_arg_int(vm, args, argc, i, fn, &id)) return NULL;
  PdbSlot *slot = id > 0 && id <= INT32_MAX ? pdb_slot_find((int)id) : NULL;
  if (!slot) vm_raise_msg(vm, "database", "%s: invalid or closed connection handle", fn);
  return slot;
}

static int pdb_sql_valid(VM *vm, Str *sql, const char *fn) {
  if (sql->len <= 0 || sql->len > PF_PDB_MAX_SQL) {
    vm_raise_msg(vm, "database", "%s: SQL length must be 1..%d bytes",
                 fn, PF_PDB_MAX_SQL);
    return 0;
  }
  if (memchr(sql->bytes, 0, (size_t)sql->len)) {
    vm_raise_msg(vm, "database", "%s: SQL contains NUL", fn);
    return 0;
  }
  return 1;
}

/* Classify the leading SQL keyword before calling the engine: pdb_query_params
 * executes statements, so checking stmt_kind only after the call would let a
 * mistaken query(INSERT ...) mutate data before reporting an error. */
static int pdb_starts_select(const Str *sql) {
  const char *p = sql->bytes;
  const char *end = p + sql->len;
  for (;;) {
    while (p < end && (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n')) p++;
    if (p + 1 < end && p[0] == '-' && p[1] == '-') {
      p += 2;
      while (p < end && *p != '\r' && *p != '\n') p++;
      continue;
    }
    if (p + 1 < end && p[0] == '/' && p[1] == '*') {
      p += 2;
      while (p + 1 < end && !(p[0] == '*' && p[1] == '/')) p++;
      if (p + 1 >= end) return 0;
      p += 2;
      continue;
    }
    break;
  }
  const char *word = p;
  while (p < end && ((*p >= 'A' && *p <= 'Z') ||
                     (*p >= 'a' && *p <= 'z') || *p == '_')) p++;
  return (size_t)(p - word) == 6 && strncasecmp(word, "SELECT", 6) == 0;
}

static pdb_value *pdb_params_from_list(VM *vm, List *list, int *count,
                                       const char *fn) {
  if (list->len < 0 || list->len > PF_PDB_MAX_PARAMS) {
    vm_raise_msg(vm, "database", "%s: parameter count exceeds %d",
                 fn, PF_PDB_MAX_PARAMS);
    return NULL;
  }
  pdb_value *params = (pdb_value *)calloc((size_t)(list->len ? list->len : 1),
                                          sizeof(pdb_value));
  if (!params) {
    vm_raise_msg(vm, "database", "%s: out of memory", fn);
    return NULL;
  }
  for (int i = 0; i < list->len; i++) {
    Value v = list->items[i];
    if (v.tag == VAL_NIL) params[i] = pdb_nil();
    else if (v.tag == VAL_BOOL) params[i] = pdb_bool(v.b);
    else if (v.tag == VAL_INT) params[i] = pdb_int(v.i);
    else if (v.tag == VAL_NUM && isfinite(v.n)) params[i] = pdb_num(v.n);
    else if (is_obj(v, OBJ_STR)) {
      Str *s = (Str *)v.o;
      if (s->len < 0 || s->len > PF_PDB_MAX_CELL) {
        vm_raise_msg(vm, "database", "%s: parameter %d exceeds %d bytes",
                     fn, i + 1, PF_PDB_MAX_CELL);
        for (int j = 0; j < i; j++) pdb_value_free(&params[j]);
        free(params);
        return NULL;
      }
      params[i] = pdb_text_len(s->bytes, s->len);
      if (params[i].type != PDB_T_TEXT || (s->len && !params[i].v.t.data)) {
        vm_raise_msg(vm, "database", "%s: could not copy parameter %d", fn, i + 1);
        for (int j = 0; j <= i; j++) pdb_value_free(&params[j]);
        free(params);
        return NULL;
      }
    } else {
      vm_raise_msg(vm, "database",
                   "%s: parameter %d must be Nil, Bool, Int, finite Num, or Text",
                   fn, i + 1);
      for (int j = 0; j < i; j++) pdb_value_free(&params[j]);
      free(params);
      return NULL;
    }
  }
  *count = list->len;
  return params;
}

static void pdb_params_free(pdb_value *params, int count) {
  if (!params) return;
  for (int i = 0; i < count; i++) pdb_value_free(&params[i]);
  free(params);
}

static void pdb_map_set(VM *vm, Map *map, const char *key, Value value) {
  vm_push(vm, value);
  Str *k = str_new(vm, key, (int)strlen(key));
  vm_push(vm, val_obj(k));
  map_set(vm, map, val_obj(k), value);
  vm_pop(vm);
  vm_pop(vm);
}

static Value pdb_cell_value(VM *vm, const pdb_value *cell, const char *fn) {
  switch (cell->type) {
    case PDB_T_NIL: return val_nil();
    case PDB_T_BOOL: return val_bool(cell->v.b != 0);
    case PDB_T_INT: return val_int(cell->v.i);
    case PDB_T_NUM:
      if (!isfinite(cell->v.n)) {
        vm_raise_msg(vm, "database", "%s: PooriaDB returned a non-finite number", fn);
        return val_nil();
      }
      return val_num(cell->v.n);
    case PDB_T_TEXT:
      if (cell->v.t.len < 0 || cell->v.t.len > PF_PDB_MAX_CELL ||
          (cell->v.t.len && !cell->v.t.data)) {
        vm_raise_msg(vm, "database", "%s: invalid or oversized Text result", fn);
        return val_nil();
      }
      return val_obj(str_new(vm, cell->v.t.data ? cell->v.t.data : "",
                             cell->v.t.len));
    default:
      vm_raise_msg(vm, "database", "%s: PooriaDB returned unknown value type %u",
                   fn, (unsigned)cell->type);
      return val_nil();
  }
}

static Value n_pf_pooriadb_open(VM *vm, Value *args, int argc) {
  Str *path = NULL;
  if (!pdb_arg_text(vm, args, argc, 0, "pf_pooriadb_open", &path)) return val_nil();
  if (path->len <= 0 || path->len > 4096 || memchr(path->bytes, 0, (size_t)path->len)) {
    vm_raise_msg(vm, "database", "pf_pooriadb_open: path must be 1..4096 bytes without NUL");
    return val_nil();
  }
  pdb_error err;
  memset(&err, 0, sizeof(err));
  pdb_db *db = pdb_open(path->bytes,
      PDB_OPEN_READ | PDB_OPEN_WRITE | PDB_OPEN_CREATE, &err);
  if (!db) { pdb_raise(vm, "pf_pooriadb_open", &err); return val_nil(); }
  PdbSlot *slot = pdb_slot_allocate(db);
  if (!slot) {
    pdb_close(db);
    vm_raise_msg(vm, "database", "pf_pooriadb_open: connection limit or handle space exhausted");
    return val_nil();
  }
  if (!pdb_cleanup_registered) {
    if (atexit(pdb_close_all_at_exit) != 0) {
      slot->db = NULL;
      slot->id = 0;
      pdb_close(db);
      vm_raise_msg(vm, "database", "pf_pooriadb_open: could not register process-exit cleanup");
      return val_nil();
    }
    pdb_cleanup_registered = 1;
  }
  return val_int(slot->id);
}

static Value n_pf_pooriadb_close(VM *vm, Value *args, int argc) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, "pf_pooriadb_close");
  if (!slot) return val_nil();
  pdb_db *db = slot->db;
  slot->db = NULL;
  slot->id = 0;
  pdb_close(db);
  return val_nil();
}

static Value n_pf_pooriadb_query(VM *vm, Value *args, int argc) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, "pf_pooriadb_query");
  Str *sql = NULL;
  List *list = NULL;
  if (!slot || !pdb_arg_text(vm, args, argc, 1, "pf_pooriadb_query", &sql) ||
      !pdb_arg_list(vm, args, argc, 2, "pf_pooriadb_query", &list) ||
      !pdb_sql_valid(vm, sql, "pf_pooriadb_query")) return val_nil();
  if (!pdb_starts_select(sql)) {
    vm_raise_msg(vm, "database", "pf_pooriadb_query: only SELECT statements are allowed");
    return val_nil();
  }
  int nparams = 0;
  pdb_value *params = pdb_params_from_list(vm, list, &nparams, "pf_pooriadb_query");
  if (!params) return val_nil();
  pdb_result result;
  memset(&result, 0, sizeof(result));
  pdb_error err;
  memset(&err, 0, sizeof(err));
  int rc = pdb_query_params(slot->db, sql->bytes, params, nparams, &result, &err);
  pdb_params_free(params, nparams);
  if (rc != 0) { pdb_raise(vm, "pf_pooriadb_query", &err); return val_nil(); }
  if (result.stmt_kind != PDB_ST_SELECT) {
    pdb_result_free(&result);
    vm_raise_msg(vm, "database", "pf_pooriadb_query: expected a SELECT statement");
    return val_nil();
  }
  if (result.nrows < 0 || result.nrows > PF_PDB_MAX_ROWS ||
      result.ncols < 0 || result.ncols > PF_PDB_MAX_COLUMNS ||
      (result.nrows && result.ncols > INT32_MAX / result.nrows)) {
    pdb_result_free(&result);
    vm_raise_msg(vm, "database", "pf_pooriadb_query: result exceeds row or column limits");
    return val_nil();
  }
  List *rows = list_new(vm, result.nrows);
  vm_push(vm, val_obj(rows));
  size_t result_bytes = 0;
  for (int r = 0; r < result.nrows; r++) {
    Map *row = map_new(vm, result.ncols > 0 ? result.ncols : 1);
    vm_push(vm, val_obj(row));
    for (int c = 0; c < result.ncols; c++) {
      const char *name = result.colnames && result.colnames[c]
                           ? result.colnames[c] : "";
      size_t name_len = strlen(name);
      pdb_value *cell = &result.cells[r * result.ncols + c];
      size_t cell_len = cell->type == PDB_T_TEXT && cell->v.t.len > 0
                          ? (size_t)cell->v.t.len : 0;
      if (name_len > PF_PDB_MAX_COLUMN_NAME ||
          cell_len > PF_PDB_MAX_CELL ||
          name_len > PF_PDB_MAX_RESULT_BYTES - result_bytes ||
          cell_len > PF_PDB_MAX_RESULT_BYTES - result_bytes - name_len) {
        vm_pop(vm); vm_pop(vm); pdb_result_free(&result);
        vm_raise_msg(vm, "database", "pf_pooriadb_query: result exceeds byte or column-name limits");
        return val_nil();
      }
      result_bytes += name_len + cell_len;
      Value value = pdb_cell_value(vm, cell, "pf_pooriadb_query");
      if (vm->has_error) {
        vm_pop(vm); vm_pop(vm); pdb_result_free(&result); return val_nil();
      }
      pdb_map_set(vm, row, name, value);
      if (vm->has_error) {
        vm_pop(vm); vm_pop(vm); pdb_result_free(&result); return val_nil();
      }
    }
    list_push_value(vm, rows, val_obj(row));
    vm_pop(vm);
    if (vm->has_error) { vm_pop(vm); pdb_result_free(&result); return val_nil(); }
  }
  pdb_result_free(&result);
  vm_pop(vm);
  return val_obj(rows);
}

static Value n_pf_pooriadb_execute(VM *vm, Value *args, int argc) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, "pf_pooriadb_execute");
  Str *sql = NULL;
  List *list = NULL;
  if (!slot || !pdb_arg_text(vm, args, argc, 1, "pf_pooriadb_execute", &sql) ||
      !pdb_arg_list(vm, args, argc, 2, "pf_pooriadb_execute", &list) ||
      !pdb_sql_valid(vm, sql, "pf_pooriadb_execute")) return val_nil();
  if (pdb_starts_select(sql)) {
    vm_raise_msg(vm, "database", "pf_pooriadb_execute: SELECT must use query");
    return val_nil();
  }
  int nparams = 0;
  pdb_value *params = pdb_params_from_list(vm, list, &nparams, "pf_pooriadb_execute");
  if (!params) return val_nil();
  pdb_result result;
  memset(&result, 0, sizeof(result));
  pdb_error err;
  memset(&err, 0, sizeof(err));
  int rc = pdb_query_params(slot->db, sql->bytes, params, nparams, &result, &err);
  pdb_params_free(params, nparams);
  if (rc != 0) { pdb_raise(vm, "pf_pooriadb_execute", &err); return val_nil(); }
  int kind = result.stmt_kind;
  int rows = result.nrows;
  pdb_result_free(&result);
  if (kind == PDB_ST_SELECT) {
    vm_raise_msg(vm, "database", "pf_pooriadb_execute: SELECT must use query");
    return val_nil();
  }
  Map *out = map_new(vm, 2);
  vm_push(vm, val_obj(out));
  pdb_map_set(vm, out, "statement_kind", val_int(kind));
  pdb_map_set(vm, out, "rows", val_int(rows));
  vm_pop(vm);
  return val_obj(out);
}

static Value n_pf_pooriadb_tx(VM *vm, Value *args, int argc, int op,
                              const char *fn) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, fn);
  if (!slot) return val_nil();
  pdb_error err;
  memset(&err, 0, sizeof(err));
  int rc = op == 0 ? pdb_begin(slot->db, &err)
         : op == 1 ? pdb_commit(slot->db, &err)
                   : pdb_rollback(slot->db, &err);
  if (rc != 0) pdb_raise(vm, fn, &err);
  return val_nil();
}
static Value n_pf_pooriadb_begin(VM *vm, Value *args, int argc) {
  return n_pf_pooriadb_tx(vm, args, argc, 0, "pf_pooriadb_begin");
}
static Value n_pf_pooriadb_commit(VM *vm, Value *args, int argc) {
  return n_pf_pooriadb_tx(vm, args, argc, 1, "pf_pooriadb_commit");
}
static Value n_pf_pooriadb_rollback(VM *vm, Value *args, int argc) {
  return n_pf_pooriadb_tx(vm, args, argc, 2, "pf_pooriadb_rollback");
}

static Value n_pf_pooriadb_verify(VM *vm, Value *args, int argc) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, "pf_pooriadb_verify");
  if (!slot) return val_nil();
  pdb_error err;
  memset(&err, 0, sizeof(err));
  if (pdb_verify(slot->db, &err) != 0) {
    pdb_raise(vm, "pf_pooriadb_verify", &err);
    return val_nil();
  }
  return val_bool(1);
}

static Value n_pf_pooriadb_in_transaction(VM *vm, Value *args, int argc) {
  PdbSlot *slot = pdb_get(vm, args, argc, 0, "pf_pooriadb_in_transaction");
  return slot ? val_bool(pdb_in_transaction(slot->db)) : val_nil();
}

static Value n_pf_pooriadb_version(VM *vm, Value *args, int argc) {
  (void)args; (void)argc;
  const char *version = pdb_version();
  return val_obj(str_new(vm, version ? version : "unknown",
                         (int)strlen(version ? version : "unknown")));
}

static const NativeEntry PDB_TABLE[] = {
  {"pf_pooriadb_open", n_pf_pooriadb_open, 1},
  {"pf_pooriadb_close", n_pf_pooriadb_close, 1},
  {"pf_pooriadb_query", n_pf_pooriadb_query, 3},
  {"pf_pooriadb_execute", n_pf_pooriadb_execute, 3},
  {"pf_pooriadb_begin", n_pf_pooriadb_begin, 1},
  {"pf_pooriadb_commit", n_pf_pooriadb_commit, 1},
  {"pf_pooriadb_rollback", n_pf_pooriadb_rollback, 1},
  {"pf_pooriadb_in_transaction", n_pf_pooriadb_in_transaction, 1},
  {"pf_pooriadb_verify", n_pf_pooriadb_verify, 1},
  {"pf_pooriadb_version", n_pf_pooriadb_version, 0},
  {NULL, NULL, 0}
};

const NativeEntry *pf_pooriadb_find(const char *name) {
  for (int i = 0; PDB_TABLE[i].name; i++)
    if (strcmp(PDB_TABLE[i].name, name) == 0) return &PDB_TABLE[i];
  return NULL;
}
