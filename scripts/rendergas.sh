#!/usr/bin/env bash
# Measure the gas of Render(path) on a running gnodev.
# vm/qrender responses carry no gas figure in gno v1.8.1, so for each path this
# broadcasts a MsgRun whose main() calls redline.Render(path), and subtracts a
# baseline MsgRun that imports the realm but renders nothing. The difference is
# the Render work itself (same VM gas table as a query; queries cap at 3B gas).
# Prints: gas, rendered bytes (from vm/qrender), path.
#
# usage: rendergas.sh <path>...   (signs with devtest from .tools/gnohome)
set -u
cd "$(dirname "$0")/.."
H="$(cygpath -w "$PWD/.tools/gnohome" 2>/dev/null || echo "$PWD/.tools/gnohome")"
NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
PKG=${PKG:-gno.land/r/$NS/redline/v0}
REMOTE=${REMOTE:-127.0.0.1:26657}
D=.tools/rendergas
rm -rf "$D"; mkdir -p "$D"

run() { # run <main body>: prints GAS USED
  printf 'package main\n\nimport rl "%s"\n\nfunc main() {\n\t%s\n}\n' "$PKG" "$1" > "$D/main.gno"
  echo "" | gnokey maketx run -home "$H" -insecure-password-stdin -gas-fee 3000000ugnot -gas-wanted 3000000000 \
    -chainid dev -remote "$REMOTE" devtest "$(cygpath -w "$PWD/$D/main.gno" 2>/dev/null || echo "$D/main.gno")" 2>&1 |
    sed -n 's/^GAS USED: *//p'
}

BASE=$(run '_ = rl.Render')
[ -n "$BASE" ] || { echo "baseline MsgRun failed" >&2; exit 1; }
printf '%14s %9s  %s\n' "render gas" "bytes" "path"
printf '%14s %9s  %s\n' "(baseline $BASE)" "" "MsgRun importing the realm, no Render call"
for p in "$@"; do
  g=$(run "_ = rl.Render(\"$p\")")
  b=$(python scripts/qrender.py "$REMOTE" "$PKG" "$p" | wc -c)
  if [ -n "$g" ]; then printf '%14s %9s  %s\n' "$((g - BASE))" "$b" "${p:-(home)}"
  else printf '%14s %9s  %s\n' "FAILED" "$b" "${p:-(home)}"; fi
done
