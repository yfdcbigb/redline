# Redline

Every DAO has a charter. On most chains it is a PDF hash. With Redline, a charter on gno.land is a live
repository. You commit to it, branch it, redline it (diff) and see blame per line. You sign an exact
commit, and other contracts can check that signature.

## Live on onyx-1

Deployed 2026-12-06 19:58–20:04 北京时间 (UTC+8). The demo ran 20:07–20:16 北京时间: 48 steps, 39 OK, 9 expected
rejections, 0 surprises. Logs with every tx: [docs/onyx-deploy-log.md](docs/onyx-deploy-log.md),
[docs/onyx-demo-log.md](docs/onyx-demo-log.md).

Base URL `https://onyx.testnets.gno.land`, realm `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0`, demo
repo `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter`. A Render path follows `:`, and `/-/` separates the repo id from
the page.

| Page | URL |
|---|---|
| Redline home (all repos, create form) | [redline/v0](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0) |
| Demo repo: branches, files, signatures, forms | [:…/charter](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter) |
| Commit graph (SVG) | [/-/graph](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/graph) |
| History of main | [/-/log](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/log) |
| File at main | [/-/blob/main/CHARTER.md](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/blob/main/CHARTER.md) |
| Blame | [/-/blame/main/CHARTER.md](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/blame/main/CHARTER.md) |
| Redline v1 → main (word-level diff) | [/-/diff/0c6066b1..main/CHARTER.md](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/diff/0c6066b1..main/CHARTER.md) |
| Merge commit of !1 | [/-/commit/3d8a23b3…](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/commit/3d8a23b365a501c3e70a5ff77656a346bff11f076dd6bd1baa721e98abf56a07) |
| Merge requests | [/-/mrs](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mrs) |
| !1 clean MR, merged after the timelock | [/-/mr/1](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mr/1) |
| !2 conflicting MR, refreshed, region resolved, merged | [/-/mr/2](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mr/2) |
| !3 open MR (merge checks, review forms) | [/-/mr/3](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mr/3) |
| charterdao: who signed which version, votes | [charterdao](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao) |
| Realm source, function forms | [v0$source](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$source), [v0$help](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help) |
| p/ packages | [pack](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack), [diff](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff), [merge3](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3), [chunk](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk), [policy](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy) |

All of these URLs returned HTTP 200 with rendered content on 2026-12-06.

### Real onyx numbers

Gas price 1 ugnot per 1000 gas, storage 100 ugnot per byte. Times are 北京时间.

| What | Height | Gas used | Fee (GNOT) | Storage | Deposit (GNOT) |
|---|---:|---:|---:|---:|---:|
| Deploy, 7 addpkg txs (5 p/, realm, charterdao) | 1665532–1665620 | 209.2M | 0.2726 | see note | 16.9390 |
| … of which `r/…/redline/v0` (8 files, 103,973 B of source) | 1665605 | 135.2M | 0.1759 | | |
| `CreateRepo` with an `allof(timelock 40, 2 of 3)` policy | 1665683 | 11.7M | 0.0153 | 7,495 B | 0.7495 |
| `Commit` v1, 123-line charter | 1665685 | 31.1M | 0.0405 | 11,644 B | 1.1644 |
| `Patch`, 1-line change on a branch | 1665710 | 15.5M | 0.0203 | 2,015 B | 0.2015 |
| `Patch`, 11 lines inserted into Article 9 | 1665698 | 17.6M | 0.0230 | 2,674 B | 0.2674 |
| `OpenMR` !1 (clean three-way merge) | 1665718 | 32.9M | 0.0428 | 3,138 B | 0.3138 |
| `Review` (approve) | 1665722 | 8.1M | 0.0106 | 207 B | 0.0207 |
| `Merge` !1 (2-parent commit) | 1665760 | 21.2M | 0.0276 | 986 B | 0.0986 |
| `charterdao.Vote` (cross-realm `HasSignedHead`) | 1665694 | 7.9M | 0.0103 | 656 B | 0.0656 |
| Whole demo, 39 broadcast txs | 1665674–1665819 | 495.4M | 0.6480 | 49,923 B | 5.0054 |

Note: onyx reports 0 B storage in the addpkg results. The deposit in the first row is the deployer's balance change
(17.2116 GNOT) minus the fees. It matches the gnodev estimate of 16.9390 GNOT to the last digit.

The timelock on onyx:

| MR | Approvals complete | Merge refused | Lock opens | Merged |
|---|---|---|---|---|
| !1 | height 1665724 | 20:10:38, height 1665725: `timelock: 33 more blocks` | block 1665758 (114 s later) | 20:12:40, height 1665760 |
| !2 | height 1665774 | 20:13:45, height 1665775: `timelock: 34 more blocks` | block 1665808 (117 s later) | 20:15:51, height 1665811 |

The lock opens 40 blocks after the MR's last change (OpenMR for !1, ResolveRegion at 1665768 for !2).
That is about 3.5 s per block. Notable txs: realm deploy `KDuCaOgU4PYS/7FS8/v/rBR6lJg6INKrpZhg7LluhWM=`, 1-line
Patch `Hv5pUDkhll7q1aPcWLNPircquS5axKINHhENB2ooQkY=`, Merge of !1 after the timelock
`/2b4KtQBXaDRcGB9ShG1A0QgAbCh8GdLkFBoMQArlBs=`.

Known limitation: `r/charterdao` starts out pointing at `<deployer>/charter`. Until the deployer calls `SetCharter`
with an existing repo (or creates that repo), its Render page panics with `redline: unknown repo`, because
`redline.Head` panics for an unknown repo id. On onyx the charter was set at height 1665681, so the live page works.
Deployed packages are immutable, so the fix goes into a future version (a `redline/v1` read that returns "" for an
unknown repo, or a charterdao that checks first). The deployed code stays as it is.

## Try it on onyx-1

You need `gnokey` (gnolang/gno v1.8.1) and two keys: you own the repo, a friend sends a change. Get onyx GNOT for
both from [faucet.gno.land](https://faucet.gno.land). With these flags each tx pays 0.1 GNOT in fees, plus a storage
deposit (see the table above).

```sh
export CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443
RL=gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
TX="-gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE"
gnokey add me; gnokey add friend          # or reuse existing keys
ME=g1...; FRIEND=g1...                    # their addresses (gnokey list)
headof() { gnokey query vm/qeval -remote $REMOTE -data "$RL.Head(\"$REPO\",\"$1\")" | sed -n 's/.*("\([0-9a-f]*\)" string).*/\1/p'; }

# 1. you: create a repo; merges need 1 approval from you or your friend (authors cannot review their own MR)
gnokey maketx call -pkgpath $RL -func CreateRepo -args notes -args "nofm:1:$ME,$FRIEND" $TX me
REPO=$ME/notes

# 2. you: first commit on main (parent "" because main is empty)
printf '# Notes\nline two\nline three\n' > notes.md
gnokey maketx call -pkgpath $RL -func Commit -args $REPO -args main -args notes.md \
  -args "$(cat notes.md)" -args "" -args "first version" $TX me

# 3. friend: branch, then Patch line 3 (Patch repo branch path from to text parentHash msg)
gnokey maketx call -pkgpath $RL -func Branch -args $REPO -args main -args friend/fix $TX friend
gnokey maketx call -pkgpath $RL -func Patch -args $REPO -args friend/fix -args notes.md \
  -args 3 -args 3 -args "line three, fixed" -args "$(headof friend/fix)" -args "fix line three" $TX friend

# 4. friend: open a merge request (returns its number, 1 for a new repo)
gnokey maketx call -pkgpath $RL -func OpenMR -args $REPO -args friend/fix -args main -args "Fix line three" $TX friend

# 5. you: review (approve) and merge
gnokey maketx call -pkgpath $RL -func Review -args $REPO -args 1 -args true -args "looks good" $TX me
gnokey maketx call -pkgpath $RL -func Merge -args $REPO -args 1 $TX me

# 6. both: sign the exact head of main; other realms can now check redline.HasSignedHead(repo, "main", addr)
gnokey maketx call -pkgpath $RL -func Sign -args $REPO -args main $TX me
gnokey maketx call -pkgpath $RL -func Sign -args $REPO -args main $TX friend
```

Then open `https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:<your address>/notes`.
Every repo and MR page also prints these commands with the right ids and links to gnoweb forms. For a long file,
`redline push` (below) computes the Patch or Commit for you. Other policies: `""` (owner only),
`unanimous:g1a,g1b`, `timelock:40:nofm:2:g1a,g1b,g1c`, `allof:<spec>|<spec>` (see `p/redline/policy`).

## Features

- Diff (Myers O(ND)), three-way merge (diff3), content-defined chunking and blame all run **inside the
  contract**. Content and history are stored in the realm, not off-chain.
- Other realms gate on `redline.HasSignedHead(repo, branch, addr)`. The included `charterdao` rejects
  a vote from anyone who signed v3 but not v4.
- Merge requests with review policies (`2 of 3 approvals`, `timelock until block N`, combined with
  `allof`), diff3 conflict regions with markers, per-region resolution, and stale-MR detection.
- A Render UI with an SVG commit graph (data URI, 2.6 KB), per-line blame, word-level redlines
  (~~old~~**new**), MR pages with policy checks, breadcrumbs, and gnokey commands (with `$CHAINID` / `$REMOTE`
  placeholders) plus gnoweb form links for every action (create, commit, patch, branch, sign, open MR, review,
  resolve, merge).
- An off-chain Go CLI: `redline push` turns a local file into one `Patch` or `Commit` tx (no 10-row
  form limit), and `redline pkgdiff` diffs two deployed package versions.

Prior art: Gitopia, a Cosmos chain, hosts git with the objects stored off-chain. Redline computes diff,
merge and blame in the contract, so other contracts can use the results.
`gno.land/p/onbloc/diff` exists in examples, but it diffs characters only; we wrote a line-level one
(SPIKES §7).

## Status (Phase 4b, 2026-12-06)

| Part | State |
|---|---|
| `p/…/redline/pack`: varint records | done, 3 tests |
| `p/…/redline/diff`: Myers, Hunks, Unified, Offset | done, 9 tests |
| `p/…/redline/merge3`: diff3 with conflicts | done, 4 tests (15 table cases + 75 property checks) |
| `p/…/redline/chunk`: content-defined chunks, canonical `Resplit`, `MatchEnds`, 35-byte manifest entries | done, 8 tests |
| `p/…/redline/policy`: OwnerOnly / NOfM / Unanimous / Timelock (blocks or seconds) / AllOf / Parse | done, 7 tests |
| `r/…/redline/v0`: repos namespaced `<creator>/<name>`, Commit / Patch / Branch / Sign / SetPolicy, merge requests (OpenMR / Review / Resolve / ResolveRegion / Refresh / Close / Merge), reads, word-level redline (`words.gno`), Render routes: home, namespace, repo, graph, blob, blame, log, commit, diff, MR list, MR detail | done, 34 tests, full demo on local gnodev |
| `r/…/charterdao`: propose/vote only with a signature on the current charter head; re-sign after every amendment; Render shows who signed which version | done, 3 tests |
| `cmd/redline` (Go): `push`, `pkgdiff`, Go port of `p/redline/diff` with a golden test against the Gno output | done, 23 tests, `go vet` clean |
| onyx deployment | **live on onyx-1** (see [Live on onyx-1](#live-on-onyx-1)): 7 packages deployed and the full demo run with [scripts/onyx](scripts/onyx/README.md) `deploy.sh` and `demo.sh` |

**`gno test`: 68/68 project tests pass; `go test`: 23/23. `gno lint`, `gno fmt -diff`, `go vet`, `gofmt`: clean.**
There are 7,073 lines of Gno in `p/` and `r/` and 2,216 lines of Go in `cmd/redline`.

Measured on a fresh local chain (gno v1.8.1, the onyx-1 release) with `scripts/demo-local.sh`. Before = Day 1 (`ccf3796`),
after = Phase 2 (`d914802`). Full table and profiling: [SPIKES.md, "Phase 2 optimization"](SPIKES.md).

| What | Gas before | Gas after | Storage before | Storage after |
|---|---:|---:|---:|---:|
| Commit a 120-line charter | 246.5M | 37.3M | 60,705 B | 18,700 B |
| Commit a 1-line amendment | 355.9M | **18.1M** (−95%) | 12,951 B | **2,220 B** (−83%) |
| Commit a 4-line amendment | 355.6M | 37.9M | 25,087 B | 6,062 B |
| `OpenMR` (clean three-way merge, diff3 cached) | n/a | 38.4M | n/a | 3,050 B |
| `Review` | n/a | 8.6M | n/a | 205 B |
| `Merge` (clean, 2-parent commit, 0 new chunks) | n/a | 22.1M | n/a | 894 B |
| `charterdao.Vote` (cross-realm `HasSignedHead`) | 6.1M | 6.7M | 173 B | 173 B |

On onyx (1 ugnot per 1000 gas, 100 ugnot per byte) a 1-line amendment now costs 0.018 GNOT in gas
plus 0.222 GNOT locked. On Day 1 it was 0.356 + 1.295 GNOT.

Phase 3 full demo (`scripts/demo-full.sh`, [docs/demo-full-run.txt](docs/demo-full-run.txt)): an
11-line amendment sent by `redline push` as one `Patch` costs 17.5M gas and 2,389 B. `Refresh` of a stale MR
costs 34.1M gas. The heaviest Render pages are blame (46.2M gas, 12.5 KB) and a v1..v5 diff (43.9M gas,
4.9 KB), both under 2% of the 3,000M query cap. Per-tx and per-page tables: [SPIKES.md, "Phase 3"](SPIKES.md).
The charterdao page costs the most: 95.5M gas (3.2% of the cap), because it looks up about 15 version numbers
and embeds a cross-realm diff ([SPIKES.md, "Phase 4a"](SPIKES.md)).

Timelock, Phase 4a: with a 40-block lock, Merge of an MR that already has both approvals is refused with
`redline: cannot merge !1 yet: timelock: 33 more blocks (policy …)`. The demo polls the block height and merges at
block 84, after the lock opens at block 83. On onyx-1 (3.7 s per block) that is about 2.5 minutes.

Design, routes and exact Render strings: [docs/design.md](docs/design.md).
Render output captured from the live realm, including a merge request with diff3 conflict markers:
[docs/render-samples/](docs/render-samples/).

## Layout

```
p/redline/{pack,diff,merge3,chunk,policy}  pure packages   gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/...
r/redline/v0                               the realm       gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
r/charterdao                               demo consumer   gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao
spikes/                                    measurement code, Day 1 and Phase 2 r/store2 (not deployed)
cmd/redline                                off-chain Go CLI: push, pkgdiff (stdlib only)
examples/charter.md                        sample charter of a fictional community DAO (123 lines)
scripts/demo-full.sh                       Phase 3 full demo: push, sign, vote, MRs, conflict, re-sign, captures
scripts/demo-local.sh                      Phase 1/2 end-to-end txs against gnodev (prints gas and storage per tx)
scripts/qrender.py, scripts/rendergas.sh   Render output via vm/qrender; Render gas via MsgRun minus a baseline
scripts/onyx/{deploy,demo}.sh              deploy to onyx-1 (lint, simulate, addpkg, wait until live) and run the demo there
scripts/spike-store2.sh                    storage-layout spike (avl vs map vs buckets vs slice)
```

## Run locally

Needs gno, gnokey and gnodev from gnolang/gno **v1.8.1**, with `GNOROOT` pointing at that checkout.

```sh
# tests: name the package dirs explicitly (on Windows, ./... wandered into GNOROOT)
gno test ./p/... ./r/...

# local chain + gnoweb at http://127.0.0.1:8888/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
gnodev local -no-watch -paths gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0,gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao .

# import gnodev's public devtest key into a project-local keybase, then run the demo txs
gnokey add -recover -home .tools/gnohome devtest   # mnemonic: gno.land/pkg/integration/node_testing.go
# the merge-request part also needs a throwaway second key (devtest funds it)
gnokey add -home .tools/gnohome -nobackup bob
bash scripts/demo-local.sh
```

### Full demo (Phase 3)

`scripts/demo-full.sh` runs the whole story on a fresh gnodev. It uses the charter in `examples/charter.md`
and three keys: devtest, bob and carol. Steps: create a repo with an `allof(timelock 40 blocks, 2 of 3
reviewers)` policy (`TL=40`), commit v1 with `redline push`, everyone signs, a charterdao vote, then an 11-line
amendment (push picks `Patch`). Stale signatures block proposals and votes until members re-sign. Next come two
branches, a clean MR and an MR that conflicts with main, and a self-review that is rejected. With both approvals
in, the timelock refuses the merge. The script polls the block height (it sends 1ugnot txs if gnodev makes no
empty blocks) and merges once the lock opens. After that: `Refresh`, `ResolveRegion` (which restarts the timelock,
so there is a second refusal and wait), a second merge and a re-sign. One MR is left open for the list
page. It prints gas and storage for every tx, writes `docs/render-samples/*.md` and gnoweb HTML into
`docs/render-samples/html/`, and ends with a table of Render gas and bytes for each page.

```sh
gnokey add -home .tools/gnohome -nobackup carol          # once, besides devtest and bob
go -C cmd/redline build -o ../../.tools/redline.exe .     # the CLI the demo uses for pushes
# start gnodev as above, then:
bash scripts/demo-full.sh | tee docs/demo-full-run.txt
```

### Deploy to onyx-1 and run the demo there

`scripts/onyx/deploy.sh` deploys the five p/ packages, then `r/redline/v0`, then `r/charterdao`, each after
`gno lint`. It sizes gas by simulation and waits until each package passes onyx's automatic review. `scripts/onyx/demo.sh`
creates and funds throwaway keys and runs the full story, including the timelock refusal and 9 expected
rejections. Both log every tx (hash, height, gas, storage, 北京时间 timestamps). Estimated total for the deploy key:
about 28.8 GNOT, of which about 22.9 is spent (deploy 17.26, demo 5.67). Details, options and the gnodev dry run:
[scripts/onyx/README.md](scripts/onyx/README.md).

```sh
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file bash scripts/onyx/deploy.sh
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file \
  DEMOHOME=/path/to/new/demo-keybase DEMOPW='some-throwaway-password' bash scripts/onyx/demo.sh
```

### CLI

```sh
# send a local file to a branch: prints the plan and the exact gnokey command (dry run by default)
redline push -remote 127.0.0.1:26657 -repo <creator>/charter -path CHARTER.md -key devtest   -home .tools/gnohome -msg "amend article 9" [-broadcast] CHARTER.md

# diff two deployed package versions (read-only vm/qfile queries), see gnolang/gno#6455
redline pkgdiff -remote https://rpc.onyx.testnets.gno.land:443 gno.land/p/<ns>/foo/v0 gno.land/p/<ns>/foo/v1
```

`push` diffs the file against the branch head with the same Myers algorithm as the realm. One changed
region becomes a `Patch`; several regions or a new file become a `Commit`. It then re-reads the result to
verify it. `pkgdiff` pairs files by name, prints unified hunks and ends with a summary line (files
added/removed/changed, +/- lines). It exists because there is no way on chain to see what changed between
two package versions ([gnolang/gno#6455](https://github.com/gnolang/gno/issues/6455)). Flags, details and
sample outputs: [cmd/redline/README.md](cmd/redline/README.md), [docs/push-local.txt](docs/push-local.txt),
[docs/pkgdiff-local.txt](docs/pkgdiff-local.txt), [docs/pkgdiff-onyx.txt](docs/pkgdiff-onyx.txt).

**Windows note.** v1.8.1 `gno test` fails on Windows for packages with external imports
(`bad pkg path "gno.land\\p\\..."`), and a second nil-pointer bug hides type-check errors. `scripts/build-gno-windows.sh` builds a
patched CLI into `.tools/gno.exe` from the same source with `go build -overlay`, leaving the checkout
untouched. The overlay is two one-line fixes, plus deps resolved from `$GNOROOT/examples`. See SPIKES.md "Tooling blocker".

## License

MIT, see [LICENSE](LICENSE).
