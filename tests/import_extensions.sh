#!/usr/bin/env bash
set -euo pipefail
POR="${1:?usage: import_extensions.sh /path/to/por}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat >"$TMP/main.pooria" <<'POORIA'
use "./probe".
POORIA
cat >"$TMP/probe.pooria" <<'POORIA'
function probe() as Int
  return 1.
end
POORIA
"$POR" check "$TMP/main.pooria" >/dev/null

# When both extension candidates exist, the historic .por candidate wins.
# Making the .pooria candidate invalid ensures resolution order is observable.
cat >"$TMP/probe.por" <<'POORIA'
function probe() as Int
  return 2.
end
POORIA
cat >"$TMP/probe.pooria" <<'POORIA'
this is deliberately invalid POORIA source
POORIA
"$POR" check "$TMP/main.pooria" >/dev/null
printf 'POORIA .pooria fallback and .por precedence passed\n'
