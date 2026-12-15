#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/tools/build.sh"
make -C "$ROOT/.build/pooria-language" test
POR="$ROOT/bin/por-pf"
for file in "$ROOT/tests/smoke.por" "$ROOT/src/Cli.por" "$ROOT/examples/"*.por "$ROOT/examples/framework-readiness/server.por"; do
  "$POR" check "$file"
done
POR_GC_STRESS=1 "$POR" run "$ROOT/tests/smoke.por"
for demo in core json named_routes response template validation; do
  "$POR" run "$ROOT/examples/$demo.por" >/dev/null
done
"$ROOT/bin/pooria" help >/dev/null
"$ROOT/bin/pooria" check "$ROOT/tests/smoke.por" >/dev/null
python3 "$ROOT/tests/http_integration.py"
python3 "$ROOT/tests/framework_readiness_integration.py"
printf 'All PF checks passed.\n'
