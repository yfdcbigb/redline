# Redline: design

Every number below comes from `gno test -v` (`--- GAS:`) or from a real transaction on a local gnodev
chain running gno v1.8.1, the same release as onyx-1. Sources are given in brackets. The full
BEFORE/AFTER measurements and profiling evidence are in [SPIKES.md, "Phase 2 optimization"](../SPIKES.md).

## 1. Packages

Namespace: `gno.land/{p,r}/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/…` (the deploy key's address).

| Package | Files | Exported API | Tests |
|---|---|---|---|
| `p/…/redline/pack` | `pack.gno` | `Writer` (`Uvarint`, `Int`, `Byte`, `String`, `Raw`, `Done`), `Reader` (same + `Rest`, `Done`): varint records | 3 |
| `p/…/redline/diff` | `diff.gno`, `hunk.gno` | `Myers(a, b []string) []Edit`, `Hunks`, `Unified`, `Offset`, `Apply`, `Stats`, `SplitLines`, `JoinLines` | 8 |
| `p/…/redline/merge3` | `merge3.gno` | `Merge(base, ours, theirs []string) ([]string, []Conflict)`, `Regions` | 4 |
| `p/…/redline/chunk` | `chunk.gno` | `Split`, `Resplit`, `MatchEnds`, `CommonEnds`, `Entry{ID, Bytes, Lines}`, `Entries`, `EncodeEntries`, `(*Chunk).Record`, `Decode`, `IDOf` | 8 |
| `p/…/redline/policy` | `policy.gno` | `Policy{CanMerge, IsReviewer, String}`, `OwnerOnly`, `NOfM`, `Unanimous`, `Timelock`, `TimelockSeconds`, `AllOf`, `Parse` | 5 |
| `r/…/redline/v0` | `redline.gno`, `store.gno`, `read.gno`, `mr.gno`, `render.gno` | see §3 | 18 |
| `r/…/charterdao` | `charterdao.gno` | `Propose`, `Vote`, `SetCharter`, `CharterRepo`, `Render` | 2 |

Total: **48 project tests, all passing**, plus 12 spike tests under `spikes/`. There are 5,440 lines of
Gno in `p/`, `r/redline` and `r/charterdao`.

## 2. Algorithms

### 2.1 Line diff: `diff.Myers`

1. Trim the common prefix and suffix.
2. Intern each remaining distinct line to an int (`intern`, one `map[string]int`).
3. Run greedy forward Myers. Each step d keeps a snapshot of V (`2d+1` ints), so memory is O(D²).
4. Backtrack from (N, M) to recover the ops.

- **Correctness** [`diff_test.gno`]:
  - The Myers-paper vector ABCABBA → CBABAC gives D = 5.
  - 60 random pairs: D equals the D from an O(nm) LCS reference, and `Apply(a, Myers(a, b)) == b`.
- **Gas** [`gas_test.gno`, SPIKES §4], 300 × ~165-char lines:

| Case | Test (net of baseline) | Real tx (net) |
|---|---:|---:|
| D = 60 | 35.9M | 37.7M |
| D = 300 | 615M | 619.4M |

The per-tx limit on onyx is 3,000,000,000.

`SplitLines` ranges over `[]byte(s)` at 1,081 gas/byte. `strings.Split` costs 8,804 gas/byte
(SPIKES, Phase 2 profiling table).

### 2.2 Hunks and unified output: `diff.Hunks` / `diff.Unified`

- Changes separated by ≤ 2·ctx equal lines share a hunk.
- Header format is GNU style `@@ -a,b +c,d @@`; a zero-length side reports the line before the hunk.
- Test: 20 lines with lines 3 and 16 changed and ctx = 3 give the headers `@@ -1,6 +1,6 @@` and
  `@@ -13,7 +13,7 @@`; ctx = 7 merges them into one hunk.
- `Offset(hunks, da, db)` shifts hunk line numbers. The realm diffs only the chunks that differ (plus 3
  lines of context) and then offsets the hunks to file line numbers.

### 2.3 Three-way merge: `merge3.Merge`

- Algorithm: diff3 as formalised by Khanna/Kunal/Pierce.
  - Base lines matched in both ours and theirs, at the current offsets, are stable.
  - Between sync points, the region is resolved:
    - ours == base → take theirs;
    - theirs == base → take ours;
    - ours == theirs → take ours;
    - otherwise → conflict.
- Conflicts are written with git diff3 markers (`<<<<<<< ours`, `||||||| base`, `=======`,
  `>>>>>>> theirs`). `Conflict.Start`/`End` give the marker range in the output.
- Adjacent-line edits conflict, as in GNU diff3 (test "adjacent edits conflict").
- Tests:
  - 15 table cases;
  - 25 random disjoint-window merges: clean, and symmetric when ours/theirs are swapped;
  - 25 × 3 identity checks: `Merge(b,x,b) = Merge(b,b,x) = Merge(b,x,x) = x`.

### 2.4 Content-defined chunking and incremental commits: `chunk`

- A chunk ends after a line when `sha256(line)[0] & 7 == 0`, which gives 8 lines per chunk on average.
  Chunks are bounded by `MinLines = 2`, `MaxLines = 32` and `MaxChunkBytes = 65,535`.
- Chunk id = `sha256(text)`, 32 raw bytes. Per-line blame origins are stored in the chunk record, not
  in the id.
- **Manifest entry** = 35 B: id, `uint16` bytes, `uint8` lines (`EntrySize`). The byte and line counts
  let the realm locate a chunk in new content without splitting it.
- **Chunk record** (`(*Chunk).Record`): varint line count | varint run count | runs of
  (count, origin seq) | text. A 1-line amendment's chunk record is 1,221 B
  (`docs/render-samples/log.md`, `new bytes`).
- **`MatchEnds(content, old)`** hashes byte slices of the new content at the old chunks' lengths. It
  returns how many leading and trailing old chunks are unchanged. The leading run never includes the
  old last chunk unless it also ends the new file.
- **`Resplit(mid, suffix, load)`** re-chunks only the changed middle. When a cut does not land on an
  old boundary, it pulls the next old chunk in (`load`), until the cut is on a boundary again. The
  output equals `Split` of the whole file: `TestResplitIsCanonical` checks this on 60 random cases. So
  the same text always gets the same manifest and hash, whatever edit history produced it.
- Tests [`chunk_test.gno`, 8 tests]: 200 lines give 24 chunks (avg 8.3), a one-line edit creates 1 new
  chunk out of 24, and record encode/decode round-trips with origins.

### 2.5 Policies: `policy` (immutable `p/` package)

A repo picks a policy at `CreateRepo(…, policySpec)` or with the owner-only `SetPolicy`. `Merge`
calls `CanMerge`; `Review` accepts only callers for which `IsReviewer` is true.

| Constructor | Rule | Failure reason (exact string) |
|---|---|---|
| `OwnerOnly(a)` | `Merger == a`; `a` is the only reviewer | `only g1… can merge` |
| `NOfM(rs, n)` | ≥ n distinct approvals from `rs`, no rejection from `rs` | `1 of 2 required approvals`, `rejected by reviewer g1…` |
| `Unanimous(rs)` | every member of `rs` approved, no rejection | `1 of 2 reviewers approved (unanimous)` |
| `Timelock(b, p)` | `Now − ChangedAt ≥ b` blocks, then `p` | `timelock: 5 more blocks` |
| `TimelockSeconds(s, p)` | `NowTime − ChangedTime ≥ s` seconds, then `p` | `timelock: 15 more seconds` |
| `AllOf(ps...)` | every policy passes (was `All` on Day 1) | the first failing reason |

`Parse` grammar: `""`/`owner`, `nofm:N:addr,addr,...`, `unanimous:addr,...`, `timelock:N:<spec>`,
`timelock:Ns:<spec>`, `allof:<spec>|<spec>` (no nested `allof`). Rejected specs are tested: `all:owner`,
duplicate reviewers, N > M, a bad address, a negative timelock.

## 3. Realm `r/…/redline/v0`

### 3.1 Repo ids (Phase 2 B)

A repo id is `<namespace>/<name>`. The namespace is the creator's address when a user calls
`CreateRepo`, or the calling realm's package path when a realm calls it. Example ids:
`g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter` and `gno.land/r/demo/somedao/bylaws`. Two creators
can both have `charter` (`TestNamespaces`: alice, bob and a realm each create `bylaws`).
`CreateRepo` returns the id. An unknown id panics with
`redline: unknown repo "charter" (ids are <creator>/<name>)`.

### 3.2 State (Phase 2 A)

```
repos     map[string]*Repo           id -> repo;  repoOrder []string
Repo { ID, Namespace, Name, Owner, PolicySpec, Policy, CreatedAt,
       objs   [16]map[string]string  keyed object store (store.gno), bucket = key[1] & 15
                                      "c"+rawid -> commit record, "k"+rawid -> chunk record
       refs   map[string]string      branch -> packed {head, creator, height}
       sigs   map[string]string      signer -> packed {commit, pkgpath, height}
       seqIDs string                 raw commit id per seq, 32 B each
       mrs    []*MR                  merge requests, !N at index N-1
       seq, nChunks, chunkBytes, refsNew, refsShared int }
commit record (version 1, varints): seq, gen, height, time, parents, author, authorPkg, msg,
       path, ins, del, newChunks, shared, newBytes, mr,
       files [] {path, lines, bytes, hash, loc, manifest}   // manifest only if loc == 0
```

- **Why maps, not avl.** The `spikes/r/store2` live measurement: an avl insert costs about 2,100 B of
  deposit beyond the payload, and a map entry about 160 B. A map is one object, so insert gas grows
  with its size (4.3M gas at 30 entries, 13.0M at 200). Sixteen buckets keep that at 4.2M for
  200 entries. Full table in SPIKES.
- **Manifest only for changed files.** For an unchanged file, `loc` is the seq of the commit that
  holds its manifest.
- **Blame.** Origins are run-length encoded per chunk record. Lines kept from removed old chunks keep
  their origin (Myers over the removed vs the added lines); inserted lines get the new seq.
- **Commit id** = `sha256(parent ids ‖ 0 ‖ root ‖ 0 ‖ author ‖ 0 ‖ msg ‖ 0 ‖ height ‖ 0 ‖ seq)`, where
  `root = sha256(Σ path ‖ 0 ‖ hash ‖ 0)` and `hash = sha256(manifest)`. Code: `commitID()` in
  `store.gno`.

### 3.3 Commit path

`Commit(content)` works as follows:

1. `normalize` uses native `markdown.NormalizeBreaks` (0.65 gas/byte) and appends a final `\n`.
2. `chunk.MatchEnds` finds unchanged leading/trailing chunks without splitting.
3. Only the middle bytes are split into lines and `Resplit`.
4. New chunks are stored only if their id is not already stored. Only removed old chunks are decoded,
   for blame.
5. The commit record is written and `seqIDs` grows by 32 B.

Cost of a 1-line amendment on the 120-line charter: **18,111,746 gas and 2,220 B**. Phase 1 needed
355,903,254 gas and 12,951 B.

### 3.4 Write API (crossing)

| Function | Rule enforced | Panic text (prefix `redline: `) |
|---|---|---|
| `CreateRepo(cur, name, policySpec) string` | name `[a-z0-9][a-z0-9-]{0,31}`, unique per namespace; returns the id | `repo <id> already exists` |
| `SetPolicy(cur, repo, policySpec)` | owner only; rejected once main is protected | `only the owner g1… can change the policy of <id>`, `main of <id> is protected: the merge policy is frozen` |
| `ProtectMain(cur, repo)` (source HEAD; deployed on mainnet, not in the onyx-1 v0 build) | owner only, one way (no undo): afterwards `main` advances only by `Merge` (first commit on an empty `main` excepted) and the policy is frozen | `only the owner g1… can protect main of <id>`, `main of <id> is already protected`, on Commit/Patch: `main of <id> is protected: it changes only by Merge …` |
| `Commit(cur, repo, branch, path, content, parentHash, msg) string` | caller is the repo owner or the branch creator; `parentHash == head`; ≤ 64 KiB, ≤ 1000 lines, ≤ 2000 B/line, msg 1..200 B; content differs | `stale parent: main head is <12 hex>, got <12 hex>`, `… may not commit to <id> branch main …`, `no changes to PATH` |
| `Patch(cur, repo, branch, path, from, to, text, parentHash, msg) string` | replaces lines `from..to` (1-based); `to = from-1` inserts | `patch range a..b outside 1..n` |
| `Branch(cur, repo, from, name)` | anyone may branch; the creator may commit to it | `branch X already exists` |
| `Sign(cur, repo, ref) string` | records caller address and package path against the exact commit | n/a |
| `OpenMR(cur, repo, src, dst, title) int` | anyone; src ≠ dst; something to merge | `nothing to merge: bob/x is already in main` |
| `Review(cur, repo, mr, approve, note)` | reviewer under the policy, not the author, MR fresh, no repeated verdict | `authors cannot review their own merge request`, `g1… is not a reviewer under policy …`, `g1… already approved !1` |
| `Resolve(cur, repo, mr, path, content)` | MR author or repo owner; MR fresh; no conflict markers; clears reviews | `line 4 is a conflict marker`, `"X.md" is not part of !1` |
| `Refresh(cur, repo, mr) bool` | anyone; recomputes after src/dst moved | n/a |
| `Close(cur, repo, mr)` | MR author or repo owner | `only the author or the repo owner can close !1` |
| `Merge(cur, repo, mr) string` | MR open, fresh, 0 conflicts, `Policy.CanMerge` | `merge request !1 is merged`, `… is stale (target main moved to <hex>); call Refresh`, `!2 has 1 unresolved conflicts`, `cannot merge !1 yet: 1 of 2 required approvals (policy …)` |

Events: `RepoCreated`, `Commit`, `BranchCreated`, `Signed`, `PolicySet`, `MROpened`, `MRReviewed`,
`MRResolved`, `MRRefreshed`, `MRClosed`, `MRMerged`.

### 3.5 Merge requests (Phase 2 C, `mr.gno`)

- **Merge base.** This is the lowest common ancestor by generation number. Both histories are walked
  highest `gen` first, and the first commit reached from both sides is a common ancestor with maximal
  generation. `MergeBase(repo, a, b)` exposes it.
- **diff3 once.** `OpenMR` classifies each file of src:
  - same hash as dst: skipped;
  - src did not change it: skipped;
  - only src changed it: **take src** (`fsTheirs`), and its manifest is reused at merge;
  - both changed it: `merge3File`.
  `merge3File` trims chunks shared by base, dst and src at both ends (by id, without decoding). It
  decodes and diff3s only the middle and caches the result.
- **Cache format.** Each file is one packed string:
  `{path, status, dstPK, dstSK, midStart, lines, ins, del, conflicts, delta}`. `delta` is the edit
  script from dst's lines to the merged region: records of (keep k, drop d, insert n lines with text
  and blame origin). Kept lines are counts. On the demo's clean MR the merged region spans lines
  53–101 (49 lines), and the cache stores one line. That cut `OpenMR` storage from 7,945 B to
  3,050 B.
- **Cache invalidation.** The MR keeps the src/dst heads it was computed on. `Review`, `Resolve` and
  `Merge` panic when either branch moved (`is stale (...); call Refresh`). `Refresh` recomputes.
  New src commits or a `Resolve` clear all reviews. A dst move alone keeps them.
- **Merge** builds a 2-parent commit (dst head, src head) from the cache:
  - take-src files reference src's manifest;
  - merged and resolved files are rebuilt with `applyDelta` on dst's chunks and stored through the
    normal chunk path; lines inserted by the merge get the merge commit as blame origin.
  Merge runs no diff3. In the demo, Merge !1 stored **0 new chunks**: both changed chunks already
  existed, from bob's commit and v4.
- **Render reads only the cache.** `{repo}/-/mr/{n}` applies the delta to dst's chunks to show the
  region. It runs no diff or merge.

### 3.6 Read API (non-crossing, plain values only)

`Head`, `Read`, `Files`, `Log(repo, ref, n)`, `Diff(repo, a, b, path)`, `Blame`, `SignedCommit`,
`HasSignedHead`, `Stats`, `CommitInfo`, `MRInfo(repo, mr) (state, conflicts, approvals, rejects,
mergedAs, stale)`, `MergeBase`.
- `HasSignedHead` fails safe: an unknown repo, unknown branch or empty branch returns `false`.
- Refs accept a branch name, a full commit id, or a unique hex prefix of ≥ 7 chars.

### 3.7 Render routes (`render.gno`)

Repo ids contain `/`, so `/-/` separates the id from the page. Samples captured from the live gnodev
realm are in `docs/render-samples/*.md`.

| Route | Sample | Content (exact strings from the samples) |
|---|---|---|
| `""` | `home.md` | `Repo ids are <creator>/<name>…`, table `\| repo \| owner \| commits \| branches \| chunks \| chunk bytes \|` |
| `{namespace}` | `namespace.md` | `# Repos of g1jg8mtu…` |
| `{repo}` | `repo.md` | `**11** commits · **5** branches · **26** chunks stored (27352 record bytes) · **1** signatures`, `Structural sharing: 112 of 138 chunk references reused an existing chunk (81%).` |
| `{repo}/-/blob/{ref}/{path}` | `blob.md` | `120 lines · 11982 bytes · 12 chunks`, the file, a `<gno-form exec="Patch">` |
| `{repo}/-/log[/{ref}]` | `log.md` | `\| seq \| commit \| message \| lines \| new chunks \| shared \| new bytes \| height \|` |
| `{repo}/-/commit/{id}` | `commit.md` | `- merges !2`, both parents, `1 new chunks (1221 record bytes), 11 chunks shared`, a `diff` fence |
| `{repo}/-/diff/{a}..{b}/{path}` | `diff.md` | `**+4 −4** lines in 4 hunks (120 → 120 lines)` |
| `{repo}/-/blame/{ref}/{path}` | `blame.md` | `\| # \| commit \| line \|`, one row per line |
| `{repo}/-/mrs` | `mrs.md` | `\| # \| title \| branches \| state \| lines \| conflicts \| reviews \|` |
| `{repo}/-/mr/{n}` | `mr-clean.md`, `mr-conflict.md`, `mr-resolved.md` | `policy owner(g1…): can the owner merge now? **no** (1 unresolved conflicts)`, files table `\| path \| result \| lines \| +/− vs main \| conflicts \|`, the region with `<<<<<<< ours` / `\|\|\|\|\|\|\| base` / `=======` / `>>>>>>> theirs`, then Review and Merge forms |

User text is escaped with `gno.land/p/nt/markdown/sanitize/v0`: `InlineText`, `TableCell`, `CodeBlock`,
`LanguageCodeBlock("diff", …)`.

## 4. Consumer `r/…/charterdao`

- The charter repo defaults to `<deployer>/charter`, where the deployer is the origin caller at package
  init. The deployer can point it elsewhere with `SetCharter(cur, repoID)`.
- `Vote(cur, id, yes)` and `Propose(cur, title)` call `redline.HasSignedHead(CharterRepo(), "main", caller)`.
- Rejections have two exact forms:
  - `charterdao: g1… has not signed the charter (head 7dfca1aa)`
  - `charterdao: g1… signed 07cdc1da but the charter head is now 871ed89d; review the redline and sign again`
- `Render("")` embeds `redline.Render(<charter id>)`, an on-chain cross-realm Render (SPIKES §6).

## 5. Costs measured live (gnodev, `scripts/demo-local.sh`, fresh chain, commit `d914802`)

GNOT = gas × 10⁻⁹ + bytes × 10⁻⁴ (onyx: 1 ugnot per 1000 gas, 100 ugnot per byte locked).

| Tx | Gas Phase 1 | Gas Phase 2 | Storage Phase 1 | Storage Phase 2 | GNOT Phase 2 |
|---|---:|---:|---:|---:|---:|
| CreateRepo | 6.1M | 8.1M | 6,872 B | 5,338 B | 0.54 |
| Commit 120-line file | 246.5M | 37.3M | 60,705 B | 18,700 B | 1.91 |
| Commit 1-line edit | 355.9M | **18.1M** | 12,951 B | **2,220 B** | 0.24 |
| Commit 4-line edit | 355.6M | 37.9M | 25,087 B | 6,062 B | 0.64 |
| Branch | 7.0M | 9.0M | 3,257 B | 213 B | 0.03 |
| Sign | 6.6M | 8.9M | 2,167 B | 207 B | 0.03 |
| charterdao.Propose | 6.2M | 7.0M | 1,950 B | 1,950 B | 0.20 |
| charterdao.Vote (cross-realm check) | 6.1M | 6.7M | 173 B | 173 B | 0.02 |
| OpenMR, clean (49-line region) | n/a | 38.4M | n/a | 3,050 B | 0.34 |
| OpenMR, 1 conflict | n/a | 21.6M | n/a | 2,870 B | 0.31 |
| Review | n/a | 8.6M | n/a | 205 B | 0.03 |
| Resolve | n/a | 19.1M | n/a | −91 B | 0.02 gas, 0.009 refunded |
| Merge, clean (0 new chunks) | n/a | 22.1M | n/a | 894 B | 0.11 |
| Merge, resolved (1 new chunk) | n/a | 16.0M | n/a | 2,530 B | 0.27 |

Small txs use about 2M more gas than in Phase 1 because the realm package is larger (70,550 vs
28,118 source bytes) and every tx loads it. SPIKES has the step-by-step numbers.

## 6. Known limits / open items

- **Refresh discards resolutions.** After dst moves, `Refresh` recomputes the merge from scratch, so a
  `Resolve` must be repeated.
- **Conflict files report `+0 −0`.** Stats are computed only for clean or resolved files.
- **Chunk dedup keeps the first origins.** A chunk whose text already exists is reused with the blame
  origins it was stored with.
- **OpenMR VM cost grows with the region between the two sides' edits.** 49 lines cost 27.0M VM gas;
  a 12-line region costs 10.5M.
- **MR objects** are a `*MR` struct per request plus packed strings. `Review` costs 205 B.
- **[planned]** SVG commit graph as a `data:image/svg+xml` image. The CSP allows it (SPIKES §8).
- Testing rule: `testing.SetRealm` affects only the test function's own frame (SPIKES "Testing gotcha").
