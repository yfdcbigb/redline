# Redline

**Version control, review and signatures for DAO charters, inside a gno.land contract.**

- **What:** a DAO charter kept as a repository in a realm: commits, branches, merge requests under a review policy with a timelock, and signatures on an exact commit.
- **Live on Gno.land mainnet (gnoland-1):** all 8 packages, see the [table below](#on-gnoland-mainnet-gnoland-1): the `redline/v0` realm with a demo repo whose `main` is protected, [charterdao/v1](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1), a DAO realm that owns its charter repo (amendment #1 proposed, voted and executed on mainnet), and [signgate](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate), where only signers of the current charter may post. The earlier onyx-1 testnet deployment stays up ([appendix](#appendix-onyx-1-testnet)).
- **Gno-native:** diff, three-way merge and blame run inside the contract, and `HasSignedHead(repo, branch, who)` is a plain read that any realm can import to gate an action on "signed the exact current text".
- **Verify in 2 minutes:** click through the [60-second mainnet tour](#60-second-mainnet-tour) (no wallet), or open the [web page](https://yfdcbigb.github.io/redline/app/) (live charterdao/v1 state from Gno.land mainnet by default, `?chain=onyx-1` for the testnet; read-only without a wallet; [details](#web-page-adena)). To send transactions yourself, run [Try it on onyx-1](#try-it-on-onyx-1) (copy-paste gnokey block, 9 txs; it took about a minute on onyx-1).
- **Caveat:** on mainnet the demo repo `handbook` uses `ProtectMain`, so even its owner can change `main` only by a merge request, and the charter of `charterdao/v1` is owned by the DAO realm, which has no function that writes `main` or the policy. A repo owned by a person that is *not* protected (and every repo on the older onyx-1 v0 build, which lacks `ProtectMain`) still lets its owner commit to `main` and change the policy, so there the timelock and n-of-m review bind only non-owners ([Known limitations](#known-limitations), [onyx-1 v0 vs mainnet build](#onyx-1-v0-vs-mainnet-build)).

A DAO's charter, bylaws or a contract between members is usually an opaque blob: a PDF on a website, or a hash
of one stored on chain. Nobody can see on chain what changed between two versions, who wrote which clause, who
approved the change, or which exact text a member agreed to. Redline turns such a document into a live
repository on gno.land. You commit to it, branch it, open merge requests, see a word-level redline (diff) and
per-line blame, merge under a review policy with a timelock, and sign an exact commit. Other contracts can
check those signatures: the included `charterdao` lets only members who signed the *current* charter vote.

Why Gno: the contract source is on chain and readable, so members can audit the rules they sign under; realms
render Markdown, so the repository, diffs, blame and merge requests are web pages served by the contract
itself through gnoweb; cross-realm calls let any realm read Redline's state; `chain/runtime` and crossing
calls (`cur.Previous()`) give every commit, review and signature an authenticated author and a block height;
and gas is cheap enough to run Myers diff, three-way merge and blame on chain (a 1-line amendment to a
123-line charter costs about 0.02 GNOT in fees on onyx-1).

> Redline is an independent hackathon project, not an official Gno.land / Gnolang product.

> **TL;DR** Redline is git for a DAO's charter, inside a gno.land realm: commits, word-level diffs, blame,
> merge requests with on-chain policies (timelock, n-of-m review, protected `main`), and signatures on an exact
> version that other realms can check (`HasSignedHead`). It is deployed on **Gno.land mainnet (gnoland-1)**,
> together with a DAO that owns its own charter and a board only signers of the current charter may post to.

## On Gno.land mainnet (gnoland-1)

All 8 packages were submitted on 2026-12-12 18:44–18:46 UTC (heights 2236735–2236764) from
`g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt` (the same key as on onyx-1) and enabled by the package approvals oracle
(all 8 live by 2026-12-14/15 UTC). They are built from this repo's source HEAD, `ProtectMain` included. The demo
ran on 2026-12-16 05:35–05:49 UTC: 32 txs. Times in this README are UTC; the raw logs in `docs/` record UTC+8.

| What | Link |
|---|---|
| Redline core realm | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 |
| Charter DAO v1 (owns its charter repo, no admin) | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1 |
| Its charter repo (v2 after proposal #1) | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter |
| Amendment proposal #1 (executed, 3 of 4 yes) | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1 |
| signgate (sign-gated board) | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate |
| Demo repo `handbook` (protected main, 20-block timelock + 2-of-3 review, MR !1 merged) | https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook |
| Wallet page (Adena), defaults to mainnet | https://yfdcbigb.github.io/redline/app/ (`?chain=onyx-1` for the testnet) |
| Library packages | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/{pack,diff,policy,merge3,chunk}` |
| Every mainnet tx (heights, gas, deposits) | [docs/mainnet-log.md](docs/mainnet-log.md) |

charterdao/v1's founding members on mainnet are three demo accounts (alice, bob, carol) and the project author's
own wallet (`g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`). The demo also checked the expected refusals (an owner
`Patch` of protected `main`, a `Merge` before the timelock, an early `Execute`, a deployer `Patch` of the DAO's
`main`, a `Post` by a non-signer); on mainnet these were simulated with `gnokey -simulate only`, not broadcast
(simulated, logged in [docs/mainnet-log.md](docs/mainnet-log.md)). The deployer's balance went from 50 to 21.618
GNOT (fees, package deposits, and 5.6836 GNOT sent to the four demo accounts and the 4th member's wallet). How it was deployed and rehearsed:
[docs/mainnet-plan.md](docs/mainnet-plan.md), [docs/mainnet-rehearsal.md](docs/mainnet-rehearsal.md).

**Demo video (mainnet):** https://youtu.be/nKY-eesbDck (read-only walkthrough of the live mainnet deployment; no wallet session)

**onyx-1 demo video (3:28, recorded on the testnet):** https://youtu.be/xQELrWjdFbU

Development note: the first-day commits (2026-12-06) are large because the first version was written and tested
with AI assistance that same day and committed in a few big steps; later work is in smaller commits.

## 60-second mainnet tour

No wallet needed; every page is rendered by the contracts through gnoweb.

1. **[Demo repo `handbook`](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook)**:
   branches, files, signatures and a commit graph drawn by the contract; `main` is marked protected.
2. **[Merge request !1](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook/-/mr/1)**:
   the policy `allof(timelock 20 blocks, 2-of-3)` with each rule's state, the two approvals, and the merge after the
   timelock opened.
3. **[Redline v1 → main of HANDBOOK.md](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook/-/diff/30f0a5ed..main/HANDBOOK.md)**
   (word-level ~~old~~ **new**) and **[blame](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook/-/blame/main/HANDBOOK.md)**
   (which commit and author wrote each line).
4. **[charterdao/v1](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1)**: a DAO that owns
   its charter repo, its members, who signed which version, and its proposals; then
   **[proposal #1](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1)**, executed with
   3 yes of 4 members.
5. **[The charter's history](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/log)**
   and the **[v1 → v2 redline](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/diff/67a736cf..982aa03b/CHARTER.md)**:
   `main` moved only when `Execute` merged the passed amendment (v2 head `982aa03b`).
6. **[signgate](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate)**: a board where only
   addresses that signed the current charter head may post.
7. **[Web page](https://yfdcbigb.github.io/redline/app/)**: the same charterdao/v1 state read from mainnet in the
   browser. Then [docs/mainnet-log.md](docs/mainnet-log.md) for every tx and the simulated refusals.

## Web page (Adena)

[https://yfdcbigb.github.io/redline/app/](https://yfdcbigb.github.io/redline/app/) ([source](docs/app/)) is a static page on GitHub Pages: no backend, no build step, no external
scripts. It reads the charter, members, signatures and proposals of `charterdao/v1` straight from the public RPC
of the selected network, so without a wallet it is read-only. The network comes from `?chain=gnoland-1` (Gno.land
mainnet) or `?chain=onyx-1` (also `?net=mainnet|testnet`); without one the page uses mainnet if `charterdao/v1`
answers there, else onyx-1, and it has a switch at the top. With the [Adena](https://adena.app) extension it can
also send transactions, each one approved in Adena's own popup; the page never sees keys. A connected member can
sign the current charter head on `redline/v0`, propose an amendment (from a branch that already exists in the
charter repo), propose adding or removing a member, and vote; anyone connected can execute a proposal after its
voting period. Only the DAO's members can propose or vote: the project's demo accounts alice, bob and carol, and a
4th member, the project author's own wallet (a founding member on mainnet; on onyx-1 it was added by the passed
add-member proposal #2, see [docs/onyx-charterdao-v1-log.md](docs/onyx-charterdao-v1-log.md)). For other visitors
the page stays a viewer plus Execute. Status: wallet flow checked against a mock Adena in a headless browser, and
tested with the real extension on onyx-1 on 2026-12-12 16:18 UTC: the 4th member signed charter v2 from Adena
(`HasSignedHead` is true for that account).

## Who would use this

Intended users; outside the demo, nobody uses Redline yet.

- **DAOs, including GovDAO-style bodies, amending a charter or constitution**: each amendment is a reviewed,
  timelocked merge request with a word-level redline, and votes count only from members who signed the text in
  force (what `charterdao` does).
- **Realms with terms of use or a licence** that other realms gate on: keep the text in a Redline repo and check
  `HasSignedHead` before the action, so every change to the terms forces re-acceptance.
- **Multisig-reviewed config or parameter documents** (fee schedules, allowlists, risk parameters kept as text):
  n-of-m stewards approve each change, and anyone can read the diff and the blame.
- **Open-source licences, codes of conduct and contributor agreements**, with a record of who signed which exact
  version.
- **Agreements between a DAO and a contributor** (grants, service terms): both sides sign the same commit id, and
  any later edit makes both signatures stale.
- **Gno package authors and reviewers**: `redline pkgdiff` shows what changed between two published package
  versions ([gnolang/gno#6455](https://github.com/gnolang/gno/issues/6455)).

Gating a realm on a signed document takes a few lines (a sketch; `HasSignedHead` is the deployed v0 read function
`HasSignedHead(repo, branch string, who address) bool`). A complete, tested example is
[`r/signgate`](r/signgate/signgate.gno) ([live](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate)): a message board where `Post` works only for
addresses that signed the current head of the `charterdao/v1` charter.

```go
package licensegate

import redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"

const terms = "g1…/terms" // a Redline repo id "<creator>/<name>"

// Use runs only for callers who signed the exact current head of the terms.
func Use(cur realm) {
	who := cur.Previous().Address()
	if !redline.HasSignedHead(terms, "main", who) {
		panic("sign the current terms first: Sign(" + terms + ", main)")
	}
	// ... the gated action
}
```

## Architecture

```
  gnoweb (Markdown, SVG graph, forms)          redline CLI (Go, off-chain, stdlib only)
          |  Render(path)                        push:    local file -> one Patch or Commit tx
          v                                      pkgdiff: two package versions -> unified diff
  +--------------------------------------------------------------------------+
  | r/.../redline/v0   the realm: state, write API, read API, Render         |
  |   repos <creator>/<name>: commits, branches, chunk store, merge          |
  |   requests, reviews, signatures                                          |
  +----+-------------+-------------+--------------+--------------+-----------+
       |             |             |              |              |
  p/.../diff    p/.../merge3   p/.../chunk    p/.../policy   p/.../pack
  Myers O(ND),  diff3 with     content-       owner, nofm,   varint
  hunks         conflict       defined        unanimous,     records
                regions        chunks         timelock, allof

  r/.../charterdao --- HasSignedHead, SignedCommit, Version, Head, Log, Render ---> redline/v0
```

- **`p/redline/*`**, pure packages: `diff` (Myers line diff, hunks, unified output), `merge3` (diff3 three-way
  merge with conflict regions), `chunk` (content-defined chunking: a file is stored as chunks keyed by sha256, so
  an amendment stores only the chunks it touches), `policy` (merge policies and their parser), `pack` (compact
  varint records, because every stored byte costs a deposit).
- **`r/redline/v0`**, the realm. Write API (crossing): `CreateRepo`, `SetPolicy`, `ProtectMain` (mainnet build; not in the onyx-1 v0), `Commit`, `Patch`, `Branch`,
  `Sign`, `OpenMR`, `Review`, `Resolve`, `ResolveRegion`, `Refresh`, `Close`, `Merge`. Read API (plain values, for
  other realms and `vm/qeval`): `Head`, `Read`, `Files`, `Log`, `Diff`, `Blame`, `SignedCommit`, `HasSignedHead`,
  `Signatures`, `Version`, `Stats`, `CommitInfo`, `MRInfo`, `MergeBase`, `MainProtected` (mainnet build). `Render` serves the home page, namespace,
  repo, graph, blob, blame, log, commit, diff, MR list and MR pages. Routes and storage layout: [docs/design.md](docs/design.md).
- **`r/charterdao`** (onyx-1 only), a minimal consumer: `Propose` and `Vote` require `redline.HasSignedHead(charter, "main",
  caller)`, so after every amendment each member must read the redline and sign again.
- **`r/charterdao/v1`** (on mainnet and onyx-1): a DAO realm that creates and owns its charter repo, with no admin; members
  propose and vote, and `main` changes only when `Execute` merges a passed amendment ([docs/charterdao-v1.md](docs/charterdao-v1.md)).
- **`r/signgate`** (on mainnet and onyx-1): the smallest import example, a board whose `Post` requires `HasSignedHead` on the
  `charterdao/v1` charter.
- **`cmd/redline`**, the off-chain CLI (below).

Prior art: Gitopia, a Cosmos chain, hosts git with the objects stored off-chain. Redline computes diff, merge and
blame in the contract, so other contracts can use the results. `gno.land/p/onbloc/diff` exists in the examples but
diffs characters only; Redline needed a line-level one (SPIKES.md §7).

### How the timelock and signatures work

**Policy.** Each repo has a merge policy, set by `CreateRepo(name, spec)` or later by the owner with `SetPolicy`.
`policy.Parse` reads the spec:

| Spec | Merge allowed when |
|---|---|
| `""` or `owner` | the owner merges |
| `nofm:2:g1a,g1b,g1c` | at least 2 of the listed reviewers approved and none of them requested changes |
| `unanimous:g1a,g1b` | every listed reviewer approved |
| `timelock:40:<spec>` | 40 blocks have passed since the MR's last content change, then `<spec>` holds (`timelock:3600s:<spec>` counts seconds of block time) |
| `allof:<spec>\|<spec>` | every sub-policy holds |

Only reviewers named in the policy may review, never the MR's author, and only while the MR is up to date. The
timelock clock starts at `OpenMR` and restarts on every change to the proposed content: new commits on the source
branch (picked up by `Refresh`) and conflict resolutions (`Resolve`, `ResolveRegion`). Those changes also clear
the reviews. When only the target branch moves, `Refresh` recomputes the merge (and any conflicts) but keeps the
existing approvals and the timelock clock ([r/redline/v0/mr.gno](r/redline/v0/mr.gno), `Refresh`), so an approval
refers to the source branch as approved, not necessarily to the exact merge result. `Merge` refuses an MR that is
stale, has unresolved conflicts or does not satisfy the policy at the current block height, for example
`redline: cannot merge !1 yet: timelock: 33 more blocks (policy allof(timelock(40,2-of-3(…))))`. The MR page
shows each rule with its state, including the block at which the lock opens. The mainnet `handbook` repo uses
`allof:timelock:20:nofm:2:<alice>,<bob>,<carol>`; the onyx-1 demo repo uses `allof:timelock:40:nofm:2:<alice>,<bob>,<carol>`.

**Who the rules bind.** Until `main` is protected, the repo owner can commit to `main` directly and can change the
policy with `SetPolicy`, so the rules bind only non-owners. `ProtectMain` (mainnet build) ends that for good: `main`
then moves only by `Merge`, for the owner too, and the policy is frozen. When the owner is a realm with no write
calls, as for the `charterdao/v1` charter, nobody can use the bypass either. See [Known limitations](#known-limitations).

**What is signed.** `Sign(repo, ref)` resolves `ref` (a branch or commit id) to one commit at that moment and
stores, for the caller, that commit id and the block height. The caller is `cur.Previous()`: the account that
signed the transaction, or the realm that called `Sign`. The chain has already authenticated it, so there is no
separate off-chain signature to check. A commit id is
`sha256(parents | root | author | msg | height | seq)`, where `root` hashes every file's path and
`sha256(manifest)` and the manifest lists the sha256 ids of the file's chunks. So a signature pins the exact
bytes of every file and the whole history behind them. Each address has one current signature per repo; signing
again replaces it.

**How verification works.** `HasSignedHead(repo, branch, who)` is true only if `who`'s signature points at the
branch's *current* head. Any later commit or merge on that branch makes every earlier signature stale. It fails
safe: an unknown repo, unknown branch or empty branch gives `false`. `SignedCommit(repo, who)` returns the
signed id, and `Version(repo, branch, id)` returns its position on the branch's first-parent history (3 for
v3). Any realm can import the realm and call these. `charterdao` does exactly that: a member who signed v3
gets `signed v3 (…) but the charter head is now v4 (…); review the redline and sign again`.

## CLI

`cmd/redline` is a Go program using only the standard library. Build it with `go -C cmd/redline build -o redline .`
(`redline.exe` on Windows). Both examples were run as written against onyx-1 on 2026-12-06 13:48 UTC.

```sh
# diff two published versions of a package (read-only vm/qfile queries, no key), see gnolang/gno#6455
redline pkgdiff -remote $REMOTE -stat \
  gno.land/p/g1magld5ptgzaktqcexxq0pgq5lmdf0kz6re8hlv/addrset/v0 gno.land/p/g1magld5ptgzaktqcexxq0pgq5lmdf0kz6re8hlv/addrset/v1
#  changed   README.md  +26 -3
#  ...
# 6 files: 0 added, 2 removed, 3 changed, 1 unchanged; +60 -222 lines

# plan the smallest tx that turns the branch into a local file (dry run: prints the plan and a gnokey command)
printf '# Notes\nline two, edited\nline three, fixed\n' > notes.md
redline push -remote $REMOTE -chainid $CHAINID -repo $REPO -path notes.md -key me -msg "edit line two" notes.md
# # +1 -1 lines, 1 hunk (0 context), 3 -> 3 lines; mode Patch: single contiguous region: old lines 2..2 -> 1 new line
# gnokey maketx call -pkgpath gno.land/r/…/redline/v0 -func Patch -args <repo> -args main -args notes.md -args 2 -args 2 ...
```

(`$REMOTE`, `$CHAINID` and `$REPO` as in [Try it](#try-it-on-onyx-1); without `-remote` both commands default to a
local gnodev at `127.0.0.1:26657`.) `push` reads the branch head over RPC, diffs with the same Myers algorithm as
the realm, and emits one `Patch` for one changed region or a `Commit` for several regions or a new file. It sends any edit the
realm accepts. The printed command uses push's defaults `-gas-wanted 3000000000 -gas-fee 3000000ugnot`, which
suit gnodev. On onyx, size the gas by simulation instead: send the same `-func`/`-args` with the `rl` helper from
Try it, or pass `-gas-wanted`/`-gas-fee`. `-broadcast` makes push run gnokey itself with an empty password on
stdin, so it only works for keys without a password (gnodev's `devtest`). The demo on onyx planned every push with
the dry run and sent it with simulated gas (`scripts/onyx/demo.sh`). `pkgdiff` pairs files by name, prints unified
hunks (or per-file counts with `-stat`) and a summary line. It exists because there is no way on chain to see what
changed between two package versions ([gnolang/gno#6455](https://github.com/gnolang/gno/issues/6455)). Flags and
sample outputs: [cmd/redline/README.md](cmd/redline/README.md), [docs/pkgdiff-onyx.txt](docs/pkgdiff-onyx.txt),
[docs/push-local.txt](docs/push-local.txt).

## Tests

**96 Gno tests and 23 Go tests, all passing** (re-run one package at a time on 2026-12-12 with gno v1.8.1;
`gno lint`, `go vet` clean):

| Package | Tests |
|---|---:|
| `p/redline/pack` | 3 |
| `p/redline/diff` (including a golden test shared with the Go port) | 9 |
| `p/redline/merge3` (15 table cases + 75 property checks) | 4 |
| `p/redline/chunk` | 8 |
| `p/redline/policy` | 7 |
| `r/redline/v0` (including 4 protected-`main` tests) | 38 |
| `r/charterdao` | 4 |
| `r/charterdao/v1` | 20 |
| `r/signgate` | 3 |
| `cmd/redline` (Go) | 23 |

```sh
for p in p/redline/pack p/redline/diff p/redline/merge3 p/redline/chunk p/redline/policy r/redline/v0 r/charterdao \
         r/charterdao/v1 r/signgate; do
  gno test ./$p
done
(cd cmd/redline && go test ./...)
```

On Windows use the patched `gno` from `scripts/build-gno-windows.sh` (see [docs/development.md](docs/development.md)).
The local chain, the full local demo and the onyx deploy scripts are described there too. The code is 9,125 lines
of Gno in `p/` and `r/` and 2,216 lines of Go in `cmd/redline`.

## Upstream contributions

Found while building Redline on Windows and filed against gnolang/gno (state checked 2026-12-06):

- [gnolang/gno#6581](https://github.com/gnolang/gno/pull/6581) "fix(gnovm): use slash-separated import path for
  modcache packages": **open**. Fixes `gno test` on Windows for packages with external imports.
- [gnolang/gno#6582](https://github.com/gnolang/gno/pull/6582) "fix(gnovm): avoid nil FileInfo deref in
  fileExists/dirExists": **open**. Fixes a nil-pointer crash that hid type-check errors.
- [gnolang/gno#6455](https://github.com/gnolang/gno/issues/6455) "gnoweb: show source diffs between package
  versions" (open issue, not ours): `redline pkgdiff` addresses it from the command line today.

## Known limitations

- **The owner of an unprotected repo can bypass the merge policy.** `checkWrite`
  ([r/redline/v0/redline.gno:247-255](r/redline/v0/redline.gno#L247-L255)) lets the repo owner, like a branch's
  creator, `Commit` or `Patch` any branch directly, `main` included, unless `main` is protected. `SetPolicy`
  ([redline.gno:113-121](r/redline/v0/redline.gno#L113-L121)) lets the owner replace the policy at any time until
  then. So in an unprotected repo the timelock and the N-of-M review bind only non-owners. The onyx-1 v0 build has
  no `ProtectMain`, and its demo shows this: v2 ("add the repair café", demo-log step 15) and v3 ("quorum two
  fifths", step 26) are direct owner Patches to `main` with no merge request, and v3 is the change that made !2
  conflict. Article 8.2 of the sample charter ("an amendment is proposed as a branch and a merge request") is
  therefore not enforced against the owner there. There are two fixes, both deployed on mainnet:
  - (a) Let a realm with no write entry point own the repo. `CreateRepo` called from a realm makes that realm the
    owner ([redline.gno:82-88](r/redline/v0/redline.gno#L82-L88)). If the realm has no function that calls `Commit`,
    `Patch` or `SetPolicy`, nobody can use the owner rights, and `main` changes only through merge requests under
    the policy. A DAO realm built this way, [`r/charterdao/v1`](docs/charterdao-v1.md), needs no new redline
    version, so it also runs on the onyx-1 v0. It was deployed on onyx-1 on 2026-12-12 and ran one amendment cycle
    there: bob proposed, the three members voted yes, dave (not a member) executed it after the 40-block window, and
    `main` moved from v1 to v2; a `Patch` of `main` by the deployer was refused ([log](docs/onyx-charterdao-v1-log.md)).
    On mainnet, proposal #1 was executed the same way, and a deployer `Patch` of `main` was refused (simulated,
    logged in [docs/mainnet-log.md](docs/mainnet-log.md)). This covers only repos owned by such a realm.
    [`r/signgate`](https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate) shows another realm gating
    on that charter.
  - (b) Protected `main` (mainnet build; not in the onyx-1 v0). `ProtectMain(repo)` is a one-way owner call: there
    is no function that turns it off. Afterwards `Commit` and `Patch` to `main` fail for everyone, owner included
    (`main of <id> is protected: it changes only by Merge`), except the first commit on an empty `main`; `main`
    moves only by `Merge` of a merge request; and `SetPolicy` fails (`the merge policy is frozen`), so the review
    rule cannot be weakened afterwards: set the final policy first, then protect. Other branches are unaffected.
    The repo page shows "🔒 main protected" and `MainProtected(repo)` reads the flag. With the option off nothing
    changes. Tests: `r/redline/v0/protect_test.gno`. The mainnet `handbook` repo is protected; an owner `Patch` of
    its `main` was refused (simulated, logged in [docs/mainnet-log.md](docs/mainnet-log.md)). Protection is opt-in:
    a person-owned repo whose owner never calls `ProtectMain` keeps the bypass.
- **gnokey hints on gnoweb pages name gnodev and onyx-1, not mainnet.** The gnokey commands that the realm prints
  on its home, repo, file and merge-request pages use `-chainid $CHAINID -remote $REMOTE`, and the line saying what
  to set them to offers only gnodev and onyx-1 values; the home page's help text likewise names
  `-chainid dev` and `-chainid onyx-1` ([render.gno](r/redline/v0/render.gno), `gnokeyEnv` and `renderHome`). On
  mainnet use `-chainid gnoland-1 -remote https://rpc.gno.land:443`. Deployed packages are immutable, so fixing the
  text needs a new realm version.
- **A branch named like a short commit id shadows that commit.** Wherever a ref is accepted, `resolve`
  ([redline.gno:497-517](r/redline/v0/redline.gno#L497-L517)) looks up a branch of that name first and only then
  treats the ref as a commit id or a unique id prefix of 7 or more hex characters. Branch names may be any
  `[a-z0-9][a-z0-9/-]{0,39}`, so a branch named, say, `982aa03b` takes precedence over the commit with that prefix:
  in `Read`, `Files`, `Log`, `Diff`, `Blame`, `CommitInfo`, `Version`, `MergeBase`, `Sign`, `Branch` (its `from`)
  and in gnoweb pages such as `/-/commit/…`, `/-/blob/…` and `/-/diff/<a>..<b>/…`, whose links use 8-character
  short ids. A full 64-character commit id can never
  be a branch name (40 characters at most), so check and sign full commit ids; `Sign` returns the full id it
  recorded. A fix is planned for a later version.
- **onyx-1's first charterdao panics without a charter.** The `r/charterdao` deployed on onyx-1 (not on mainnet)
  starts out pointing at `<deployer>/charter`; until the admin calls `SetCharter` with an existing repo, its Render
  page panics with `redline: unknown repo`, because `redline.Head` panics for an unknown repo id. On onyx-1 the
  charter was set at height 1665681, so the live page works. Fixed in this repo's source: Render now shows "No
  charter set yet - the admin must call SetCharter …" and `Propose`/`Vote` fail with the same message (test
  `TestNoCharterYet`). The check asks `redline.Render`, which never panics, so it works against the deployed
  `redline/v0` unchanged. Deployed packages are immutable, so the fix takes effect on the next deploy.
- **Signature history is partial.** Each address keeps one current signature per repo; signing again replaces
  it. Earlier signatures survive only as `Signed` events in the tx results, not in queryable state.
- **onyx-1 is a testnet** and may be reset; the onyx-1 links and tx hashes would then disappear. The logs in
  `docs/` keep the record, and `scripts/onyx/` can redeploy and rerun the demo.
- **File limits**: 64 KiB, 1,000 lines and 2,000 bytes per line per file, 96-byte paths, 200-byte messages.
  Text only; there is no binary content and no rename tracking.
- **Storage deposit dominates cost**: creating a repo locks 0.57–0.75 GNOT (measured) and a 123-line first commit
  1.16 GNOT; amendments that touch few chunks are cheap (0.2 GNOT for a 1-line change).
- **charterdao Render is the heaviest page** (95.5M gas, 3.2% of the query cap): each `version` lookup walks
  main's first-parent history. Fine at demo scale; a long history would need a cache.
- **`redline push -broadcast`** only works for keys with an empty password, and its default gas flags are sized
  for gnodev; on onyx use the dry run and send with simulated gas (see [CLI](#cli)).
- **gno v1.8.1 on Windows** needs the patched `gno` for tests (upstream fixes pending, see above).

## Appendix: onyx-1 testnet

The first deployment, on the onyx-1 testnet. It stays up unchanged and runs the older v0 build (no `ProtectMain`).

### Live on onyx-1

Deployed 2026-12-06 11:58–12:04 UTC: 7 packages. The full demo ran 12:07–12:16 UTC: 48 steps,
39 OK, 9 expected rejections, 0 surprises. Every tx is logged in [docs/onyx-deploy-log.md](docs/onyx-deploy-log.md)
and [docs/onyx-demo-log.md](docs/onyx-demo-log.md). Times in this README are UTC; the raw logs in `docs/` record
UTC+8.

Base URL `https://onyx.testnets.gno.land`, realm `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0`,
demo repo `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter`. A Render path follows `:`, and `/-/` separates the
repo id from the page.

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
| charterdao/v1: DAO-owned charter, members, signatures, proposals | [charterdao/v1](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1) |
| charterdao/v1 proposal #1 (amendment, executed by a non-member after the vote) | [charterdao/v1:p/1](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1) |
| The DAO-owned charter repo (owner = the charterdao/v1 realm) | [:…/charterdao/v1/charter](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter) |
| Web page: charterdao/v1 charter, members, proposals; Adena actions (static, no backend) | [yfdcbigb.github.io/redline/app/?chain=onyx-1](https://yfdcbigb.github.io/redline/app/?chain=onyx-1) |
| signgate: posts only from addresses that signed the current charter | [signgate](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate) |
| Realm source, function forms | [v0$source](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$source), [v0$help](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help) |
| p/ packages | [pack](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack), [diff](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff), [merge3](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3), [chunk](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk), [policy](https://onyx.testnets.gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy) |

All of these URLs returned HTTP 200 with rendered content on 2026-12-06; the four charterdao/v1 and signgate rows
were added and checked (HTTP 200) on 2026-12-12, as was the web page row. Their deploy and amendment cycle (15 txs,
UTC times) is logged in [docs/onyx-charterdao-v1-log.md](docs/onyx-charterdao-v1-log.md).

**onyx-1 demo video (3:28):** https://youtu.be/xQELrWjdFbU

[![Redline onyx-1 demo video](https://img.youtube.com/vi/xQELrWjdFbU/maxresdefault.jpg)](https://youtu.be/xQELrWjdFbU)

**Two things in the demo data that look inconsistent.** (a) Article 8.4 of the live charter says an amendment waits
"a timelock of 100 blocks". That is prose from the sample charter ([examples/charter.md](examples/charter.md)); the
contract never reads it. What it enforces is the repo policy, `allof:timelock:40:nofm:2:<alice>,<bob>,<carol>`, so
40 blocks. (b) MR !2 is titled "Quorum of one quarter" because that was bob's proposal (Art. 6.4, "one third" →
"one quarter"). Meanwhile the owner changed `main` to "two fifths" (v3, demo-log step 26), so !2 conflicted. Bob
resolved the region as "three tenths", the reviewers approved that ("three tenths is the compromise"), and it was
merged. Redline has no call to rename a merge request, so the title and the merge commit message keep the original
proposal; the merged text says three tenths.

### onyx-1 v0 vs mainnet build

Deployed packages are immutable. On onyx-1 the redline packages run the code deployed on 2026-12-06;
`charterdao/v1` and `signgate` were added there on 2026-12-12 on top of that same `redline/v0`. The mainnet
packages were built later from source HEAD, so the two differ:

| Item | onyx-1 | gnoland-1 (mainnet) |
|---|---|---|
| Protected `main` (`ProtectMain`, `MainProtected`): `main` moves only by `Merge`, owner included | not in the 2026-12-06 v0 | deployed; the `handbook` demo repo uses it |
| `charterdao/v1`: a DAO realm owns the charter repo, no admin, amendments merged only by vote ([design](docs/charterdao-v1.md)) | deployed 2026-12-12, block 1797402 ([live](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1), [log](docs/onyx-charterdao-v1-log.md)); the 4th member joined by proposal #2 | deployed; the 4th member is a founding member; proposal #1 executed |
| `signgate`: ~40-line example realm, `Post` only after signing the current charter head | deployed 2026-12-12, block 1797432 ([live](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate)) | deployed |
| `r/charterdao` (first consumer, admin-set charter) | deployed 2026-12-06; the no-charter fix (Render explains a missing charter instead of panicking) is in source only | not deployed |
| Web page: read-only view of `charterdao/v1`, plus sign / propose / vote / execute through Adena ([page](https://yfdcbigb.github.io/redline/app/)) | `?chain=onyx-1`; tested with the real Adena extension on 2026-12-12 | the default network |

### 60-second tour on onyx-1

1. **[charterdao](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao)**: the
   charter's current version, who signed which version (and so who may vote), the proposals and votes, and the
   latest amendment as a redline rendered by the Redline realm (a cross-realm `Render` call).
2. **[Demo repo](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter)**:
   branches, files, signatures, and a ready gnokey command plus a gnoweb form link for every action.
3. **[Commit graph](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/graph)**:
   an SVG drawn by the contract, with the two merges.
4. **[Redline v1 → main](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/diff/0c6066b1..main/CHARTER.md)**
   (word-level ~~old~~ **new**) and **[blame](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/blame/main/CHARTER.md)**
   (which commit and author wrote each line).
5. **[Merge requests](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mrs)**:
   open [!2](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mr/2)
   (a conflict with main, resolved region by region, merged after a 40-block timelock) and
   [!3](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mr/3)
   (still open: the policy checks and the review forms).
6. **[docs/onyx-demo-log.md](docs/onyx-demo-log.md)**: the same story as transactions, including the merges the
   timelock refused (`timelock: 33 more blocks`) and the votes charterdao rejected for stale signatures.

### Try it on onyx-1

**Verified on onyx-1 on 2026-12-06 between 13:43:39 and 13:44:37 UTC**: the block below ran in order, with
two existing demo keys standing in for `me` and `friend`. All 9 txs and the 3 queries succeeded (repo
`g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s/tryit-20025`). Each step carries its verification time, and every tx hash is in
[docs/onyx-demo-log.md, "Try-it verification"](docs/onyx-demo-log.md#try-it-verification). The 9 txs cost
0.1332 GNOT in fees plus 1.2393 GNOT of storage deposit, 0.57 GNOT of that for `CreateRepo` alone.

You need `gnokey` (gnolang/gno v1.8.1), bash, and two keys: you own the repo, a friend sends a change. Get onyx
GNOT for both from [faucet.gno.land](https://faucet.gno.land). Every call is simulated first, and the fee covers
the simulated gas plus 30%.

```sh
export CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443
RL=gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
gnokey add me; gnokey add friend          # or reuse existing keys
ME=g1...; FRIEND=g1...                    # their addresses (gnokey list)

# rl <key> <Func> [args...]: simulate the call to size the gas, then broadcast it with 30% headroom
# at onyx's minimum gas price (1 ugnot per 1000 gas). gnokey asks for the password twice.
rl() {
  local key=$1 fn=$2 a=() x sim used want; shift 2
  for x in "$@"; do a+=(-args "$x"); done
  sim=$(gnokey maketx call -pkgpath $RL -func $fn "${a[@]}" -gas-wanted 100000000 -gas-fee 100000ugnot \
    -simulate only -broadcast -chainid $CHAINID -remote $REMOTE $key) || { printf '%s\n' "$sim"; return 1; }
  used=$(printf '%s\n' "$sim" | sed -n 's/^GAS USED: *//p')
  want=$((used * 13 / 10 + 100000))
  gnokey maketx call -pkgpath $RL -func $fn "${a[@]}" -gas-wanted $want -gas-fee $((want / 1000 + 1))ugnot \
    -broadcast -chainid $CHAINID -remote $REMOTE $key
}
headof() { gnokey query vm/qeval -remote $REMOTE -data "$RL.Head(\"$REPO\",\"$1\")" | sed -n 's/.*("\([0-9a-f]*\)" string).*/\1/p'; }

# 1. you: create a repo; a merge needs 1 approval from you or your friend (nobody approves their own MR)
#    [verified 13:43:39]
NAME=tryit-$RANDOM; REPO=$ME/$NAME
rl me CreateRepo $NAME "nofm:1:$ME,$FRIEND"

# 2. you: first commit on main (Commit repo branch path content parent msg; parent "" because main is empty)
#    [verified 13:43:46]
printf '# Notes\nline two\nline three\n' > notes.md
rl me Commit $REPO main notes.md "$(cat notes.md)" "" "first version"

# 3. friend: branch, then replace line 3 (Patch repo branch path from to text parent msg) [verified 13:43:53, 13:44:01]
rl friend Branch $REPO main friend/fix
rl friend Patch $REPO friend/fix notes.md 3 3 "line three, fixed" "$(headof friend/fix)" "fix line three"

# 4. friend: open a merge request (returns its number: 1 in a new repo) [verified 13:44:07]
rl friend OpenMR $REPO friend/fix main "Fix line three"

# 5. you: approve and merge (no timelock in this policy, so Merge works right away) [verified 13:44:14, 13:44:21]
rl me Review $REPO 1 true "looks good"
rl me Merge $REPO 1

# 6. both: sign the exact head of main [verified 13:44:28, 13:44:35]
rl me Sign $REPO main
rl friend Sign $REPO main

# 7. read-only checks (no key, no fee): what other contracts see [verified 13:44:37]
#    prints (true bool), then the file with the fixed line 3, then the merged MR page
gnokey query vm/qeval -remote $REMOTE -data "$RL.HasSignedHead(\"$REPO\",\"main\",\"$FRIEND\")"
gnokey query vm/qeval -remote $REMOTE -data "$RL.Read(\"$REPO\",\"main\",\"notes.md\")"
gnokey query vm/qrender -remote $REMOTE -data "$RL:$REPO/-/mr/1"
echo "https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:$REPO"
```

Then open the printed URL. Every repo and MR page also prints these commands with the right ids and links to
gnoweb forms. For a long file, `redline push` (above) computes the Patch or Commit for you. Other policies:
`""` (owner only), `unanimous:g1a,g1b`, `timelock:40:nofm:2:g1a,g1b,g1c` (merge allowed 40 blocks, about 2.5
minutes on onyx-1, after the MR's last change), `allof:<spec>|<spec>`. See [the policy table](#how-the-timelock-and-signatures-work).

### Gas and cost on onyx-1

Gas price 1 ugnot per 1000 gas, storage 100 ugnot per byte (deposit, locked while the data exists). From
[docs/onyx-deploy-log.md](docs/onyx-deploy-log.md) and [docs/onyx-demo-log.md](docs/onyx-demo-log.md):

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
| Try it (above), 9 txs on a 3-line file | 1667233–1667248 | 101.8M | 0.1332 | 12,393 B | 1.2393 |

| Render page (query, no fee; cap 3,000M gas per query) | Gas | Share of cap |
|---|---:|---:|
| charterdao home (≈15 version lookups + an embedded cross-realm diff) | 95.5M | 3.2% |
| redline blame of the 123-line charter | 46.2M | 1.5% |
| redline diff v1..v5 | 43.9M | 1.5% |

Note: onyx reports 0 B storage in the addpkg results. The deploy deposit is the deployer's balance change
(17.2116 GNOT) minus the fees. It matches the gnodev estimate of 16.9390 GNOT to the last digit. Render gas was
measured on gnodev with the same code and data shape ([SPIKES.md](SPIKES.md), the development log, sections "Phase 3" and "Phase 4a").

The timelock on onyx-1 (about 3.5 s per block; times UTC):

| MR | Approvals complete | Merge refused | Lock opens | Merged |
|---|---|---|---|---|
| !1 | height 1665724 | 12:10:38, height 1665725: `timelock: 33 more blocks` | block 1665758 (114 s later) | 12:12:40, height 1665760 |
| !2 | height 1665774 | 12:13:45, height 1665775: `timelock: 34 more blocks` | block 1665808 (117 s later) | 12:15:51, height 1665811 |

The lock opens 40 blocks after the MR's last change (`OpenMR` for !1, `ResolveRegion` at 1665768 for !2). Notable
txs: realm deploy `KDuCaOgU4PYS/7FS8/v/rBR6lJg6INKrpZhg7LluhWM=`, 1-line Patch
`Hv5pUDkhll7q1aPcWLNPircquS5axKINHhENB2ooQkY=`, Merge of !1 after the timelock
`/2b4KtQBXaDRcGB9ShG1A0QgAbCh8GdLkFBoMQArlBs=`. How the costs came down during development (a 1-line amendment
went from 355.9M gas and 12,951 B to 18.1M gas and 2,220 B): [docs/development.md](docs/development.md#how-the-gas-came-down).

## Credits

The onyx-1 demo video's narration was generated offline with [Piper TTS](https://github.com/rhasspy/piper) (MIT; the
`piper-tts` 1.9.0 package used comes from its successor [OHF-Voice/piper1-gpl](https://github.com/OHF-Voice/piper1-gpl),
GPL-3.0-or-later), voice `en_US-ljspeech-high` from [rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices/tree/main/en/en_US/ljspeech/high).
That voice's [model card](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_US/ljspeech/high/MODEL_CARD) names
its training data as the [LJ Speech Dataset](https://keithito.com/LJ-Speech-Dataset/) with "License: public domain"; the
dataset page states that its texts and audio (LibriVox recordings) are in the public domain. An earlier draft used the
`en_US-lessac-high` voice, which is no longer used.

## License

MIT, see [LICENSE](LICENSE).
