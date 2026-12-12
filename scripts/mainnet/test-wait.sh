#!/usr/bin/env bash
# Offline test of the wait/poll phase of scripts/mainnet/deploy.sh
# (scripts/mainnet/waitlib.sh) against a fake chain: no node, no keys, no tx.
# gnodev enables a package in the addpkg tx itself, so the inert flow of
# mainnet (parked -> gpao review -> 1 h hold -> enabled, dependents pending
# until their imports are live) can only be exercised this way.
# A fake clock advances POLL seconds per poll; each scenario runs in a subshell.
#   bash scripts/mainnet/test-wait.sh
set -u -o pipefail
cd "$(dirname "$0")/../.."
NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
CHAINID=fake LOGSUFFIX=-test
T=$(mktemp -d)
LOG=$T/log.md STATUS_FILE=$T/status.md
now() { echo "2026-12-13 00:00:00"; }
say() { :; }
die() { echo "DIE: $*" >> "$T/out"; printf '\n**Stopped: %s**\n' "$*" >> "$LOG"; exit 1; }
. scripts/mainnet/common.sh
. scripts/mainnet/waitlib.sh

# fake chain: LIVE_AT[name]=poll round at which the package is enabled
# (empty = never), GPAS_TXT[name]=gpas status while parked (up to poll
# GPAS_UNTIL[name] if set, then "in review queue"), ABSENT=names never submitted
ROUND=1; FAKE_T=1000000
epoch() { echo "$FAKE_T"; }
poll_sleep() { ROUND=$((ROUND + 1)); FAKE_T=$((FAKE_T + POLL)); }
submit_epoch() { echo 1000000; }
storage_of() { printf '1234\t123400\n'; }
declare -A LIVE_AT GPAS_TXT GPAS_UNTIL
ABSENT=""
name_of() { local p=$1; echo "${p##*/}"; }
pkg_state() {
  local n; n=$(name_of "$1")
  [[ " $ABSENT " == *" $n "* ]] && { printf 'absent\t\t\t\t\n'; return; }
  if [ -n "${LIVE_AT[$n]:-}" ] && [ "$ROUND" -ge "${LIVE_AT[$n]}" ]; then printf 'live\t%s\t100\t1ugnot\t\n' "$NS"
  else printf 'inert\t%s\t100\t1ugnot\twaiting for a package approver to enable it\n' "$NS"; fi
}
gpas_line() {
  local n m; n=$(name_of "$1"); m=$(pkg_state "$1")
  [ "${m%%$'\t'*}" = live ] && { echo "passed|2026-12-12T17:00:00Z|"; return; }
  if [ -n "${GPAS_UNTIL[$n]:-}" ] && [ "$ROUND" -gt "${GPAS_UNTIL[$n]}" ]; then echo "in review queue||"; return; fi
  echo "${GPAS_TXT[$n]:-in review queue}||"
}
pipeline() { # level L enabled at poll 1 + 3*(L+1): one level per ~1 h at POLL=1200
  LIVE_AT=([pack]=4 [diff]=4 [policy]=4 [merge3]=7 [chunk]=7 [v0]=10 [v1]=13 [signgate]=13)
}

PASS=0 FAIL=0
check() { # check <name> <expected exit> <grep pattern in output+log or ""> <scenario body>
  local name=$1 want=$2 pat=$3 body=$4 rc
  : > "$T/out"; : > "$LOG"; rm -f "$STATUS_FILE"
  ( POLL=1200; WAIT_TIMEOUT=${WT:-21600}; eval "$body"; wait_all; echo "rounds=$WAIT_ROUNDS" >> "$T/out" ) >> "$T/out" 2>&1
  rc=$?
  if [ "$rc" = "$want" ] && { [ -z "$pat" ] || grep -qE -- "$pat" "$T/out" "$LOG"; }; then
    PASS=$((PASS + 1)); echo "ok   $name"
  else
    FAIL=$((FAIL + 1)); echo "FAIL $name (exit $rc, want $want, pattern '$pat')"; sed 's/^/     /' "$T/out" | tail -5
  fi
}

check "pipeline: 4 levels enabled one after another, all live at poll 13" 0 "rounds=13" \
  'pipeline'
check "pipeline: one live row per package in the log" 0 "" \
  'pipeline; trap "[ \$(grep -c \"| live\" $LOG) = 8 ] || exit 7" EXIT'
check "status table written with all 8 packages" 0 "" \
  'pipeline; trap "[ \$(grep -c \"| live |\" $STATUS_FILE) = 8 ] || exit 7" EXIT'
check "dependent shows a failure while its import is parked: keeps waiting" 0 "rounds=13" \
  'pipeline; GPAS_TXT=([v0]="type check failed: import not live" [merge3]="error: import pending"); GPAS_UNTIL=([v0]=7 [merge3]=4)'
check "old failure text lingers 1 poll after the import is live (within REJECT_GRACE): keeps waiting" 0 "rounds=13" \
  'pipeline; GPAS_TXT=([merge3]="type check failed: unknown import"); GPAS_UNTIL=([merge3]=5)'
check "failure text 3 polls after the imports are live (past REJECT_GRACE): stops" 1 "merge3 failed review" \
  'pipeline; LIVE_AT[merge3]=""; GPAS_TXT=([merge3]="type check failed: unknown import")'
check "rejected with all imports live (diff: does not compile): stops, nothing resent" 1 "diff failed review while all its imports are live" \
  'pipeline; LIVE_AT[diff]=""; GPAS_TXT=([diff]="does not compile")'
check "rejection of a level-2 package after its imports went live: stops" 1 "v0 failed review" \
  'pipeline; LIVE_AT[v0]=""; GPAS_TXT=([v0]="type check failed")'
check "a package never enabled: timeout after WAIT_TIMEOUT, re-run STEPS=wait" 1 "not all packages live after" \
  'pipeline; LIVE_AT[signgate]=""'
check "short timeout (1 poll) while everything is parked" 1 "not all packages live after 1200s" \
  'pipeline; WAIT_TIMEOUT=1200'
check "a package never submitted: stops and asks for STEPS=submit" 1 "run STEPS=submit first" \
  'pipeline; ABSENT="signgate"'
check "resume: level 0 live before this run is not logged again" 0 "" \
  'pipeline; LIVE_AT[pack]=1; LIVE_AT[diff]=1; LIVE_AT[policy]=1; WAIT_LIVE_BEFORE="p/redline/pack p/redline/diff p/redline/policy"; trap "[ \$(grep -c \"| live\" $LOG) = 5 ] || exit 7" EXIT'
check "already all live: returns after the first poll" 0 "rounds=1" \
  'for k in pack diff policy merge3 chunk v0 v1 signgate; do LIVE_AT[$k]=1; done'

rm -rf "$T"
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
