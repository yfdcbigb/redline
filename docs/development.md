# Redline: development notes

Detail moved out of the README: repository layout, how to run everything locally, the onyx scripts, and
how the gas numbers came down during development. Measured numbers come from `gno test -v`, from real
transactions on a local gnodev (gno v1.8.1, the release onyx-1 runs) and from the onyx logs.

## Layout

```
p/redline/{pack,diff,merge3,chunk,policy}  pure packages   gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/...
r/redline/v0                               the realm       gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
r/charterdao                               demo consumer   gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao
spikes/                                    measurement code from day 1 and the storage-layout spike (not deployed)
cmd/redline                                off-chain Go CLI: push, pkgdiff (stdlib only)
examples/charter.md                        sample charter of a fictional community DAO (123 lines)
scripts/demo-full.sh                       full local demo: push, sign, vote, MRs, conflict, timelock, re-sign, captures
scripts/demo-local.sh                      first end-to-end txs against gnodev (prints gas and storage per tx)
scripts/qrender.py, scripts/rendergas.sh   Render output via vm/qrender; Render gas via MsgRun minus a baseline
scripts/onyx/{deploy,demo}.sh              deploy to onyx-1 (lint, simulate, addpkg, wait until live) and run the demo there
scripts/spike-store2.sh                    storage-layout spike (avl vs map vs buckets vs slice)
```

## Run locally

Needs gno, gnokey and gnodev from gnolang/gno **v1.8.1**, with `GNOROOT` pointing at that checkout.

```sh
# tests: one package at a time (on Windows, ./... wandered into GNOROOT)
for p in p/redline/pack p/redline/diff p/redline/merge3 p/redline/chunk p/redline/policy r/redline/v0 r/charterdao; do
  gno test ./$p
done
(cd cmd/redline && go test ./...)

# local chain + gnoweb at http://127.0.0.1:8888/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
gnodev local -no-watch -paths gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0,gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao .

# import gnodev's public devtest key into a project-local keybase, then run the demo txs
gnokey add -recover -home .tools/gnohome devtest   # its well-known test mnemonic: gno.land/pkg/integration/node_testing.go
# the merge-request part also needs a throwaway second key (devtest funds it)
gnokey add -home .tools/gnohome -nobackup bob
bash scripts/demo-local.sh
```

**Windows note.** v1.8.1 `gno test` fails on Windows for packages with external imports
(`bad pkg path "gno.land\\p\\..."`, fix proposed in gnolang/gno#6581), and a nil-pointer bug hides
type-check errors (fix proposed in gnolang/gno#6582). `scripts/build-gno-windows.sh` builds a patched CLI into
`.tools/gno.exe` from the same source with `go build -overlay`, leaving the checkout untouched. The overlay
is the two one-line fixes, plus deps resolved from `$GNOROOT/examples`. See SPIKES.md "Tooling blocker".

### Full local demo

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
`gno lint`. It sizes gas by simulation and waits until each package passes onyx's automatic review.
`scripts/onyx/demo.sh` creates and funds throwaway keys and runs the full story, including the timelock refusal
and 9 expected rejections. Both log every tx (hash, height, gas, storage, UTC+8 timestamps). Estimated total
for the deploy key: about 28.8 GNOT, of which about 22.9 is spent (deploy 17.26, demo 5.67). Details, options
and the gnodev dry run: [scripts/onyx/README.md](../scripts/onyx/README.md).

```sh
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file bash scripts/onyx/deploy.sh
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file \
  DEMOHOME=/path/to/new/demo-keybase DEMOPW='some-throwaway-password' bash scripts/onyx/demo.sh
```

## How the gas came down

Measured on a fresh local chain (gno v1.8.1) with `scripts/demo-local.sh`. Before = first working version
(`ccf3796`), after = the storage redesign (`d914802`). Full table and profiling: [SPIKES.md, "Phase 2
optimization"](../SPIKES.md).

| What | Gas before | Gas after | Storage before | Storage after |
|---|---:|---:|---:|---:|
| Commit a 120-line charter | 246.5M | 37.3M | 60,705 B | 18,700 B |
| Commit a 1-line amendment | 355.9M | **18.1M** (−95%) | 12,951 B | **2,220 B** (−83%) |
| Commit a 4-line amendment | 355.6M | 37.9M | 25,087 B | 6,062 B |
| `OpenMR` (clean three-way merge, diff3 cached) | n/a | 38.4M | n/a | 3,050 B |
| `Review` | n/a | 8.6M | n/a | 205 B |
| `Merge` (clean, 2-parent commit, 0 new chunks) | n/a | 22.1M | n/a | 894 B |
| `charterdao.Vote` (cross-realm `HasSignedHead`) | 6.1M | 6.7M | 173 B | 173 B |

On onyx (1 ugnot per 1000 gas, 100 ugnot per byte) a 1-line amendment costs 0.018 GNOT in gas plus 0.222 GNOT
locked as storage deposit. The first version needed 0.356 + 1.295 GNOT.

Full local demo ([docs/demo-full-run.txt](demo-full-run.txt)): an 11-line amendment sent by `redline push` as
one `Patch` costs 17.5M gas and 2,389 B. `Refresh` of a stale MR costs 34.1M gas. The heaviest redline Render
pages are blame (46.2M gas, 12.5 KB) and a v1..v5 diff (43.9M gas, 4.9 KB), both under 2% of the 3,000M query
cap. The charterdao page costs the most: 95.5M gas (3.2% of the cap), because it looks up about 15 version
numbers and embeds a cross-realm diff. Per-tx and per-page tables: [SPIKES.md, "Phase 3" and "Phase 4a"](../SPIKES.md).

Timelock on gnodev: with a 40-block lock, Merge of an MR that already has both approvals is refused with
`redline: cannot merge !1 yet: timelock: 33 more blocks (policy …)`. The demo polls the block height and merges
once the lock opens.

Design, routes and exact Render strings: [design.md](design.md). Render output captured from the realm,
including a merge request with diff3 conflict markers: [render-samples/](render-samples/).
