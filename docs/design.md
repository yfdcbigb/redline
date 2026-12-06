# Redline: design (state after Day 1, 2026-12-06)

Every number below comes from `gno test -v` (`--- GAS:`) or from a real transaction on a local gnodev
chain running gno v1.8.1, the same release as onyx-1. Sources are given in brackets.
Planned (not yet built) items are marked **[planned]**.

## 1. Packages

Namespace: `gno.land/{p,r}/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/…` (the deploy key's address).

| Package | Files | Exported API | Tests |
|---|---|---|---|
| `p/…/redline/diff` | `diff.gno`, `hunk.gno` | `Myers(a, b []string) []Edit`, `Hunks([]Edit, ctx int) []Hunk`, `Unified([]Hunk) string`, `Hunk.Header()`, `Apply`, `Stats`, `SplitLines`, `JoinLines` | 8 |
| `p/…/redline/merge3` | `merge3.gno` | `Merge(base, ours, theirs []string) ([]string, []Conflict)`, `Regions(...) []Region` | 4 |
| `p/…/redline/chunk` | `chunk.gno` | `Split([]Line) []*Chunk`, `New`, `Hash(*Chunk) [32]byte`, `IsBoundary`, `Manifest`, `IDs`, `(*Chunk).Lines()` | 5 |
| `p/…/redline/policy` | `policy.gno` | `Policy{CanMerge(MRView) (bool, string); String()}`, `OwnerOnly`, `NOfM`, `Timelock`, `All`, `Parse(spec, owner)` | 4 |
| `r/…/redline/v0` | `redline.gno`, `read.gno`, `render.gno` | see §3 | 6 |
| `r/…/charterdao` | `charterdao.gno` | `Propose`, `Vote`, `Render` | 2 |

Total: **29 tests, all passing**. A further 12 spike tests live under `spikes/`.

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

### 2.2 Hunks and unified output: `diff.Hunks` / `diff.Unified`

- Changes separated by ≤ 2·ctx equal lines share a hunk.
- Header format is GNU style `@@ -a,b +c,d @@`; a zero-length side reports the line before the hunk.
- Test: 20 lines with lines 3 and 16 changed and ctx = 3 give the headers `@@ -1,6 +1,6 @@` and
  `@@ -13,7 +13,7 @@`; ctx = 7 merges them into one hunk.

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

### 2.4 Content-defined chunking: `chunk.Split`

- A chunk ends after a line when `sha256(line)[0] & 7 == 0`. That gives 8 lines per chunk on average,
  bounded by `MinLines = 2` and `MaxLines = 32`.
- Chunk id = `sha256(Text)`, as 32 raw bytes in a string. Per-line origins are not part of the id.
- Measured [`chunk_test.gno`]:
  - 200 lines give 24 chunks (avg 8.3);
  - a one-line edit in 200 lines creates 1 new chunk out of 24.
- sha256 costs ≈ 4,800 gas per 160-byte line and ≈ 92,000 gas per 10 KB [SPIKES §3].

### 2.5 Policies: `policy`

| Constructor | Rule | Example failure reason (exact string) |
|---|---|---|
| `OwnerOnly(a)` | `Merger == a` | `only g1… can merge` |
| `NOfM(rs, n)` | ≥ n distinct approvals from `rs`, and no reject from `rs` | `1 of 2 required approvals`, `rejected by reviewer g1…` |
| `Timelock(b, p)` | `Now - OpenedAt ≥ b`, then `p` | `timelock: 5 more blocks` |
| `All(ps...)` | every policy passes | the first failing reason |

`Parse` grammar: `owner`, `nofm:N:addr,addr,...`, `timelock:BLOCKS:<spec>`, `all:<spec>|<spec>`.

## 3. Realm `r/…/redline/v0`

### 3.1 State

```
repos avl.Tree                    name -> *Repo
Repo { Name, Owner, PolicySpec, Policy, CreatedAt,
       chunks avl.Tree            raw chunk id -> *chunk.Chunk{ID, Text, Origin, N}
       commits avl.Tree           hex id -> *CommitNode
       bySeq avl.Tree             %010d seq -> *CommitNode
       branches avl.Tree          name -> *BranchRef{Name, Head *CommitNode, Creator, CreatedAt}
       sigs avl.Tree              signer address -> *Signature{Signer, PkgPath, Commit, Height}
       seq uint32, chunkBytes int }
CommitNode { ID, Seq, Parents []*CommitNode, Gen, Author, AuthorPkg, Msg, Height,
             Files []File{Path, Manifest, Lines, Bytes}, Path, Ins, Del,
             NewChunks, SharedChunks, NewBytes }
```

- **File version** = `Manifest`, a string of concatenated 32-byte chunk ids. There are no pointer
  slices, because a pointer costs ≈ 290 B of deposit (SPIKES §5, layout D vs C).
- **Blame**: each line's origin commit seq is packed as 4 bytes in `Chunk.Origin`. `Commit` carries
  origins over unchanged lines by running `diff.Myers(old, new)`; inserted lines get the new seq.
- **Commit id** = `sha256(parent ids ‖ 0 ‖ sha256(Σ path‖0‖manifest‖0) ‖ 0 ‖ author ‖ 0 ‖ msg ‖ 0 ‖ height ‖ 0 ‖ seq)`.
  Code: `commitID()` in `redline.gno`.

### 3.2 Write API (crossing)

| Function | Rule enforced | Panic text (prefix `redline: `) |
|---|---|---|
| `CreateRepo(cur, name, policySpec) string` | name `[a-z0-9][a-z0-9-]{0,31}`, unique | `repo X already exists` |
| `Commit(cur, repo, branch, path, content, parentHash, msg) string` | caller is the repo owner or the branch creator; `parentHash == head`; ≤ 64 KiB, ≤ 1000 lines, ≤ 2000 B/line, msg 1..200 B; content differs | `stale parent: main head is <12 hex>, got <12 hex>`, `… may not commit to repo/branch (create a branch and open a merge request)`, `no changes to PATH` |
| `Patch(cur, repo, branch, path, from, to, text, parentHash, msg) string` | replaces lines `from..to` (1-based, inclusive); `to = from-1` inserts | `patch range a..b outside 1..n` |
| `Branch(cur, repo, from, name)` | anyone may branch; the creator may commit to it | `branch X already exists` |
| `Sign(cur, repo, ref) string` | records `cur.Previous().Address()` and `.PkgPath()` against the exact commit | n/a |
| `OpenMR`, `Review`, `Resolve`, `Merge` | **[planned D5]**; they currently panic | `merge requests are not implemented yet (TODO D5)` |

Every write emits an event: `RepoCreated`, `Commit` (attrs `repo, branch, id, path, ins, del, newBytes`),
`BranchCreated` or `Signed`.

### 3.3 Read API (non-crossing, plain values only)

`Head`, `Read`, `Files`, `Log(repo, ref, n)`, `Diff(repo, a, b, path)`, `Blame`, `SignedCommit`,
`HasSignedHead`, `Stats`, `CommitInfo`.
- `HasSignedHead` fails safe: an unknown repo, unknown branch or empty branch returns `false`.
- Refs accept a branch name, a full commit id, or a unique hex prefix of ≥ 7 chars.

### 3.4 Render routes (`render.gno`)

Samples captured from the live gnodev realm are in `docs/render-samples/*.md`.

| Route | Content (exact strings) |
|---|---|
| `""` | `# Redline`, table `\| repo \| owner \| commits \| branches \| chunks \| chunk bytes \|` |
| `{repo}` | `**3** commits · **2** branches · **19** chunks stored (19022 payload bytes) · **1** signatures`, `Structural sharing: 22 of 41 chunk references reused an existing chunk (53%).`, branches table, files table |
| `{repo}/blob/{ref}/{path}` | `… · 120 lines · 12187 bytes · 13 chunks`, file in a code block, and on branches a `<gno-form exec="Patch">` with a `<gno-textarea name="text" rows="8">` |
| `{repo}/log[/{ref}]` | table `\| seq \| commit \| message \| lines \| new chunks \| shared \| new bytes \| height \|`, e.g. `\| 2 \| 7a5ea1a6 \| v2: amend article 4 \| +1 −1 \| 1 \| 13 \| 1260 \| 7 \|` |
| `{repo}/commit/{id}` | `- storage: 1 new chunks (1260 payload bytes), 13 chunks shared with earlier versions`, then a ```` ```diff ```` fence |
| `{repo}/diff/{a}..{b}/{path}` | `**+5 −5** lines in 5 hunks (120 → 120 lines)`, then a ```` ```diff ```` fence |
| `{repo}/blame/{ref}/{path}` | table `\| # \| commit \| line \|`, one row per line, linking to the origin commit |

User text is escaped with `gno.land/p/nt/markdown/sanitize/v0`: `InlineText`, `TableCell`, `CodeBlock`,
`LanguageCodeBlock("diff", …)`.

## 4. Consumer `r/…/charterdao`

- `Vote(cur, id, yes)` and `Propose(cur, title)` call `redline.HasSignedHead("charter", "main", caller)`.
- Rejections have two exact forms:
  - `charterdao: g1… has not signed the charter (head 7dfca1aa)`
  - `charterdao: g1… signed 07cdc1da but the charter head is now 871ed89d; review the redline and sign again`
- `Render("")` embeds `redline.Render("charter")`, an on-chain cross-realm Render (SPIKES §6).

## 5. Costs measured live (gnodev, `scripts/demo-local.sh`)

| Tx | Gas | Storage delta |
|---|---:|---:|
| Commit 120-line file | 246.5M | 60,705 B |
| Commit 1-line edit | 355.9M | 12,951 B |
| Commit 4-line edit | 355.6M | 25,087 B |
| Sign | 6.6M | 2,167 B |
| charterdao.Vote, including the cross-realm check | 6.1M | 173 B |

Onyx prices: gas 1 ugnot / 1000 gas; storage 100 ugnot / byte. A 1-line commit therefore costs
≈ 0.36 GNOT in gas plus 1.30 GNOT locked.

**[planned D3]**
- Reduce a 1-line commit to ≤ 6 KB: merge `bySeq` into `commits` and keep a single index tree.
- Reduce it to ≤ 150M gas: compare manifests first, and unpack only chunks whose id changed.

## 6. Known limits / open items

- **[planned D4]** Repo names are global, first come first served. The original idea, namespacing by
  the caller's path, is not built.
- **[planned D5]**
  - merge requests: `OpenMR` computes and stores `merge3.Regions` once;
  - `Review`;
  - `Merge` under `Policy.CanMerge`;
  - merge base via `Gen` (generation numbers);
  - a resolution commit with 2 parents.
- **[planned D6]** SVG commit graph as a `data:image/svg+xml` image. The CSP allows it: gnoweb's
  `img-src 'self' data:` (SPIKES §8).
- Testing rule: `testing.SetRealm` affects only the test function's own frame (SPIKES "Testing gotcha").
