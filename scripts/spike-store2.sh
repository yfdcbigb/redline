#!/usr/bin/env bash
# Phase 2 storage-layout spike: deposit of one 33-byte-key insert into
# several index layouts (spikes/r/store2). Needs a running gnodev that
# loaded spikes/r/store2 (see README "Run locally").
set -u
cd "$(dirname "$0")/.."
H="$(cygpath -w "$PWD/.tools/gnohome" 2>/dev/null || echo "$PWD/.tools/gnohome")"
PKG=gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/spike/store2
REMOTE=${REMOTE:-127.0.0.1:26657}
call() {
  local fn=$1; shift
  local a=(); for x in "$@"; do a+=(-args "$x"); done
  local out; out=$(echo "" | gnokey maketx call -home "$H" -insecure-password-stdin -pkgpath "$PKG" -func "$fn" "${a[@]}" \
    -gas-fee 3000000ugnot -gas-wanted 3000000000 -chainid dev -remote "$REMOTE" devtest 2>&1)
  printf '%-28s gas=%-11s storage=%s\n' "$fn $*" "$(echo "$out" | sed -n 's/GAS USED: *//p')" \
    "$(echo "$out" | sed -n 's/STORAGE DELTA: *//p')"
  echo "$out" | grep -qi error && echo "$out" | head -5
}
for kind in avl map bucket holder slice; do
  call Fill $kind 30 1000
  call Put $kind 1000
  call Put $kind 1000
  call Put $kind 100
  call Fill $kind 200 1000
  call Put $kind 1000
done
