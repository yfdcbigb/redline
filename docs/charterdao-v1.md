# charterdao/v1: a DAO that owns its charter

> **Status: deployed on onyx-1 on 2026-12-12** (block 1797402, [live page](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1)). One amendment
> cycle ran there live; see [onyx-charterdao-v1-log.md](onyx-charterdao-v1-log.md). The realm lives in [`r/charterdao/v1`](../r/charterdao/v1). Its
> founding members are the project's demo accounts alice, bob and carol. The deployed [`r/charterdao`](../r/charterdao) (v0) and
> [`r/redline/v0`](../r/redline/v0) are unchanged. v1 uses only the API of the deployed `redline/v0`.

Package path: `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1`

## Why

In the deployed `redline/v0`, a repo's owner can `Commit`/`Patch` `main` directly and replace the merge policy with
`SetPolicy` (README, "Known limitations"). The v0 charter DAO's repo is owned by the deployer's key, so the
deployer can rewrite the charter at will. Votes and the timelock bind everyone except the owner.

v1 closes that on-chain. `CreateRepo` called from a realm makes the **realm** the owner. v1 creates the charter
repo in its own `init`, and after `init` it has no function that calls `Commit`, `Patch`, `SetPolicy`, `Resolve`,
`ResolveRegion`, `Close` or `Review`. The owner rights exist, but no code can use them except
`Execute → redline.Merge` after a passed vote. There is no admin.

## Design

| | |
|---|---|
| Setup | `init` checks its own package path, loads the founding members ([`members.gno`](../r/charterdao/v1/members.gno)), calls `redline.CreateRepo("charter", "timelock:40:owner")` and commits `CHARTER.md` v1 ([`charter.gno`](../r/charterdao/v1/charter.gno)). Cross-realm calls from `init` work in Gno v1.8.1, so no Bootstrap function is needed. |
| Repo id | `gno.land/r/g1a39…/charterdao/v1/charter` |
| Merge policy | `timelock:40:owner`: only the owner (the realm) can merge, and only 40 blocks after the merge request last changed. Non-owner `Merge` fails with `only <dao> can merge`. |
| Charter text | Generated from the same constants the code enforces (voting period, quorum, majority), so the prose cannot drift. A test checks the numbers. |
| Proposals | `ProposeAmend(src, title)`, `ProposeAddMember(member, title)`, `ProposeRemoveMember(member, title)`. Members only. Titles: 1–120 bytes, no control characters. |
| Amend | The DAO opens the merge request `src → main` itself, in the proposal tx, so only the DAO (author and owner) could resolve or close it, and it never does. It records the source head and the main head. Rejected at proposal time: `main` as source, an unknown or empty branch, a branch already contained in main, and a branch that conflicts with main. |
| Voting | `VotingPeriod = 40` blocks from the proposal block (votes accepted up to `created + 40`). One vote per member. A member can switch yes ↔ no until voting ends; repeating the same vote is rejected. Only members at proposal time vote (snapshot `Eligible`). |
| Amend voting | Only members who signed the **current head of main** (`redline.HasSignedHead`) can vote. At execution a vote counts only if that signature is still on the head. |
| Thresholds | Quorum: counted votes ≥ ⌈50% of eligible⌉ (at least 1). Majority: yes > 50% of counted votes (a tie fails). A vote counts only if the voter is still a member at execution. |
| Execute | Anyone may call it from block `end + 1`. Each proposal executes at most once and ends in a final status: `executed`, `rejected` (quorum or majority not met) or `failed` (passed or not, but can no longer be applied as voted). Amend: fails if the MR is no longer open, if the source branch or main moved since the proposal, or if the MR is stale or conflicting. Otherwise the DAO merges. Members: add or remove. Removing the last member fails. |
| Render | Home: charter link and version, members with ✅/❌ "signed current head", the newest 50 proposals with status, tally and countdown, and the Propose forms. `p/{id}`: recorded vs current heads, tally, per-member ballots and whether each counts, a countdown in blocks, and **Vote yes / Vote no / Execute** one-click `<gno-form>`s (same pattern as `redline/v0`). Signing links to redline's Sign form, because a DAO cannot sign for a member: the signer would be the DAO. Unknown paths render "Not found", and titles are escaped. |

Lifecycle of an amendment:

1. A member signs the current charter on redline (`Sign(repo, "main")`).
2. Someone creates a branch from `main` and commits the amended `CHARTER.md` to it (redline `Branch`, `Patch`/`Commit`
   or `redline push`).
3. A member calls `ProposeAmend(branch, title)`. The DAO opens MR !N and records both heads.
4. For 40 blocks, signers of the current head vote.
5. From block `end + 1`, anyone calls `Execute(id)`. The DAO merges !N, `main` gets a new version, and every
   earlier signature becomes stale until each member reads the redline and signs again.

## Threat model

**Closed**

- **Owner backdoor.** The owner is the realm. No v1 function calls a redline write other than `OpenMR` (in
  `ProposeAmend`) and `Merge` (in `Execute`). Deployed packages are immutable, so this cannot be added later.
  Tests assert the behaviour: the deployer, members, non-members and other realms all fail to `Commit`/`Patch`
  `main` or call `SetPolicy`.
- **Deployer privileges.** The deploying key is not a member and not the owner. Deploying `charterdao/v2` would
  give v2 a different realm address, and that address does not own this repo.
- **Bypassing the vote via redline.** Only the DAO can merge (policy `owner`), and only through `Execute`. The
  timelock is a second lock: even the DAO cannot merge an MR younger than 40 blocks.
- **Vote-then-swap.** An MR's source can move after the vote (and `Refresh` makes it fresh again). `Execute`
  compares the source head and main head with the ones recorded at proposal time and fails on any change.
  Members vote on one exact text.
- **Voting without reading.** Amendment votes need a signature on the current head. Merging invalidates all
  signatures, so each amendment requires members to re-endorse the text it changes.
- **Membership churn.** Members added after a proposal cannot vote on it. Removed members' votes stop counting.
  The DAO cannot be emptied.
- **Render injection.** Titles and branch names are escaped. Form values are HTML-escaped. A test feeds a title
  containing `<gno-form …>`, a `javascript:` link, `|`, `**` and `#`.
- **Log forging.** Titles with control characters are rejected. A line break in an Amend title would otherwise go
  into the merge commit message and forge lines in the line-oriented `redline.Log`.

**Not closed / accepted**

- **Majority rule is the trust model.** A coalition that meets quorum and majority controls everything, including
  adding members. With 4 members, 2 yes votes pass a proposal if the others abstain. The thresholds are constants
  and can only change by deploying a new realm.
- **Liveness.** If too few members stay active to reach quorum, the DAO is stuck forever. There is no admin escape
  hatch by design. A sole remaining member can still govern (quorum 1 of 1).
- **Branch owner veto.** Whoever created the amendment's branch can push to it and make the proposal fail at
  execution. Merging one amendment also fails every other open amendment (main moved). Both cases are visible on
  the proposal page (⚠️ moved). The remedy is to propose again.
- **Member votes need no signature.** AddMember/RemoveMember votes do not require a charter signature, only
  membership.
- **Repo noise.** Anyone can create branches and open MRs on the charter repo (`redline/v0` allows it). They
  cannot reach `main`: the DAO merges only the MR it opened for a passed proposal.
- **Proposal spam by members.** Proposals are unbounded. The home page shows the newest 50 (~0.8M gas per row;
  populated home ≈ 24M gas in tests, against the 3B query cap). Older proposals remain at `p/{id}`.
- **Trust in `redline/v0`.** v1 inherits the deployed redline code, including its merge and signature semantics.
  A bug there is a bug here.
- **Founding list.** The initial member list in source is the root of trust. Verify it before deploying.
- **Execute panics.** If `redline.Merge` panicked for a reason `amendBlocker` does not foresee, the tx reverts and
  the proposal stays open, so `Execute` can be retried. None is known: the MR can only change through source/main
  moves, which are checked first.

## Tests

`gno test ./r/charterdao/v1`: 20 tests, run as one story in file order (`dao_test.gno`, then `render_test.gno`).
They cover setup and ownership, policy parsing and non-owner merge, charter text vs constants, no direct writes,
propose and vote permissions, title and no-op checks, quorum, majority, unsigned votes, the moved source and
moved main, a successful amendment that makes signatures stale, add/remove member, the last-member guard, and
Render (empty state, every final status, the open proposal countdown and forms, the open amendment's head
tracking, escaping, odd paths).

## Deploying (G2), not done yet

- Founding members (`members.gno`): the demo accounts alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`,
  bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s` and carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`. The
  tests use the same addresses under the same names; dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv` is the
  non-member.
- Deploy with the key that owns the `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt` namespace, at exactly
  `…/charterdao/v1`. `init` panics if `PkgPath` differs.
- The `addpkg` tx runs `init`. That is `CreateRepo` plus a ~45-line `Commit` of the charter: by the costs in
  `design.md` §5, roughly 8M + 20–40M gas plus package loading, with a few KB of redline storage deposit on top of
  the package's own. This is an estimate, not measured. Use generous `-gas-wanted` and dry-run on gnodev first.
- After deploy: each member signs v1 on redline before any amendment can be voted. Then update README links and
  record the deploy in a log, as for v0.

## Web page

[https://yfdcbigb.github.io/redline/app/](https://yfdcbigb.github.io/redline/app/) (source in [`docs/app/`](app/)) shows this realm's charter, members, signatures and proposals,
read from the Gno.land mainnet RPC by default (`?chain=onyx-1` for the testnet), and needs no wallet to view. With the Adena extension a member can sign the current head
(`redline.Sign(repo, <full head id>)`), call `ProposeAmend`, `ProposeAddMember`, `ProposeRemoveMember` and `Vote`;
anyone connected on onyx-1 can call `Execute` after the voting window. Buttons explain why they are disabled (not a
member, voting over, already voted that way, not signed the current head). Wallet flow implemented; first in-browser
test with the real extension pending.
