# Redline: Day-1 spike results (2026-12-06)

> Timezone: the run times in this file are UTC+8 (China Standard Time, labelled 北京时间); subtract 8 hours for UTC.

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

At these prices gas is cheap (37.7M gas costs 37,700 ugnot = 0.0377 GNOT; corrected in Phase 2, Day 1 said 37.7 ugnot) and **storage is what costs money**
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

120-line charter, ~105 chars per line (v1 is 12,597 bytes; Day 1 wrote 12,187, which is the size of v3):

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

---

# Phase 2 optimization (2026-12-06)

Same script (`scripts/demo-local.sh`), same inputs and a fresh `gnodev` chain for each run. BEFORE is
commit `ccf3796` (output `.tools/demo-base.txt`). AFTER is commit `d914802`, which has Phase 2 A, B and C
(output `.tools/demo-c2.txt`). Both runs used a gnodev built with `-tags gastrace` from the same v1.8.1
checkout (`.tools/gnodev-trace.exe`), so every store operation is logged (`.tools/trace-*.txt`).

GNOT at onyx prices = gas used × 10⁻⁹ (1 ugnot per 1000 gas) + storage bytes × 10⁻⁴ (100 ugnot per
byte, locked as a deposit). The fee a tx actually pays is the `-gas-fee` it offers, so the gas part
is a lower bound.

## BEFORE vs AFTER: every Phase 1 row

| Tx | Gas BEFORE | Gas AFTER | Storage BEFORE | Storage AFTER | GNOT BEFORE | GNOT AFTER |
|---|---:|---:|---:|---:|---:|---:|
| `CreateRepo charter` | 6,120,531 | 8,079,935 | 6,872 B | 5,338 B | 0.6933 | 0.5419 |
| `Commit` v1 (120 lines, 12,597 B) | 246,485,228 | 37,332,330 | 60,705 B | 18,700 B | 6.3170 | 1.9073 |
| `Commit` v2 (1 line changed) | **355,903,254** | **18,111,746** | **12,951 B** | **2,220 B** | 1.6510 | 0.2401 |
| `Commit` v3 (4 lines changed) | 355,626,235 | 37,878,785 | 25,087 B | 6,062 B | 2.8643 | 0.6441 |
| `Branch` | 6,954,857 | 8,958,270 | 3,257 B | 213 B | 0.3327 | 0.0303 |
| `Sign` | 6,642,301 | 8,910,976 | 2,167 B | 207 B | 0.2233 | 0.0296 |
| `charterdao.Propose` | 6,171,865 | 6,968,976 | 1,950 B | 1,950 B | 0.2012 | 0.2020 |
| `charterdao.Vote` (crosses into `HasSignedHead`) | 6,091,262 | 6,687,272 | 173 B | 173 B | 0.0234 | 0.0240 |

**Targets for the 1-line amendment: storage < 6 KB and gas < 150M. Both are met.** The result is
2,220 B (2.7× under the target, −83%) and 18.1M gas (8.3× under, −95%). The first commit dropped from
246.5M to 37.3M gas and from 60,705 to 18,700 B.

Small txs (`CreateRepo`, `Branch`, `Sign`) now use 2.0–2.3M more gas. The realm grew from 3 to 5
source files (28,118 to 70,550 bytes), and every tx loads it: `Branch` makes 60 store GETs (5.98M gas)
to load package and realm objects. Measured per step, `Branch` cost 6,954,857 gas at BEFORE, 7,957,439 after A
(`41d6c20`, `.tools/demo-a.txt`), 7,987,308 after B (`65a93b3`) and 8,958,270 after C. The extra
2M gas costs 0.002 GNOT. The same txs now lock less: 1,534 B less for `CreateRepo`, 3,044 B less for `Branch` and 1,960 B
less for `Sign`, worth 0.15–0.30 GNOT each.

## Merge-request rows (new, AFTER only, same run)

| Tx | Gas | Storage | GNOT | Notes |
|---|---:|---:|---:|---|
| `Branch` bob/fees (by `bob`) | 8,951,585 | 211 B | 0.0301 | |
| `Commit` bob/fees: article 60 | 21,588,469 | 3,873 B | 0.4089 | new chunk record 2,387 B |
| `Commit` main v4: article 100 | 19,324,026 | 2,611 B | 0.2804 | new chunk record 1,651 B |
| **`OpenMR` !1 (clean)** | **38,430,138** | **3,050 B** | 0.3434 | merged region = lines 53–101 |
| **`Review` !1 approve** | **8,569,554** | **205 B** | 0.0291 | |
| **`Merge` !1 (clean)** | **22,117,569** | **894 B** | 0.1115 | 0 new chunks: both changed chunks already stored |
| `Branch` bob/quorum | 9,033,279 | 213 B | 0.0303 | |
| `Commit` bob/quorum: article 4 = 1/2 | 18,072,308 | 2,136 B | 0.2317 | |
| `Commit` main v5: article 4 = 3/4 | 18,127,751 | 2,140 B | 0.2321 | |
| **`OpenMR` !2 (1 conflict)** | **21,581,591** | **2,870 B** | 0.3086 | conflict region = lines 1–12 |
| **`Resolve` !2 (article 4 = 3/5)** | **19,083,416** | **−91 B** | 0.0191 gas, 0.0091 refunded | |
| **`Review` !2 approve** | **8,587,801** | **196 B** | 0.0282 | |
| **`Merge` !2 (resolved)** | **16,000,886** | **2,530 B** | 0.2690 | 1 new chunk (1,221 B record) |

Commit storage is now the new chunk records plus 894–1,486 B for the rest. The new chunk bytes are the
log page's `new bytes` column (`docs/render-samples/log.md`):

| Commit | Storage | New chunk bytes | Rest |
|---|---:|---:|---:|
| v2 | 2,220 | 1,221 | 999 |
| bob/fees | 3,873 | 2,387 | 1,486 |
| v4 | 2,611 | 1,651 | 960 |
| Merge !1 | 894 | 0 | 894 |
| bob/quorum | 2,136 | 1,221 | 915 |
| v5 | 2,140 | 1,221 | 919 |
| Merge !2 (2 parents, MR number) | 2,530 | 1,221 | 1,309 |

The rest is the commit record and its map entry, the 32-byte `seqIDs` growth and the branch-ref
update. I did not split it per object, and I did not trace why bob/fees is about 500 B above the
others.

### The OpenMR cache went from storing the whole region to storing a delta

The first live run of C (`.tools/demo-c.txt`) cached the merged region as text. `OpenMR` !1 then
stored **7,945 B** (40.4M gas), mostly the 49 unchanged lines between the two edits. The cache is now
an edit script against dst's lines (`encodeDelta`/`applyDelta` in `mr.gno`): kept lines are stored as
counts, and only inserted lines are stored as text plus blame origin. Same inputs after the change:
`OpenMR` !1 **3,050 B** (38.4M gas) and `OpenMR` !2 2,870 B, down from 4,037 B. `Merge` !1 went from
21.5M to 22.1M gas, because it now decodes dst's chunks for the region instead of splitting cached
text. The `TestDeltaRoundTrip` test covers 80 random cases and checks that a 1-line change in a
40-line region encodes in ≤ 40 bytes.

### Where OpenMR gas goes (trace `.tools/trace-c2.txt`)

| Tx | Total | Store ops | VM (rest) |
|---|---:|---:|---:|
| `Commit` v2 | 18.1M | 11.4M (87 GET, 16 SET) | 6.7M |
| `OpenMR` !1 clean | 38.4M | 11.4M (87 GET, 18 SET) | 27.0M |
| `OpenMR` !2 conflict | 21.6M | 11.1M (83 GET, 19 SET, 1 DELETE) | 10.5M |
| `Merge` !1 | 22.1M | 11.8M (91 GET, 18 SET) | 10.3M |
| `Review` | 8.6M | 8.8M (60 GET, 16 SET), minus 0.5M refund | ≈ 0 |

"Store ops" is the sum of the traced charges before refunds, so the VM column is accurate to about
0.5M. `OpenMR` VM cost grows with the distance between the two sides' edits. !1 decodes the 49-line
region three times (base, dst, src) and runs four Myers passes on it: two inside `merge3.Merge`, one
for stats and the delta, and one for src's blame origins. !2's region is 12 lines.

## Profiling evidence: where the 356M gas of a 1-line commit went

Store side, from the gastrace of BEFORE `Commit` v2 (`.tools/trace-base.txt`): 168 GET (12.70M), 58 SET
(3.77M), 6 DELETE (0.14M), plus ≈1.0M decode/encode, for ≈17.6M in total. The tx created 25 new objects
(oids 156–180) in a layout with three avl trees. That leaves **≈338M (95%) in the VM**.

VM side, re-measured with a probe on the same 12,597-byte charter (`gno test -v`, net of the 9.37M
baseline that builds the text):

| Operation on 12,597 B | Gas | Per byte |
|---|---:|---:|
| `strings.ReplaceAll` ×2 (`\r\n`, `\r`): Phase 1 `normalize` | 109,054,227 | 8,657 |
| `strings.Split(s, "\n")`: Phase 1 line split | 110,908,712 | 8,804 |
| `for _, c := range []byte(s)` split (`diff.SplitLines` now) | 13,617,374 | 1,081 |
| `markdown.NormalizeBreaks` (native, used now) | 8,143 | 0.65 |

The two interpreted passes account for ≈220M of the 338M. The remaining ≈118M is spread across unpacking
all 14 chunk objects into lines, the avl walks and Myers on the full 120 lines. Myers was never the
bottleneck: SPIKES §4 measured 37.7M for D = 60 on 300 lines.

AFTER `Commit` v2: store 11.4M (87 GET, 16 SET, 0 DELETE) and VM 6.7M. Right after A (`41d6c20`) the
same tx had 81 GET and 16 SET (10.3M). The 6 extra GETs come from the larger B+C package.

## What changed (A), and why it works

1. **Native normalize.** `markdown.NormalizeBreaks` replaces two `strings.ReplaceAll` passes:
   −109M gas.
2. **No full split, no full unpack.** Manifest entries are 35 B (32-byte id, uint16 bytes, uint8
   lines; `chunk.EntrySize`). `chunk.MatchEnds` finds the unchanged leading and trailing chunks by
   hashing byte slices of the new content at the old chunk lengths. Only the middle is split into
   lines and re-chunked (`chunk.Resplit`), and that resynchronises with old boundaries. Only removed
   old chunks are decoded, to carry blame origins. A 1-line edit therefore splits and decodes only
   the chunks around the edit, not all 120 lines and 14 chunks. v2 stores 1 new chunk and shares 13.
3. **One keyed store per repo instead of three avl trees.** There are 16 lazily created
   `map[string]string` buckets (`store.gno`). Keys are `"c"+rawid` for commit records and
   `"k"+rawid` for chunk records, and the bucket is `key[1] & 15`. A seq → id index is one packed
   string (32 B per commit), and refs and signatures are maps of packed strings. Records are
   compact binary (`p/redline/pack`, varints).
4. **Manifest only for the changed file.** Unchanged files point to the commit that holds their
   manifest (`fileEntry.Loc`).

`spikes/r/store2` (`scripts/spike-store2.sh`) measured each layout live on gnodev. The table gives the
storage delta of one insert into an index that already holds 30 entries, and the gas of one 1000 B
insert at 200 entries:

| Layout | Insert 1000 B | Insert 100 B | Overhead per entry | Gas at 200 entries |
|---|---:|---:|---:|---:|
| `p/nt/avl/v0` tree | 3,089 B | 2,198 B | ≈ 2,100 B | 9.6M |
| one `map[string]string` | 1,171 B | 261 B | ≈ 160 B | 13.0M |
| 16 map buckets (chosen) | 1,170 B | 267 B | ≈ 165 B | **4.2M** |
| map in a holder struct | 1,165 B | 261 B | ≈ 160 B | 13.2M |
| `[]string` slice | 1,066 B | 163 B | ≈ 63 B | 12.2M |

A map is stored as one object, so an insert's gas grows with the map's size: 4.3M gas at 30 entries
and 13.0M at 200 entries. Buckets keep each map at 1/16 of the size. The avl tree rewrites its path
on every insert, about 2,100 B per entry.

## Corrections to Day 1 text

- "37.7M gas costs 37.7 ugnot" was wrong by 1000×: it is 37,700 ugnot (0.0377 GNOT). The Day 1 cost
  table already used the correct rate (0.36 GNOT for 356M gas).
- The charter v1 is 12,597 B, not 12,187 B (12,187 B is v3 without its final newline).

# Phase 3: full demo flow and Render costs (2026-12-06, run 18:58–19:00 北京时间)

`scripts/demo-full.sh` against a fresh `gnodev local` (gno v1.8.1, realm at commit `5350d24`), keys
`devtest` (gnodev's public key), `bob` and `carol` (throwaway, funded by devtest). Full output:
[docs/demo-full-run.txt](docs/demo-full-run.txt). The charter is `examples/charter.md`, a 123-line
fictional community charter (6,084 B). Repo policy: `allof:timelock:3:nofm:2:<devtest>,<bob>,<carol>`
(3-block timelock after 2 of 3 approvals). Every content change goes through `redline push`, which
picks Commit or Patch itself.

GNOT at onyx prices = gas × 10⁻⁹ + storage bytes × 10⁻⁴ (same formula as Phase 2).

## Every tx of the run

| # | Tx (signer) | Gas | Storage | GNOT |
|---:|---|---:|---:|---:|
| 1 | `CreateRepo charter` with the allof policy (devtest) | 11,611,440 | 7,492 B | 0.7608 |
| 2 | push v1 → **Commit**, new file, 123 lines (devtest) | 31,067,522 | 11,930 B | 1.2241 |
| 3–5 | `Sign` v1 (devtest / bob / carol) | 9,535,812 / 9,542,370 / 9,549,925 | 207 / 201 / 201 B | ≈ 0.030 each |
| 6 | `charterdao.Propose` "cider press" | 7,509,546 | 2,027 B | 0.2102 |
| 7–8 | `charterdao.Vote` 1 (bob / carol) | 7,821,245 / 7,923,086 | 656 / 325 B | 0.0734 / 0.0404 |
| 9 | push v2 → **Patch**, 11 inserted lines in Article 9 (devtest) | 17,534,007 | 2,389 B | 0.2564 |
| – | `Propose` by devtest, who signed v1 only | **rejected**: "signed v1 (8003ee20) but the charter head is now v2 (e5d6108d)" | | |
| 10 | `Sign` v2 (devtest), re-sign: no new record | 9,288,311 | 0 B | 0.0093 |
| 11 | `charterdao.Propose` "repair café" | 7,706,480 | 1,694 B | 0.1771 |
| – | `Vote` 2 by bob (signed v1) | **rejected**, same message | | |
| 12–13 | `Sign` v2 (bob), `Vote` 2 (bob) | 9,288,249 / 7,830,977 | 0 / 656 B | 0.0093 / 0.0734 |
| 14 | `Branch` carol/fees | 9,655,518 | 213 B | 0.0310 |
| 15 | push carol/fees → Patch, 1 line (Art. 2.6) | 15,443,288 | 1,730 B | 0.1884 |
| 16 | `Branch` bob/quorum | 9,666,908 | 213 B | 0.0310 |
| 17 | push bob/quorum → Patch, 1 line (Art. 6.4) | 17,645,682 | 2,371 B | 0.2547 |
| 18 | push main v3 → Patch, same line 6.4 (conflict source) | 17,619,885 | 2,370 B | 0.2546 |
| 19 | **`OpenMR` !1** carol/fees (clean) | 32,701,796 | 3,138 B | 0.3465 |
| 20 | **`OpenMR` !2** bob/quorum (1 conflict) | 22,869,642 | 2,934 B | 0.3163 |
| – | `Review` !1 by carol, its author | **rejected**: "authors cannot review their own merge request" | | |
| 21–22 | `Review` !1 approve (bob / devtest) | 8,055,325 / 8,061,838 | 205 / 193 B | ≈ 0.028 each |
| 23 | **`Merge` !1** (main → v4) | 21,013,190 | 989 B | 0.1199 |
| – | `Vote` 2 by carol, who signed v1 | **rejected**: "signed v1 (8003ee20) but the charter head is now v4 (395bafb3)" | | |
| 24–25 | `Sign` v4 (carol), `Vote` 2 (carol) | 9,622,067 / 7,946,695 | 1 / 324 B | 0.0097 / 0.0404 |
| – | `Review` !2 while main moved | **rejected**: "merge request !2 is stale (target main moved to 395bafb3); call Refresh" | | |
| 26 | **`Refresh` !2** (recompute diff3 on the new main) | 34,115,958 | 18 B | 0.0359 |
| 27 | **`ResolveRegion` !2** (53-line region, "three tenths") | 33,353,547 | −131 B | 0.0334 gas, 0.0131 refunded |
| 28–29 | `Review` !2 approve (devtest / carol) | 9,517,582 / 9,526,413 | 206 / 175 B | ≈ 0.030 each |
| 30 | **`Merge` !2** (resolved, main → v5) | 17,767,829 | 2,473 B | 0.2651 |
| 31 | `Sign` v5 (devtest) | 9,287,116 | 0 B | 0.0093 |
| 32–34 | `Branch` carol/pantry, push → Patch, `OpenMR` !3 (left open) | 9,675,106 / 17,028,303 / 19,003,995 | 215 / 2,333 / 2,718 B | |

Observations:

- An 11-line insertion sent as one Patch costs 17.5M gas and 2,389 B, the same as a 1-line amendment
  in Phase 2 (18.1M, 2,220 B). The gnoweb form is limited to 10 rows; the CLI is not.
- Re-signing (tx 10, 12, 31) stores 0 B: each signer has one signature record, which `Sign` replaces
  (carol's re-sign, tx 24: 1 B).
- `Refresh` is the most expensive MR step (34.1M): it re-runs the three-way merge against the moved
  target. `ResolveRegion` with a 53-line region is 33.4M and frees 131 B.
- The timelock was visible on the page: right after `ResolveRegion`, MR !2 showed "can the owner merge now? **no** (until
  block 62 (2 more blocks))" (`docs/render-samples/mr-resolved.md`). By the time both reviews landed the
  3 blocks had passed, so both merges went through on the first try.

## Render pages: bytes and query gas

`vm/qrender` returns no gas figure in v1.8.1, so `scripts/rendergas.sh` broadcasts a MsgRun whose `main()`
calls `redline.Render(path)` and subtracts a baseline MsgRun that only imports the realm (9,047,221 gas).
Same VM gas table as a query. Queries are capped at 3,000M gas, so the largest page uses 1.5% of the cap. Measured
on the final state of the run (main at v5, 3 MRs).

| Page | Path (under the repo `g1jg8m…sqf5/charter`) | Render gas | Bytes |
|---|---|---:|---:|
| home | `""` | 3,545,435 | 3,630 |
| repo | `<repo>` | 32,984,992 | 9,283 |
| commit graph (SVG data URI) | `<repo>/-/graph` | 17,001,013 | 3,087 (SVG URI: 2,622) |
| file view | `<repo>/-/blob/main/CHARTER.md` | 9,234,842 | 9,112 |
| **blame**, 134 lines | `<repo>/-/blame/main/CHARTER.md` | **46,158,214** | **12,548** |
| log | `<repo>/-/log` | 11,878,545 | 2,330 |
| commit (merge !2) | `<repo>/-/commit/2bf9d47d…` | 23,869,769 | 2,508 |
| **diff v1..main** | `<repo>/-/diff/8003ee20..main/CHARTER.md` | **43,930,459** | 4,862 |
| MR list | `<repo>/-/mrs` | 10,627,805 | 1,845 |
| MR detail !1 (merged) | `<repo>/-/mr/1` | 18,239,477 | 4,901 |
| MR detail !2 (merged after resolve) | `<repo>/-/mr/2` | 14,025,324 | 3,256 |
| MR detail !3 (open, clean) | `<repo>/-/mr/3` | 15,814,927 | 3,777 |

Sizes of the MR pages captured mid-run (no gas, the state changed afterwards): !1 open with 0
approvals 6,498 B (`mr-clean.md`), !1 with 1 of 2 approvals 6,449 B (`mr-pending.md`), !2 with the
diff3 conflict markers 7,387 B (`mr-conflict.md`), !2 after `ResolveRegion` 4,885 B (`mr-resolved.md`).
gnoweb HTML of the same pages is 61–83 KB each (`docs/render-samples/html/`). An empty gnoweb
404 page from the same server was 54,435 B, so most of each HTML file is gnoweb's page frame.

Blame and diff cost the most because they rebuild file versions from chunks and run Myers on them, at
render time. Both stay under 50M gas on a 134-line file with 5 versions on main.

# Phase 4a: timelock refusal, more gnokey commands, charterdao page gas (2026-12-06, run 19:25–19:29 北京时间)

Fresh `gnodev local` (gno v1.8.1, realm at `0efbe4c`), `scripts/demo-full.sh`, output in
[docs/demo-full-run.txt](docs/demo-full-run.txt). The repo policy is now
`allof:timelock:40:nofm:2:<devtest>,<bob>,<carol>` (`TL=40`, configurable).

## The timelock refuses a fully approved merge

The timelock counts blocks from the MR's last content change (open, new source commits, resolution).
Reviews do not restart it. In the run:

| Height | Step |
|---:|---|
| 43 | `OpenMR` !1; the lock opens at 43 + 40 = **83** |
| 47, 49 | `Review` approve by bob, then devtest: 2 of 2 approvals |
| 50 | `Merge` !1 **rejected**: `redline: cannot merge !1 yet: timelock: 33 more blocks (policy allof(timelock(40,2-of-3(…))))` |
| 50→84 | the script polls `/status` until the height reaches the "until block 83" on the MR page (gnodev without `-empty-blocks` makes no empty blocks, so it sends 1ugnot txs while the height stalls) |
| 84 | `Merge` !1 OK, 21.1M gas, 989 B |
| 93 | `ResolveRegion` !2 restarts its lock: until block 133 |
| 98 | `Merge` !2 **rejected**: `cannot merge !2 yet: timelock: 35 more blocks` |
| 134 | `Merge` !2 OK, 17.8M gas, 2,474 B |

A refused Merge costs nothing. gnokey simulates every tx before broadcasting it (`-simulate test`, the default),
the simulation hits the timelock panic, and nothing is broadcast, so there is no tx hash and no fee. The same
happens to the other expected rejections in the demo (self-review, stale MR, votes on a stale signature).

`docs/render-samples/mr-timelocked.md` captures the page at that point: every check is ✅ except
"wait 40 blocks after the last change: until block 83 (33 more blocks)". Test: `TestMRTimelockAfterApprovals`
(r/redline/v0): two approvals in, Merge aborts with "timelock: 37 more blocks", then "1 more blocks",
then it succeeds.

The Merge refusal used to read `policy <long policy string> does not allow this merge: <reason>`. It now
puts the reason first: `cannot merge !N yet: <reason> (policy …)`.

Why 40 blocks: onyx-1 made 214 blocks in 795 s (heights 1,664,843 → 1,665,057, 11:16:12 → 11:29:27 UTC),
3.7 s per block. The first sample, 8 blocks in 35 s, gave 4.4 s. Each demo tx waits for its block, so the two
reviews and the refused Merge take 3 or more blocks. 40 blocks leaves about 35 blocks (over 2 minutes) of
refusal on onyx and about 2.5 minutes of waiting per timelocked MR.

## gnokey commands and form links for Branch, OpenMR, Patch

The help table on the home page links gnoweb's `$help&func=` form for Patch, Branch, Sign and OpenMR, as it
already did for CreateRepo, Commit and Resolve. Command blocks: home page (CreateRepo, Patch, Sign, Branch,
OpenMR), repo page (Sign, Branch for that repo), MR list (OpenMR for that repo), file page (Patch with the
branch, path and current head hash filled in), MR page (Review, ResolveRegion, Merge). Every command uses the
realm's pkgpath and `-chainid $CHAINID -remote $REMOTE`. A comment line above each block gives the values:
`CHAINID=dev REMOTE=127.0.0.1:26657` (gnodev) or `CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443`. Test:
`TestUIGnokeyCommands`. Compared with Phase 3, the pages grew: home +1,495 B / +0.16M gas, repo +888 B /
+0.45M, file +765 B / +0.28M, MR list +570 B / +0.46M.

## charterdao page gas

Same method as `scripts/rendergas.sh` (MsgRun calling `charterdao.Render("")` minus a baseline that only
imports charterdao, 6,450,019 gas), on the final state of the run (v5, 3 signers, 2 proposals, 5 votes):

| Page | Render gas | Bytes |
|---|---:|---:|
| charterdao home | **95,463,995** | 5,236 |

It is the most expensive page in the project, about twice the redline blame page (46.2M), and 3.2% of the 3,000M query cap.
Two things make it expensive. First, `version(id)` calls `redline.Version` about 15 times (head, each signature, each
proposal and each vote), and every call walks and decodes the whole first-parent chain. Second, the page embeds
the latest amendment as a cross-realm `redline.Render` of the v4..v5 diff. A cache of version numbers per call
would remove most of the first part. Not done, because the page is far under the cap.

Redline pages after the change (same run): home 3.70M / 5,125 B, repo 33.43M / 10,171 B, file 9.52M / 9,877 B,
MR list 11.08M / 2,415 B. Other pages are unchanged within 0.1%.
