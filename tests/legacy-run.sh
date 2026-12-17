#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/tools/build-legacy.sh"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
make -C "$ROOT/.build/pooria-language-legacy" test PF_NATIVE_LIBS="$NATIVE_LIBS"
POR="$ROOT/bin/por-pf-legacy"
export PF_POR="$POR" PF_LEGACY_CLI=1
for file in "$ROOT/tests/smoke.por" "$ROOT/tests/sqlite.por" "$ROOT/tests/passwords.por" "$ROOT/tests/query_builder.por" "$ROOT/src/Cli.por" "$ROOT/src/Database.por" "$ROOT/src/Migrations.por" "$ROOT/src/QueryBuilder.por" "$ROOT/src/Auth.por" "$ROOT/examples/"*.por "$ROOT/examples/framework-readiness/server.por"; do
  "$POR" check "$file"
done
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/smoke.por"
"$POR" run "$ROOT/tests/sqlite.por"
"$POR" run "$ROOT/tests/passwords.por"
"$POR" run "$ROOT/tests/query_builder.por"
for demo in core json named_routes response template validation database; do
  "$POR" run "$ROOT/examples/$demo.por" >/dev/null
done
"$ROOT/bin/pooria" help >/dev/null
"$ROOT/bin/pooria" check "$ROOT/tests/smoke.por" >/dev/null
python3 "$ROOT/tests/http_integration.py"
python3 "$ROOT/tests/framework_readiness_integration.py"
printf 'All PF checks passed.\n'
