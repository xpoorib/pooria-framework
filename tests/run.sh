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
  "$ROOT/framework/Config.pooria" \
  "$ROOT/framework/Framework.pooria" \
  "$ROOT/framework/PooriaDBNative.pooria" \
  "$ROOT/framework/PooriaDB.pooria" \
  "$ROOT/framework/Store.pooria" \
  "$ROOT/framework/Resources.pooria" \
  "$ROOT/framework/Auth.pooria" \
  "$ROOT/framework/EcosystemAPI.pooria" \
  "$ROOT/examples/framework-api/server.pooria" \
  "$ROOT/tests/framework_store.pooria" \
  "$ROOT/tests/framework_ecosystem_api_client.pooria"; do
  "$POR" check "$file"
done
"$POR" check "$ROOT/tests/passwords.pooria"
"$POR" run "$ROOT/tests/passwords.pooria"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_pooriadb.pooria"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_store.pooria"
python3 "$ROOT/tests/framework_api_integration.py"
ECOSYSTEM_POR="${PF_ECOSYSTEM_POR:-$ROOT/.build/pooria-ecosystem-current/por}"
if [[ -x "$ECOSYSTEM_POR" ]]; then
  env PF_TEST_POR="$POR" PF_ECOSYSTEM_POR="$ECOSYSTEM_POR" PF_ECOSYSTEM_ROOT="${PF_ECOSYSTEM_ROOT:-$(dirname "$ECOSYSTEM_POR")}" python3 "$ROOT/tests/framework_ecosystem_api_integration.py"
else
  printf 'Skipped live ecosystem API check; set PF_ECOSYSTEM_POR to a built ecosystem executable.\n'
fi
printf 'All legacy and current POORIA Framework checks passed.\n'
