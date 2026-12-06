# Redline

Every DAO has a charter. On most chains it is a PDF hash. With Redline, a charter on gno.land is a live
repository. You commit to it, branch it, redline it (diff) and see blame per line. You sign an exact
commit, and other contracts can check that signature.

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

## Status (Phase 4a, 2026-12-06)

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
| onyx deployment | scripts ready ([scripts/onyx](scripts/onyx/README.md): `deploy.sh`, `demo.sh`), dry-run end to end on a fresh gnodev; not run on onyx yet |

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
