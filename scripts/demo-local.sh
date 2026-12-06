#!/usr/bin/env bash
# Redline local demo against a running gnodev (see README "Run locally").
# Signs with gnodev's public `devtest` key from the project-local keybase
# .tools/gnohome (never the deploy key). The merge-request section also
# uses `bob`, a throwaway local key (create it once with
# `gnokey add bob -home .tools/gnohome -nobackup`); devtest funds it.
# Prints GAS USED / STORAGE DELTA for every transaction.
set -u
cd "$(dirname "$0")/.."
H="$(cygpath -w "$PWD/.tools/gnohome" 2>/dev/null || echo "$PWD/.tools/gnohome")"
NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
RL=gno.land/r/$NS/redline/v0
DAO=gno.land/r/$NS/charterdao
REMOTE=${REMOTE:-127.0.0.1:26657}

call() { # call <pkg> <func> [args...]
  local pkg=$1 fn=$2; shift 2
  local a=(); for x in "$@"; do a+=(-args "$x"); done
  echo "== $fn (${KEY:-devtest}) $(printf '%s ' "${@:1:2}" | head -c 60)" >&2
  echo "" | gnokey maketx call -home "$H" -insecure-password-stdin -pkgpath "$pkg" -func "$fn" "${a[@]}" \
    -gas-fee 3000000ugnot -gas-wanted 3000000000 -chainid dev -remote "$REMOTE" "${KEY:-devtest}" 2>&1 |
    grep -E '^\(|GAS USED|STORAGE DELTA|Data:' >&2
}
result() { # like call, but prints the returned string value on stdout
  local pkg=$1 fn=$2; shift 2
  local a=(); for x in "$@"; do a+=(-args "$x"); done
  local out; out=$(echo "" | gnokey maketx call -home "$H" -insecure-password-stdin -pkgpath "$pkg" -func "$fn" "${a[@]}" \
    -gas-fee 3000000ugnot -gas-wanted 3000000000 -chainid dev -remote "$REMOTE" "${KEY:-devtest}" 2>&1)
  echo "== $fn (${KEY:-devtest})" >&2; echo "$out" | grep -E 'GAS USED|STORAGE DELTA|Data:' >&2
  echo "$out" | sed -n 's/^("\(.*\)" string)$/\1/p'
}

charter() { # charter <amend-line-number> <amend-text> ... (120 lines)
  local i
  for i in $(seq 1 120); do
    local t="Article $i. The members of the Example Cooperative agree that clause $((i*7)) applies to every working group."
    local j=1
    while [ $j -lt $# ]; do
      if [ "${!j}" = "$i" ]; then k=$((j+1)); t="${!k}"; fi
      j=$((j+2))
    done
    echo "$t"
  done
}

# repo ids are "<creator>/<name>" (Phase 2 B): devtest's charter
R=$(result $RL CreateRepo charter "")
echo "REPO=$R"
V1=$(result $RL Commit "$R" main CHARTER.md "$(charter)" "" "v1: initial charter (120 lines)")
V2=$(result $RL Commit "$R" main CHARTER.md "$(charter 4 'Article 4. Amended: quorum is 2/3 of members.')" "$V1" "v2: amend article 4")
V3=$(result $RL Commit "$R" main CHARTER.md "$(charter 4 'Article 4. Amended: quorum is 2/3 of members.' 20 'Article 20. New.' 50 'Article 50. New.' 80 'Article 80. New.' 110 'Article 110. New.')" "$V2" "v3: amend 4 more articles")
call $RL Branch "$R" main alice/fees
call $RL Sign "$R" main
call $DAO Propose "Adopt the 2027 budget"
call $DAO Vote 1 true
echo "V1=$V1"; echo "V2=$V2"; echo "V3=$V3"

# ---- merge requests (Phase 2 C) --------------------------------------------
BOB=$(gnokey list -home "$H" 2>/dev/null | grep -o "bob (local) - addr: g1[0-9a-z]*" | sed "s/.* //")
if [ -z "$BOB" ]; then echo "no local key 'bob': skipping merge requests" >&2; exit 0; fi
echo "" | gnokey maketx send -home "$H" -insecure-password-stdin -send 100000000ugnot -to "$BOB" \
  -gas-fee 1000000ugnot -gas-wanted 20000000 -chainid dev -remote "$REMOTE" devtest >/dev/null 2>&1
E3=(4 'Article 4. Amended: quorum is 2/3 of members.' 20 'Article 20. New.' 50 'Article 50. New.' 80 'Article 80. New.' 110 'Article 110. New.')
# 1) clean three-way merge: bob edits article 60 on his branch, main edits article 100
KEY=bob call $RL Branch "$R" main bob/fees
B1=$(KEY=bob result $RL Commit "$R" bob/fees CHARTER.md "$(charter "${E3[@]}" 60 'Article 60. Fees are 1% of turnover.')" "$V3" "bob: set fees")
V4=$(result $RL Commit "$R" main CHARTER.md "$(charter "${E3[@]}" 100 'Article 100. Meetings are monthly.')" "$V3" "v4: monthly meetings")
KEY=bob call $RL OpenMR "$R" bob/fees main "Set fees (article 60)"
call $RL Review "$R" 1 true "fees look right"
M1=$(result $RL Merge "$R" 1)
# 2) conflict: both sides rewrite article 4; bob resolves, devtest approves and merges
E4=("${E3[@]:2}" 60 'Article 60. Fees are 1% of turnover.' 100 'Article 100. Meetings are monthly.')
KEY=bob call $RL Branch "$R" main bob/quorum
KEY=bob result $RL Commit "$R" bob/quorum CHARTER.md "$(charter "${E4[@]}" 4 'Article 4. Amended: quorum is 1/2 of members.')" "$M1" "bob: quorum 1/2" >/dev/null
V5=$(result $RL Commit "$R" main CHARTER.md "$(charter "${E4[@]}" 4 'Article 4. Amended: quorum is 3/4 of members.')" "$M1" "v5: quorum 3/4")
KEY=bob call $RL OpenMR "$R" bob/quorum main "Quorum 1/2 (article 4)"
KEY=bob call $RL Resolve "$R" 2 CHARTER.md "$(charter "${E4[@]}" 4 'Article 4. Amended: quorum is 3/5 of members.')"
call $RL Review "$R" 2 true "3/5 is the compromise"
M2=$(result $RL Merge "$R" 2)
echo "B1=$B1"; echo "V4=$V4"; echo "M1=$M1"; echo "V5=$V5"; echo "M2=$M2"
