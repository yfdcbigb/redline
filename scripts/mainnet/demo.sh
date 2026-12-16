#!/usr/bin/env bash
# The Redline demo on Gno.land mainnet (gnoland-1), after scripts/mainnet/deploy.sh
# has made all 8 packages live; or the same on a local gnodev (CHAINID=dev).
#
# Steps (STEPS, default "fund repo dao gate"); each reads the chain first and
# skips what is already done, so a re-run sends only what is missing (0 txs
# once everything is done):
#   fund  KEY tops up alice, bob, carol, dave only by what their remaining
#         steps need (measured cost x 1.5 + the simulation hold), and the
#         project author's Adena account (4th founding member) to AUTHOR_TARGET
#         (3 GNOT) for live wallet demos.
#   repo  on redline/v0: alice creates repo "handbook" with policy
#         allof:timelock:TL:nofm:2:<alice>,<bob>,<carol> (TL=20 blocks), commits v1,
#         turns ProtectMain on (her own Patch of main is then refused, simulated);
#         bob branches, patches one line, opens a merge request; alice and carol
#         approve; alice's Merge is REFUSED by the timelock (simulated only, no
#         fee); after TL blocks alice merges; alice signs the new head.
#   dao   on charterdao/v1: alice, bob, carol sign charter v1; bob branches,
#         patches line 3 and calls ProposeAmend; alice, bob, carol vote yes
#         (3 of 4 members: quorum 2, majority > 50%); an early Execute is
#         refused (simulated); after the 40-block vote dave (not a member)
#         executes; the deployer's Patch of the DAO-owned main is refused
#         (simulated: no backdoor).
#   gate  on signgate: alice signs the current charter head (v2) and posts one
#         short message; dave (never signed) is refused (simulated).
# Expected refusals are simulated only (-simulate only): nothing broadcast or paid.
# Every broadcast is simulated first, sent once, never retried; the signer's
# account sequence is read before and after. Any failure stops the script
# after reading the chain state.
#
# On gnoland-1 nothing is sent without CONFIRM=gnoland-1 (checked inside every
# gnokey maketx too). Signers: KEY (GNOHOME + PWFILE) and alice, bob, carol,
# dave in DEMOHOME (password file DEMOPWFILE); passwords only through `<`.
#   KEY=redline PWFILE=... DEMOHOME=... DEMOPWFILE=... CONFIRM=gnoland-1 bash scripts/mainnet/demo.sh
# Options: STEPS, TL, REPO_NAME, AUTHOR_TARGET, FUND_PCT, KEY_RESERVE, LOG,
# WAIT_TIMEOUT. Local rehearsal: CHAINID=dev REMOTE=127.0.0.1:26657;
# STOP_AFTER_TX=n (not on gnoland-1) stops after n broadcasts to rehearse an
# interruption and the resume.
set -u -o pipefail
cd "$(dirname "$0")/../.."
CHAINID=${CHAINID:-gnoland-1}
MAINNET_SCRIPT=1   # lets scripts/onyx/lib.sh accept gnoland-1
. scripts/onyx/lib.sh
. scripts/mainnet/common.sh
case "$CHAINID" in gnoland-1) LOGSUFFIX="" ;; esac
LOG=${LOG:-docs/mainnet-log$LOGSUFFIX.md}
STEPS=" ${STEPS:-fund repo dao gate} "
has() { [[ "$STEPS" == *" $1 "* ]]; }

RL=$(pkgpath r/redline/v0); DAO1=$(pkgpath r/charterdao/v1); GATE=$(pkgpath r/signgate)
DREPO=$DAO1/charter
AUTHOR=g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7   # project author's Adena account, 4th founding member
AUTHOR_TARGET=${AUTHOR_TARGET:-1000000}   # 1 GNOT: enough for a few live Adena demos (sign, propose, vote)
TL=${TL:-20}
REPO_NAME=${REPO_NAME:-handbook}
FILE=HANDBOOK.md
BR=bob/notes-two-days
MR_TITLE="Publish meeting notes within two days"
AMEND_BRANCH=bob/clarify-version
AMEND_TITLE="Clarify which version is in force"
AMEND_TEXT='Version 1 was adopted at deployment; the version in force is the head of `main`, numbered by redline. This text lives in the redline repository `charter` owned by the DAO realm'
GATE_MSG=${GATE_MSG:-"Read the redline of the charter and signed v2."}
WAIT_TIMEOUT=${WAIT_TIMEOUT:-1800}
SIM_GAS_KEY=${SIM_GAS_KEY:-1000000000}       # deployer simulations hold 1 GNOT
SIM_GAS_MEMBER=${SIM_GAS_MEMBER:-100000000}  # members hold 0.1 GNOT; largest call ~25M
sim_gas_for() { if [ "$1" = "$KEY" ]; then SIM_GAS=$SIM_GAS_KEY; else SIM_GAS=$SIM_GAS_MEMBER; fi; }
KEY_RESERVE=${KEY_RESERVE:-1000000}          # KEY keeps at least this after funding (its own fees)
FUND_PCT=${FUND_PCT:-120}

# Cost of each step per signer (fees + deposits, ugnot), measured on a fresh
# gnodev v1.8.1 with this script (docs/mainnet-rehearsal.md). fund sends
# FUND_PCT% of the cost of a signer's remaining steps + its simulation hold.
# (measured 2026-12-13: repo alice 1.1417 bob 0.5937 carol 0.0301; dao alice
# 0.1348 bob 0.9583 carol 0.1020 dave 0.0978; gate alice 0.0756; 5 sends 0.0086)
COST_repo_alice=1150000 COST_repo_bob=600000 COST_repo_carol=31000
COST_dao_alice=135000 COST_dao_bob=960000 COST_dao_carol=103000 COST_dao_dave=98000
COST_gate_alice=76000
COST_key=9000                                # KEY's own fees: up to 5 sends
cost_of() { local v="COST_$1_$2"; echo "${!v:-0}"; }

[ -n "${DEMOHOME:-}" ] || die "set DEMOHOME to the keybase holding alice, bob, carol, dave"
[ -r "${DEMOPWFILE:-}" ] || die "set DEMOPWFILE to a readable file holding the demo keys' password"
DEMOHOME_W=$(winpath "$DEMOHOME")
require_confirm; need_tools; check_pwfile; check_chain
KEYADDR=$(key_addr "$GNOHOME_W" "$KEY"); [ "$KEYADDR" = "$NS" ] || die "$KEY is '$KEYADDR', expected the deployer $NS"
declare -A A
for k in alice bob carol dave; do A[$k]=$(key_addr "$DEMOHOME_W" "$k"); [ -n "${A[$k]}" ] || die "no key $k in $DEMOHOME"; done
A[$KEY]=$KEYADDR; A[author]=$AUTHOR
ALICE=${A[alice]} BOB=${A[bob]} CAROL=${A[carol]} DAVE=${A[dave]}
R=$ALICE/$REPO_NAME

qeval() { $RPC qeval "$REMOTE" "$1" "$2"; }
qevalall() { $RPC qevalall "$REMOTE" "$1" "$2"; }
qrender() { python scripts/qrender.py "$REMOTE" "$1" "${2:-}"; }
qbool() { case "$(qeval "$1" "$2" 2>/dev/null)" in 1|true) return 0 ;; *) return 1 ;; esac; }   # rpc.py prints a bool as 1/0

# every package must be live: on mainnet the deposits are charged at enable,
# so KEY must not spend on the demo before that
for d in $MN_PKGS; do
  st=$(pkg_state "$(pkgpath "$d")" | cut -f1); [ "$st" = live ] || die "$(pkgpath "$d") is $st, not live: finish scripts/mainnet/deploy.sh (STEPS=wait) first"
done
for k in alice bob carol author; do qbool "$DAO1" "IsMember(\"${A[$k]}\")" || die "$k (${A[$k]}) is not a member of charterdao/v1"; done
! qbool "$DAO1" "IsMember(\"$DAVE\")" || die "dave should not be a member"

# ---- chain-state probes ----
repo_exists() { qeval "$RL" "Head(\"$R\",\"main\")" >/dev/null 2>&1; }
rhead() { qeval "$RL" "Head(\"$1\",\"$2\")" 2>/dev/null; }          # rhead <repo> <branch>
signed_head() { [ "$(qeval "$RL" "SignedCommit(\"$1\",\"$2\")" 2>/dev/null)" = "$(rhead "$1" main)" ]; }
mr_state() { qevalall "$RL" "MRInfo(\"$R\",1)" 2>/dev/null | cut -f1; }   # open|merged|closed or ""
mr_page() { qrender "$RL" "$R/-/mr/1"; }
approved_by() { mr_page | grep -F "\`$1\`" | grep -qF "✅ approved"; }
unlock_at() { mr_page | grep -oE 'until block [0-9]+' | head -1 | grep -oE '[0-9]+'; }
prop_id() { local n i; n=$(qeval "$DAO1" 'NumProposals()' 2>/dev/null || echo 0)
  for ((i = 1; i <= n; i++)); do qrender "$DAO1" "p/$i" | grep -qF "branch \`$AMEND_BRANCH\` →" && { echo "$i"; return; }; done; }
prop_field() { qevalall "$DAO1" "ProposalInfo($1)" | cut -f"$2"; }   # 1 kind 2 status 3 reason 4 mr 5 created 6 end
voted() { qrender "$DAO1" "p/$1" | grep -qF "| \`$2\` | yes |"; }
posted() { qrender "$GATE" "" | grep -qF "\`$ALICE\` (signed $(rhead "$DREPO" main | cut -c1-8))"; }
wait_past() { # wait_past <h>: until the chain height is > h (queries only)
  local t0; t0=$(date +%s)
  while [ "$(safe_height)" -le "$1" ]; do
    [ $(( $(date +%s) - t0 )) -lt "$WAIT_TIMEOUT" ] || die "chain did not pass block $1 within ${WAIT_TIMEOUT}s"
    sleep 5
  done
}
repo_done() { repo_exists && [ "$(mr_state)" = merged ] && signed_head "$R" "$ALICE"; }
dao_done() { local id; id=$(prop_id); [ -n "$id" ] && [ "$(prop_field "$id" 2)" = executed ]; }
gate_done() { posted; }
DONE_repo=0 DONE_dao=0 DONE_gate=0
repo_done && DONE_repo=1; dao_done && DONE_dao=1; gate_done && DONE_gate=1
signers_of() { case "$1" in repo) echo alice bob carol ;; dao) echo alice bob carol dave ;; gate) echo alice ;; esac; }
need_of() { # ugnot signer k should hold for its remaining steps (0 if none)
  local k=$1 s c=0; for s in repo dao gate; do v="DONE_$s"; [ "${!v}" = 1 ] && continue; c=$((c + $(cost_of "$s" "$k"))); done
  [ $c = 0 ] && { echo 0; return; }; echo $(( c * FUND_PCT / 100 + SIM_GAS_MEMBER / 1000 * GAS_PRICE ))
}

bal_line() { local k s=""; for k in $KEY alice bob carol dave author; do s+="$k $(gnot "$(balance "${A[$k]}")"), "; done; echo "${s%, }"; }
say "chain $CHAINID at $REMOTE, height $(height); done: repo=$DONE_repo dao=$DONE_dao gate=$DONE_gate; balances: $(bal_line)"
for s in repo dao gate; do
  c=0; for k in $(signers_of $s); do c=$((c + $(cost_of $s "$k"))); done
  v="DONE_$s"; say "estimate $s: $(gnot "$c") GNOT of fees + deposits (paid by $(signers_of $s | tr ' ' ','))$([ "${!v}" = 1 ] && echo ', already done')"
done

{
  [ -s "$LOG" ] || printf '# Redline mainnet log\n\nWritten by `scripts/mainnet/deploy.sh` and `scripts/mainnet/demo.sh`. Times are 北京时间 (UTC+8).\n'
  printf '\n## demo.sh run %s (北京时间) on %s, steps:%s\n\n' "$(now)" "$CHAINID" "${STEPS% }"
  printf -- '- remote `%s`, height %s; deployer `%s` = `%s`\n' "$REMOTE" "$(height)" "$KEY" "$KEYADDR"
  printf -- '- members alice `%s`, bob `%s`, carol `%s`, author (Adena) `%s`; non-member dave `%s`\n' "$ALICE" "$BOB" "$CAROL" "$AUTHOR" "$DAVE"
  printf -- '- already done before this run: repo %s, dao %s, gate %s; balances (GNOT): %s\n\n' "$DONE_repo" "$DONE_dao" "$DONE_gate" "$(bal_line)"
  printf '| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |\n'
  printf '|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|\n'
} >> "$LOG"
row() { printf '| %s | %s | %s | %s | %s | | | | | | | |\n' "$(now)" "$1" "$2" "$3" "${4//|/\\|}" >> "$LOG"; }

N=0 TOT_FEE=0 TOT_DEP=0 TOT_GAS=0 TOT_SENT=0
declare -A SPENT
# send1 <step> <signer> <what> <maketx sub> <gnokey flags...>: one tx, never retried
send1() {
  local step=$1 who=$2 what=$3 sub=$4; shift 4
  local addr=${A[$who]} s0 s1
  s0=$(seq_of "$addr"); [[ "$s0" =~ ^[0-9]+$ ]] || die "cannot read the sequence of $who"
  sim_gas_for "$who"; tx "$who" "$sub" auto "$@"
  if [ "$TX_OK" != 1 ]; then
    if [ "$TX_SENT" = 0 ]; then
      row "$step" "$who" "\`$what\`" "**FAILED in simulation** (nothing broadcast): $TX_ERR"
      die "$step $what ($who) failed in simulation (nothing broadcast): $TX_ERR"
    fi
    printf '| %s | %s | %s | `%s` | **BROADCAST FAILED/TIMED OUT**: %s | %s | %s | | | | | |\n' "$(now)" "$step" "$who" "$what" "${TX_ERR//|//}" "$TX_HASH" "$TX_HEIGHT" >> "$LOG"
    after_failure "$step $what ($who)" "$addr" "$s0"
  fi
  s1=$(seq_of "$addr")
  N=$((N + 1)); TOT_FEE=$((TOT_FEE + TX_FEE)); TOT_DEP=$((TOT_DEP + TX_DEPOSIT)); TOT_GAS=$((TOT_GAS + TX_GAS))
  SPENT[$who]=$(( ${SPENT[$who]:-0} + TX_FEE + TX_DEPOSIT ))
  printf '| %s | %s | %s | `%s` | OK %s | `%s` | %s | %s | %s | %s | %s | %s |\n' "$(now)" "$step" "$who" "$what" \
    "$(echo "$TX_RET" | cut -c1-40 | tr -d '|')" "$TX_HASH" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "$TX_STORAGE" "$TX_DEPOSIT" >> "$LOG"
  say "  $step $what ($who): height $TX_HEIGHT gas $TX_GAS fee ${TX_FEE}ugnot deposit ${TX_DEPOSIT}ugnot ${TX_RET:0:50}"
  [ "$s1" = $((s0 + 1)) ] || die "sequence of $who moved $s0 -> $s1 for one tx: is another client using this key? stopping"
  if [ -n "${STOP_AFTER_TX:-}" ] && ! is_mainnet && [ "$N" -ge "$STOP_AFTER_TX" ]; then die "STOP_AFTER_TX=$STOP_AFTER_TX reached (rehearsal of an interruption)"; fi
}
call() { local step=$1 who=$2 pkg=$3 fn=$4; shift 4; local a=() x; for x in "$@"; do a+=(-args "$x"); done
  send1 "$step" "$who" "${pkg##*/}.$fn" call -pkgpath "$pkg" -func "$fn" "${a[@]}"; }
# refuse <step> <signer> <expected error substring> <pkg> <func> [args...]: simulated only
refuse() {
  local step=$1 who=$2 want=$3 pkg=$4 fn=$5; shift 5; local a=() x out msg
  for x in "$@"; do a+=(-args "$x"); done
  sim_gas_for "$who"
  out=$(signer_gnokey "$who" maketx call -pkgpath "$pkg" -func "$fn" "${a[@]}" -gas-wanted "$SIM_GAS" -gas-fee "$(fee_for "$SIM_GAS")ugnot" \
    -simulate only -broadcast -chainid "$CHAINID" -remote "$REMOTE" 2>&1)
  grep -q "^OK!" <<< "$out" && { row "$step" "$who" "\`${pkg##*/}.$fn\` (simulated only)" "**NOT REFUSED**"; die "$step $fn ($who) was expected to be refused"; }
  msg=$(grep -oE '(redline|charterdao|signgate|policy): [^"]*' <<< "$out" | head -1 | tr -d '\r' | cut -c1-240)
  grep -qF -- "$want" <<< "$out" || { row "$step" "$who" "\`${pkg##*/}.$fn\` (simulated only)" "**WRONG ERROR**: ${msg:-$(reject_reason <<< "$out")}"; die "$step $fn ($who): expected '$want', got: ${msg:-$(reject_reason <<< "$out")}"; }
  row "$step" "$who" "\`${pkg##*/}.$fn\` (simulated only, not broadcast, no fee)" "refused as expected: \`$msg\`"
  say "  $step $fn ($who) refused as expected: $msg"
}

# ---- a. fund -------------------------------------------------------------------
if has fund; then
  declare -A SEND; TOTAL=0
  for k in alice bob carol dave; do
    need=$(need_of "$k"); have=$(balance "${A[$k]}"); SEND[$k]=0
    [ "$have" -lt "$need" ] && SEND[$k]=$((need - have))
    TOTAL=$((TOTAL + SEND[$k]))
  done
  have=$(balance "$AUTHOR"); SEND[author]=0; [ "$have" -lt "$AUTHOR_TARGET" ] && SEND[author]=$((AUTHOR_TARGET - have))
  TOTAL=$((TOTAL + SEND[author]))
  KB=$(balance "$KEYADDR")
  say "fund: sends $(for k in alice bob carol dave author; do printf '%s %s, ' "$k" "$(gnot "${SEND[$k]}")"; done)total $(gnot "$TOTAL") GNOT; $KEY holds $(gnot "$KB")"
  if [ "$TOTAL" -gt 0 ]; then
    [ "$KB" -ge $((TOTAL + COST_key + KEY_RESERVE + SIM_GAS_KEY / 1000)) ] || die "$KEY holds $(gnot "$KB") GNOT, needs $(gnot $((TOTAL + COST_key + KEY_RESERVE + SIM_GAS_KEY / 1000))) to fund and keep its reserve"
  fi
  for k in alice bob carol dave author; do
    [ "${SEND[$k]}" -gt 0 ] || continue
    send1 "a. fund" "$KEY" "send $(gnot "${SEND[$k]}") GNOT to $k" send -send "${SEND[$k]}ugnot" -to "${A[$k]}"
    TOT_SENT=$((TOT_SENT + SEND[$k]))
  done
fi

# ---- b. repo demo on redline/v0 ---------------------------------------------------
handbook_v1() { cat <<EOF
# Team handbook

Version 1. A short handbook for a small volunteer team, kept in a Redline repository.
Changes to main go through a merge request: two of three reviewers approve it, and
it can be merged only after a waiting period of $TL blocks.

## 1. Meetings

1.1 The team meets every second Tuesday at 18:00.
1.2 Anyone can add an item to the agenda until the day before.
1.3 Meeting notes are published within three days.

## 2. Work

2.1 Tasks are tracked on the shared board.
2.2 A task has one owner at a time.
2.3 Unfinished tasks are reviewed at each meeting.

## 3. Changes to this handbook

3.1 Anyone may open a merge request.
3.2 Two of the three reviewers must approve it.
3.3 It can be merged $TL blocks after its last change.
EOF
}
if has repo; then
  if [ $DONE_repo = 1 ]; then say "repo: done (repo $R, !1 merged, alice signed the head), skipped"; else
    SPEC="allof:timelock:$TL:nofm:2:$ALICE,$BOB,$CAROL"
    if repo_exists; then say "  repo $R exists, CreateRepo skipped"
    else call "b. repo" alice "$RL" CreateRepo "$REPO_NAME" "$SPEC"; fi
    if [ -n "$(rhead "$R" main)" ]; then say "  main has v1, Commit skipped"
    else call "b. repo" alice "$RL" Commit "$R" main "$FILE" "$(handbook_v1)" "" "v1: team handbook"; fi
    if qbool "$RL" "MainProtected(\"$R\")"; then say "  main already protected, ProtectMain skipped"
    else call "b. repo" alice "$RL" ProtectMain "$R"; fi
    V1=$(rhead "$R" main)
    if [ "$(mr_state)" = "" ]; then
      refuse "b. repo" alice "is protected" "$RL" Patch "$R" main "$FILE" 1 1 "# Handbook" "$V1" "direct edit"
      if [ -n "$(rhead "$R" "$BR")" ]; then say "  branch $BR exists, skipped"
      else call "b. repo" bob "$RL" Branch "$R" main "$BR"; fi
      if [ "$(rhead "$R" "$BR")" != "$V1" ]; then say "  $BR already patched, skipped"
      else
        L=$(handbook_v1 | grep -n '^1\.3 ' | cut -d: -f1)
        call "b. repo" bob "$RL" Patch "$R" "$BR" "$FILE" "$L" "$L" "1.3 Meeting notes are published within two days, in the shared folder." "$V1" "Notes within two days"
      fi
      call "b. repo" bob "$RL" OpenMR "$R" "$BR" main "$MR_TITLE"
    else say "  !1 exists ($(mr_state)), OpenMR skipped"
    fi
    mr_page | grep -qF "\`$BR\` → \`main\`" || die "!1 of $R is not $BR -> main"
    if [ "$(mr_state)" = open ]; then
      for k in alice carol; do
        if approved_by "${A[$k]}"; then say "  $k already approved !1, skipped"
        else call "b. repo" "$k" "$RL" Review "$R" 1 true "$([ $k = alice ] && echo 'Clear and useful.' || echo 'Agreed.')"; fi
      done
      AT=$(unlock_at)
      if [ -n "$AT" ] && [ "$(safe_height)" -lt "$AT" ]; then
        refuse "b. repo" alice "timelock" "$RL" Merge "$R" 1
        say "  waiting for block $AT (timelock of $TL blocks; height now $(height))"
        wait_past "$AT"
      fi
      call "b. repo" alice "$RL" Merge "$R" 1
    fi
    [ "$(mr_state)" = merged ] || die "!1 is not merged"
    if signed_head "$R" "$ALICE"; then say "  alice already signed the head, skipped"
    else call "b. repo" alice "$RL" Sign "$R" main; fi
    row "b. check" "-" "query" "$R main at $(rhead "$R" main | cut -c1-8), version $(qeval "$RL" "Version(\"$R\",\"main\",\"main\")"), !1 merged, protected $(qbool "$RL" "MainProtected(\"$R\")" && echo yes || echo no)"
  fi
fi

# ---- c. DAO amendment round on charterdao/v1 ----------------------------------------
if has dao; then
  if [ $DONE_dao = 1 ]; then say "dao: done (proposal #$(prop_id) executed), skipped"; else
    ID=$(prop_id)
    if [ -z "$ID" ]; then
      [ "$(qeval "$RL" "Version(\"$DREPO\",\"main\",\"main\")")" = 1 ] || die "dao: charter main is not at version 1"
      V1=$(rhead "$DREPO" main)
      for k in alice bob carol; do
        if signed_head "$DREPO" "${A[$k]}"; then say "  $k already signed charter v1, skipped"
        else call "c. dao" "$k" "$RL" Sign "$DREPO" main; fi
      done
      if [ -n "$(rhead "$DREPO" "$AMEND_BRANCH")" ]; then say "  branch $AMEND_BRANCH exists, skipped"
      else call "c. dao" bob "$RL" Branch "$DREPO" main "$AMEND_BRANCH"; fi
      if [ "$(rhead "$DREPO" "$AMEND_BRANCH")" != "$V1" ]; then say "  $AMEND_BRANCH already patched, skipped"
      else call "c. dao" bob "$RL" Patch "$DREPO" "$AMEND_BRANCH" CHARTER.md 3 3 "$AMEND_TEXT" "$V1" "$AMEND_TITLE"; fi
      call "c. dao" bob "$DAO1" ProposeAmend "$AMEND_BRANCH" "$AMEND_TITLE"
      ID=$(prop_id); [ -n "$ID" ] || die "dao: proposal not found after ProposeAmend"
    fi
    say "  proposal #$ID: $(qevalall "$DAO1" "ProposalInfo($ID)" | tr '\t' ' ')"
    END=$(prop_field "$ID" 6)
    if [ "$(prop_field "$ID" 2)" = open ]; then
      for k in alice bob carol; do
        if voted "$ID" "${A[$k]}"; then say "  $k already voted yes on #$ID, skipped"
        elif [ "$(safe_height)" -le "$END" ]; then
          signed_head "$DREPO" "${A[$k]}" || call "c. dao" "$k" "$RL" Sign "$DREPO" main
          call "c. dao" "$k" "$DAO1" Vote "$ID" true
        else say "  voting on #$ID ended before $k voted"; fi
      done
      if [ "$(safe_height)" -le "$END" ]; then
        refuse "c. dao" dave "voting on proposal #$ID ends at block $END" "$DAO1" Execute "$ID"
        say "  waiting for block $((END + 1)) (40-block vote; height now $(height))"
        wait_past "$END"
      fi
      call "c. dao" dave "$DAO1" Execute "$ID"
      grep -q executed <<< "$TX_RET" || die "Execute returned '$TX_RET', not executed: $(prop_field "$ID" 3)"
    fi
    row "c. check" "-" "query" "proposal #$ID $(prop_field "$ID" 2): $(prop_field "$ID" 3); charter main v$(qeval "$RL" "Version(\"$DREPO\",\"main\",\"main\")") at $(rhead "$DREPO" main | cut -c1-8)"
  fi
  refuse "c. dao backdoor" "$KEY" "may not commit to $DREPO branch main" "$RL" Patch "$DREPO" main CHARTER.md 1 1 "# Hijacked" "$(rhead "$DREPO" main)" hijack
fi

# ---- d. signgate ------------------------------------------------------------------
if has gate; then
  if [ $DONE_gate = 1 ] || posted; then say "gate: alice already posted on the current head, skipped"; else
    if signed_head "$DREPO" "$ALICE"; then say "  alice already signed the current charter head, skipped"
    else call "d. gate" alice "$RL" Sign "$DREPO" main; fi
    call "d. gate" alice "$GATE" Post "$GATE_MSG"
  fi
  signed_head "$DREPO" "$DAVE" || refuse "d. gate" dave "has not signed the current head" "$GATE" Post "hello"
fi

# ---- a2. topup: explicit extra GNOT for demo accounts (TOPUP_alice/bob/carol in ugnot; default 0) ----
if has topup; then
  for k in alice bob carol; do
    v="TOPUP_$k"; amt=${!v:-0}; [ "$amt" -gt 0 ] || continue
    send1 "a2. topup" "$KEY" "send $(gnot "$amt") GNOT to $k" send -send "${amt}ugnot" -to "${A[$k]}"
    TOT_SENT=$((TOT_SENT + amt))
  done
fi

# ---- e. video: the state for recording the mainnet video (demo accounts only, never the author) ----
# bob and carol sign the current charter head (alice did in d), and bob prepares a branch the author
# can propose live from the wallet page. Never signs or votes as the author.
if has video; then
  VB=${VIDEO_BRANCH:-bob/live-amendment}
  VTITLE="State when voting ends"
  VTEXT='2.2 Voting on a proposal lasts 40 blocks from the block it was made in; the proposal page shows the last block.'
  for k in alice bob carol; do
    if signed_head "$DREPO" "${A[$k]}"; then say "  $k already signed the current charter head, skipped"
    else call "e. video" "$k" "$RL" Sign "$DREPO" main; fi
  done
  if [ -n "$(rhead "$DREPO" "$VB")" ]; then say "  branch $VB exists, skipped"
  else call "e. video" bob "$RL" Branch "$DREPO" main "$VB"; fi
  if [ "$(rhead "$DREPO" "$VB")" != "$(rhead "$DREPO" main)" ]; then say "  $VB already patched, skipped"
  else call "e. video" bob "$RL" Patch "$DREPO" "$VB" CHARTER.md 18 18 "$VTEXT" "$(rhead "$DREPO" main)" "$VTITLE"; fi
fi

# ---- f. livevote: for the video. Waits for a charterdao/v1 proposal sourced from LIVE_BRANCH, casts yes
# votes from demo accounts (LIVE_VOTERS, default alice bob: 2 of 4 members already meet quorum and majority),
# simulate first and send once each, never as the author. Then waits for Execute and shows (simulated only)
# that a member whose signature went stale is refused by signgate. LIVEVOTE_DRY=1 sends nothing.
if has livevote; then
  LB=${LIVE_BRANCH:-bob/live-amendment}; LT=${LIVE_TIMEOUT:-1800}; LT0=$(date +%s); LID=""; LIVE_SKIP=""
  say "livevote: waiting for a charterdao/v1 proposal from branch $LB (timeout ${LT}s)"
  while :; do
    n=$(qeval "$DAO1" 'NumProposals()' 2>/dev/null || echo 0)
    for ((i = n; i >= 1; i--)); do qrender "$DAO1" "p/$i" | grep -qF "branch \`$LB\` →" && { LID=$i; break; }; done
    [ -n "$LID" ] && break
    [ $(( $(date +%s) - LT0 )) -lt "$LT" ] || die "livevote: no proposal from $LB within ${LT}s; nothing sent"
    sleep 10
  done
  END=$(prop_field "$LID" 6); LST=$(prop_field "$LID" 2)
  say "livevote: proposal #$LID ($LST), voting ends at block $END, height now $(height)"
  [ "$LST" = open ] || { say "livevote: #$LID is $LST, nothing to vote"; LIVE_SKIP=1; }
  if [ -z "$LIVE_SKIP" ]; then
    for k in ${LIVE_VOTERS:-alice bob}; do
      if voted "$LID" "${A[$k]}"; then say "  $k already voted yes on #$LID, skipped"; continue; fi
      [ "$(safe_height)" -le "$END" ] || { say "  voting on #$LID ended before $k voted"; break; }
      signed_head "$DREPO" "${A[$k]}" || die "livevote: $k has not signed the current charter head; not voting"
      if [ -n "${LIVEVOTE_DRY:-}" ]; then say "  DRY: would vote yes on #$LID as $k (simulate, then send once)"
      else call "f. livevote" "$k" "$DAO1" Vote "$LID" true; fi
    done
    say "livevote: tally #$LID now: $(qevalall "$DAO1" "Tally($LID)" | tr '\t' ' ')"
  fi
  if [ -z "${LIVEVOTE_DRY:-}" ]; then
    say "livevote: waiting for #$LID to be executed (anyone may Execute after block $END)"
    while [ "$(prop_field "$LID" 2)" = open ]; do
      [ $(( $(date +%s) - LT0 )) -lt "$LT" ] || { say "livevote: #$LID not executed within the timeout; done"; break; }
      sleep 10
    done
    say "livevote: #$LID is $(prop_field "$LID" 2): $(prop_field "$LID" 3)"
    if [ "$(prop_field "$LID" 2)" = executed ] && ! signed_head "$DREPO" "$CAROL"; then
      refuse "f. livevote after execute" carol "has not signed the current head" "$GATE" Post "hello after the amendment"
    fi
  fi
fi

{
  printf '\nThis run: %s txs broadcast, %s gas, fees %s ugnot, deposits %s ugnot: **%s GNOT**; sent from %s: %s GNOT.\n' \
    "$N" "$TOT_GAS" "$TOT_FEE" "$TOT_DEP" "$(gnot $((TOT_FEE + TOT_DEP)))" "$KEY" "$(gnot "$TOT_SENT")"
  printf 'Spent per signer (fees + deposits, GNOT):'
  for k in "$KEY" alice bob carol dave; do printf ' %s %s;' "$k" "$(gnot "${SPENT[$k]:-0}")"; done
  printf '\nBalances after (GNOT): %s. Finished %s (北京时间), height %s.\n' "$(bal_line)" "$(now)" "$(height)"
} >> "$LOG"
say "done: $N txs, $(gnot $((TOT_FEE + TOT_DEP))) GNOT in fees + deposits, sent $(gnot "$TOT_SENT"); balances $(bal_line); log $LOG"
