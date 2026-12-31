#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Keep exact source pins in one reviewed file shared with docs/tooling.
# shellcheck disable=SC1091
source "$ROOT/tools/versions.env"
LANGUAGE_REF="$POORIA_LANGUAGE_REF"
LANGUAGE_DIR="$ROOT/.build/pooria-language"
POORIA_DB_DIR="$ROOT/.build/pooria-db-current"
mkdir -p "$ROOT/.build" "$ROOT/bin"
if [[ ! -d "$LANGUAGE_DIR/.git" ]]; then
  git clone --quiet https://github.com/xpoorib/pooria-language.git "$LANGUAGE_DIR"
fi
git -C "$LANGUAGE_DIR" fetch --quiet origin "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" checkout --quiet --detach "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" reset --hard --quiet "$LANGUAGE_REF"
[[ "$(git -C "$LANGUAGE_DIR" rev-parse HEAD)" == "$LANGUAGE_REF" ]]
if [[ ! -d "$POORIA_DB_DIR/.git" ]]; then
  git clone --quiet https://github.com/xpoorib/pooria-db.git "$POORIA_DB_DIR"
fi
git -C "$POORIA_DB_DIR" fetch --quiet origin "$POORIA_DB_REF"
git -C "$POORIA_DB_DIR" checkout --quiet --detach "$POORIA_DB_REF"
git -C "$POORIA_DB_DIR" reset --hard --quiet "$POORIA_DB_REF"
[[ "$(git -C "$POORIA_DB_DIR" rev-parse HEAD)" == "$POORIA_DB_REF" ]]
make -C "$POORIA_DB_DIR" clean >/dev/null
make -C "$POORIA_DB_DIR" -j"${JOBS:-2}" build/libpooriadb.a
cp "$ROOT/runtime/pf_native.c" "$LANGUAGE_DIR/src/pf_native.c"
cp "$ROOT/runtime/pf_native.h" "$LANGUAGE_DIR/src/pf_native.h"
cp "$ROOT/runtime/pf_database.c" "$LANGUAGE_DIR/src/pf_database.c"
cp "$ROOT/runtime/pf_security.c" "$LANGUAGE_DIR/src/pf_security.c"
cp "$ROOT/runtime/pf_sqlite_api.h" "$LANGUAGE_DIR/src/pf_sqlite_api.h"
cp "$ROOT/runtime/pf_pooriadb.c" "$LANGUAGE_DIR/src/pf_pooriadb.c"
cp "$POORIA_DB_DIR/src/database/pdb.h" "$LANGUAGE_DIR/src/pdb.h"
PF_WITH_POORIADB=1 python3 "$ROOT/tools/patch_language.py" "$LANGUAGE_DIR"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
NATIVE_LIBS="$NATIVE_LIBS $POORIA_DB_DIR/build/libpooriadb.a -lm -lpthread"
make -C "$LANGUAGE_DIR" clean >/dev/null
make -C "$LANGUAGE_DIR" -j"${JOBS:-2}" PF_NATIVE_LIBS="$NATIVE_LIBS"
TEMP_BINARY="$ROOT/bin/por-pf.new.$$"
trap 'rm -f "$TEMP_BINARY"' EXIT
cp "$LANGUAGE_DIR/por" "$TEMP_BINARY"
chmod +x "$TEMP_BINARY"
mv -f "$TEMP_BINARY" "$ROOT/bin/por-pf"
trap - EXIT
"$ROOT/bin/por-pf" version
