#!/usr/bin/env bash
# The Lanternwick Commons demo on onyx-1 (or any chain where deploy.sh ran):
# the scripts/demo-full.sh story with throwaway member keys.
#
#   0. create (or reuse) throwaway keys alice, bob, carol, dave in DEMOHOME
#      (password DEMOPW), fund them from KEY, point charterdao at alice's repo
#   1. alice creates the repo, policy allof(timelock TL blocks, 2 of
#      alice/bob/carol); v1 by `redline push`; all sign; a DAO vote
#   2. alice amends Article 9 (push picks Patch); stale signatures block
#      proposals and votes until members re-sign
#   3. two branches, and a change on main that conflicts with one of them
#   4. a clean MR: self-review and outsider review rejected, two approvals,
#      Merge REFUSED by the timelock, wait (poll the height), Merge
#   5. the conflicting MR: stale until Refresh, ResolveRegion, reviews,
#      Merge refused (the resolution restarted the timelock), wait, Merge
#   6. one MR left open
# Every tx is simulated first. Expected rejections fail in simulation, so
# nothing is broadcast and nothing is paid; they are logged as such and
# the script goes on. Any other failure stops it. Log:
# docs/onyx-demo-log.md (docs/onyx-demo-log-gnodev.md when CHAINID=dev).
#
# Run from Git Bash, gnokey on PATH, after deploy.sh:
#   KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file \
#   DEMOHOME=/path/to/new/demo-keybase DEMOPW=<throwaway password> bash scripts/onyx/demo.sh
# Options: REPO_NAME (default charter; must not exist yet), TL (timelock
# blocks, default 40), FUND (ugnot per member, default 3000000),
# FUND_alice (default 5000000, the owner pays most storage), FUND_dave
# (default 500000), RLX (redline CLI, default .tools/redline.exe),
# WAIT_TIMEOUT (seconds, default 1800), LOG.
set -u -o pipefail
cd "$(dirname "$0")/../.."
# simulation gas wanted for calls (the heaviest demo tx uses ~35M); its fee
# must be covered by the signer's balance during the simulation
SIM_GAS=${SIM_GAS:-100000000}
. scripts/onyx/lib.sh

REPO_NAME=${REPO_NAME:-charter}
TL=${TL:-40}
RLX=${RLX:-.tools/redline.exe}
WAIT_TIMEOUT=${WAIT_TIMEOUT:-1800}
LOG=${LOG:-docs/onyx-demo-log$LOGSUFFIX.md}
W=.tools/onyx-demo
rm -rf "$W"; mkdir -p "$W"
TX_FAILDIR=$W/fail   # raw gnokey output of failed tries

[ -n "${DEMOHOME:-}" ] || die "set DEMOHOME to a directory for the throwaway demo keybase"
[ -n "${DEMOPW:-}" ] || die "set DEMOPW to the throwaway password of the demo keys"
mkdir -p "$DEMOHOME"; DEMOHOME_W=$(winpath "$DEMOHOME")
[ -x "$RLX" ] || die "no redline CLI at $RLX (go -C cmd/redline build -o ../../.tools/redline.exe .)"
need_tools; check_pwfile; check_chain
live "$RL" && live "$DAO" || die "redline/v0 and charterdao must be live first (run deploy.sh)"


KEYADDR=$(key_addr "$GNOHOME_W" "$KEY"); [ -n "$KEYADDR" ] || die "no key '$KEY' in $GNOHOME"
say "chain $CHAINID at $REMOTE, height $(height); funder $KEY = $KEYADDR, balance $(gnot "$(balance "$KEYADDR")") GNOT"
print_estimate

# ---- logging
N=0 OKS=0 EXPECTED=0 SURPRISES=0 TOT_GAS=0 TOT_FEE=0 TOT_ST=0 TOT_DEP=0
declare -A SPENT
{
  [ -s "$LOG" ] || printf '# Redline demo log\n\nWritten by `scripts/onyx/demo.sh`. Times are 北京时间 (UTC+8).\n'
  printf '\n## Run %s (北京时间) on %s\n\n' "$(now)" "$CHAINID"
  printf -- '- remote `%s`, funder `%s` = `%s`, start height %s\n' "$REMOTE" "$KEY" "$KEYADDR" "$(height)"
  printf -- '- timelock %s blocks; gas wanted = simulated x %s%%; gas price %s ugnot / 1000 gas, storage %s ugnot / byte\n' \
    "$TL" "$GAS_MARGIN" "$GAS_PRICE" "$STORAGE_PRICE"
  printf -- '- estimate before the run: %s GNOT of demo txs, %s GNOT transferred to the members\n' \
    "$(gnot "$EST_DEMO")" "$(gnot "$EST_FUND")"
  printf -- '- expected rejections fail in simulation: no tx is broadcast, no hash, no fee\n\n'
  printf '| # | time | who | func | args | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |\n'
  printf '|---:|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|\n'
} >> "$LOG"
note() { say "$*"; printf '| | %s | | | | _%s_ | | | | | | | |\n' "$(now)" "$(printf '%s' "$*" | tr '|' '/')" >> "$LOG"; }
section() { echo; say "### $*"; printf '| | | | | | **%s** | | | | | | | |\n' "$*" >> "$LOG"; }
argsum() { # short, table-safe summary of call args
  local s="" x; for x in "$@"; do x=${x//$'\n'/⏎}; [ ${#x} -gt 28 ] && x="${x:0:25}…(${#x} B)"; s+="${s:+, }$x"; done
  printf '%s' "$s" | tr '|' '/'
}

# run <who> <expect> <label> <args summary> <maketx sub> <gnokey flags...>
# expect: ok | reject:<substring>. A failed "ok" stops the script.
run() {
  local who=$1 exp=$2 label=$3 sum=$4 sub=$5; shift 5
  N=$((N + 1))
  tx "$who" "$sub" auto "$@"
  local res
  if [ "$TX_OK" = 1 ]; then
    TOT_GAS=$((TOT_GAS + TX_GAS)); TOT_FEE=$((TOT_FEE + TX_FEE)); TOT_ST=$((TOT_ST + TX_STORAGE)); TOT_DEP=$((TOT_DEP + TX_DEPOSIT))
    SPENT[$who]=$(( ${SPENT[$who]:-0} + TX_FEE + TX_DEPOSIT ))
    if [ "$exp" = ok ]; then res="OK${TX_RET:+ → $TX_RET}"; OKS=$((OKS + 1))
    else res="**UNEXPECTED OK** (expected a rejection: ${exp#reject:})"; SURPRISES=$((SURPRISES + 1)); fi
  else
    if [ "$exp" = ok ]; then res="**FAILED**: $TX_ERR"
    elif [[ "$TX_ERR" == *"${exp#reject:}"* ]]; then res="expected reject: $TX_ERR"; EXPECTED=$((EXPECTED + 1))
    else res="rejected, but not with \"${exp#reject:}\": $TX_ERR"; SURPRISES=$((SURPRISES + 1)); fi
  fi
  res=$(printf '%s' "$res" | tr '|\n' '/ ')
  say "#$N $who $label: $res${TX_HASH:+ | tx $TX_HASH h$TX_HEIGHT gas $TX_GAS st ${TX_STORAGE}B}"
  printf '| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n' "$N" "$(now)" "$who" "$label" "$sum" "$res" \
    "${TX_HASH:+\`$TX_HASH\`}" "$TX_HEIGHT" "$TX_GAS" "$TX_WANTED" "$TX_FEE" "${TX_HASH:+$TX_STORAGE}" "${TX_HASH:+$TX_DEPOSIT}" >> "$LOG"
  [ "$exp" = ok ] && [ "$TX_OK" != 1 ] && die "#$N $who $label failed: $TX_ERR"
  return 0
}
call() { # call <who> <expect> <pkg> <func> [args...]
  local who=$1 exp=$2 pkg=$3 fn=$4; shift 4
  local a=() x; for x in "$@"; do a+=(-args "$x"); done
  local label=$fn; [ "$pkg" = "$DAO" ] && label="charterdao.$fn"
  run "$who" "$exp" "$label" "$(argsum "$@")" call -pkgpath "$pkg" -func "$fn" "${a[@]}"
}
ret_int() { printf '%s' "${TX_RET%% *}"; }

# push <who> <branch> <file> <msg>: plan with `redline push` (dry run), send
# the planned Patch/Commit through run(), then check the branch equals the file
push() {
  local who=$1 br=$2 file=$3 msg=$4 plan line fn="" i
  plan=$("$RLX" push -remote "$REMOTE" -realm "$RL" -repo "$R" -branch "$br" -path CHARTER.md -msg "$msg" -chainid "$CHAINID" "$file" 2>&1) ||
    die "redline push plan failed: $plan"
  say "   $(grep -m1 '^# +' <<< "$plan" | cut -c3-)"
  line=$(tail -1 <<< "$plan")
  [[ $line == gnokey\ * ]] || die "unexpected redline push output: $line"
  local argv=(); eval "argv=(${line#gnokey })"   # ShellQuote'd by redline push
  local args=()
  for ((i = 0; i < ${#argv[@]}; i++)); do
    case "${argv[$i]}" in -func) fn=${argv[$((i + 1))]} ;; -args) args+=("${argv[$((i + 1))]}") ;; esac
  done
  [ -n "$fn" ] || die "no -func in the planned command"
  local a=() x; for x in "${args[@]}"; do a+=(-args "$x"); done
  run "$who" ok "$fn (push)" "$br: $(argsum "$msg")" call -pkgpath "$RL" -func "$fn" "${a[@]}"
  "$RLX" push -remote "$REMOTE" -realm "$RL" -repo "$R" -branch "$br" -path CHARTER.md -msg x "$file" 2>&1 | grep -q '^no changes$' ||
    die "after the push, $br differs from $file"
}
unlock_at() { python scripts/qrender.py "$REMOTE" "$RL" "$R/-/mr/$1" | grep -oE 'until block [0-9]+' | head -1 | grep -oE '[0-9]+'; }
wait_unlock() { # poll the height until the timelock of MR $1 has run out
  local at h t0; at=$(unlock_at "$1"); t0=$(date +%s)
  [ -n "$at" ] || { note "timelock of !$1 already open"; return 0; }
  note "!$1: waiting for block $at (height now $(height)), polling /status"
  while h=$(height); [ "$h" -lt "$at" ]; do
    [ $(( $(date +%s) - t0 )) -lt "$WAIT_TIMEOUT" ] || die "height still $h after ${WAIT_TIMEOUT}s, waiting for $at"
    sleep 3
  done
  note "!$1: height $h reached after $(( $(date +%s) - t0 ))s, the timelock is open"
}

# ---- 0. keys, funds, charterdao
section "0. throwaway member keys, funding, charterdao points at the repo"
declare -A A
for k in $DEMO_KEYS; do
  a=$(key_addr "$DEMOHOME_W" "$k")
  if [ -z "$a" ]; then
    printf '%s\n%s\n' "$DEMOPW" "$DEMOPW" | gnokey add -insecure-password-stdin -nobackup -home "$DEMOHOME_W" "$k" >/dev/null 2>&1 ||
      die "gnokey add $k failed"
    a=$(key_addr "$DEMOHOME_W" "$k"); [ -n "$a" ] || die "gnokey add $k: no address"
    note "created throwaway key $k = $a"
  else
    note "reusing key $k = $a"
  fi
  A[$k]=$a
done
for k in $DEMO_KEYS; do
  want=$(fund_of "$k"); have=$(balance "${A[$k]}")
  if [ "$have" -lt "$want" ]; then
    run "$KEY" ok "send" "$(( want - have ))ugnot → $k" send -send "$(( want - have ))ugnot" -to "${A[$k]}"
  else
    note "$k already holds $(gnot "$have") GNOT"
  fi
done
ALICE=${A[alice]} BOB=${A[bob]} CAROL=${A[carol]}
R=$ALICE/$REPO_NAME
if $RPC qeval "$REMOTE" "$RL" "Head(\"$R\",\"main\")" >/dev/null 2>&1; then
  die "repo $R already exists; set REPO_NAME to a new name"
fi
if [ "$($RPC qeval "$REMOTE" "$DAO" 'CharterRepo()')" != "$R" ]; then
  call "$KEY" ok "$DAO" SetCharter "$R"
fi

section "1. create, first version, signatures, a DAO vote"
SPEC="allof:timelock:$TL:nofm:2:$ALICE,$BOB,$CAROL"
call alice ok "$RL" CreateRepo "$REPO_NAME" "$SPEC"
cp examples/charter.md "$W/v1.md"
push alice main "$W/v1.md" "v1: charter of the Lanternwick Commons"
for k in alice bob carol; do call $k ok "$RL" Sign "$R" main; done
call alice ok "$DAO" Propose "Buy a cider press for the autumn harvest"; P1=$(ret_int)
call bob ok "$DAO" Vote "$P1" true
call carol ok "$DAO" Vote "$P1" true
call dave reject:"has not signed the charter" "$DAO" Vote "$P1" true

section "2. owner amendment: 11 new lines in Article 9 (push picks Patch)"
python - "$W/v1.md" "$W/v2.md" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
lines = open(src, encoding="utf-8").read().split("\n")
i = next(k for k, l in enumerate(lines) if l.startswith("9.5 "))
new = [
 "9.6 A repair café is held on the first Saturday of every month in the library.",
 "9.7 Any neighbour may bring a broken household item to the repair café, member or not.",
 "9.8 Volunteer fixers are members who have completed the safety session.",
 "9.9 Repairs are free; donations go to the tool fund.",
 "9.10 Spare parts that cost more than 20 tokens are paid by the owner of the item.",
 "9.11 Electrical items are tested before they are handed back.",
 "9.12 The librarian keeps a log of repairs, without the names of visitors.",
 "9.13 Items that cannot be repaired are taken to the municipal recycling point.",
 "9.14 Children may attend with an adult and may use hand tools under supervision.",
 "9.15 The repair café may be cancelled by the stewards with seven days' notice.",
 "9.16 Fixers may borrow library tools for repair work without counting against their limit.",
]
lines[i+1:i+1] = new
open(dst, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
PY
push alice main "$W/v2.md" "v2: add the repair café (Article 9.6-9.16)"
call alice reject:"but the charter head is now v2" "$DAO" Propose "Open the repair café in April"
call alice ok "$RL" Sign "$R" main
call alice ok "$DAO" Propose "Open the repair café in April"; P2=$(ret_int)
call bob reject:"but the charter head is now v2" "$DAO" Vote "$P2" true
call bob ok "$RL" Sign "$R" main
call bob ok "$DAO" Vote "$P2" true

section "3. two branches and a conflicting change on main"
call carol ok "$RL" Branch "$R" main carol/fees
sed 's/^2.6 The annual contribution is 12 tokens, payable in January\./2.6 The annual contribution is 10 tokens, payable in January or in two halves./' "$W/v2.md" > "$W/carol.md"
push carol carol/fees "$W/carol.md" "carol: lower the contribution to 10 tokens"
call bob ok "$RL" Branch "$R" main bob/quorum
sed 's/^6.4 Quorum is one third of members/6.4 Quorum is one quarter of members/' "$W/v2.md" > "$W/bob.md"
push bob bob/quorum "$W/bob.md" "bob: quorum one quarter"
sed 's/^6.4 Quorum is one third of members/6.4 Quorum is two fifths of members/' "$W/v2.md" > "$W/v3.md"
push alice main "$W/v3.md" "v3: quorum two fifths"

section "4. merge requests under allof(timelock $TL blocks, 2 of 3 reviewers)"
call carol ok "$RL" OpenMR "$R" carol/fees main "Lower the annual contribution to 10 tokens"; M1=$(ret_int)
call bob ok "$RL" OpenMR "$R" bob/quorum main "Quorum of one quarter"; M2=$(ret_int)
call carol reject:"authors cannot review" "$RL" Review "$R" "$M1" true "fine by me"
call dave reject:"is not a reviewer" "$RL" Review "$R" "$M1" true "drive-by"
call bob ok "$RL" Review "$R" "$M1" true "affordable for students"
call alice ok "$RL" Review "$R" "$M1" true "approved by the stewards"
note "!$M1 has 2 of 2 approvals at height $(height); its timelock opens at block $(unlock_at "$M1")"
call alice reject:"timelock" "$RL" Merge "$R" "$M1"
wait_unlock "$M1"
call alice ok "$RL" Merge "$R" "$M1"
call carol reject:"but the charter head is now v4" "$DAO" Vote "$P2" false
call carol ok "$RL" Sign "$R" main
call carol ok "$DAO" Vote "$P2" false

section "5. the conflict: refresh after main moved, resolve the region, review, merge"
call bob reject:"is stale" "$RL" Review "$R" "$M2" true "x"
call bob ok "$RL" Refresh "$R" "$M2"
python scripts/qrender.py "$REMOTE" "$RL" "$R/-/mr/$M2" > "$W/mr2.md"
python - "$W/mr2.md" "$W/region.txt" <<'PY'
import re, sys
page = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r"### CHARTER\\\.md: conflict, lines \d+.\d+\n\n.*?\n\n(`{3,})\n(.*?)\n\1", page, re.S)
out, side = [], None
for l in m.group(2).split("\n"):
    if l.startswith("<<<<<<<"):
        side = "ours"; out.append("6.4 Quorum is three tenths of members who have signed the current charter.")
    elif l.startswith("|||||||") or l.startswith("======="):
        side = "skip"
    elif l.startswith(">>>>>>>"):
        side = None
    elif side is None:
        out.append(l)
open(sys.argv[2], "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
PY
call bob ok "$RL" ResolveRegion "$R" "$M2" CHARTER.md "$(cat "$W/region.txt")"
call alice ok "$RL" Review "$R" "$M2" true "three tenths is the compromise"
call carol ok "$RL" Review "$R" "$M2" true "agreed"
call alice reject:"timelock" "$RL" Merge "$R" "$M2"
wait_unlock "$M2"
call alice ok "$RL" Merge "$R" "$M2"
call alice ok "$RL" Sign "$R" main

section "6. leave one open MR for the list page"
call carol ok "$RL" Branch "$R" main carol/pantry
$RPC qeval "$REMOTE" "$RL" "Read(\"$R\",\"main\",\"CHARTER.md\")" > "$W/main.md" || die "cannot read main"
python - "$W/main.md" "$W/pantry.md" <<'PY'
import sys
text = open(sys.argv[1], encoding="utf-8").read()
text = text.replace("1.4 Surplus produce is given to the Lanternwick food pantry every Saturday.",
                    "1.4 Surplus produce is given to the Lanternwick food pantry every Saturday and Wednesday.")
open(sys.argv[2], "w", encoding="utf-8", newline="\n").write(text)
PY
push carol carol/pantry "$W/pantry.md" "carol: pantry twice a week"
call carol ok "$RL" OpenMR "$R" carol/pantry main "Pantry deliveries twice a week"

# ---- summary
{
  printf '\n**Summary** (finished %s 北京时间, height %s): %s steps, %s OK, %s expected rejections, %s surprises. ' \
    "$(now)" "$(height)" "$N" "$OKS" "$EXPECTED" "$SURPRISES"
  printf 'Broadcast txs used %s gas, paid %s ugnot in fees and %s ugnot in storage deposits (%s B), total %s GNOT.\n\n' \
    "$TOT_GAS" "$TOT_FEE" "$TOT_DEP" "$TOT_ST" "$(gnot $((TOT_FEE + TOT_DEP)))"
  printf '| account | address | paid (fees + deposits, GNOT) | balance now (GNOT) |\n|---|---|---:|---:|\n'
  printf '| %s (funder) | `%s` | %s | %s |\n' "$KEY" "$KEYADDR" "$(gnot "${SPENT[$KEY]:-0}")" "$(gnot "$(balance "$KEYADDR")")"
  for k in $DEMO_KEYS; do
    printf '| %s | `%s` | %s | %s |\n' "$k" "${A[$k]}" "$(gnot "${SPENT[$k]:-0}")" "$(gnot "$(balance "${A[$k]}")")"
  done
  printf '\nRepo `%s`; pages: `%s:%s`, `%s:%s/-/mrs`, charterdao `%s:`.\n' "$R" "$RL" "$R" "$RL" "$R" "$DAO"
} >> "$LOG"
say "done: $N steps, $OKS OK, $EXPECTED expected rejections, $SURPRISES surprises; $(gnot $((TOT_FEE + TOT_DEP))) GNOT in txs; log: $LOG"
[ "$SURPRISES" = 0 ] || exit 2
