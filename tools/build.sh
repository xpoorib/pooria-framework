#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LANGUAGE_REF="9260570e54ee33f0b5b4c603da2542628b23750c"
LANGUAGE_DIR="$ROOT/.build/pooria-language"
mkdir -p "$ROOT/.build" "$ROOT/bin"
if [[ ! -d "$LANGUAGE_DIR/.git" ]]; then
  git clone --quiet https://github.com/xpoorib/pooria-language.git "$LANGUAGE_DIR"
fi
git -C "$LANGUAGE_DIR" fetch --quiet origin "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" checkout --quiet --detach "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" reset --hard --quiet "$LANGUAGE_REF"
[[ "$(git -C "$LANGUAGE_DIR" rev-parse HEAD)" == "$LANGUAGE_REF" ]]
cp "$ROOT/runtime/pf_native.c" "$LANGUAGE_DIR/src/pf_native.c"
cp "$ROOT/runtime/pf_native.h" "$LANGUAGE_DIR/src/pf_native.h"
cp "$ROOT/runtime/pf_database.c" "$LANGUAGE_DIR/src/pf_database.c"
cp "$ROOT/runtime/pf_security.c" "$LANGUAGE_DIR/src/pf_security.c"
cp "$ROOT/runtime/pf_sqlite_api.h" "$LANGUAGE_DIR/src/pf_sqlite_api.h"
python3 "$ROOT/tools/patch_language.py" "$LANGUAGE_DIR"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
make -C "$LANGUAGE_DIR" clean >/dev/null
make -C "$LANGUAGE_DIR" -j"${JOBS:-2}" PF_NATIVE_LIBS="$NATIVE_LIBS"
TEMP_BINARY="$ROOT/bin/por-pf.new.$$"
trap 'rm -f "$TEMP_BINARY"' EXIT
cp "$LANGUAGE_DIR/por" "$TEMP_BINARY"
chmod +x "$TEMP_BINARY"
mv -f "$TEMP_BINARY" "$ROOT/bin/por-pf"
trap - EXIT
"$ROOT/bin/por-pf" version
