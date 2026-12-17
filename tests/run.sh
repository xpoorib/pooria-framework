#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Keep the original PF API covered against the compiler revision it targets.
"$ROOT/tests/legacy-run.sh"
unset PF_POR
# Current framework runs on the language repository's Web/API/DB stack.
"$ROOT/tools/build.sh"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
make -C "$ROOT/.build/pooria-language" test PF_NATIVE_LIBS="$NATIVE_LIBS"
POR="$ROOT/bin/por-pf"
for file in \
  "$ROOT/framework/Config.por" \
  "$ROOT/framework/Framework.por" \
  "$ROOT/framework/Store.por" \
  "$ROOT/framework/Resources.por" \
  "$ROOT/framework/Auth.por" \
  "$ROOT/examples/framework-api/server.por" \
  "$ROOT/tests/framework_store.por"; do
  "$POR" check "$file"
done
"$POR" check "$ROOT/tests/passwords.por"
"$POR" run "$ROOT/tests/passwords.por"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_store.por"
python3 "$ROOT/tests/framework_api_integration.py"
printf 'All legacy and current POORIA Framework checks passed.\n'
