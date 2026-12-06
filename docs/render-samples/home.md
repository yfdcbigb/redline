# Redline

Versioned documents on gno.land: commit, branch, redline (diff), blame, merge requests with three-way merge, and signatures on exact versions. Diff, merge and blame run inside this realm; other realms can gate on `HasSignedHead(repo, branch, addr)`.

Repo ids are `<creator>/<name>`: the creator's address, or its package path when a realm creates the repo.

| repo | owner | commits | branches | open MRs | signatures | chunks | chunk bytes |
|---|---|---:|---:|---:|---:|---:|---:|
| [g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter) | `g1jg8m…sqf5` | 8 | 4 | 1 | 3 | 21 | 12504 |

## How to use it

Every action is a transaction on this realm. The pages below carry forms (gnoweb shows the `gnokey` command to sign, or a wallet signs it), or call gnokey directly. Local gnodev: `-chainid dev -remote 127.0.0.1:26657`. onyx-1: `-chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443`.

| action | function | where |
|---|---|---|
| create a repo | `CreateRepo(name, policySpec)` | form below · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=CreateRepo) |
| edit a line range | `Patch(repo, branch, path, from, to, text, parentHash, msg)` | form on every file page · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=Patch) |
| commit a whole file | `Commit(repo, branch, path, content, parentHash, msg)` | `redline push` CLI (any size) · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=Commit) |
| branch | `Branch(repo, from, name)` | form on the repo page · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=Branch) |
| sign an exact version | `Sign(repo, ref)` | form on the repo page · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=Sign) |
| open a merge request | `OpenMR(repo, src, dst, title)` | form on the merge requests page · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=OpenMR) |
| review | `Review(repo, mr, approve, note)` | form on the merge request page |
| resolve a conflict | `ResolveRegion(repo, mr, path, text)` | form on the merge request page |
| resolve with a whole file | `Resolve(repo, mr, path, content)` | gnokey · [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=Resolve) |
| recompute a stale MR | `Refresh(repo, mr)` | form on the merge request page |
| merge | `Merge(repo, mr)` | form on the merge request page |

Merge policy specs: `owner` (default), `nofm:2:g1…,g1…,g1…`, `unanimous:g1…,g1…`, `timelock:100:<spec>` (blocks), `timelock:3600s:<spec>` (seconds), `allof:<spec>|<spec>`.

Read-only queries (no gas): `Head`, `Read`, `Log`, `Diff`, `Blame`, `Signatures`, `Version`, `HasSignedHead`, `MRInfo`, `MergeBase` via `gnokey query vm/qeval -data 'gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0.Head("<repo>","main")'`.

```
# gnodev: CHAINID=dev REMOTE=127.0.0.1:26657 · onyx: CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443
# create a repo with an owner-only merge policy
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func CreateRepo -args "charter" -args "" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
# commit or patch a local file: fetches the head, diffs, picks Patch or Commit (dry run prints the gnokey command)
redline push -repo <creator>/charter -branch main -msg "amend article 4" -key YOURKEY CHARTER.md
# replace lines 12..13 of a file on a branch (parentHash = the branch head, shown on the file page)
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func Patch -args "<creator>/charter" -args "main" -args "CHARTER.md" -args "12" -args "13" -args "<new lines>" -args "<head hash>" -args "amend 4.2" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
# sign the current head of main
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func Sign -args "<creator>/charter" -args "main" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
# branch off main, commit to the branch, then ask for a merge into main
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func Branch -args "<creator>/charter" -args "main" -args "yourname/topic" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func OpenMR -args "<creator>/charter" -args "yourname/topic" -args "main" -args "what it changes" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY

```

### Create a repo

<gno-form exec="CreateRepo">
<gno-input name="name" placeholder="lowercase name, e.g. charter" />
<gno-input name="policySpec" placeholder="empty = owner only" />
</gno-form>
