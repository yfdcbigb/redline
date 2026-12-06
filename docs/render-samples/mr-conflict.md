[Redline](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0) / [g1jg8m…sqf5](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5) / [charter](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter) / [merge requests](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/mrs) / !2

# !2 Quorum of one quarter

`bob/quorum` → `main` · **open** · opened by `g1s6cstanezq92k8r02h5a3hqkkvglqpnmegel09` at height 45

- base [e5d6108d](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/commit/e5d6108dd97389bc360d0ee112c3e88ed9b39a26b0846301e586c9ec46d179b4) · source head [6f019ce9](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/commit/6f019ce94013ecbb9b34a5cab1184a5731cd44e25ecc94dd18c97f445c51306e) · target head [6d60449e](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/commit/6d60449e939f283a25767e7e15ae6df906d8d880be29f581e9436c74580e44ac) (merge computed at height 45)
- **+0 −0** lines vs `main` · **1** unresolved conflicts
- redline of the source branch for `CHARTER.md`: [base → source](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/diff/e5d6108d..6f019ce9/CHARTER.md)
- policy `allof(timelock(3,2-of-3(g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5,g1s6cstanezq92k8r02h5a3hqkkvglqpnmegel09,g1k2j4wle0zy46dmfmqdl7nq82q02e2xfzfms7y2)))`: can the owner merge now? **no** (1 unresolved conflicts)

## Merge checks

| | rule | state |
|---|---|---|
| ❌ | no unresolved conflicts | 1 unresolved conflicts |
| ✅ | merge computed on the current branch heads | up to date |
| ❌ | wait 3 blocks after the last change | until block 48 \(2 more blocks\) |
| ❌ | 2 of 3 reviewers approve, none rejects | 0 of 2 required approvals |

## Reviews

| reviewer | verdict | height | note |
|---|---|---:|---|
| `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5` (owner) | ⏳ pending | | |
| `g1s6cstanezq92k8r02h5a3hqkkvglqpnmegel09` (author, cannot review) | ⏳ pending | | |
| `g1k2j4wle0zy46dmfmqdl7nq82q02e2xfzfms7y2` | ⏳ pending | | |

_No reviews yet._ New source commits and resolutions clear earlier reviews.

## Files

| path | result | lines | +/− vs main | conflicts |
|---|---|---:|---|---:|
| CHARTER\.md | conflict | 140 | +0 −0 | 1 |

### CHARTER\.md: conflict, lines 48–75

`ours` is `main`, `theirs` is `bob/quorum`, `base` is the merge base. Conflict lines: 52–58.

```

6.1 The annual assembly is held in the first week of March.
6.2 An extraordinary assembly is called by the stewards or by ten members in writing.
6.3 Notice of an assembly is given at least fourteen days in advance.
<<<<<<< ours
6.4 Quorum is two fifths of members who have signed the current charter.
||||||| base
6.4 Quorum is one third of members who have signed the current charter.
=======
6.4 Quorum is one quarter of members who have signed the current charter.
>>>>>>> theirs
6.5 Assemblies may be held in person, online, or both.
6.6 Minutes of every assembly are committed to the Commons records repository within seven days.

## Article 7. Proposals and voting

7.1 Any member who has signed the current charter may submit a proposal.
7.2 A proposal stays open for votes for seven days.
7.3 Each member has one vote.
7.4 Ordinary proposals pass by a simple majority of votes cast.
7.5 Votes are cast on chain and are public.
7.6 A member may change their vote while the proposal is open.
7.7 A tie means the proposal fails.

## Article 8. Amending this charter

8.1 This charter is kept as a Redline repository; its main branch is the charter in force.
8.2 An amendment is proposed as a branch and a merge request against main.
```

## Act

**Resolve CHARTER\.md** (MR author or repo owner): edit lines 48–75 below, keep one side or write a compromise, and delete the four marker lines. The rest of the file comes from `main`. Resolving clears the reviews.

<gno-form exec="ResolveRegion">
<gno-input name="repo" value="g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" readonly="true" />
<gno-input name="mr" value="2" readonly="true" />
<gno-input name="path" value="CHARTER.md" readonly="true" />
<gno-textarea name="text" rows="10" value="\n6.1 The annual assembly is held in the first week of March.\n6.2 An extraordinary assembly is called by the stewards or by ten members in writing.\n6.3 Notice of an assembly is given at least fourteen days in advance.\n&lt;&lt;&lt;&lt;&lt;&lt;&lt; ours\n6.4 Quorum is two fifths of members who have signed the current charter.\n||||||| base\n6.4 Quorum is one third of members who have signed the current charter.\n=======\n6.4 Quorum is one quarter of members who have signed the current charter.\n&gt;&gt;&gt;&gt;&gt;&gt;&gt; theirs\n6.5 Assemblies may be held in person, online, or both.\n6.6 Minutes of every assembly are committed to the Commons records repository within seven days.\n\n## Article 7. Proposals and voting\n\n7.1 Any member who has signed the current charter may submit a proposal.\n7.2 A proposal stays open for votes for seven days.\n7.3 Each member has one vote.\n7.4 Ordinary proposals pass by a simple majority of votes cast.\n7.5 Votes are cast on chain and are public.\n7.6 A member may change their vote while the proposal is open.\n7.7 A tie means the proposal fails.\n\n## Article 8. Amending this charter\n\n8.1 This charter is kept as a Redline repository; its main branch is the charter in force.\n8.2 An amendment is proposed as a branch and a merge request against main." />
</gno-form>

**Review** (reviewers under the policy, not the author): `approve` = `true` approves, `false` requests changes.

<gno-form exec="Review">
<gno-input name="repo" value="g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" readonly="true" />
<gno-input name="mr" value="2" readonly="true" />
<gno-input name="approve" value="true" />
<gno-input name="note" placeholder="optional note" />
</gno-form>

**Merge** (when every check above passes):

<gno-form exec="Merge">
<gno-input name="repo" value="g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" readonly="true" />
<gno-input name="mr" value="2" readonly="true" />
</gno-form>

The same with gnokey:

```
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func Review -args "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" -args "2" -args "true" -args "looks right" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid dev -remote 127.0.0.1:26657 YOURKEY
# region only (text from a file), or the whole file with -func Resolve
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func ResolveRegion -args "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" -args "2" -args "CHARTER.md" -args "$(cat region.txt)" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid dev -remote 127.0.0.1:26657 YOURKEY
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func Merge -args "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" -args "2" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid dev -remote 127.0.0.1:26657 YOURKEY

```
