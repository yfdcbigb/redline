#!/usr/bin/env bash
# Redline Phase 3 end-to-end demo against a fresh local gnodev:
#   create -> commit (redline push) -> sign -> DAO vote -> 11-line amendment
#   (push picks Patch) -> branches -> clean MR + conflicting MR -> reviews
#   under a 2-of-3 + timelock policy -> Merge refused by the timelock with
#   every approval in -> wait (poll the block height) -> merge -> stale
#   signatures block votes -> re-sign -> ResolveRegion -> merge.
# Captures Render output (docs/render-samples/*.md) and gnoweb HTML
# (docs/render-samples/html/*.html) along the way, and prints GAS USED /
# STORAGE DELTA for every tx (tee it into docs/demo-full-run.txt).
#
# Needs: gnodev running (README "Run locally"), .tools/redline.exe
# (go -C cmd/redline build -o ../../.tools/redline.exe .), and three keys in
# the project-local keybase .tools/gnohome: devtest (gnodev's public key),
# plus throwaway bob and carol (gnokey add -home .tools/gnohome -nobackup X).
# TL (default 40) is the timelock in blocks. gnodev makes a block per tx
# unless started with -empty-blocks; the wait sends 1ugnot txs if the
# height stalls.
set -u
cd "$(dirname "$0")/.."
H="$(cygpath -w "$PWD/.tools/gnohome" 2>/dev/null || echo "$PWD/.tools/gnohome")"
NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
RL=gno.land/r/$NS/redline/v0
DAO=gno.land/r/$NS/charterdao
REMOTE=${REMOTE:-127.0.0.1:26657}
WEB=${WEB:-http://127.0.0.1:8888}
RLX=${RLX:-.tools/redline.exe}
OUT=docs/render-samples
W=.tools/demo
rm -rf "$W"; mkdir -p "$OUT/html" "$W"

addr() { gnokey list -home "$H" 2>/dev/null | grep -o "$1 (local) - addr: g1[0-9a-z]*" | sed "s/.* //"; }
DEVTEST=$(addr devtest); BOB=$(addr bob); CAROL=$(addr carol)
[ -n "$BOB" ] && [ -n "$CAROL" ] || { echo "need local keys bob and carol" >&2; exit 1; }
R=$DEVTEST/charter

tx() { # tx <key> <func> [args...]: call the redline realm (or $PKG)
  local key=$1 fn=$2; shift 2
  local a=(); for x in "$@"; do a+=(-args "$x"); done
  local out; out=$(echo "" | gnokey maketx call -home "$H" -insecure-password-stdin -pkgpath "${PKG:-$RL}" -func "$fn" "${a[@]}" \
    -gas-fee 3000000ugnot -gas-wanted 3000000000 -chainid dev -remote "$REMOTE" "$key" 2>&1)
  local rc=$?
  local first; first=$(printf '%s' "${1:-}" | head -c 40)
  if [ $rc -eq 0 ] && echo "$out" | grep -q "GAS USED"; then
    echo "== $fn ($key) $first | $(echo "$out" | grep -E 'GAS USED|STORAGE DELTA' | tr -s ' ' | tr '\n' ' ')"
    echo "$out" | sed -n 's/^(\(.*\))$/   -> \1/p' | head -c 300; echo
    return 0
  fi
  echo "== $fn ($key) $first | REJECTED: $(echo "$out" | grep -oE '(redline|charterdao): [^"]*' | head -1)"
  return 1
}
push() { # push <key> <branch> <file> <msg>
  echo "== redline push ($1) $2: $4"
  "$RLX" push -remote "$REMOTE" -home "$H" -key "$1" -repo "$R" -branch "$2" -path CHARTER.md -msg "$4" -broadcast "$3" 2>&1 |
    grep -E 'mode |GAS USED|STORAGE DELTA|verified|no changes|rror' | sed 's/^/   /'
}
cap() { # cap <name> <render path>: markdown + bytes; html if <name> is in HTML list
  python scripts/qrender.py "$REMOTE" "${CPKG:-$RL}" "$2" > "$OUT/$1.md"
  echo "   captured $OUT/$1.md ($(wc -c < "$OUT/$1.md") bytes)"
  case " $HTML " in *" $1 "*)
    # gnoweb serves gno.land/r/x as /r/x (the domain prefix is a 404)
    curl -sf "$WEB/$(echo "${CPKG:-$RL}" | sed "s#^gno.land/##"):$2" -o "$OUT/html/$1.html" ||
      echo "   WARNING: gnoweb returned an error for $1" >&2
    echo "   captured $OUT/html/$1.html ($(wc -c < "$OUT/html/$1.html") bytes)";;
  esac
}
HTML="home repo graph blame diff commit mr-conflict mr-clean charterdao"
edit() { # edit <in> <out> <sed-expr>...
  local in=$1 out=$2; shift 2; local e=(); for x in "$@"; do e+=(-e "$x"); done
  sed "${e[@]}" "$in" > "$out"
}
bump() { echo "" | gnokey maketx send -home "$H" -insecure-password-stdin -send 1ugnot -to "$BOB" \
  -gas-fee 1000000ugnot -gas-wanted 20000000 -chainid dev -remote "$REMOTE" devtest >/dev/null 2>&1; }
height() { curl -s "http://${REMOTE#http://}/status" | python -c "import sys,json; print(json.load(sys.stdin)['result']['sync_info']['latest_block_height'])"; }
unlock_at() { # unlock_at <mr>: the block the timelock opens at, from the MR page ("until block N")
  python scripts/qrender.py "$REMOTE" "$RL" "$R/-/mr/$1" | grep -oE 'until block [0-9]+' | head -1 | grep -oE '[0-9]+'
}
wait_unlock() { # wait_unlock <mr>: poll the height until the timelock has run out
  local at h last=0 still=0; at=$(unlock_at "$1")
  [ -n "$at" ] || { echo "   timelock of !$1 already open"; return 0; }
  echo "   waiting for block $at (now $(height)) ..."
  while h=$(height); [ "$h" -lt "$at" ]; do
    if [ "$h" = "$last" ]; then still=$((still + 1)); else still=0; last=$h; fi
    [ $still -ge 3 ] && bump
    sleep 1
  done
  echo "   height $h: timelock of !$1 open"
}

for k in "$BOB" "$CAROL"; do
  echo "" | gnokey maketx send -home "$H" -insecure-password-stdin -send 200000000ugnot -to "$k" \
    -gas-fee 1000000ugnot -gas-wanted 20000000 -chainid dev -remote "$REMOTE" devtest >/dev/null 2>&1
done
echo "devtest=$DEVTEST bob=$BOB carol=$CAROL repo=$R"

echo; echo "### 1. create, first version, signatures, a DAO vote"
TL=${TL:-40}
SPEC="allof:timelock:$TL:nofm:2:$DEVTEST,$BOB,$CAROL"
tx devtest CreateRepo charter "$SPEC"
cp examples/charter.md "$W/v1.md"
push devtest main "$W/v1.md" "v1: charter of the Lanternwick Commons"
for k in devtest bob carol; do tx $k Sign "$R" main; done
PKG=$DAO tx devtest Propose "Buy a cider press for the autumn harvest"
PKG=$DAO tx bob Vote 1 true
PKG=$DAO tx carol Vote 1 true

echo; echo "### 2. owner amendment: 11 new lines in Article 9 (push picks Patch)"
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
push devtest main "$W/v2.md" "v2: add the repair café (Article 9.6-9.16)"
PKG=$DAO tx devtest Propose "Open the repair café in April" || true
tx devtest Sign "$R" main
PKG=$DAO tx devtest Propose "Open the repair café in April"
PKG=$DAO tx bob Vote 2 true || true     # rejected: bob signed v1, head is v2
tx bob Sign "$R" main
PKG=$DAO tx bob Vote 2 true

echo; echo "### 3. two branches and a conflicting change on main"
tx carol Branch "$R" main carol/fees
edit "$W/v2.md" "$W/carol.md" 's/^2.6 The annual contribution is 12 tokens, payable in January\./2.6 The annual contribution is 10 tokens, payable in January or in two halves./'
push carol carol/fees "$W/carol.md" "carol: lower the contribution to 10 tokens"
tx bob Branch "$R" main bob/quorum
edit "$W/v2.md" "$W/bob.md" 's/^6.4 Quorum is one third of members/6.4 Quorum is one quarter of members/'
push bob bob/quorum "$W/bob.md" "bob: quorum one quarter"
edit "$W/v2.md" "$W/v3.md" 's/^6.4 Quorum is one third of members/6.4 Quorum is two fifths of members/'
push devtest main "$W/v3.md" "v3: quorum two fifths"

echo; echo "### 4. merge requests under allof(timelock $TL blocks, 2 of 3 reviewers)"
tx carol OpenMR "$R" carol/fees main "Lower the annual contribution to 10 tokens"
tx bob OpenMR "$R" bob/quorum main "Quorum of one quarter"
cap mr-clean "$R/-/mr/1"
cap mr-conflict "$R/-/mr/2"
tx carol Review "$R" 1 true "fine by me" || true   # rejected: carol is the author
tx bob Review "$R" 1 true "affordable for students"
cap mr-pending "$R/-/mr/1"
tx devtest Review "$R" 1 true "approved by the stewards"
echo "   !1 has 2 of 2 approvals at height $(height); the timelock opens at block $(unlock_at 1)"
cap mr-timelocked "$R/-/mr/1"
tx devtest Merge "$R" 1 || true   # rejected: approvals are in, but the timelock has not run out
wait_unlock 1
tx devtest Merge "$R" 1
CPKG=$DAO cap charterdao-after-merge ""
PKG=$DAO tx carol Vote 2 false || true   # rejected: carol signed v1
tx carol Sign "$R" main
PKG=$DAO tx carol Vote 2 false

echo; echo "### 5. the conflict: refresh after main moved, resolve the region, review, merge"
tx bob Review "$R" 2 true "x" || true    # rejected: MR is stale (main moved); call Refresh first
tx bob Refresh "$R" 2
python scripts/qrender.py "$REMOTE" "$RL" "$R/-/mr/2" > "$W/mr2.md"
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
echo "   region text: $(wc -l < "$W/region.txt") lines"
tx bob ResolveRegion "$R" 2 CHARTER.md "$(cat "$W/region.txt")"
cap mr-resolved "$R/-/mr/2"
tx devtest Review "$R" 2 true "three tenths is the compromise"
tx carol Review "$R" 2 true "agreed"
tx devtest Merge "$R" 2 || true   # rejected: ResolveRegion restarted the timelock
wait_unlock 2
tx devtest Merge "$R" 2
tx devtest Sign "$R" main

echo; echo "### 6. leave one open MR for the list page"
tx carol Branch "$R" main carol/pantry
python - "$REMOTE" "$RL" "$R" "$W/pantry.md" <<'PY'
import sys, json, base64, urllib.request
remote, rl, repo, dst = sys.argv[1:]
q = (rl + '.Read("' + repo + '","main","CHARTER.md")').encode()
body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "abci_query",
                   "params": {"path": "vm/qeval_json", "data": base64.b64encode(q).decode()}}).encode()
res = json.load(urllib.request.urlopen("http://" + remote, body))["result"]["response"]["ResponseBase"]
text = json.loads(base64.b64decode(res["Data"]))["results"][0]["V"]["value"]
text = text.replace("1.4 Surplus produce is given to the Lanternwick food pantry every Saturday.",
                    "1.4 Surplus produce is given to the Lanternwick food pantry every Saturday and Wednesday.")
open(dst, "w", encoding="utf-8", newline="\n").write(text)
PY
push carol carol/pantry "$W/pantry.md" "carol: pantry twice a week"
tx carol OpenMR "$R" carol/pantry main "Pantry deliveries twice a week"

echo; echo "### 7. captures"
V1=$(gnokey query vm/qeval -remote "$REMOTE" -data "$RL.Log(\"$R\",\"main\",50)" 2>/dev/null | grep -oE '1 [0-9a-f]{64}' | tail -1 | cut -d' ' -f2)
V2=$(gnokey query vm/qeval -remote "$REMOTE" -data "$RL.Log(\"$R\",\"main\",50)" 2>/dev/null | grep -oE '2 [0-9a-f]{64}' | tail -1 | cut -d' ' -f2)
HEAD=$(gnokey query vm/qeval -remote "$REMOTE" -data "$RL.Head(\"$R\",\"main\")" 2>/dev/null | grep -oE '[0-9a-f]{64}' | head -1)
cap home ""
cap namespace "$DEVTEST"
cap repo "$R"
cap graph "$R/-/graph"
cap blob "$R/-/blob/main/CHARTER.md"
cap blame "$R/-/blame/main/CHARTER.md"
cap log "$R/-/log"
cap commit "$R/-/commit/$V2"
cap commit-merge "$R/-/commit/$HEAD"
cap diff "$R/-/diff/${V1:0:8}..main/CHARTER.md"
cap mrs "$R/-/mrs"
cap mr-merged "$R/-/mr/1"
CPKG=$DAO cap charterdao ""
echo "V1=$V1"; echo "V2=$V2"; echo "HEAD=$HEAD"

echo; echo "### 8. Render query gas (MsgRun calling Render, minus an empty-run baseline)"
echo "charterdao:"
PKG=$DAO bash scripts/rendergas.sh ""
echo "redline:"
bash scripts/rendergas.sh "" "$R" "$R/-/graph" "$R/-/blob/main/CHARTER.md" "$R/-/blame/main/CHARTER.md"   "$R/-/log" "$R/-/commit/$HEAD" "$R/-/diff/${V1:0:8}..main/CHARTER.md" "$R/-/mrs" "$R/-/mr/1" "$R/-/mr/2" "$R/-/mr/3"
