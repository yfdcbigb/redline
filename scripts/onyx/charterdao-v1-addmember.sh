#!/usr/bin/env bash
# Add one member to the live charterdao/v1 DAO through its own governance:
#   fund:    KEY sends NEWM up to NEWM_TOPUP ugnot (default 3 GNOT) and tops bob
#            up to TOPUP_bob (default 2 GNOT); only what is missing is sent
#   propose: alice ProposeAddMember(NEWM) (skipped if NEWM is already a member
#            or an open add-member proposal is the newest one)
#   vote:    VOTERS (default alice bob carol) vote yes
#   execute: after the 40-block voting period, dave (not a member) executes;
#            then IsMember(NEWM) must be true
# NEWM's own key is never used. Same safety rules as charterdao-v1.sh: every
# tx is simulated first, a failed tx is never retried (check the chain first),
# passwords are read only through `<`, times are UTC.
#
#   NEWM=g1... KEY=redline PWFILE=... DEMOHOME=... DEMOPWFILE=... \
#   CONFIRM=onyx-1 bash scripts/onyx/charterdao-v1-addmember.sh
set -u -o pipefail
cd "$(dirname "$0")/../.."
. scripts/onyx/lib.sh
[[ "${NEWM:-}" =~ ^g1[0-9a-z]{38}$ ]] || { echo "set NEWM to the address to add" >&2; exit 2; }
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
STEPS=${STEPS:-fund propose vote execute}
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
TOPUP_alice=${TOPUP_alice:-500000} TOPUP_bob=${TOPUP_bob:-2000000}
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
bal_line() { local k s=""; for k in $KEY alice bob carol dave; do s+="$k $(gnot "$(balance "${A[$k]}")"), "; done; s+="new member ${NEWM:0:10}… $(gnot "$(balance "$NEWM")")"; echo "$s"; }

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
  printf -- '- new member proposed: `%s` (Jun'"'"'s own Adena account; never signed by this script)\n' "$NEWM"
  printf -- '- balances before (GNOT): %s\n\n' "$(bal_line)"
  printf '| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |\n'
  printf '|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|\n'
} >> "$LOG"

NEWM_TOPUP=${NEWM_TOPUP:-3000000}
TOPUP_bob=${TOPUP_bob:-2000000}
ADD_TITLE=${ADD_TITLE:-Add Jun Yin (Adena account) as a member}
# strict reads: retry a failing query up to 8 times (flaky RPC), then stop;
# a missing answer must never be read as "not a member" or "no proposal"
strict() { local out i; for i in 1 2 3 4 5 6 7 8; do out=$("$@" 2>/dev/null) && [ -n "$out" ] && { echo "$out"; return 0; }; sleep 10; done; die "query failed 8 times: $*"; }
# qeval renders bools as 1/0 (rpc.py's plain()); map them, anything else is fatal
ismember() { local v; v=$(strict qeval "$DAO1" "IsMember(\"$NEWM\")") || return 1
  case "$v" in 1|true) echo true ;; 0|false) echo false ;; *) die "IsMember gave '$v'" ;; esac; }
sbalance() { strict balance "$1"; }
ID=$(strict qeval "$DAO1" 'NumProposals()') || exit 1
prop_field() { strict qevalall "$DAO1" "ProposalInfo($ID)" | cut -f"$1"; }   # kind status reason mr created end

# ---- fund ----
if has fund; then
  have=$(sbalance "$NEWM") || exit 1
  if [ "$have" -lt "$NEWM_TOPUP" ]; then
    sim_gas_for "$KEY"; tx "$KEY" send auto -send "$((NEWM_TOPUP - have))ugnot" -to "$NEWM"
    ok fund "$KEY" "send $(gnot $((NEWM_TOPUP - have))) GNOT to new member"
    TOT_SENT=$((TOT_SENT + NEWM_TOPUP - have))
  else say "  new member already holds $(gnot "$have") GNOT, skipped"; fi
  have=$(sbalance "${A[bob]}") || exit 1
  if [ "$have" -lt "$TOPUP_bob" ]; then
    sim_gas_for "$KEY"; tx "$KEY" send auto -send "$((TOPUP_bob - have))ugnot" -to "${A[bob]}"
    ok fund "$KEY" "send $(gnot $((TOPUP_bob - have))) GNOT to bob"
    TOT_SENT=$((TOT_SENT + TOPUP_bob - have))
  else say "  bob already holds $(gnot "$have") GNOT, skipped"; fi
fi

# ---- propose ----
if has propose; then
  M=$(ismember) || exit 1
  K=none S=none
  if [ "$ID" -gt 0 ]; then K=$(prop_field 1) || exit 1; S=$(prop_field 2) || exit 1; fi
  if [ "$M" = true ]; then say "  $NEWM is already a member, skipped"
  elif [ "$K" = add-member ] && [[ "$S" != executed && "$S" != rejected && "$S" != failed ]]; then
    say "  newest proposal #$ID is an open add-member proposal, reused"
  else
    call alice "$DAO1" ProposeAddMember "$NEWM" "$ADD_TITLE"; ok "propose" alice "ProposeAddMember new member"
    ID=$(strict qeval "$DAO1" 'NumProposals()') || exit 1
  fi
  say "  proposal #$ID: $(qevalall "$DAO1" "ProposalInfo($ID)" | tr '\t' ' ')"
fi

# ---- vote ----
M=$(ismember) || exit 1
if has vote && [ "$M" != true ]; then
  for k in $VOTERS; do call "$k" "$DAO1" Vote "$ID" true; ok "vote" "$k" "Vote $ID yes"; done
  say "  tally: $(qevalall "$DAO1" "Tally($ID)" | tr '\t' ' ')"
fi

# ---- execute ----
M=$(ismember) || exit 1
if has execute && [ "$M" != true ]; then
  END=$(prop_field 6) || exit 1
  say "  waiting for block $((END + 1)) (now $(height)); polling height every 15 s"
  wait_height "$END"
  call dave "$DAO1" Execute "$ID"; ok "execute" dave "Execute $ID"
  grep -q executed <<< "$TX_RET" || die "Execute returned '$TX_RET', not executed"
fi
if has execute; then
  M=$(ismember) || exit 1; [ "$M" = true ] || die "IsMember(new member) is not true"
  MC=$(strict qeval "$DAO1" 'MemberCount()') || exit 1
  say "  IsMember(new member) = true, MemberCount = $MC"
  row "check" "-" "query" "IsMember(\`$NEWM\`) = true, MemberCount = $MC"
fi

{
  printf '\nTotals for this run: %s txs broadcast, %s gas used, fees %s ugnot, storage deposits %s ugnot: **%s GNOT**' \
    "$N" "$TOT_GAS" "$TOT_FEE" "$TOT_DEP" "$(gnot $((TOT_FEE + TOT_DEP)))"
  printf '; sent from %s: %s GNOT.\n' "$KEY" "$(gnot "$TOT_SENT")"
  printf 'Spent per signer (fees + deposits, GNOT):'
  for k in "$KEY" alice bob carol dave; do printf ' %s %s;' "$k" "$(gnot "${SPENT[$k]:-0}")"; done
  printf '\n\nBalances after (GNOT): %s. Finished %s UTC, height %s.\n' "$(bal_line)" "$(now)" "$(height)"
} >> "$LOG"
say "done: $N txs, $(gnot $((TOT_FEE + TOT_DEP))) GNOT, sent $(gnot "$TOT_SENT"); balances $(bal_line); log $LOG"
