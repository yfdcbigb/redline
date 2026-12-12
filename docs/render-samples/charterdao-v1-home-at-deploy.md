# Charter DAO v1

A DAO that owns its charter. This realm created the redline repo [`gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter) in its `init`, so the repo owner is the realm itself, not a person. There is no admin: the charter's main branch changes only when a passed amendment is executed, and then the DAO merges it.

## Charter

Current version **v1** · head [`7aff1737`](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/commit/7aff173786646ef2f5beb3cbb505b63a28f3aa5581b630fe9524d73843bdeee3) · [read](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/blob/main/CHARTER.md) · [blame](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/blame/main/CHARTER.md) · [history](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/log) · [merge requests](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/mrs)

Merge policy `timelock:40:owner`: only the DAO merges, and only 40 blocks after the merge request last changed.

**Sign the current version** on the redline realm: [Sign form on the repo page](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter) (repo `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`, ref `main`). Signing is your own transaction there; the DAO cannot sign for you. Only members who signed the current version can vote on amendments.

## Members (3)

| member | signed current head | signature |
|---|---|---|
| `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j` | ❌ | never signed |
| `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s` | ❌ | never signed |
| `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z` | ❌ | never signed |

## Proposals

_No proposals yet._

## Propose

Members only. Voting lasts 40 blocks; after that anyone executes.

**Amend the charter.** 1) On the redline realm, create a branch from `main` ([Branch form on the repo page](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter)). 2) Commit the amended `CHARTER.md` to it (patch form on the [file page](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter/-/blob/main/CHARTER.md), or `redline push`). 3) Propose the branch here; the DAO opens the merge request itself. The branch must merge cleanly into main, and it must not move afterwards, or the amendment fails at execution.

<gno-form exec="ProposeAmend">
<gno-input name="src" placeholder="your branch, e.g. yourname/article-5" />
<gno-input name="title" placeholder="short title of the amendment" />
</gno-form>

**Add a member:**

<gno-form exec="ProposeAddMember">
<gno-input name="member" placeholder="g1... address of the new member" />
<gno-input name="title" placeholder="why" />
</gno-form>

**Remove a member** (the last member cannot be removed):

<gno-form exec="ProposeRemoveMember">
<gno-input name="member" placeholder="g1... address of the member" />
<gno-input name="title" placeholder="why" />
</gno-form>

The same with gnokey:

```
# gnodev: CHAINID=dev REMOTE=127.0.0.1:26657 · onyx: CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1 -func ProposeAmend -args "yourname/article-5" -args "Add article 5" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1 -func ProposeAddMember -args "g1..." -args "Add a member" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1 -func ProposeRemoveMember -args "g1..." -args "Remove a member" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY
```

## Rules

- Voting period: **40** blocks from the proposal's block; one vote per member, changeable until voting ends; only members at proposal time vote.
- Quorum: counted votes ≥ **50%** of the members who could vote. Majority: yes > **50%** of counted votes.
- A vote counts only if its member is still a member at execution and, on an amendment, still has a signature on the current head of main.
- An amendment is merged exactly as voted: if its branch or main moved, it fails and must be proposed again.
- The last member cannot be removed. There is no admin and no direct write to main.
