#define _POSIX_C_SOURCE 200809L
#include "common.h"
#include "vm.h"
#include "pf_sqlite_api.h"

#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PF_DB_MAX_HANDLES 128
#define PF_DB_MAX_SQL (1024 * 1024)
#define PF_DB_MAX_ROWS 100000
#define PF_DB_MAX_COLUMNS 256
#define PF_DB_MAX_CELL (16 * 1024 * 1024)
#define PF_DB_MAX_RESULT_BYTES (64 * 1024 * 1024)
#define PF_DB_MAX_COLUMN_NAME 4096

typedef struct { int id; sqlite3 *db; } DbSlot;
static DbSlot db_slots[PF_DB_MAX_HANDLES];
static int db_next_id = 1;

static int db_arg_text(VM *vm, Value *args, int argc, int index,
                       const char *name, Str **out) {
  if (index >= argc || !is_obj(args[index], OBJ_STR)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Text", name, index + 1);
    return 0;
  }
  *out = (Str *)args[index].o;
  return 1;
}

static int db_arg_int(VM *vm, Value *args, int argc, int index,
                      const char *name, int64_t *out) {
  if (index >= argc || args[index].tag != VAL_INT) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be Int", name, index + 1);
    return 0;
  }
  *out = args[index].i;
  return 1;
}

static int db_arg_list(VM *vm, Value *args, int argc, int index,
                       const char *name, List **out) {
  if (index >= argc || !is_obj(args[index], OBJ_LIST)) {
    vm_raise_msg(vm, "fault", "%s: argument %d must be List", name, index + 1);
    return 0;
  }
  *out = (List *)args[index].o;
  return 1;
}

static void db_map_set(VM *vm, Map *map, const char *key, Value value) {
  vm_push(vm, value);
  Str *k = str_new(vm, key, (int)strlen(key));
  vm_push(vm, val_obj(k));
  map_set(vm, map, val_obj(k), value);
  vm_pop(vm);
  vm_pop(vm);
}

static DbSlot *db_slot_find(int id) {
  for (int i = 0; i < PF_DB_MAX_HANDLES; i++)
    if (db_slots[i].id == id && db_slots[i].db) return &db_slots[i];
  return NULL;
}

static DbSlot *db_slot_allocate(sqlite3 *db) {
  for (int i = 0; i < PF_DB_MAX_HANDLES; i++) {
    if (!db_slots[i].db) {
      int id = db_next_id++;
      if (db_next_id <= 0) db_next_id = 1;
      while (db_slot_find(id)) {
        id = db_next_id++;
        if (db_next_id <= 0) db_next_id = 1;
      }
      db_slots[i].id = id;
      db_slots[i].db = db;
      return &db_slots[i];
    }
  }
  return NULL;
}

static DbSlot *db_get(VM *vm, Value *args, int argc, int index, const char *name) {
  int64_t id;
  if (!db_arg_int(vm, args, argc, index, name, &id)) return NULL;
  DbSlot *slot = id > 0 && id <= INT32_MAX ? db_slot_find((int)id) : NULL;
  if (!slot) vm_raise_msg(vm, "database", "%s: invalid or closed connection handle", name);
  return slot;
}

static void db_raise(VM *vm, sqlite3 *db, const char *operation) {
  const char *message = db ? sqlite3_errmsg(db) : "SQLite operation failed";
  vm_raise_msg(vm, "database", "%s: %s", operation, message ? message : "unknown SQLite error");
}

static int db_sql_valid(VM *vm, Str *sql, const char *name) {
  if (sql->len <= 0 || sql->len > PF_DB_MAX_SQL) {
    vm_raise_msg(vm, "database", "%s: SQL length must be 1..%d bytes", name, PF_DB_MAX_SQL);
    return 0;
  }
  if (memchr(sql->bytes, 0, (size_t)sql->len)) {
    vm_raise_msg(vm, "database", "%s: SQL contains NUL", name);
    return 0;
  }
  return 1;
}

static int db_only_trivia(const char *tail) {
  const unsigned char *p = (const unsigned char *)tail;
  while (p && *p) {
    if (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n' || *p == ';') {
      p++;
      continue;
    }
    if (p[0] == '-' && p[1] == '-') {
      p += 2;
      while (*p && *p != '\r' && *p != '\n') p++;
      continue;
    }
    if (p[0] == '/' && p[1] == '*') {
      p += 2;
      while (*p && !(p[0] == '*' && p[1] == '/')) p++;
      if (!*p) return 0;
      p += 2;
      continue;
    }
    return 0;
  }
  return 1;
}

static int db_prepare(VM *vm, sqlite3 *db, Str *sql, const char *name,
                      sqlite3_stmt **stmt) {
  const char *tail = NULL;
  int rc = sqlite3_prepare_v2(db, sql->bytes, sql->len, stmt, &tail);
  if (rc != SQLITE_OK) { db_raise(vm, db, name); return 0; }
  if (!*stmt) {
    vm_raise_msg(vm, "database", "%s: SQL contains no statement", name);
    return 0;
  }
  if (!db_only_trivia(tail)) {
    sqlite3_finalize(*stmt); *stmt = NULL;
    vm_raise_msg(vm, "database", "%s: exactly one SQL statement is allowed", name);
    return 0;
  }
  return 1;
}

static int db_bind(VM *vm, sqlite3 *db, sqlite3_stmt *stmt, List *params,
                   const char *name) {
  int count = sqlite3_bind_parameter_count(stmt);
  if (count != params->len) {
    vm_raise_msg(vm, "database", "%s: statement expects %d bindings, got %d",
                 name, count, params->len);
    return 0;
  }
  for (int i = 0; i < count; i++) {
    Value v = params->items[i];
    int rc = SQLITE_ERROR;
    if (v.tag == VAL_NIL) rc = sqlite3_bind_null(stmt, i + 1);
    else if (v.tag == VAL_BOOL) rc = sqlite3_bind_int64(stmt, i + 1, v.b ? 1 : 0);
    else if (v.tag == VAL_INT) rc = sqlite3_bind_int64(stmt, i + 1, v.i);
    else if (v.tag == VAL_NUM && isfinite(v.n)) rc = sqlite3_bind_double(stmt, i + 1, v.n);
    else if (is_obj(v, OBJ_STR)) {
      Str *s = (Str *)v.o;
      if (s->len > PF_DB_MAX_CELL) {
        vm_raise_msg(vm, "database", "%s: bound Text exceeds %d bytes", name, PF_DB_MAX_CELL);
        return 0;
      }
      rc = sqlite3_bind_text(stmt, i + 1, s->bytes, s->len, SQLITE_TRANSIENT);
    } else {
      vm_raise_msg(vm, "database", "%s: binding %d must be Nil, Bool, Int, finite Num, or Text", name, i + 1);
      return 0;
    }
    if (rc != SQLITE_OK) { db_raise(vm, db, name); return 0; }
  }
  return 1;
}

static Value n_pf_db_open(VM *vm, Value *args, int argc) {
  Str *path = NULL; int64_t timeout = 5000;
  if (!db_arg_text(vm, args, argc, 0, "pf_db_open", &path) ||
      !db_arg_int(vm, args, argc, 1, "pf_db_open", &timeout)) return val_nil();
  if (!path->len || path->len > 4096 || memchr(path->bytes, 0, (size_t)path->len)) {
    vm_raise_msg(vm, "database", "pf_db_open: path must be 1..4096 bytes without NUL");
    return val_nil();
  }
  if (timeout < 0 || timeout > 60000) {
    vm_raise_msg(vm, "database", "pf_db_open: busy timeout must be 0..60000 ms");
    return val_nil();
  }
  sqlite3 *db = NULL;
  int rc = sqlite3_open_v2(path->bytes, &db,
      SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, NULL);
  if (rc != SQLITE_OK) {
    db_raise(vm, db, "pf_db_open");
    if (db) sqlite3_close_v2(db);
    return val_nil();
  }
  if (sqlite3_busy_timeout(db, (int)timeout) != SQLITE_OK) {
    db_raise(vm, db, "pf_db_open busy timeout");
    sqlite3_close_v2(db);
    return val_nil();
  }
  DbSlot *slot = db_slot_allocate(db);
  if (!slot) {
    sqlite3_close_v2(db);
    vm_raise_msg(vm, "database", "pf_db_open: connection limit (%d) reached", PF_DB_MAX_HANDLES);
    return val_nil();
  }
  return val_int(slot->id);
}

static Value n_pf_db_close(VM *vm, Value *args, int argc) {
  DbSlot *slot = db_get(vm, args, argc, 0, "pf_db_close");
  if (!slot) return val_nil();
  sqlite3 *db = slot->db;
  int rc = sqlite3_close_v2(db);
  if (rc != SQLITE_OK) { db_raise(vm, db, "pf_db_close"); return val_nil(); }
  slot->db = NULL; slot->id = 0;
  return val_nil();
}

static Value n_pf_db_execute(VM *vm, Value *args, int argc) {
  DbSlot *slot = db_get(vm, args, argc, 0, "pf_db_execute");
  Str *sql = NULL; List *params = NULL;
  if (!slot || !db_arg_text(vm, args, argc, 1, "pf_db_execute", &sql) ||
      !db_arg_list(vm, args, argc, 2, "pf_db_execute", &params)) return val_nil();
  if (!db_sql_valid(vm, sql, "pf_db_execute")) return val_nil();
  sqlite3_stmt *stmt = NULL;
  if (!db_prepare(vm, slot->db, sql, "pf_db_execute", &stmt)) return val_nil();
  if (sqlite3_column_count(stmt) != 0) {
    sqlite3_finalize(stmt);
    vm_raise_msg(vm, "database", "pf_db_execute: statement returns rows; use query");
    return val_nil();
  }
  if (!db_bind(vm, slot->db, stmt, params, "pf_db_execute")) {
    sqlite3_finalize(stmt); return val_nil();
  }
  int rc = sqlite3_step(stmt);
  if (rc != SQLITE_DONE) {
    db_raise(vm, slot->db, "pf_db_execute");
    sqlite3_finalize(stmt);
    return val_nil();
  }
  sqlite3_finalize(stmt);
  Map *result = map_new(vm, 2); vm_push(vm, val_obj(result));
  db_map_set(vm, result, "changes", val_int(sqlite3_changes(slot->db)));
  db_map_set(vm, result, "last_insert_id", val_int(sqlite3_last_insert_rowid(slot->db)));
  vm_pop(vm);
  return val_obj(result);
}

static Value db_column_value(VM *vm, sqlite3_stmt *stmt, int col) {
  switch (sqlite3_column_type(stmt, col)) {
    case SQLITE_NULL: return val_nil();
    case SQLITE_INTEGER: return val_int(sqlite3_column_int64(stmt, col));
    case SQLITE_FLOAT: return val_num(sqlite3_column_double(stmt, col));
    case SQLITE_TEXT: {
      int n = sqlite3_column_bytes(stmt, col);
      const unsigned char *p = sqlite3_column_text(stmt, col);
      if (n < 0 || n > PF_DB_MAX_CELL || (!p && n)) {
        vm_raise_msg(vm, "database", "pf_db_query: invalid or oversized Text result");
        return val_nil();
      }
      return val_obj(str_new(vm, (const char *)(p ? p : (const unsigned char *)""), n));
    }
    case SQLITE_BLOB:
      vm_raise_msg(vm, "database", "pf_db_query: BLOB columns are unsupported; encode binary data explicitly");
      return val_nil();
    default:
      vm_raise_msg(vm, "database", "pf_db_query: SQLite returned an unknown value type");
      return val_nil();
  }
}

static Value n_pf_db_query(VM *vm, Value *args, int argc) {
  DbSlot *slot = db_get(vm, args, argc, 0, "pf_db_query");
  Str *sql = NULL; List *params = NULL;
  if (!slot || !db_arg_text(vm, args, argc, 1, "pf_db_query", &sql) ||
      !db_arg_list(vm, args, argc, 2, "pf_db_query", &params)) return val_nil();
  if (!db_sql_valid(vm, sql, "pf_db_query")) return val_nil();
  sqlite3_stmt *stmt = NULL;
  if (!db_prepare(vm, slot->db, sql, "pf_db_query", &stmt)) return val_nil();
  int columns = sqlite3_column_count(stmt);
  if (columns < 0 || columns > PF_DB_MAX_COLUMNS) {
    sqlite3_finalize(stmt);
    vm_raise_msg(vm, "database", "pf_db_query: result has too many columns");
    return val_nil();
  }
  if (!db_bind(vm, slot->db, stmt, params, "pf_db_query")) {
    sqlite3_finalize(stmt); return val_nil();
  }
  List *rows = list_new(vm, 8); vm_push(vm, val_obj(rows));
  int row_count = 0, rc;
  size_t result_bytes = 0;
  while ((rc = sqlite3_step(stmt)) == SQLITE_ROW) {
    if (row_count >= PF_DB_MAX_ROWS) {
      sqlite3_finalize(stmt); vm_pop(vm);
      vm_raise_msg(vm, "database", "pf_db_query: row limit (%d) exceeded", PF_DB_MAX_ROWS);
      return val_nil();
    }
    Map *row = map_new(vm, columns > 0 ? columns : 1); vm_push(vm, val_obj(row));
    for (int c = 0; c < columns; c++) {
      const char *name = sqlite3_column_name(stmt, c);
      if (!name) name = "";
      size_t name_bytes = strlen(name);
      int type = sqlite3_column_type(stmt, c);
      int byte_count = (type == SQLITE_TEXT || type == SQLITE_BLOB) ? sqlite3_column_bytes(stmt, c) : 0;
      if (name_bytes > PF_DB_MAX_COLUMN_NAME || byte_count < 0 ||
          (size_t)byte_count > PF_DB_MAX_CELL ||
          name_bytes > PF_DB_MAX_RESULT_BYTES - result_bytes ||
          (size_t)byte_count > PF_DB_MAX_RESULT_BYTES - result_bytes - name_bytes) {
        vm_pop(vm); sqlite3_finalize(stmt); vm_pop(vm);
        vm_raise_msg(vm, "database", "pf_db_query: result exceeds its byte or column-name limit");
        return val_nil();
      }
      result_bytes += name_bytes + (size_t)byte_count;
      Value value = db_column_value(vm, stmt, c);
      if (vm->has_error) {
        vm_pop(vm); sqlite3_finalize(stmt); vm_pop(vm); return val_nil();
      }
      db_map_set(vm, row, name, value);
      if (vm->has_error) {
        vm_pop(vm); sqlite3_finalize(stmt); vm_pop(vm); return val_nil();
      }
    }
    list_push_value(vm, rows, val_obj(row));
    vm_pop(vm);
    if (vm->has_error) { sqlite3_finalize(stmt); vm_pop(vm); return val_nil(); }
    row_count++;
  }
  if (rc != SQLITE_DONE) {
    db_raise(vm, slot->db, "pf_db_query");
    sqlite3_finalize(stmt); vm_pop(vm); return val_nil();
  }
  sqlite3_finalize(stmt);
  vm_pop(vm);
  return val_obj(rows);
}

static Value n_pf_db_script(VM *vm, Value *args, int argc) {
  DbSlot *slot = db_get(vm, args, argc, 0, "pf_db_script");
  Str *sql = NULL;
  if (!slot || !db_arg_text(vm, args, argc, 1, "pf_db_script", &sql)) return val_nil();
  if (!db_sql_valid(vm, sql, "pf_db_script")) return val_nil();
  char *message = NULL;
  int rc = sqlite3_exec(slot->db, sql->bytes, NULL, NULL, &message);
  if (rc != SQLITE_OK) {
    vm_raise_msg(vm, "database", "pf_db_script: %s", message ? message : sqlite3_errmsg(slot->db));
    if (message) sqlite3_free(message);
    return val_nil();
  }
  if (message) sqlite3_free(message);
  return val_nil();
}

static Value n_pf_db_version(VM *vm, Value *args, int argc) {
  (void)vm; (void)args; (void)argc;
  return val_int(sqlite3_libversion_number());
}

static const NativeEntry DB_TABLE[] = {
  {"pf_db_open", n_pf_db_open, 2},
  {"pf_db_close", n_pf_db_close, 1},
  {"pf_db_execute", n_pf_db_execute, 3},
  {"pf_db_query", n_pf_db_query, 3},
  {"pf_db_script", n_pf_db_script, 2},
  {"pf_db_version", n_pf_db_version, 0},
  {NULL, NULL, 0}
};

const NativeEntry *pf_database_find(const char *name) {
  for (int i = 0; DB_TABLE[i].name; i++)
    if (strcmp(DB_TABLE[i].name, name) == 0) return &DB_TABLE[i];
  return NULL;
}
