#!/usr/bin/env bash
# Compatibility build for the original PF API that preceded POORIA's Web/API/DB stack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "$ROOT/tools/versions.env"
LANGUAGE_REF="$POORIA_LANGUAGE_LEGACY_REF"
LANGUAGE_DIR="$ROOT/.build/pooria-language-legacy"
mkdir -p "$ROOT/.build" "$ROOT/bin"
if [[ ! -d "$LANGUAGE_DIR/.git" ]]; then
  git clone --quiet https://github.com/xpoorib/pooria-language.git "$LANGUAGE_DIR"
fi
git -C "$LANGUAGE_DIR" fetch --quiet origin "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" checkout --quiet --detach "$LANGUAGE_REF"
git -C "$LANGUAGE_DIR" reset --hard --quiet "$LANGUAGE_REF"
[[ "$(git -C "$LANGUAGE_DIR" rev-parse HEAD)" == "$LANGUAGE_REF" ]]
cp "$ROOT/runtime/pf_native.c" "$ROOT/runtime/pf_native.h" \
   "$ROOT/runtime/pf_database.c" "$ROOT/runtime/pf_security.c" \
   "$ROOT/runtime/pf_sqlite_api.h" "$LANGUAGE_DIR/src/"
python3 "$ROOT/tools/patch_language.py" "$LANGUAGE_DIR"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
make -C "$LANGUAGE_DIR" clean >/dev/null
make -C "$LANGUAGE_DIR" -j"${JOBS:-2}" PF_NATIVE_LIBS="$NATIVE_LIBS"
TEMP_BINARY="$ROOT/bin/por-pf-legacy.new.$$"
trap 'rm -f "$TEMP_BINARY"' EXIT
cp "$LANGUAGE_DIR/por" "$TEMP_BINARY"
chmod +x "$TEMP_BINARY"
mv -f "$TEMP_BINARY" "$ROOT/bin/por-pf-legacy"
trap - EXIT
"$ROOT/bin/por-pf-legacy" version
