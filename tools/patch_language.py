#!/usr/bin/env python3
"""Apply PF's import/native hooks and safe test-path fix to a pinned POORIA checkout."""
from __future__ import annotations

from pathlib import Path
import os
import sys


root = Path(sys.argv[1]).resolve()


def replace_once(text: str, old: str, new: str, label: str) -> str:
    if old not in text:
        raise SystemExit(f"unexpected pinned POORIA {label}; update tools/patch_language.py")
    return text.replace(old, new, 1)


# Add .pooria as the second extensionless quoted-file import fallback. Keep
# the compiler's existing .por precedence and preserve explicit file paths.
compiler = root / "src" / "compile.c"
c = compiler.read_text()
if 'sprintf(cand3, "%s.pooria", cand);' not in c:
    c = replace_once(
        c,
        '''      if (file_text) { free(cand); cand = cand2; }
      else free(cand2);
    }
    if (!file_text) {''',
        '''      if (file_text) { free(cand); cand = cand2; }
      else {
        free(cand2);
        char *cand3 = por_alloc(strlen(cand) + 9);
        sprintf(cand3, "%s.pooria", cand);
        file_text = read_file_or_null(cand3, &src_name);
        if (file_text) { free(cand); cand = cand3; }
        else free(cand3);
      }
    }
    if (!file_text) {''',
        "quoted import fallback",
    )
if 'strcmp(dot, ".pooria")' not in c:
    c = replace_once(
        c,
        '''    if (dot && strcmp(dot, ".por") == 0) *dot = 0;
    display = display_buf;''',
        '''    if (dot && strcmp(dot, ".por") == 0) *dot = 0;
    else if (dot && strcmp(dot, ".pooria") == 0) *dot = 0;
    display = display_buf;''',
        "quoted import display-name logic",
    )
compiler.write_text(c)

# The pinned upstream package test helper composed paths from two fixed-size
# buffers with snprintf. Its output was truncation-prone for long TMPDIR/tag
# values and triggered -Wformat-truncation on current GCC. Compose only after
# bounds checks; this changes test setup, not package-manager behavior.
pkg_test = root / "tests" / "pkg.c"
pkg = pkg_test.read_text()
if "root_len = strlen(roots[r])" not in pkg:
    pkg = replace_once(
        pkg,
        '''    snprintf(root, sizeof root, "%s", roots[r]);
    for (char *q = root; *q; q++) if (*q == '\\\\') *q = '/';
    int usable = 1;
    for (int t = 0; t < 1000; t++) {
      snprintf(tmpl, sizeof tmpl, "%s/por-%s-%u", root, tag, seq++);
      if (mkdir(tmpl, 0700) == 0) return por_strdup(tmpl);''',
        '''    size_t root_len = strlen(roots[r]);
    if (root_len >= sizeof root) { errno = ENAMETOOLONG; continue; }
    memcpy(root, roots[r], root_len + 1);
    for (char *q = root; *q; q++) if (*q == '\\\\') *q = '/';
    int usable = 1;
    for (int t = 0; t < 1000; t++) {
      char number[16];
      int number_len = snprintf(number, sizeof number, "%u", seq++);
      size_t tag_len = strlen(tag);
      if (number_len < 0 || (size_t)number_len >= sizeof number ||
          root_len + 5 + tag_len + 1 + (size_t)number_len >= sizeof tmpl) {
        errno = ENAMETOOLONG;
        usable = 0;
        break;
      }
      size_t pos = 0;
      memcpy(tmpl + pos, root, root_len); pos += root_len;
      memcpy(tmpl + pos, "/por-", 5); pos += 5;
      memcpy(tmpl + pos, tag, tag_len); pos += tag_len;
      tmpl[pos++] = '-';
      memcpy(tmpl + pos, number, (size_t)number_len);
      tmpl[pos + (size_t)number_len] = '\\0';
      if (mkdir(tmpl, 0700) == 0) return por_strdup(tmpl);''',
        "package-test temporary-directory path composition",
    )
pkg_test.write_text(pkg)

# Register PF native functions without modifying upstream application modules.
native = root / "src" / "natives.c"
s = native.read_text()
if "pf_native.h" not in s:
    s = replace_once(
        s,
        '#include "portable.h"',
        '#include "portable.h"\n#include "pf_native.h"',
        "native registry includes",
    )
if "pf_native_find(name)" not in s:
    s = replace_once(
        s,
        '''const NativeEntry *native_find(const char *name) {
  for (int i = 0; TABLE[i].name; i++)''',
        '''const NativeEntry *native_find(const char *name) {
  const NativeEntry *pf = pf_native_find(name);
  if (pf) return pf;
  for (int i = 0; TABLE[i].name; i++)''',
        "native registry entry point",
    )
native.write_text(s)

# Link PF's narrow native adapters into the pinned compiler executable.
makefile = root / "Makefile"
m = makefile.read_text()
if "src/pf_database.c" not in m:
    m = replace_once(
        m,
        "CORE_SRC = src/common.c",
        "CORE_SRC = src/pf_native.c src/pf_database.c src/pf_security.c src/common.c",
        "Makefile core source list",
    )
if os.environ.get("PF_WITH_POORIADB") == "1":
    if "src/pf_pooriadb.c" not in m:
        m = replace_once(
            m,
            "src/pf_security.c src/common.c",
            "src/pf_security.c src/pf_pooriadb.c src/common.c",
            "Makefile PooriaDB source list",
        )
    if "-DPF_WITH_POORIADB" not in m:
        m += "\nCFLAGS += -DPF_WITH_POORIADB -Isrc/database\n"
if "PF_NATIVE_LIBS" not in m:
    m = replace_once(
        m,
        "LDFLAGS ?= -lm",
        "\n".join(
            [
                "LDFLAGS ?= -lm",
                "PF_NATIVE_LIBS ?= -Wl,-l:libsqlite3.so.0 -Wl,-l:libcrypto.so.3",
                "LDFLAGS += $(PF_NATIVE_LIBS)",
            ]
        ),
        "Makefile link flags",
    )
makefile.write_text(m)
print(f"patched POORIA runtime at {root}")
