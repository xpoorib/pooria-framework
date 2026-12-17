#!/usr/bin/env python3
"""Apply the small, reviewable PF native hook to a pinned POORIA checkout."""
from pathlib import Path
import os
import sys

root = Path(sys.argv[1])
native = root / "src" / "natives.c"
makefile = root / "Makefile"
s = native.read_text()
if "pf_native.h" not in s:
    s = s.replace('#include "portable.h"', '#include "portable.h"\n#include "pf_native.h"')
if "pf_native_find(name)" not in s:
    old = '''const NativeEntry *native_find(const char *name) {
  for (int i = 0; TABLE[i].name; i++)'''
    new = '''const NativeEntry *native_find(const char *name) {
  const NativeEntry *pf = pf_native_find(name);
  if (pf) return pf;
  for (int i = 0; TABLE[i].name; i++)'''
    if old not in s:
        raise SystemExit("unexpected POORIA natives.c; update tools/patch_language.py")
    s = s.replace(old, new)
native.write_text(s)

m = makefile.read_text()
if "src/pf_database.c" not in m:
    m = m.replace("CORE_SRC = src/common.c", "CORE_SRC = src/pf_native.c src/pf_database.c src/pf_security.c src/common.c")
if os.environ.get("PF_WITH_POORIADB") == "1":
    if "src/pf_pooriadb.c" not in m:
        m = m.replace("src/pf_security.c src/common.c", "src/pf_security.c src/pf_pooriadb.c src/common.c")
    if "-DPF_WITH_POORIADB" not in m:
        m += "\nCFLAGS += -DPF_WITH_POORIADB -Isrc/database\n"
if "PF_NATIVE_LIBS" not in m:
    m = m.replace("LDFLAGS ?= -lm", "\n".join(["LDFLAGS ?= -lm", "PF_NATIVE_LIBS ?= -Wl,-l:libsqlite3.so.0 -Wl,-l:libcrypto.so.3", "LDFLAGS += $(PF_NATIVE_LIBS)"]))
makefile.write_text(m)
print(f"patched POORIA runtime at {root}")
