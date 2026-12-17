#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Keep the original PF API covered against the compiler revision it targets.
"$ROOT/tests/legacy-run.sh"
unset PF_POR
# Current framework uses upstream Web/API and HTTP client modules plus the pinned PooriaDB engine.
"$ROOT/tools/build.sh"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh") $ROOT/.build/pooria-db-current/build/libpooriadb.a -lm -lpthread"
make -C "$ROOT/.build/pooria-language" test PF_NATIVE_LIBS="$NATIVE_LIBS"
POR="$ROOT/bin/por-pf"
for file in \
  "$ROOT/framework/Config.por" \
  "$ROOT/framework/Framework.por" \
  "$ROOT/framework/PooriaDBNative.por" \
  "$ROOT/framework/PooriaDB.por" \
  "$ROOT/framework/Store.por" \
  "$ROOT/framework/Resources.por" \
  "$ROOT/framework/Auth.por" \
  "$ROOT/framework/EcosystemAPI.por" \
  "$ROOT/examples/framework-api/server.por" \
  "$ROOT/tests/framework_store.por" \
  "$ROOT/tests/framework_ecosystem_api_client.por"; do
  "$POR" check "$file"
done
"$POR" check "$ROOT/tests/passwords.por"
"$POR" run "$ROOT/tests/passwords.por"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_pooriadb.por"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_store.por"
python3 "$ROOT/tests/framework_api_integration.py"
ECOSYSTEM_POR="${PF_ECOSYSTEM_POR:-$ROOT/.build/pooria-ecosystem-current/por}"
if [[ -x "$ECOSYSTEM_POR" ]]; then
  env PF_TEST_POR="$POR" PF_ECOSYSTEM_POR="$ECOSYSTEM_POR" PF_ECOSYSTEM_ROOT="${PF_ECOSYSTEM_ROOT:-$(dirname "$ECOSYSTEM_POR")}" python3 "$ROOT/tests/framework_ecosystem_api_integration.py"
else
  printf 'Skipped live ecosystem API check; set PF_ECOSYSTEM_POR to a built ecosystem executable.\n'
fi
printf 'All legacy and current POORIA Framework checks passed.\n'
