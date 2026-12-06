# Redline

Every DAO has a charter. On most chains it is a PDF hash. With Redline, a charter on gno.land is a live
repository. You commit to it, branch it, redline it (diff) and see blame per line. You sign an exact
commit, and other contracts can check that signature.

- Diff (Myers O(ND)), three-way merge (diff3), content-defined chunking and blame all run **inside the
  contract**. Content and history are stored in the realm, not off-chain.
- Other realms gate on `redline.HasSignedHead(repo, branch, addr)`. The included `charterdao` rejects
  a vote from anyone who signed v3 but not v4.

Prior art: Gitopia, a Cosmos chain, hosts git with the objects stored off-chain. Redline computes diff,
merge and blame in the contract, so other contracts can use the results.
`gno.land/p/onbloc/diff` exists in examples, but it diffs characters only; we wrote a line-level one
(SPIKES §7).

## Status (Phase 2, 2026-12-06)

| Part | State |
|---|---|
| `p/…/redline/pack`: varint records | done, 3 tests |
| `p/…/redline/diff`: Myers, Hunks, Unified, Offset | done, 8 tests |
| `p/…/redline/merge3`: diff3 with conflicts | done, 4 tests (15 table cases + 75 property checks) |
| `p/…/redline/chunk`: content-defined chunks, canonical `Resplit`, `MatchEnds`, 35-byte manifest entries | done, 8 tests |
| `p/…/redline/policy`: OwnerOnly / NOfM / Unanimous / Timelock (blocks or seconds) / AllOf / Parse | done, 5 tests |
| `r/…/redline/v0`: repos namespaced `<creator>/<name>`, Commit / Patch / Branch / Sign / SetPolicy, merge requests (OpenMR / Review / Resolve / Refresh / Close / Merge), reads, 10 Render routes | done, 18 tests, verified on local gnodev |
| `r/…/charterdao`: vote gated on a signed charter head | done, 2 tests |
| onyx deployment | not yet (the deploy key is unfunded) |

**`gno test`: 48/48 project tests pass, plus 12/12 spike tests.** There are 5,440 lines of Gno in `p/` and `r/`.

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

Design, routes and exact Render strings: [docs/design.md](docs/design.md).
Render output captured from the live realm, including a merge request with diff3 conflict markers:
[docs/render-samples/](docs/render-samples/).

## Layout

```
p/redline/{pack,diff,merge3,chunk,policy}  pure packages   gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/...
r/redline/v0                               the realm       gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
r/charterdao                               demo consumer   gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao
spikes/                                    measurement code, Day 1 and Phase 2 r/store2 (not deployed)
scripts/demo-local.sh                      end-to-end txs against gnodev (prints gas and storage per tx)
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

**Windows note.** v1.8.1 `gno test` fails on Windows for packages with external imports
(`bad pkg path "gno.land\\p\\..."`), and a second nil-pointer bug hides type-check errors. `scripts/build-gno-windows.sh` builds a
patched CLI into `.tools/gno.exe` from the same source with `go build -overlay`, leaving the checkout
untouched. The overlay is two one-line fixes, plus deps resolved from `$GNOROOT/examples`. See SPIKES.md "Tooling blocker".

## License

MIT, see [LICENSE](LICENSE).
