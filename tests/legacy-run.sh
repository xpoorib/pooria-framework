#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/tools/build-legacy.sh"
NATIVE_LIBS="$("$ROOT/tools/detect-native-libs.sh")"
make -C "$ROOT/.build/pooria-language-legacy" test PF_NATIVE_LIBS="$NATIVE_LIBS"
TMPDIR="$(python3 -c 'print("x" * 600)')" "$ROOT/.build/pooria-language-legacy/tests/pkg"
POR="$ROOT/bin/por-pf-legacy"
"$ROOT/tests/import_extensions.sh" "$POR"
export PF_POR="$POR" PF_LEGACY_CLI=1
for file in "$ROOT/tests/smoke.pooria" "$ROOT/tests/sqlite.pooria" "$ROOT/tests/passwords.pooria" "$ROOT/tests/query_builder.pooria" "$ROOT/src/Cli.pooria" "$ROOT/src/Database.pooria" "$ROOT/src/Migrations.pooria" "$ROOT/src/QueryBuilder.pooria" "$ROOT/src/Auth.pooria" "$ROOT/examples/"*.pooria "$ROOT/examples/framework-readiness/server.pooria"; do
  "$POR" check "$file"
done
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/smoke.pooria"
"$POR" run "$ROOT/tests/sqlite.pooria"
"$POR" run "$ROOT/tests/passwords.pooria"
"$POR" run "$ROOT/tests/query_builder.pooria"
for demo in core json named_routes response template validation database; do
  "$POR" run "$ROOT/examples/$demo.pooria" >/dev/null
done
"$ROOT/bin/pooria" help >/dev/null
"$ROOT/bin/pooria" check "$ROOT/tests/smoke.pooria" >/dev/null
python3 "$ROOT/tests/http_integration.py"
python3 "$ROOT/tests/framework_readiness_integration.py"
printf 'All PF checks passed.\n'
