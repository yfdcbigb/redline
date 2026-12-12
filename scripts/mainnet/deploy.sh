#!/usr/bin/env bash
# Deploy Redline to Gno.land mainnet (gnoland-1), or rehearse on a local gnodev.
#
# Packages (source HEAD, production files only: gnomod.toml + *.gno without
# *_test.gno / *_filetest.gno), in dependency order, under the deployer's
# namespace gno.land/{p,r}/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/...:
#   level 0  p/redline/pack  p/redline/diff  p/redline/policy
#   level 1  p/redline/merge3 (diff)  p/redline/chunk (pack)
#   level 2  r/redline/v0
#   level 3  r/charterdao/v1  r/signgate          (both import redline/v0)
# External dependency, must already be live: gno.land/p/nt/markdown/sanitize/v0.
#
# STEPS (default "submit wait"):
#   plan    read-only: chain, key, external dep, `gno lint`, the status of every
#           package (vm/qpkgmeta_json: live / inert = parked / absent; gpas),
#           sizes, max-deposits, the GNOT estimate and the balance. Sends
#           nothing and needs neither CONFIRM nor a password. Always runs first.
#   submit  for each package in order: live -> skip; parked (inert) -> skip,
#           never resubmitted (only the creator may overwrite a parked path,
#           and an overwrite would restart the review); absent -> simulate,
#           then broadcast ONE addpkg (gas = simulated x 1.3 + 100k, fee at
#           GAS_PRICE, -max-deposit = file bytes x 100 x 3). The account
#           sequence is read before and after; it must move by exactly one.
#           Any failure stops the script after reading the chain state
#           (sequence, status, gpas). Nothing is ever retried automatically.
#   wait    poll all packages every POLL s (60) until all are live, at most
#           WAIT_TIMEOUT s (21600 = 6 h); resumable (state is read from the
#           chain each time; status table in .tools/mainnet-status*.md).
#
# Why submit everything first: under mainnet's "inert" code submission policy an
# addpkg only parks the bytes (no type check, no init, no deposit). The gpao
# oracle type-checks each package, and one that imports a still-parked package
# stays pending and is re-checked every ~10 min once the import is live. So the
# four levels pipeline on their own (about 1-1.3 h each, ~4-5 h in total) with
# nobody at the keyboard, instead of a person or a script having to submit each
# level after the previous one is enabled. The storage deposit is charged from
# the deployer when each package is enabled, so the balance must cover all the
# deposits until everything is live (demo.sh refuses to start before that).
#
# On gnoland-1 nothing is sent without CONFIRM=gnoland-1 (also enforced inside
# every gnokey maketx call). The deployer key must be the namespace address.
#   KEY=redline PWFILE=/path/to/redline-key-password.txt bash scripts/mainnet/deploy.sh   # plan only, read-only
#   STEPS="submit wait" KEY=redline PWFILE=... CONFIRM=gnoland-1 bash scripts/mainnet/deploy.sh
# Local rehearsal: CHAINID=dev REMOTE=127.0.0.1:26657 (log docs/mainnet-log-gnodev.md).
# Options: GNOHOME (keybase of KEY, default gnokey's), GNO (lint binary),
# DEPLOY_MARGIN (ugnot above the estimate, default 2000000), POLL,
# WAIT_TIMEOUT, LOG, SIM_GAS (simulation gas wanted, default 1000M = 1 GNOT
# held during the simulation).
set -u -o pipefail
cd "$(dirname "$0")/../.."
CHAINID=${CHAINID:-gnoland-1}
MAINNET_SCRIPT=1   # lets scripts/onyx/lib.sh accept gnoland-1
SIM_GAS=${SIM_GAS:-1000000000}
. scripts/onyx/lib.sh
. scripts/mainnet/common.sh
case "$CHAINID" in gnoland-1) LOGSUFFIX="" ;; esac
. scripts/mainnet/waitlib.sh

STEPS=" ${STEPS:-submit wait} "
has() { [[ "$STEPS" == *" $1 "* ]]; }
LOG=${LOG:-docs/mainnet-log$LOGSUFFIX.md}
DEPLOY_MARGIN=${DEPLOY_MARGIN:-2000000}
STAGE=.tools/mainnet-stage
if [ -z "${GNO:-}" ]; then if [ -x .tools/gno.exe ]; then GNO=$PWD/.tools/gno.exe; else GNO=gno; fi; fi
epoch() { date +%s; }
poll_sleep() { sleep "$POLL"; }
submit_epoch() { local t; t=$($RPC blocktime "$REMOTE" "$1" 2>/dev/null) && date -u -d "$t UTC" +%s 2>/dev/null; }

# Measured on a fresh gnodev v1.8.1 with this script (docs/mainnet-rehearsal.md),
# package order as MN_PKGS. gnodev runs the package at addpkg (gas includes
# init); mainnet's inert addpkg uses less gas, so the fee estimate is high.
EST_STORAGE_pack=3310 EST_STORAGE_diff=12951 EST_STORAGE_policy=15262 EST_STORAGE_merge3=6459 EST_STORAGE_chunk=20817
EST_STORAGE_v0=100548 EST_STORAGE_v1=60165 EST_STORAGE_signgate=4075
EST_GAS_pack=6596063 EST_GAS_diff=15258421 EST_GAS_policy=20301577 EST_GAS_merge3=8672969 EST_GAS_chunk=17841238
EST_GAS_v0=157856011 EST_GAS_v1=76965223 EST_GAS_signgate=14438207
est_storage() { local v="EST_STORAGE_${1##*/}"; echo "${!v}"; }
est_gas() { local v="EST_GAS_${1##*/}"; echo "${!v}"; }

if has submit; then require_confirm; check_pwfile; fi
need_tools; check_chain
ADDR=$(key_addr "$GNOHOME_W" "$KEY"); [ -n "$ADDR" ] || die "no key '$KEY' in keybase $GNOHOME"
[ "$ADDR" = "$NS" ] || die "$KEY is $ADDR, not the namespace owner $NS: the packages' paths and gnomod.toml use $NS"
for p in $EXTERNAL_DEPS; do live "$p" || die "external dependency $p is not live on $CHAINID"; done
H0=$(height); BAL0=$(balance "$ADDR"); SEQ0=$(seq_of "$ADDR")
say "chain $CHAINID at $REMOTE, height $H0; deployer $KEY = $ADDR, balance $(gnot "$BAL0") GNOT, sequence $SEQ0"
say "external deps live: $EXTERNAL_DEPS"

# ---- stage and lint (local) ----
declare -A NF BYTES MAXDEP ST
for d in $MN_PKGS; do
  P=$(pkgpath "$d")
  mod=$(sed -n 's/^module *= *"\(.*\)"/\1/p' "$d/gnomod.toml" | tr -d '\r')
  [ "$mod" = "$P" ] || die "$d/gnomod.toml says module $mod, expected $P"
  out=$(cd "$d" && "$GNO" lint . 2>&1) || die "gno lint $d failed: $(echo "$out" | head -5 | tr '\n' ' ')"
  S=$STAGE/${d//\//_}; rm -rf "$S"; mkdir -p "$S"
  for f in "$d"/gnomod.toml "$d"/*.gno; do case "$f" in *_test.gno|*_filetest.gno) ;; *) cp "$f" "$S/" ;; esac; done
  NF[$d]=$(ls "$S" | wc -l); BYTES[$d]=$(cat "$S"/* | wc -c)
  MAXDEP[$d]=$(( ${BYTES[$d]} * STORAGE_PRICE * 3 ))
  [ "${MAXDEP[$d]}" -ge $(( $(est_storage "$d") * STORAGE_PRICE * 12 / 10 )) ] || die "$d: max-deposit ${MAXDEP[$d]} is below 1.2 x the measured deposit"
done
say "gno lint ok ($GNO); staged production files in $STAGE"

# ---- status and plan ----
EST_FEE=0 EST_DEP=0 N_ABSENT=0
printf '\n%-18s %5s %5s %7s %12s %12s  %-8s %s\n' package level files bytes "max-deposit" "est.deposit" status "gpas / note"
for d in $MN_PKGS; do
  P=$(pkgpath "$d"); m=$(pkg_state "$P"); ST[$d]=${m%%$'\t'*}
  dep=$(( $(est_storage "$d") * STORAGE_PRICE )); note=$(gpas_line "$P")
  case "${ST[$d]}" in
    live) ;;
    inert) EST_DEP=$((EST_DEP + dep))
      creator=$(cut -f2 <<< "$m"); md=$(cut -f4 <<< "$m" | tr -dc '0-9'); note="parked at block $(cut -f3 <<< "$m") by $creator, max-deposit ${md:-?}; ${note}"
      [ -z "$creator" ] || [ "$creator" = "$ADDR" ] || die "$P is parked by $creator, not by $ADDR"
      [ -z "$md" ] || [ "$md" -ge "$dep" ] || say "WARNING: $P was parked with max-deposit $md < estimated deposit $dep: its enable may fail" ;;
    absent) EST_DEP=$((EST_DEP + dep)); N_ABSENT=$((N_ABSENT + 1))
      EST_FEE=$((EST_FEE + $(fee_for $(( $(est_gas "$d") * GAS_MARGIN / 100 + 100000 ))) )) ;;
    *) die "unexpected status of $P: $m" ;;
  esac
  printf '%-18s %5s %5s %7s %12s %12s  %-8s %s\n' "${d#*/}" "$(level_of "$d")" "${NF[$d]}" "${BYTES[$d]}" "${MAXDEP[$d]}" "$dep" "${ST[$d]}" "${note:0:110}"
done
EST=$((EST_FEE + EST_DEP)); NEED=$((EST + DEPLOY_MARGIN))
echo
say "estimate for what is not live yet: fees $(gnot "$EST_FEE") (${N_ABSENT} addpkg) + deposits $(gnot "$EST_DEP") (charged at enable) = $(gnot "$EST") GNOT"
say "needs balance >= estimate + margin $(gnot "$DEPLOY_MARGIN") = $(gnot "$NEED") GNOT; balance $(gnot "$BAL0") GNOT"
BAL_OK=1; [ "$BAL0" -ge "$NEED" ] || BAL_OK=0
[ $BAL_OK = 1 ] || say "balance too low: submit would refuse"
if ! has submit && ! has wait; then say "plan only (read-only): nothing sent, nothing logged"; exit 0; fi
if has submit && [ $BAL_OK = 0 ]; then die "balance $(gnot "$BAL0") < $(gnot "$NEED") GNOT needed (estimate + margin): refusing to submit"; fi

# ---- log header ----
{
  [ -s "$LOG" ] || printf '# Redline mainnet log\n\nWritten by `scripts/mainnet/deploy.sh` and `scripts/mainnet/demo.sh`. Times are 北京时间 (UTC+8).\n'
  printf '\n## deploy.sh run %s (北京时间) on %s, steps:%s\n\n' "$(now)" "$CHAINID" "${STEPS% }"
  printf -- '- remote `%s`, deployer `%s` = `%s`, height %s, balance %s GNOT, sequence %s\n' "$REMOTE" "$KEY" "$ADDR" "$H0" "$(gnot "$BAL0")" "$SEQ0"
  printf -- '- gas price %s ugnot / 1000 gas, storage %s ugnot / byte, gas wanted = simulated x %s%% + 100000, max-deposit = bytes x %s x 3\n' \
    "$GAS_PRICE" "$STORAGE_PRICE" "$GAS_MARGIN" "$STORAGE_PRICE"
  printf -- '- plan: '; for d in $MN_PKGS; do printf '`%s` (L%s, %s B, %s) ' "${d#*/}" "$(level_of "$d")" "${BYTES[$d]}" "${ST[$d]}"; done; printf '\n'
  printf -- '- estimate for what is not live: fees %s + deposits %s = %s GNOT; margin %s GNOT\n\n' "$(gnot "$EST_FEE")" "$(gnot "$EST_DEP")" "$(gnot "$EST")" "$(gnot "$DEPLOY_MARGIN")"
  printf '| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |\n'
  printf '|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|\n'
} >> "$LOG"
lrow() { # lrow <d> <result> [hash height gas wanted fee maxdep deposit liveafter]
  local d=$1; printf '| %s | `%s` | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n' "$(now)" "$(pkgpath "$d")" "$(level_of "$d")" \
    "${NF[$d]}" "${BYTES[$d]}" "$2" "${3:+\`$3\`}" "${4:-}" "${5:-}" "${6:-}" "${7:-}" "${8:-}" "${9:-}" "${10:-}" >> "$LOG"; }

# ---- submit ----
N_TX=0 TOT_FEE=0 TOT_GAS=0
LIVE_DONE=""
for d in $MN_PKGS; do [ "${ST[$d]}" = live ] && LIVE_DONE+=" $d"; done
if has submit; then
  for d in $MN_PKGS; do
    P=$(pkgpath "$d"); m=$(pkg_state "$P"); st=${m%%$'\t'*}
    case "$st" in
      live) say "skip $P: live"; lrow "$d" "already live, skipped"; continue ;;
      inert) say "skip $P: parked since block $(cut -f3 <<< "$m") (gpas: $(gpas_line "$P")), not resubmitted"
        lrow "$d" "already parked (block $(cut -f3 <<< "$m")), not resubmitted; gpas: $(gpas_line "$P")"; continue ;;
      absent) ;;
      *) die "unexpected status of $P: $m" ;;
    esac
    s0=$(seq_of "$ADDR"); [[ "$s0" =~ ^[0-9]+$ ]] || die "cannot read the sequence of $ADDR"
    say "addpkg $P (${NF[$d]} files, ${BYTES[$d]} B, max-deposit ${MAXDEP[$d]} ugnot): simulating, then one broadcast"
    tx "$KEY" addpkg "${MAXDEP[$d]}" -pkgpath "$P" -pkgdir "$(winpath "$PWD/$STAGE/${d//\//_}")"
    if [ "$TX_OK" != 1 ]; then
      if [ "$TX_SENT" = 0 ]; then
        lrow "$d" "**FAILED in simulation** (nothing broadcast): ${TX_ERR//|//}"
        die "addpkg $P failed in simulation (nothing was broadcast): $TX_ERR"
      fi
      lrow "$d" "**BROADCAST FAILED/TIMED OUT**: ${TX_ERR//|//}" "$TX_HASH" "$TX_HEIGHT" "" "$TX_WANTED" "$TX_FEE" "${MAXDEP[$d]}"
      after_failure "addpkg $P" "$ADDR" "$s0" "$P"
    fi
    s1=$(seq_of "$ADDR"); m=$(pkg_state "$P"); st=${m%%$'\t'*}
    N_TX=$((N_TX + 1)); TOT_FEE=$((TOT_FEE + TX_FEE)); TOT_GAS=$((TOT_GAS + TX_GAS))
    case "$st" in
      live) dep=$TX_DEPOSIT; res="OK, live at once"; LIVE_DONE+=" $d"; after="0 (same tx)" ;;
      inert) dep="at enable"; res="OK, parked (inert)${GPAS:+; gpas: $(gpas_line "$P")}"; after="" ;;
      *) dep=""; res="OK but status is $st" ;;
    esac
    lrow "$d" "$res" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "${MAXDEP[$d]}" "$dep" "$after"
    say "  tx $TX_HASH height $TX_HEIGHT gas $TX_GAS/$TX_WANTED fee ${TX_FEE}ugnot deposit $dep; status $st; sequence $s0 -> $s1"
    [ "$s1" = $((s0 + 1)) ] || die "sequence of $ADDR moved $s0 -> $s1 for one tx: is another client using this key? stopping"
    [ "$st" = live ] || [ "$st" = inert ] || die "$P is '$st' after a successful addpkg"
  done
fi

# ---- wait ----
if has wait; then
  say "waiting until all packages are live (poll every ${POLL}s, at most ${WAIT_TIMEOUT}s); Ctrl-C is safe, re-run STEPS=wait"
  WAIT_LIVE_BEFORE=$LIVE_DONE wait_all
  say "all ${#ST[@]} packages are live"
fi

BAL1=$(balance "$ADDR"); TOT_DEP=0
for d in $MN_PKGS; do s=$(storage_of "$(pkgpath "$d")" | cut -f2); [[ "$s" =~ ^[0-9]+$ ]] && TOT_DEP=$((TOT_DEP + s)); done
{
  printf '\nThis run: %s addpkg txs, %s gas, fees %s ugnot. Deposits now held by the %s packages (vm/qstorage): %s ugnot. ' \
    "$N_TX" "$TOT_GAS" "$TOT_FEE" "$(echo $MN_PKGS | wc -w)" "$TOT_DEP"
  printf 'Balance of %s: %s -> %s GNOT (change %s GNOT), sequence %s -> %s. Finished %s (北京时间), height %s.\n' \
    "$KEY" "$(gnot "$BAL0")" "$(gnot "$BAL1")" "$(gnot $((BAL0 - BAL1)))" "$SEQ0" "$(seq_of "$ADDR")" "$(now)" "$(height)"
} >> "$LOG"
say "done: $N_TX addpkg txs this run, fees $(gnot "$TOT_FEE"), deposits held $(gnot "$TOT_DEP"); balance change $(gnot $((BAL0 - BAL1))) GNOT; log $LOG"
