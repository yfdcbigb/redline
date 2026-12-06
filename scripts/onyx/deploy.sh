#!/usr/bin/env bash
# Deploy Redline to onyx-1 (or any chain): every p/ package, then
# r/redline/v0, then r/charterdao, in dependency order, under
# gno.land/{p,r}/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/... (the namespace of KEY).
#
# For each package:
#   1. `gno lint` locally (all packages first, deps before dependents);
#   2. skip it if it is already live (vm/qfile answers);
#   3. on onyx, read its gpas status: "does not compile" stops the script
#      (a byte-identical resubmission would be dropped), a pending status
#      skips the submission and only waits;
#   4. simulate the addpkg (-simulate only), then broadcast with gas-wanted =
#      simulated gas x GAS_MARGIN%, gas-fee = gas-wanted x GAS_PRICE / 1000,
#      max-deposit = max(file bytes x STORAGE_PRICE x 3, 2 x simulated deposit);
#   5. poll vm/qfile until the package is live (LIVE_TIMEOUT, default 600 s),
#      printing the gpas status line meanwhile (packages go live after review).
# Stops on the first failure. Every step goes to docs/onyx-deploy-log.md
# (docs/onyx-deploy-log-gnodev.md when CHAINID=dev), times in 北京时间 (UTC+8).
#
# Run from Git Bash with gnokey on PATH:
#   KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file bash scripts/onyx/deploy.sh
# Options: INCLUDE_TESTS=1 also uploads *_test.gno (default: production files
# only, about 40% less storage); GNO=<gno binary for lint> (default
# .tools/gno.exe if present, else gno); LIVE_TIMEOUT=<seconds>; LOG=<file>.
set -u -o pipefail
cd "$(dirname "$0")/../.."
. scripts/onyx/lib.sh

PKGS="p/redline/pack p/redline/diff p/redline/merge3 p/redline/chunk p/redline/policy r/redline/v0 r/charterdao"
EXTERNAL="gno.land/p/nt/markdown/sanitize/v0"
INCLUDE_TESTS=${INCLUDE_TESTS:-0}
[ "$INCLUDE_TESTS" = 1 ] && EXTERNAL="$EXTERNAL gno.land/p/nt/testutils/v0 gno.land/p/nt/uassert/v0"
LIVE_TIMEOUT=${LIVE_TIMEOUT:-600}
LOG=${LOG:-docs/onyx-deploy-log$LOGSUFFIX.md}
if [ -z "${GNO:-}" ]; then if [ -x .tools/gno.exe ]; then GNO=$PWD/.tools/gno.exe; else GNO=gno; fi; fi
STAGE=.tools/onyx-stage

pkgpath() { echo "gno.land/${1%%/*}/$NS/${1#*/}"; }
gpas_line() { [ -n "$GPAS" ] && $RPC gpas "$GPAS" "$1" 2>/dev/null | tr '\t' '|' | cut -c1-500; }

# Measured on a fresh gnodev with this script (docs/onyx-deploy-log-gnodev.md),
# production files only: gas used and storage bytes per package, in PKGS order.
MEASURED_GAS="6596063 15258421 8672969 17841238 20301577 155703770 22047562"
MEASURED_STORAGE="3310 12951 6459 20817 15262 98974 11617"
estimate() {
  local g s fee=0 dep=0
  for g in $MEASURED_GAS; do fee=$(( fee + $(fee_for $(( g * GAS_MARGIN / 100 + 100000 ))) )); done
  for s in $MEASURED_STORAGE; do dep=$(( dep + s * STORAGE_PRICE )); done
  echo "$fee $dep"
}

need_tools; check_pwfile; check_chain
ADDR=$(key_addr "$GNOHOME_W" "$KEY")
[ -n "$ADDR" ] || die "no key '$KEY' in keybase $GNOHOME"
[ "$ADDR" = "$NS" ] || say "note: $KEY is $ADDR, not the namespace owner $NS (fine on gnodev, rejected on onyx)"
read -r EST_FEE EST_DEP <<< "$(estimate)"
BAL0=$(balance "$ADDR")
say "chain $CHAINID at $REMOTE, height $(height); deployer $KEY = $ADDR, balance $(gnot "$BAL0") GNOT"
say "estimate (measured on gnodev, prod files): gas fees $(gnot "$EST_FEE") + storage deposit $(gnot "$EST_DEP") = $(gnot $((EST_FEE + EST_DEP))) GNOT"
[ "$INCLUDE_TESTS" = 1 ] && say "INCLUDE_TESTS=1: test files add storage; budget about 1.7x the deposit"

{
  [ -s "$LOG" ] || printf '# Redline deploy log\n\nWritten by `scripts/onyx/deploy.sh`. Times are 北京时间 (UTC+8).\n'
  printf '\n## Run %s (北京时间) on %s\n\n' "$(now)" "$CHAINID"
  printf -- '- remote `%s`, deployer `%s` = `%s`, start height %s, balance %s GNOT\n' "$REMOTE" "$KEY" "$ADDR" "$(height)" "$(gnot "$BAL0")"
  printf -- '- gas price %s ugnot / 1000 gas, storage %s ugnot / byte, gas wanted = simulated x %s%%, tests uploaded: %s\n' \
    "$GAS_PRICE" "$STORAGE_PRICE" "$GAS_MARGIN" "$([ "$INCLUDE_TESTS" = 1 ] && echo yes || echo no)"
  printf -- '- estimate before the run: %s GNOT (gas fees %s, storage %s)\n\n' \
    "$(gnot $((EST_FEE + EST_DEP)))" "$(gnot "$EST_FEE")" "$(gnot "$EST_DEP")"
} >> "$LOG"

# external deps must be live first
for p in $EXTERNAL; do live "$p" || die "dependency $p is not live on $CHAINID"; done
say "external deps live: $EXTERNAL"

# 1. lint everything, deps first
for d in $PKGS; do
  out=$(cd "$d" && "$GNO" lint . 2>&1) || die "gno lint $d failed: $(echo "$out" | head -5 | tr '\n' ' ')"
  say "lint ok: $d"
done
printf 'Local `gno lint` passed for all %s packages (%s).\n\n' "$(echo $PKGS | wc -w)" "$GNO" >> "$LOG"
printf '| time | package | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) | live after |\n' >> "$LOG"
printf '|---|---|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|\n' >> "$LOG"

TOT_GAS=0 TOT_FEE=0 TOT_ST=0 TOT_DEP=0 N_TX=0
for d in $PKGS; do
  P=$(pkgpath "$d")
  if live "$P"; then
    say "skip $P: already live"
    printf '| %s | `%s` | | | already live, skipped | | | | | | | | |\n' "$(now)" "$P" >> "$LOG"
    continue
  fi
  # stage the files to upload
  S=$STAGE/${d//\//_}; rm -rf "$S"; mkdir -p "$S"
  for f in "$d"/gnomod.toml "$d"/*.gno; do
    case "$f" in *_filetest.gno) continue ;; *_test.gno) [ "$INCLUDE_TESTS" = 1 ] || continue ;; esac
    cp "$f" "$S/"
  done
  NF=$(ls "$S" | wc -l); BYTES=$(cat "$S"/* | wc -c)

  submit=1
  if [ -n "$GPAS" ]; then
    st=$(gpas_line "$P")
    case "${st%%|*}" in
      unknown|"") ;;
      *compile*|*fail*|*reject*|*error*) die "$P was already submitted and failed review: $st (a byte-identical resubmission is dropped; change the package path)" ;;
      *) submit=0; say "$P already submitted (gpas: $st); waiting for it instead of resubmitting" ;;
    esac
  fi

  if [ $submit = 1 ]; then
    MAXDEP=$(( BYTES * STORAGE_PRICE * 3 ))
    say "addpkg $P ($NF files, $BYTES bytes): simulating"
    tx "$KEY" addpkg "$MAXDEP" -pkgpath "$P" -pkgdir "$(winpath "$PWD/$S")"
    if [ "$TX_OK" != 1 ]; then
      printf '| %s | `%s` | %s | %s | **FAILED**: %s | %s | %s | %s | %s | %s | | | |\n' "$(now)" "$P" "$NF" "$BYTES" "$TX_ERR" \
        "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" >> "$LOG"
      die "addpkg $P failed: $TX_ERR"
    fi
    N_TX=$((N_TX + 1)); TOT_GAS=$((TOT_GAS + TX_GAS)); TOT_FEE=$((TOT_FEE + TX_FEE))
    TOT_ST=$((TOT_ST + TX_STORAGE)); TOT_DEP=$((TOT_DEP + TX_DEPOSIT))
    say "  tx $TX_HASH height $TX_HEIGHT gas $TX_GAS/$TX_WANTED fee ${TX_FEE}ugnot storage ${TX_STORAGE}B deposit ${TX_DEPOSIT}ugnot"
  fi

  # wait until it is live (review on onyx takes seconds to minutes)
  t0=$(date +%s); last=""
  until live "$P"; do
    el=$(( $(date +%s) - t0 ))
    if [ $el -ge "$LIVE_TIMEOUT" ]; then
      st=$(gpas_line "$P")
      printf '| %s | `%s` | %s | %s | **NOT LIVE after %ss** (gpas: %s) | %s | %s | %s | %s | %s | %s | %s | |\n' "$(now)" "$P" "$NF" "$BYTES" \
        "$el" "${st:-n/a}" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "$TX_STORAGE" "$TX_DEPOSIT" >> "$LOG"
      die "$P not live after ${el}s (gpas: ${st:-n/a})"
    fi
    st=$(gpas_line "$P")
    case "${st%%|*}" in *compile*|*fail*|*reject*|*error*)
      printf '| %s | `%s` | %s | %s | **REJECTED by review**: %s | %s | %s | %s | %s | %s | %s | %s | |\n' "$(now)" "$P" "$NF" "$BYTES" \
        "$st" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "$TX_STORAGE" "$TX_DEPOSIT" >> "$LOG"
      die "$P failed review: $st";;
    esac
    [ "$st" != "$last" ] && [ -n "$st" ] && say "  gpas: $st"; last=$st
    sleep 5
  done
  el=$(( $(date +%s) - t0 ))
  st=$(gpas_line "$P")
  say "  live after ${el}s${st:+ (gpas: $st)}"
  if [ $submit = 1 ]; then
    printf '| %s | `%s` | %s | %s | OK%s | `%s` | %s | %s | %s | %s | %s | %s | %ss |\n' "$(now)" "$P" "$NF" "$BYTES" \
      "${st:+, gpas: ${st%%|*}}" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "$TX_STORAGE" "$TX_DEPOSIT" "$el" >> "$LOG"
  else
    printf '| %s | `%s` | %s | %s | submitted earlier, now live%s | | | | | | | | %ss |\n' "$(now)" "$P" "$NF" "$BYTES" \
      "${st:+, gpas: ${st%%|*}}" "$el" >> "$LOG"
  fi
done

BAL1=$(balance "$ADDR")
{
  printf '\nTotals: %s addpkg txs, %s gas used, fees %s ugnot, storage %s B, deposit %s ugnot. ' \
    "$N_TX" "$TOT_GAS" "$TOT_FEE" "$TOT_ST" "$TOT_DEP"
  printf 'Balance %s -> %s GNOT (spent %s GNOT). Finished %s (北京时间), height %s.\n' \
    "$(gnot "$BAL0")" "$(gnot "$BAL1")" "$(gnot $((BAL0 - BAL1)))" "$(now)" "$(height)"
} >> "$LOG"
say "done: $N_TX packages deployed, spent $(gnot $((BAL0 - BAL1))) GNOT; log: $LOG"
