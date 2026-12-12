#!/usr/bin/env bash
# Deploy r/charterdao/v1 and r/signgate, then run one live governance cycle:
#   a. addpkg charterdao/v1 (init creates <pkgpath>/charter, owner = the realm,
#      and commits charter v1) and signgate, from KEY; check both Renders
#   b. alice, bob, carol Sign v1 on redline/v0
#   c. bob branches from main, Patches it (AMEND_* below), ProposeAmend
#   d. alice, bob, carol vote yes; Execute before the period ends is refused;
#      wait for the 40-block period; dave (not a member) Executes -> v2
#   f. signgate: alice (signed v1 only) is refused, re-signs v2, posts;
#      dave (never signed) is refused
#   e. backdoor: KEY tries to Patch main of the DAO-owned repo -> refused
# Expected refusals are simulated only (-simulate only): nothing is broadcast
# or paid. Every broadcast tx is simulated first and sized like lib.sh.
#
# Needs the redline/v0 and p/redline/* packages live (they are on onyx-1).
# Signers: KEY (deployer, GNOHOME + PWFILE) and alice, bob, carol, dave in
# DEMOHOME (password file DEMOPWFILE). Passwords are read only through `<`.
#
#   KEY=redline PWFILE=/path/to/redline-key-password.txt \
#   DEMOHOME=/path/to/demo-keys DEMOPWFILE=/path/to/demo-keys-password.txt \
#   CONFIRM=onyx-1 bash scripts/onyx/charterdao-v1.sh
#
# STEPS (default "fund deploy cycle"; "cycle" = "sign amend vote execute gate
# backdoor") can be run one at a time. Each step reads its state from the chain
# and skips txs whose effect is already there (a member who signed the head, an
# existing branch, a patched branch, an existing proposal, an executed one),
# except votes: on a rerun of "vote", list only the missing voters in VOTERS.
# A failed tx is never retried: the script stops (raw gnokey output, which
# holds no password, goes to .tools/cdv1-fail/), so check the chain first.
# Options: DEPLOY_PKGS (default "r/charterdao/v1 r/signgate"), VOTERS,
# TOPUP_alice/bob/carol/dave (ugnot: KEY sends whatever is missing to reach
# this balance before the cycle), AMEND_FROM/AMEND_TO/AMEND_TEXT/AMEND_TITLE/
# AMEND_BRANCH, GATE_MSG, LOG, LIVE_TIMEOUT, WAIT_TIMEOUT. Times are UTC.
# On onyx-1 the script refuses to run unless CONFIRM=onyx-1.
# CHAINID=dev REMOTE=127.0.0.1:26657 targets a local gnodev.
set -u -o pipefail
cd "$(dirname "$0")/../.."
. scripts/onyx/lib.sh
# A simulation is sent with SIM_GAS gas wanted, and its fee is held against the
# signer's balance before the storage deposit is: lib.sh's 3,000M gas = 3 GNOT
# is more than a member holds, and 0.3 GNOT already left bob too little for a
# vote's deposit on gnodev. So the deployer simulates with 1,000M (its addpkg
# of charterdao/v1 uses about 77M) and members with 80M (0.08 GNOT; their
# largest call uses about 25M).
# Times in the log and on screen are UTC (lib.sh uses 北京时间).
now() { date -u '+%Y-%m-%d %H:%M:%S'; }
say() { printf '%s %s\n' "$(date -u '+%H:%M:%S')" "$*"; }
die() { say "FATAL: $*" >&2; [ -n "${LOG:-}" ] && printf '\n**Stopped at %s UTC: %s**\n' "$(now)" "$*" >> "$LOG"; exit 1; }
# No automatic retry (lib.sh retries once on non-realm failures): a broadcast
# that timed out on a slow RPC may still be committed, and a blind resend
# could double-spend. Any failure stops the script; the raw gnokey output
# (which never contains a password) goes to $TX_FAILDIR for inspection.
tx() {
  tx_once "$@"
  if [ "$TX_OK" != 1 ]; then
    TX_FAILS=$((TX_FAILS + 1)); mkdir -p "$TX_FAILDIR"
    { echo "$TX_ERR"; echo "--- simulation ---"; echo "$TX_SIM"; echo "--- broadcast ---"; echo "$TX_OUT"; } > "$TX_FAILDIR/fail-$(date -u +%H%M%S)-$TX_FAILS.txt"
  fi
}
SIM_GAS_KEY=${SIM_GAS_KEY:-1000000000}
SIM_GAS_MEMBER=${SIM_GAS_MEMBER:-80000000}
sim_gas_for() { if [ "$1" = "$KEY" ]; then SIM_GAS=$SIM_GAS_KEY; else SIM_GAS=$SIM_GAS_MEMBER; fi; }

DAO1=gno.land/r/$NS/charterdao/v1
GATE=gno.land/r/$NS/signgate
REPO=$DAO1/charter
STEPS=${STEPS:-fund deploy cycle}
STEPS=${STEPS//cycle/sign amend vote execute gate backdoor}
DEPLOY_PKGS=${DEPLOY_PKGS:-r/charterdao/v1 r/signgate}
VOTERS=${VOTERS:-alice bob carol}
LOG=${LOG:-docs/onyx-charterdao-v1-log$LOGSUFFIX.md}
LIVE_TIMEOUT=${LIVE_TIMEOUT:-600}
WAIT_TIMEOUT=${WAIT_TIMEOUT:-900}
VOTING_PERIOD=40
STAGE=.tools/cdv1-stage
TX_FAILDIR=.tools/cdv1-fail
# the amendment bob proposes: line 3 of charter v1 says "Version 1.", which
# stops being true once an amendment is merged
AMEND_BRANCH=${AMEND_BRANCH:-bob/clarify-version}
AMEND_FROM=${AMEND_FROM:-3}
AMEND_TO=${AMEND_TO:-3}
AMEND_TEXT=${AMEND_TEXT:-'Version 1 was adopted at deployment; the version in force is the head of `main`, numbered by redline. This text lives in the redline repository `charter` owned by the DAO realm'}
AMEND_TITLE=${AMEND_TITLE:-Clarify which version is in force}
# Balance each member should hold before the cycle (ugnot). Measured spend on
# gnodev (docs/charterdao-v1-rehearsal.md): alice 0.21, bob 0.89, carol 0.10,
# dave 0.10 GNOT, plus the 0.08 GNOT simulation fee hold; these add margin.
# The fund step sends only what is missing.
TOPUP_alice=${TOPUP_alice:-500000} TOPUP_bob=${TOPUP_bob:-1500000}
TOPUP_carol=${TOPUP_carol:-400000} TOPUP_dave=${TOPUP_dave:-300000}
if [ -z "${GNO:-}" ]; then if [ -x .tools/gno.exe ]; then GNO=$PWD/.tools/gno.exe; else GNO=gno; fi; fi
gpas_status() { [ -n "$GPAS" ] && $RPC gpas "$GPAS" "$1" 2>/dev/null | tr '\t' '|' | cut -c1-300; }

if [ "$CHAINID" = onyx-1 ] && [ "${CONFIRM:-}" != onyx-1 ]; then
  echo "refusing to send transactions to onyx-1 without CONFIRM=onyx-1" >&2; exit 2
fi
[ -n "${DEMOHOME:-}" ] || die "set DEMOHOME to the keybase holding alice, bob, carol, dave"
[ -r "${DEMOPWFILE:-}" ] || die "set DEMOPWFILE to a readable file holding the demo keys' password"
DEMOHOME_W=$(winpath "$DEMOHOME")

# lib.sh feeds demo keys a here-string; these keys have a password file instead.
# gnokey reads one line from stdin and fails with EOF if the file has no final
# newline, so one is appended (an extra empty line is ignored).
signer_gnokey() {
  local who=$1; shift
  if [ "$who" = "$KEY" ]; then
    gnokey "$@" -home "$GNOHOME_W" -insecure-password-stdin "$who" < "$PWFILE"
  else
    gnokey "$@" -home "$DEMOHOME_W" -insecure-password-stdin "$who" < <(cat "$DEMOPWFILE"; echo)
  fi
}

need_tools; check_pwfile; check_chain
ADDR_KEY=$(key_addr "$GNOHOME_W" "$KEY"); [ -n "$ADDR_KEY" ] || die "no key $KEY in $GNOHOME"
declare -A A
for k in alice bob carol dave; do
  A[$k]=$(key_addr "$DEMOHOME_W" "$k"); [ -n "${A[$k]}" ] || die "no key $k in $DEMOHOME"
done
A[$KEY]=$ADDR_KEY
for k in alice bob carol dave; do [ "${A[$k]}" != "$ADDR_KEY" ] || die "$k has the deployer's address"; done

qeval() { $RPC qeval "$REMOTE" "$1" "$2"; }
qevalall() { $RPC qevalall "$REMOTE" "$1" "$2"; }
qrender() { python scripts/qrender.py "$REMOTE" "$1" "${2:-}"; }
btime() { $RPC blocktime "$REMOTE" "$1" 2>/dev/null || now; }
bal_line() { local k s=""; for k in $KEY alice bob carol dave; do s+="$k $(gnot "$(balance "${A[$k]}")"), "; done; echo "${s%, }"; }

N=0 TOT_FEE=0 TOT_DEP=0 TOT_GAS=0 TOT_SENT=0
declare -A SPENT
# check/info row: row <step> <signer> <what> <result>
row() { printf '| %s | %s | %s | %s | %s | | | | | | | |\n' "$(now)" "$1" "$2" "$3" "$4" >> "$LOG"; }
# ok <step> <signer> <what>: log the tx in TX_*; stop if it failed
ok() {
  local step=$1 who=$2 what=$3
  if [ "$TX_OK" != 1 ]; then
    printf '| %s | %s | %s | `%s` | **FAILED**: %s | %s | %s | | | | | |\n' "$(now)" "$step" "$who" "$what" "$TX_ERR" "$TX_HASH" "$TX_HEIGHT" >> "$LOG"
    die "$step $what ($who) failed: $TX_ERR"
  fi
  N=$((N + 1)); TOT_FEE=$((TOT_FEE + TX_FEE)); TOT_DEP=$((TOT_DEP + TX_DEPOSIT)); TOT_GAS=$((TOT_GAS + TX_GAS))
  SPENT[$who]=$(( ${SPENT[$who]:-0} + TX_FEE + TX_DEPOSIT ))
  printf '| %s | %s | %s | `%s` | OK %s | `%s` | %s | %s | %s | %s | %s | %s |\n' "$(btime "$TX_HEIGHT")" "$step" "$who" "$what" \
    "$(echo "$TX_RET" | cut -c1-60 | tr -d '|')" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "$TX_STORAGE" "$TX_DEPOSIT" >> "$LOG"
  say "  $step $what ($who): hash $TX_HASH height $TX_HEIGHT gas $TX_GAS fee ${TX_FEE}ugnot storage ${TX_STORAGE}B deposit ${TX_DEPOSIT}ugnot ${TX_RET:0:60}"
}
# refuse <step> <signer> <expected error substring> <maketx call args...>:
# simulate only; the realm must panic with the expected message
refuse() {
  local step=$1 who=$2 want=$3; shift 3
  sim_gas_for "$who"
  local fn; fn=$(sed -n 's/.*-func \([A-Za-z]*\).*/\1/p' <<< "$*")
  local out; out=$(signer_gnokey "$who" maketx call "$@" -gas-wanted "$SIM_GAS" -gas-fee "$(fee_for "$SIM_GAS")ugnot" \
    -simulate only -broadcast -chainid "$CHAINID" -remote "$REMOTE" 2>&1)
  if grep -q "^OK!" <<< "$out"; then
    row "$step" "$who" "\`$fn\` (simulated only)" "**NOT REFUSED** (simulation succeeded; not broadcast)"
    die "$step $fn ($who) was expected to be refused but the simulation succeeded"
  fi
  local msg; msg=$(grep -oE '(redline|charterdao|signgate|policy): [^"]*' <<< "$out" | head -1 | tr -d '\r' | cut -c1-300)
  if ! grep -qF -- "$want" <<< "$out"; then
    row "$step" "$who" "\`$fn\` (simulated only)" "**WRONG ERROR**: ${msg:-$(reject_reason <<< "$out")}"
    die "$step $fn ($who): expected '$want', got: ${msg:-$(reject_reason <<< "$out")}"
  fi
  row "$step" "$who" "\`$fn\` (simulated only, not broadcast)" "refused as expected: \`${msg//|/\\|}\`"
  say "  $step $fn ($who) refused as expected: $msg"
}
call() { local who=$1 pkg=$2 fn=$3; shift 3; local a=(); for x in "$@"; do a+=(-args "$x"); done
  sim_gas_for "$who"; tx "$who" call auto -pkgpath "$pkg" -func "$fn" "${a[@]}"; }
head_of() { qeval "$RL" "Head(\"$REPO\", \"$1\")" 2>/dev/null; }
version() { qeval "$RL" "Version(\"$REPO\", \"main\", \"main\")"; }
signed() { qeval "$RL" "SignedCommit(\"$REPO\", \"$1\")" 2>/dev/null; }   # commit the address last signed
safe_height() { local h; h=$(height 2>/dev/null); [[ "$h" =~ ^[0-9]+$ ]] && echo "$h" || echo 0; }
wait_height() { # wait_height <h>: until the chain is past block h (polls a query every 15 s, no txs)
  local t0; t0=$(date +%s)
  while [ "$(safe_height)" -le "$1" ]; do
    [ $(( $(date +%s) - t0 )) -lt "$WAIT_TIMEOUT" ] || die "chain did not pass block $1 within ${WAIT_TIMEOUT}s"
    sleep 15
  done
}
has() { [[ " $STEPS " == *" $1 "* ]]; }

say "chain $CHAINID at $REMOTE, height $(height); balances: $(bal_line)"
{
  [ -s "$LOG" ] || printf '# charterdao/v1 deploy and governance cycle\n\nWritten by `scripts/onyx/charterdao-v1.sh`. Times are UTC (block time for txs).\n'
  printf '\n## Run %s UTC on %s, steps: %s\n\n' "$(now)" "$CHAINID" "$STEPS"
  printf -- '- remote `%s`, start height %s; deployer `%s` = `%s`\n' "$REMOTE" "$(height)" "$KEY" "$ADDR_KEY"
  printf -- '- members alice `%s`, bob `%s`, carol `%s`; non-member dave `%s`\n' "${A[alice]}" "${A[bob]}" "${A[carol]}" "${A[dave]}"
  printf -- '- balances before (GNOT): %s\n\n' "$(bal_line)"
  printf '| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |\n'
  printf '|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|\n'
} >> "$LOG"

# ---- fund: top members up to TOPUP_<name> ---------------------------------
if has fund; then
  for k in alice bob carol dave; do
    v="TOPUP_$k"; want=${!v}; [ "$want" -gt 0 ] || continue
    have=$(balance "${A[$k]}"); [ "$have" -lt "$want" ] || continue
    sim_gas_for "$KEY"; tx "$KEY" send auto -send "$((want - have))ugnot" -to "${A[$k]}"
    ok fund "$KEY" "send $(gnot $((want - have))) GNOT to $k"
    TOT_SENT=$((TOT_SENT + want - have))
  done
fi

# ---- a. deploy ---------------------------------------------------------------
if has deploy; then
  for p in "$RL" "gno.land/p/nt/markdown/sanitize/v0"; do live "$p" || die "dependency $p is not live"; done
  for d in $DEPLOY_PKGS; do
    out=$(cd "$d" && "$GNO" lint . 2>&1) || die "gno lint $d failed: $(echo "$out" | head -5 | tr '\n' ' ')"
  done
  say "gno lint ok: $DEPLOY_PKGS"
  for d in $DEPLOY_PKGS; do
    P=gno.land/r/$NS/${d#r/}
    if live "$P"; then say "skip $P: already live"; row "a. deploy" "$KEY" "addpkg $P" "already live, skipped"; continue; fi
    S=$STAGE/${d//\//_}; rm -rf "$S"; mkdir -p "$S"
    for f in "$d"/gnomod.toml "$d"/*.gno; do case "$f" in *_test.gno) ;; *) cp "$f" "$S/" ;; esac; done
    BYTES=$(cat "$S"/* | wc -c)
    say "addpkg $P ($(ls "$S" | wc -l) files, $BYTES bytes)"
    sim_gas_for "$KEY"; tx "$KEY" addpkg $(( BYTES * STORAGE_PRICE * 3 )) -pkgpath "$P" -pkgdir "$(winpath "$PWD/$S")"
    ok "a. deploy" "$KEY" "addpkg ${P#gno.land/r/$NS/} ($BYTES B of source)"
    t0=$(date +%s)
    until live "$P"; do   # onyx reviews packages before they go live
      [ $(( $(date +%s) - t0 )) -lt "$LIVE_TIMEOUT" ] || die "$P not live after ${LIVE_TIMEOUT}s (gpas: $(gpas_status "$P"))"
      st=$(gpas_status "$P")
      case "${st%%|*}" in *compile*|*fail*|*reject*|*error*) die "$P failed review: $st" ;; esac
      sleep 10
    done
    say "  $P is live after $(( $(date +%s) - t0 ))s"
  done
  if [[ " $DEPLOY_PKGS " == *" r/charterdao/v1 "* ]]; then
    [ "$(qeval "$DAO1" 'CharterRepo()')" = "$REPO" ] || die "CharterRepo() is not $REPO"
    VER=$(version); [ "$VER" -ge 1 ] || die "charter has no version"
    qrender "$DAO1" "" > "$STAGE/render-dao-v1.md"; qrender "$RL" "$REPO" > "$STAGE/render-repo-v1.md"
    OWNER=$(grep -oE 'owner `g1[0-9a-z]+`' "$STAGE/render-repo-v1.md" | head -1 | tr -d '`' | sed 's/owner //')
    [ -n "$OWNER" ] && [ "$OWNER" != "$ADDR_KEY" ] || die "charter repo owner is '$OWNER', expected the realm's address"
    say "  CharterRepo() = $REPO, version $VER, owner $OWNER (the realm); Renders saved in $STAGE"
    row "a. check" "-" "query" "CharterRepo() = \`$REPO\`, Version = $VER, repo owner \`$OWNER\` (realm address, not $KEY)"
  fi
fi

# ---- b. founding members sign v1 (skips a member who already signed the head) ----
V1=""
if has sign; then
  [ "$(version)" = 1 ] || die "sign: charter main is not at version 1"
  V1=$(head_of main)
  for k in alice bob carol; do
    if [ "$(signed "${A[$k]}")" = "$V1" ]; then say "  $k already signed v1, skipped"; continue; fi
    call "$k" "$RL" Sign "$REPO" main; ok "b. sign v1" "$k" "redline Sign main"
  done
fi

# ---- c. bob's amendment (each tx skipped if its effect is already on-chain) ----
if has amend; then
  [ "$(version)" = 1 ] || die "amend: charter main is not at version 1"
  V1=$(head_of main)
  if [ -n "$(head_of "$AMEND_BRANCH")" ]; then say "  branch $AMEND_BRANCH exists, skipped"
  else call bob "$RL" Branch "$REPO" main "$AMEND_BRANCH"; ok "c. amend" bob "redline Branch $AMEND_BRANCH"; fi
  if [ "$(head_of "$AMEND_BRANCH")" != "$V1" ]; then say "  $AMEND_BRANCH already patched, skipped"
  else
    call bob "$RL" Patch "$REPO" "$AMEND_BRANCH" CHARTER.md "$AMEND_FROM" "$AMEND_TO" "$AMEND_TEXT" "$V1" "$AMEND_TITLE"
    ok "c. amend" bob "redline Patch $AMEND_BRANCH lines $AMEND_FROM..$AMEND_TO"
  fi
  if [ "$(qeval "$DAO1" 'NumProposals()')" -gt 0 ]; then say "  a proposal exists, ProposeAmend skipped"
  else call bob "$DAO1" ProposeAmend "$AMEND_BRANCH" "$AMEND_TITLE"; ok "c. amend" bob "ProposeAmend"; fi
fi

ID=$(qeval "$DAO1" 'NumProposals()' 2>/dev/null || echo 0)
prop_field() { qevalall "$DAO1" "ProposalInfo($ID)" | cut -f"$1"; }   # kind status reason mr created end

# ---- d. votes, early Execute refused, wait, Execute by a non-member ----
if has vote; then
  [ "$ID" -gt 0 ] || die "vote: no proposal"
  say "  proposal #$ID: $(qevalall "$DAO1" "ProposalInfo($ID)" | tr '\t' ' ')"
  for k in $VOTERS; do call "$k" "$DAO1" Vote "$ID" true; ok "d. vote" "$k" "Vote $ID yes"; done
fi
if has execute; then
  [ "$ID" -gt 0 ] || die "execute: no proposal"
  END=$(prop_field 6); STATUS=$(prop_field 2)
  if [ "$STATUS" = executed ]; then say "  proposal #$ID already executed, skipped"
  else
    V1=$(head_of main)
    if [ "$(safe_height)" -le "$END" ]; then
      refuse "d. early execute" dave "voting on proposal #$ID ends at block $END" -pkgpath "$DAO1" -func Execute -args "$ID"
    fi
    say "  waiting for block $((END + 1)) (now $(height)); polling height every 15 s"
    wait_height "$END"
    call dave "$DAO1" Execute "$ID"; ok "d. execute" dave "Execute $ID"
    grep -q executed <<< "$TX_RET" || die "Execute returned '$TX_RET', not executed"
    V2=$(head_of main); VER=$(version)
    [ "$VER" = 2 ] && [ "$V2" != "$V1" ] || die "main is at version $VER ($V2), expected 2"
    say "  main: v1 ${V1:0:8} -> v2 ${V2:0:8} (version $VER)"
    row "d. check" "-" "query" "main ${V1:0:8} -> ${V2:0:8}, Version = $VER"
  fi
fi

# ---- f. signgate follows the head of the DAO's charter ----
if has gate; then
  V2=$(head_of main); [ "$(version)" = 2 ] || die "gate: charter main is not at version 2"
  if [ "$(signed "${A[alice]}")" != "$V2" ]; then
    refuse "f. signgate" alice "${A[alice]} has not signed the current head" -pkgpath "$GATE" -func Post -args "alice signed v1 only"
    call alice "$RL" Sign "$REPO" main; ok "f. signgate" alice "redline Sign main (v2)"
  fi
  call alice "$GATE" Post "${GATE_MSG:-alice read the redline and signed charter v2}"; ok "f. signgate" alice "signgate Post"
  refuse "f. signgate" dave "${A[dave]} has not signed the current head" -pkgpath "$GATE" -func Post -args "dave never signed"
fi

# ---- e. no backdoor: the deployer cannot write main of the DAO-owned repo ----
if has backdoor; then
  H=$(head_of main)
  refuse "e. backdoor" "$KEY" "may not commit to $REPO branch main" -pkgpath "$RL" -func Patch \
    -args "$REPO" -args main -args CHARTER.md -args 1 -args 1 -args "# Hijacked" -args "$H" -args hijack
fi

if has gate || has execute; then
  qrender "$DAO1" "" > "$STAGE/render-dao-end.md"; qrender "$DAO1" "p/1" > "$STAGE/render-dao-p1.md"
  qrender "$RL" "$REPO" > "$STAGE/render-repo-end.md"; qrender "$GATE" "" > "$STAGE/render-signgate-end.md"
fi

{
  printf '\nTotals for this run: %s txs broadcast, %s gas used, fees %s ugnot, storage deposits %s ugnot: **%s GNOT**' \
    "$N" "$TOT_GAS" "$TOT_FEE" "$TOT_DEP" "$(gnot $((TOT_FEE + TOT_DEP)))"
  printf '; sent from %s to members: %s GNOT.\n' "$KEY" "$(gnot "$TOT_SENT")"
  printf 'Spent per signer (fees + deposits, GNOT):'
  for k in "$KEY" alice bob carol dave; do printf ' %s %s;' "$k" "$(gnot "${SPENT[$k]:-0}")"; done
  printf '\n\nBalances after (GNOT): %s. Finished %s UTC, height %s.\n' "$(bal_line)" "$(now)" "$(height)"
} >> "$LOG"
say "done: $N txs, $(gnot $((TOT_FEE + TOT_DEP))) GNOT, sent $(gnot "$TOT_SENT"); balances $(bal_line); log $LOG"
