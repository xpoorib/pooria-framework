#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Keep the retired PF API covered against its own exact compiler pin.
"$ROOT/tests/legacy-run.sh"
unset PF_POR
# Current PF composes the upstream POORIA Web/API modules; it does not vendor
# the pooria-api service/client or pooria-web full-stack framework.
"$ROOT/tools/build.sh"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh") $ROOT/.build/pooria-db-current/build/libpooriadb.a -lm -lpthread"
make -C "$ROOT/.build/pooria-language" test PF_NATIVE_LIBS="$NATIVE_LIBS"
TMPDIR="$(python3 -c 'print("x" * 600)')" "$ROOT/.build/pooria-language/tests/pkg"
POR="$ROOT/bin/por-pf"
"$ROOT/tests/import_extensions.sh" "$POR"
for file in \
  "$ROOT/framework/Config.pooria" \
  "$ROOT/framework/Framework.pooria" \
  "$ROOT/framework/Middleware.pooria" \
  "$ROOT/framework/PooriaDBNative.pooria" \
  "$ROOT/framework/PooriaDB.pooria" \
  "$ROOT/framework/Store.pooria" \
  "$ROOT/framework/Resources.pooria" \
  "$ROOT/framework/Auth.pooria" \
  "$ROOT/examples/framework-api/server.pooria" \
  "$ROOT/tests/framework_config.pooria" \
  "$ROOT/tests/framework_middleware.pooria" \
  "$ROOT/tests/framework_store.pooria"; do
  "$POR" check "$file"
done
"$POR" check "$ROOT/tests/passwords.pooria"
"$POR" run "$ROOT/tests/framework_config.pooria"
"$POR" run "$ROOT/tests/framework_middleware.pooria"
"$POR" run "$ROOT/tests/passwords.pooria"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_pooriadb.pooria"
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/framework_store.pooria"
python3 "$ROOT/tests/framework_api_integration.py"
printf 'All legacy and current POORIA Framework checks passed.\n'
