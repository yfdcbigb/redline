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

## Status (Day 1, 2026-12-06)

| Part | State |
|---|---|
| `p/…/redline/diff`: Myers, Hunks, Unified | done, 8 tests |
| `p/…/redline/merge3`: diff3 with conflicts | done, 4 tests (15 table cases + 75 property checks) |
| `p/…/redline/chunk`: content-defined chunks, sha256 ids | done, 5 tests |
| `p/…/redline/policy`: OwnerOnly / NOfM / Timelock / All / Parse | done, 4 tests |
| `r/…/redline/v0`: CreateRepo, Commit (optimistic concurrency), Patch, Branch, Sign, Read/Head/Log/Diff/Blame/HasSignedHead, 7 Render routes | done, 6 tests, verified on local gnodev |
| Merge requests (OpenMR / Review / Resolve / Merge) | stubs that panic, planned D5 |
| `r/…/charterdao`: vote gated on a signed charter head | done, 2 tests |
| onyx deployment | not yet (the deploy key is unfunded) |

**`gno test`: 29/29 project tests pass, plus 12/12 spike tests.** About 2,770 lines of Gno.

Measured on a local chain (gno v1.8.1, the onyx-1 release). Details in [SPIKES.md](SPIKES.md):

| What | Gas | Storage locked |
|---|---:|---:|
| Myers diff, 300 lines × 165 chars, 60 changed lines | 37.7M (1.3% of the 3B tx limit) | n/a |
| Commit a 120-line charter | 246.5M | 60,705 B |
| Commit a 1-line amendment (1 new chunk, 13 shared) | 355.9M | 12,951 B |
| `charterdao.Vote` (cross-realm `HasSignedHead`) | 6.1M | 173 B |

Design, routes and exact Render strings: [docs/design.md](docs/design.md).
Render output captured from the live realm: [docs/render-samples/](docs/render-samples/).

## Layout

```
p/redline/{diff,merge3,chunk,policy}   pure packages   gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/...
r/redline/v0                           the realm       gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
r/charterdao                           demo consumer   gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao
spikes/                                Day-1 measurement code (not deployed)
scripts/demo-local.sh                  end-to-end txs against gnodev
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
bash scripts/demo-local.sh
```

**Windows note.** v1.8.1 `gno test` fails on Windows for packages with external imports
(`bad pkg path "gno.land\\p\\..."`), and a second nil-pointer bug hides type-check errors. `scripts/build-gno-windows.sh` builds a
patched CLI into `.tools/gno.exe` from the same source with `go build -overlay`, leaving the checkout
untouched. The overlay is two one-line fixes, plus deps resolved from `$GNOROOT/examples`. See SPIKES.md "Tooling blocker".

## License

MIT, see [LICENSE](LICENSE).
