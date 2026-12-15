#!/usr/bin/env python3
"""Apply the small, reviewable PF native hook to a pinned POORIA checkout."""
from pathlib import Path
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
if "src/pf_native.c" not in m:
    m = m.replace("CORE_SRC = src/common.c", "CORE_SRC = src/pf_native.c src/common.c")
makefile.write_text(m)
print(f"patched POORIA runtime at {root}")
