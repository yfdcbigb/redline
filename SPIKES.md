# Redline: Day-1 spike results (2026-12-06)

Toolchain: gno / gnokey / gnodev built from gnolang/gno tag **v1.8.1**, the same release onyx-1 runs.
Measurements come from `gno test -v`, which prints `--- GAS:` per test, and from real transactions on a
local `gnodev` chain. Those transactions were signed by gnodev's public `devtest` key, held in a
project-local keybase at `.tools/gnohome`, and the CLI printed `GAS USED` / `STORAGE DELTA` for each.
Spike code is in `spikes/` (`r/xa`, `r/xb`, `r/web`, `p/hashgas`).
The diff package measured here is the real one: `p/redline/diff`.

Onyx facts, queried from `https://rpc.onyx.testnets.gno.land:443` at block 1,659,379:

| Param | Value | Source |
|---|---|---|
| Block MaxGas (also the per-tx ceiling) | **3,000,000,000** | `/consensus_params` |
| MaxTxBytes | 1,000,000 | `/consensus_params` |
| Gas price | **1 ugnot / 1000 gas** | `abci_query auth/gasprice` |
| Storage price | **100 ugnot / byte** | `abci_query params/vm:p:storage_price` |
| Render query gas cap | 3,000,000,000 (`DefaultQueryMaxGas`) | `gno.land/pkg/sdk/vm/keeper.go:62` |

At these prices gas is cheap (37.7M gas costs 37.7 ugnot) and **storage is what costs money**
(1 KB costs 0.1 GNOT). The design below is driven by bytes, not gas.

---

## Tooling blocker found and worked around (Windows)

`gno test` on v1.8.1 fails on Windows for any package that imports something outside the workspace:
`bad pkg path "gno.land\\p\\nt\\testutils\\v0"`. The cause is a missing `filepath.ToSlash` after
`filepath.Rel` in `gnovm/pkg/packages/load_matches.go:51`.
- **Workaround, checkout untouched:** `.tools/gno.exe` is built from the same v1.8.1 source with
  `go build -overlay .tools/overlay.json`. The overlay adds that one `ToSlash` line. It also adds one
  file that sets the test fetcher to `examplespkgfetcher` (`$GNOROOT/examples`), so deps resolve from
  the local v1.8.1 examples instead of a remote RPC. VM and gas semantics are unchanged.
- Rebuild it with `scripts/build-gno-windows.sh`, which regenerates the overlay from `$GNOROOT`.
- A second Windows bug turned up during scaffolding: `fileExists` in `gnovm/cmd/gno/common.go:323`
  dereferences a nil `FileInfo`. Every type-check error then surfaced as `invalid memory address or nil
  pointer dereference`. The overlay fixes that too (`err == nil && !info.IsDir()`).
- gnodev on Windows hits the same bug when examples packages depend on each other. 31 `invalid package
  path` deploy errors appear in its log, all for unrelated examples. Our workspace packages deploy fine.
- Worth upstreaming as a 1-line PR (good will with core judges).

---

## 1. Crossing syntax on v1.8.1: **PASS**

- The package rename **has landed**. There is no `std`. Imports are `chain` (address, coins, events),
  `chain/runtime` (`ChainHeight`, `ChainID`, `AssertOriginCall`, `Realm` type), `chain/banker`, and
  `chain/runtime/unsafe` (`PreviousRealm`, `CurrentRealm`, `OriginCaller`, `OriginSend`, quarantined on purpose).
- A crossing function is declared as `func Poke(cur realm, note string) string`. `realm` is a uverse
  interface: `Address()`, `PkgPath()`, `Previous()`, `IsUser()`, `IsCode()`, `IsCurrent()`, `Sub()`, `String()`.
- Calls:
  - cross-realm: `xb.Poke(cross(cur), "hi")`. 2,761 uses in examples; the bare `cross` form appears only 3 times.
  - same-realm non-crossing call: `Fn(cur, ...)`.
- Caller identity:
  - caller address: `cur.Previous().Address()`;
  - caller pkgpath: `cur.Previous().PkgPath()`, which is `""` for a user (EOA) call;
  - origin signer: `unsafe.OriginCaller()`.
- Tests: `func TestX(cur realm, t *testing.T)`, then `testing.SetRealm(testing.NewUserRealm(addr))`
  and `testing.SetOriginCaller(addr)`.
- Verified in `spikes/r/xa/xa_test.gno` (PASS, 4,783,899 gas), and live on gnodev:
  `xa.CallB` → `xb.Poke`. Inside xb, `cur.Previous()` = `realm{gno.land/r/g1a39…/spike/xa:g1g8evyear…}` and
  `OriginCaller` = devtest. The tx used 3,235,990 gas and locked 462 bytes.
- `realm` values cannot be persisted ("realm values are ephemeral"). Store `cur.Previous().Address()` / `.PkgPath()` strings instead.
- **Design consequence:** none. The signatures in the plan (`func Commit(cur realm, ...)`) are correct as written.
  `Sign` records `cur.Previous().Address()` plus `.PkgPath()`, so realm signers work. charterdao calls `redline.HasSignedHead(...)`,
  which is non-crossing and read-only.

## 2. gnoweb forms, textarea, strikethrough, diff fences: **PASS (all four)**

- `gno.land/pkg/gnoweb/markdown/ext_forms.go` supports `<gno-form exec="Fn">` with `<gno-input>`,
  `<gno-textarea>` and `<gno-select>`.
- The textarea must be **self-closing on one line**:
  `<gno-textarea name="text" rows="8" placeholder="..." value="line1\nline2" />`. In `value`, `\n` is a
  literal backslash-n. `rows` is clamped to 2..10. A tag that is not self-closing, or one split across
  lines, renders `<!-- Error: unexpected or invalid tag -->`; the first attempt hit exactly that.
- Live gnoweb HTML, from `curl http://127.0.0.1:8888/r/…/spike/web`:
  - textarea: `<textarea id="text" name="text" placeholder="multi-line text" rows="8" …>line1\nline2</textarea>`.
    The value is pre-filled across two lines.
  - `~~struck through~~` → `<del>struck through</del>`
  - a ```` ```diff ```` fence → `<pre><code class="language-diff">@@ -1,3 +1,3 @@ …`
- An exec form does **not** sign by itself. Submit reveals a generated `gnokey maketx call ... -args $'…'`
  command; `$'…'` ANSI-C quoting carries newlines. A wallet extension such as Adena can intercept the
  submit instead. A real multi-line arg via gnokey (`SetNote`, 3 lines) used 1,970,146 gas and locked 58 bytes.
- **Design consequence:** whole-file edit through a textarea is possible but awkward past about 10 visible
  rows. Keep `Patch(from, to, text)` (line-range replace) as the main form; add a full-file `Commit` form
  for small docs and a `redline push` CLI for big ones.

## 3. crypto/sha256: **PASS (native, cheap)**

- `import "crypto/sha256"`, `sha256.Sum256(b) [32]byte`. The native gas table entry is base 226 plus
  8906/1024 per byte (`gnovm/stdlibs/native_gas.go:121`).
- Measured in `spikes/p/hashgas`, net of a 353,100-gas baseline:

| Operation | Gas |
|---|---|
| sha256 of 10,240 bytes | **≈ 92,000** (10 hashes = 922,889) |
| sha256 of a 160-byte line | **≈ 4,800** each (300 lines = 1,453,431) |
| FNV-1a 64 in pure Gno, 10,240 bytes | **14,611,119** (≈ 160× sha256) |

- Known vector `sha256("abc")` = `ba7816bf…15ad`: PASS.
- **Design consequence:** use sha256 everywhere (chunk ids, commit ids). Drop FNV.

## 4. Myers diff gas: **PASS (≈ 1.3% of the per-tx limit)**

Fixture: 300 lines of ~165 chars each (≈ 50 KB per side). Every 10th line is rewritten, so 30
deletes + 30 inserts (D = 60). Implementation: `p/redline/diff` (prefix/suffix trim → intern lines to
ints → greedy forward Myers with one V snapshot per d → backtrack).

| Measurement | Test (`gno test`) | Real tx on gnodev |
|---|---|---|
| Generate both texts (baseline) | 8,542,831 | 17,077,073 |
| Generate + `Myers` (D = 60) | 44,456,632 | 54,762,985 |
| **Net Myers, 300 lines, D = 60** | **35.9 M** | **37.7 M** |
| Generate + Myers + `Hunks(ctx=3)` + `Unified` | 125,012,033 | n/a |
| Generate + Myers, every 2nd line changed (D = 300) | 623,843,885 | 636,580,372 (net **619.4 M**) |

- Against the 3,000,000,000 per-tx max: the typical diff uses 1.3% of it; the heavy D = 300 case uses 21%.
  Gas fee at 1 ugnot/1000 gas: 38 to 620 ugnot.
- Correctness: 60 random cases are checked against an O(nm) LCS reference for minimal D, plus the
  Myers-paper vector (ABCABBA → CBABAC, D = 5). All pass.
- **Design consequence:** diff3 at `OpenMR` (two Myers runs plus a linear merge) fits in one tx even for
  heavy edits. Render-time diffs also fit: queries are capped at 3B gas. Caching hunks is still worthwhile,
  since rendering `Unified` costs about 2× the diff itself.

## 5. Storage deposit per commit: **PASS, and it changed the data model**

Real txs on gnodev. "Doc" = 300 lines × ~165 chars. Raw text is ≈ 50 KB.

| Layout | Store 300-line doc | Commit editing 1 chunk | Commit editing 5 chunks |
|---|---|---|---|
| Raw `string` (lower bound) | 50,378 B | n/a | n/a |
| A: `*Line` objects in `*Chunk{[]*Line}` (8 lines/chunk), `Doc{[]*Chunk}` | **365,195 B** (36.5 GNOT) | 14,757 B | 30,645 B |
| B: `*Chunk{Lines []string, Origin []uint32}` (8/chunk) | 142,667 B | 14,650 B | 28,394 B |
| B with 16 lines/chunk | 112,687 B | 11,909 B | n/a |
| C: `*Chunk{Text string, Origin string}` (packed), `Doc{[]*Chunk}` | 89,160 B | 13,240 B | 21,341 B |
| **D: chunk C in a hash index, doc = one string of 32-byte chunk ids** | 92,781 B | **3,694 B** (0.37 GNOT) | 13,392 B |

Findings:
- Every stored pointer (a `RefValue`) costs about **280–290 bytes**. Each separate object costs about 2 KB
  of overhead. The likely cause is the 70-char pkgpath embedded in the type and object ids.
- A flat `[]*Chunk` therefore makes every commit pay ~11 KB just to re-point 38 unchanged chunks.
- A commit that changes one line of a 300-line doc locks **3.7 KB (0.37 GNOT)** in layout D, against
  14.8 KB (1.48 GNOT) in layout A.
- **Design consequence (adopted for the scaffold):**
  - A file version is a `string` of concatenated 32-byte sha256 chunk ids.
  - Chunks are `*Chunk{Text, Origin}` values stored once per repo in an `avl.Tree` keyed by chunk id.
    That is the structural sharing.
  - Per-line blame is a packed `uint32` commit sequence number per line, in `Chunk.Origin`. A `*Line.Origin`
    pointer would cost about 290 B per line.
  - Pointers are kept where they are few and meaningful: `Commit.Parents []*Commit` (the DAG) and the
    index → `*Chunk` entries.
  - Render prints the measured bytes ("this commit locked N bytes"). Callers can see it through
    `STORAGE DELTA`; the realm can count chunk bytes it adds itself.
- Demo budget: an initial 300-line doc costs about 9.3 GNOT in deposit on onyx. **Cap the demo charter at
  about 120 lines** (≈ 3.7 GNOT), and ask the faucet / operator for at least 20 GNOT for the deploy key.

## 6. Cross-realm Render(): **PASS**

- `xa` imports `gno.land/r/…/spike/xb` and calls `xb.Render("from-xa")` inside its own `Render`.
- In `gno test` the embedded output shows `calls: 2`.
- Live: `gnokey query vm/qrender -data "gno.land/r/…/spike/xa:"` returns xb's markdown embedded in xa's.
- gnoweb shows the heading `embedded xb.Render("from-xa")`.
- **Design consequence:** charterdao can embed `redline.Render("charter/blob/main/CHARTER.md")` and
  call `redline.HasSignedHead`.

## 7. Existing diff package: **exists, not reused**

- `examples/gno.land/p/onbloc/diff/v0` (217 lines, same Apache-2.0-style license as the repo):
  `MyersDiff(old, new string) []Edit` and `Format([]Edit) string`.
- It is **character-level** (runes), keeps the full O((N+M)·D) trace, and has no hunks, no line indices and no unified output.
- **Decision:** write our own line-level `p/redline/diff` (Myers, Hunks, Unified, Apply, Stats). Credit
  onbloc/diff in the README; it can be used for intra-line word highlighting later.

## 8. Bonus: SVG data URI images: **PASS (HTML emitted)**

- `![svg](data:image/svg+xml;utf8,%3Csvg…%3C%2Fsvg%3E)` renders as
  `<img src="data:image/svg+xml;utf8,%3Csvg…" alt="svg">`. The URL-encoded form survived sanitising.
- CSP permits it. `gno.land/cmd/gnoweb/main.go:484` (`SecureHeadersMiddleware`) builds
  `img-src 'self' data: …`. The live `https://gno.land/` response header contains exactly
  `img-src 'self' data: https://gnolang.github.io …`. gnodev's embedded gnoweb sends no CSP at all.
- **Design consequence:** the SVG commit graph as a `data:image/svg+xml` image is viable. URL-encode the
  SVG. Re-check the onyx gnoweb header on D6 anyway; fallback is an ASCII graph in a code fence.

## Extra facts learned

- gnodev does **not** enforce address namespaces. Packages under `gno.land/{p,r}/g1a39…/` deploy with
  the `devtest` key locally. On onyx they need the `redline` key.
- `gnokey` fee rule: the fee must be ≥ gas-wanted / 1000 ugnot, so 3B gas-wanted needs `-gas-fee 3000000ugnot`.
- gnodev's built-in key is `devtest` = `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5`. Its mnemonic is public
  (`gno.land/pkg/integration/node_testing.go:27`). It is imported into the project-local `.tools/gnohome`
  (gitignored), never into the user keybase.
- Exec-form gas default printed by gnoweb: `-gas-fee 1000000ugnot -gas-wanted 1_000_000_000`.

## Testing gotcha found while scaffolding (cost about 30 min)

`testing.SetRealm(testing.NewUserRealm(addr))` only affects **the test function's own frame**.
Measured in `spikes/r/xb/xb_test.gno`:

| Where `SetRealm` is called | What `cur.Previous()` sees in the callee |
|---|---|
| Inline in the test body, then `Poke(cross(cur))` | alice, pkgpath `""` (correct) |
| Inside a helper `as(addr)` | the realm's own address and pkgpath (wrong) |
| Inline in an `_test` package (`package xb_test`), then `xb.Poke(cross(cur))` | dave, pkgpath `""` (correct) |
| Inside a closure passed to `uassert.AbortsContains` | the caller set in the test body; the closure's own SetRealm is ignored |

Rule used in all Redline tests: call SetRealm inline in the test body before each action. Realm tests
live in external `_test` packages so every call crosses exactly like a user transaction.

## Scaffold measured live on gnodev (`scripts/demo-local.sh`, output in `.tools/demo-run.txt`)

120-line charter, ~100 chars per line (12,187 bytes):

| Tx | GAS USED | STORAGE DELTA | Deposit on onyx (100 ugnot/B) |
|---|---:|---:|---:|
| `CreateRepo charter` | 6,120,531 | 6,872 B | 0.69 GNOT |
| `Commit` v1 (120 lines, 14 chunks) | 246,485,228 | 60,705 B | 6.07 GNOT |
| `Commit` v2 (1 line changed: 1 new chunk, 13 shared) | 355,903,254 | 12,951 B | 1.30 GNOT |
| `Commit` v3 (4 lines changed: 4 new chunks, 9 shared) | 355,626,235 | 25,087 B | 2.51 GNOT |
| `Branch` | 6,954,857 | 3,257 B | 0.33 GNOT |
| `Sign` | 6,642,301 | 2,167 B | 0.22 GNOT |
| `charterdao.Propose` | 6,171,865 | 1,950 B | 0.20 GNOT |
| `charterdao.Vote`: crosses into redline `HasSignedHead` | 6,091,262 | 173 B | 0.02 GNOT |

- A 1-line commit stores 1,260 bytes of chunk payload but locks 12,951 bytes.
- The ~11.7 KB of overhead comes from the new chunk object, the `CommitNode`, and copy-on-write path
  nodes in three avl trees (`commits`, `bySeq`, `chunks`). About 290 B per stored pointer, from spike 5.
- **D3 target: ≤ 6 KB per 1-line commit.** Plan: one tree instead of three, and the manifest stored only
  for the changed file.
- Commit gas (≈ 356M, 12% of the per-tx limit) is dominated by loading and unpacking chunk objects plus
  avl reads, not by Myers. Myers on 300 lines with D = 60 is 37.7M (spike 4), and 120 lines with D ≤ 8 is less.
- **D3 target: ≤ 150M.** Plan: skip unpacking chunks whose id is unchanged, by diffing manifests first.
