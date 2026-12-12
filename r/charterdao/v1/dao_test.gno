// External test package. The tests share one realm state and run in file
// order, as one story: setup, an amendment that passes, amendments that are
// refused, then membership changes down to the last member.
// testing.SetRealm only affects the test function's own frame, so it is
// called inline before each action.
package charterdao_test

import (
	"chain"
	"strings"
	"testing"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	dao "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

var (
	// founding members (members.gno): the demo accounts alice, bob, carol
	// and the project author's Adena account
	alice  = address("g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j")
	bob    = address("g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s")
	carol  = address("g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z")
	author = address("g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7")
	// the demo account dave: not a member until added
	dave = address("g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv")
	// the key that deploys the realm (owner of the namespace)
	deployer = address("g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt")
	daoAddr  = chain.PackageAddress(dao.PkgPath)
	repo     = dao.CharterRepo()
)

const article5 = "\n## Article 5. Minutes\n\n5.1 Minutes of every vote are published.\n"

// TestSetupOwnedByRealm: init created the repo in the DAO's namespace with
// the DAO realm as owner, and committed v1 of the charter as the DAO.
func TestSetupOwnedByRealm(t *testing.T) {
	uassert.Equal(t, dao.PkgPath+"/charter", repo)
	uassert.Equal(t, dao.CharterText(), redline.Read(repo, "main", dao.CharterPath))
	page := redline.Render(repo)
	uassert.True(t, strings.Contains(page, "owner `"+daoAddr.String()+"`"), page)
	log := redline.Log(repo, "main", 5)
	uassert.Equal(t, 1, strings.Count(log, "\n"), log)
	uassert.True(t, strings.Contains(log, " "+daoAddr.String()+" Charter v1"), log)
	uassert.Equal(t, 1, redline.Version(repo, "main", "main"))
	uassert.Equal(t, 4, dao.MemberCount())
	uassert.True(t, dao.IsMember(alice) && dao.IsMember(bob) && dao.IsMember(carol) && dao.IsMember(author))
	uassert.False(t, dao.IsMember(deployer) || dao.IsMember(dave))
	uassert.Equal(t, alice.String()+"\n"+bob.String()+"\n"+carol.String()+"\n"+author.String()+"\n", dao.Members())
}

// TestPolicyParses: the repo policy is "timelock:40:owner", which redline's
// policy grammar parses to owner-only merging behind a 40-block timelock.
func TestPolicyParses(t *testing.T) {
	uassert.Equal(t, "timelock:40:owner", dao.RepoPolicy)
	p, err := policy.Parse(dao.RepoPolicy, daoAddr)
	uassert.NoError(t, err)
	uassert.Equal(t, "timelock(40,owner("+daoAddr.String()+"))", p.String())
	uassert.True(t, p.IsReviewer(daoAddr))
	uassert.False(t, p.IsReviewer(alice))
	v := policy.MRView{Owner: daoAddr, Merger: alice, OpenedAt: 10, Now: 100}
	ok, why := p.CanMerge(v)
	uassert.False(t, ok)
	uassert.Equal(t, "only "+daoAddr.String()+" can merge", why)
	v.Merger = daoAddr
	ok, _ = p.CanMerge(v)
	uassert.True(t, ok)
	v.Now = 49 // 39 blocks after the last change
	ok, why = p.CanMerge(v)
	uassert.False(t, ok)
	uassert.Equal(t, "timelock: 1 more blocks", why)
}

// TestCharterTextMatchesRules: the prose states the enforced numbers.
func TestCharterTextMatchesRules(t *testing.T) {
	c := dao.CharterText()
	uassert.Equal(t, int64(40), dao.VotingPeriod)
	uassert.Equal(t, 50, dao.QuorumPercent)
	uassert.Equal(t, 50, dao.MajorityPercent)
	for _, want := range []string{
		"Voting on a proposal lasts 40 blocks",
		"at least 50% of the members",
		"more than 50% of the votes that count must be yes",
		"only 40 blocks after the",
		"The last remaining member cannot be removed.",
		"There is no administrator.",
		"`" + dao.PkgPath + "`",
	} {
		uassert.True(t, strings.Contains(c, want), want)
	}
}

// TestNoDirectWrites: nobody can write main directly. The deployer has no
// privileges, members cannot commit or patch main, and nobody but the DAO
// can change the policy. The DAO itself has no function that would.
func TestNoDirectWrites(cur realm, t *testing.T) {
	head := redline.Head(repo, "main")
	for _, who := range []address{deployer, alice, dave} {
		testing.SetRealm(testing.NewUserRealm(who))
		uassert.AbortsContains(t, cur, "may not commit to "+repo+" branch main", func() {
			redline.Commit(cross(cur), repo, "main", dao.CharterPath, "hijacked\n", head, "hijack")
		})
		uassert.AbortsContains(t, cur, "may not commit to "+repo+" branch main", func() {
			redline.Patch(cross(cur), repo, "main", dao.CharterPath, 1, 1, "# Hijacked", head, "hijack")
		})
		uassert.AbortsContains(t, cur, "only the owner "+daoAddr.String()+" can change the policy", func() {
			redline.SetPolicy(cross(cur), repo, "owner")
		})
	}
	// another realm is not the owner either
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/someone/else"))
	uassert.AbortsContains(t, cur, "may not commit to "+repo+" branch main", func() {
		redline.Patch(cross(cur), repo, "main", dao.CharterPath, 1, 1, "# Hijacked", head, "hijack")
	})
	uassert.Equal(t, head, redline.Head(repo, "main"))
}

// TestProposeByNonMemberRejected
func TestProposeByNonMemberRejected(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(dave))
	redline.Branch(cross(cur), repo, "main", "dave/x")
	redline.Commit(cross(cur), repo, "dave/x", dao.CharterPath, dao.CharterText()+article5,
		redline.Head(repo, "main"), "dave: article 5")
	uassert.AbortsContains(t, cur, dave.String()+" is not a member", func() {
		dao.ProposeAmend(cross(cur), "dave/x", "Add article 5")
	})
	uassert.AbortsContains(t, cur, dave.String()+" is not a member", func() {
		dao.ProposeAddMember(cross(cur), dave, "Let me in")
	})
	uassert.AbortsContains(t, cur, dave.String()+" is not a member", func() {
		dao.ProposeRemoveMember(cross(cur), alice, "Kick alice")
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "must not be main", func() {
		dao.ProposeAmend(cross(cur), "main", "x")
	})
	uassert.AbortsContains(t, cur, "unknown branch", func() {
		dao.ProposeAmend(cross(cur), "nope", "x")
	})
	uassert.AbortsContains(t, cur, "title must be", func() {
		dao.ProposeAddMember(cross(cur), dave, "")
	})
	// a line break in a title would end up in the DAO's merge commit
	// message and forge a line in redline.Log
	uassert.AbortsContains(t, cur, "must not contain control characters", func() {
		dao.ProposeAddMember(cross(cur), dave, "ok\n1 deadbeef g1x fake line")
	})
	uassert.AbortsContains(t, cur, "must not contain control characters", func() {
		dao.ProposeAmend(cross(cur), "dave/x", "tab\there")
	})
	// a branch already contained in main would merge as an empty commit
	// and still make every signature stale
	redline.Branch(cross(cur), repo, "main", "alice/noop")
	uassert.AbortsContains(t, cur, "branch alice/noop has no changes that are not already on main", func() {
		dao.ProposeAmend(cross(cur), "alice/noop", "Nothing")
	})
	uassert.AbortsContains(t, cur, "already a member", func() {
		dao.ProposeAddMember(cross(cur), bob, "again")
	})
	uassert.AbortsContains(t, cur, "unknown proposal #1", func() {
		dao.Execute(cross(cur), 1)
	})
	uassert.Equal(t, 0, dao.NumProposals())
}

// TestRenderBeforeProposals: the home page right after setup, before any
// proposal or signature exists. (render_test.gno covers the rest.)
func TestRenderBeforeProposals(t *testing.T) {
	home := dao.Render("")
	head := redline.Head(repo, "main")
	for _, want := range []string{
		"# Charter DAO v1",
		"](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:" + repo + ")",
		"Current version **v1** · head [`" + head[:8] + "`](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:" + repo + "/-/commit/" + head + ")",
		"## Members (4)",
		"| `" + alice.String() + "` | ❌ | never signed |",
		"| `" + carol.String() + "` | ❌ | never signed |",
		"| `" + author.String() + "` | ❌ | never signed |",
		"_No proposals yet._",
		"<gno-form exec=\"ProposeAmend\">",
		"<gno-form exec=\"ProposeAddMember\">",
		"<gno-form exec=\"ProposeRemoveMember\">",
		"Voting period: **40** blocks",
	} {
		uassert.True(t, strings.Contains(home, want), want)
	}
	uassert.False(t, strings.Contains(home, "exec=\"Vote\""))
	uassert.False(t, strings.Contains(home, "exec=\"Execute\""))
	for _, p := range []string{"p/1", "p/0", "p/", "x"} {
		uassert.True(t, strings.Contains(dao.Render(p), "# Not found"), p)
	}
}

// TestAmendPasses is the main story: a member's branch is proposed, the DAO
// opens the MR, signers vote, nobody but the DAO can merge it, anyone
// executes after the voting period, main advances and every earlier
// signature becomes stale.
func TestAmendPasses(cur realm, t *testing.T) {
	v1 := redline.Head(repo, "main")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/art5")
	redline.Commit(cross(cur), repo, "bob/art5", dao.CharterPath, dao.CharterText()+article5, v1, "bob: article 5")
	src := redline.Head(repo, "bob/art5")

	testing.SetRealm(testing.NewUserRealm(alice))
	id := dao.ProposeAmend(cross(cur), "bob/art5", "Add article 5 (minutes)")
	uassert.Equal(t, 1, id)
	kind, status, _, mr, created, end := dao.ProposalInfo(id)
	uassert.Equal(t, dao.KindAmend, kind)
	uassert.Equal(t, dao.StatusOpen, status)
	uassert.Equal(t, 1, mr)
	uassert.Equal(t, created+40, end)
	state, conflicts, _, _, _, stale := redline.MRInfo(repo, mr)
	uassert.Equal(t, "open", state)
	uassert.Equal(t, 0, conflicts)
	uassert.False(t, stale)
	mrPage := redline.Render(repo + "/-/mr/1")
	uassert.True(t, strings.Contains(mrPage, "# !1 Proposal \\#1: Add article 5 \\(minutes\\)"), mrPage)
	uassert.True(t, strings.Contains(mrPage, "opened by `"+daoAddr.String()+"`"), mrPage)

	// the proposer cannot close or resolve the DAO's merge request
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only the author or the repo owner can close", func() {
		redline.Close(cross(cur), repo, mr)
	})
	uassert.AbortsContains(t, cur, "only the author or the repo owner can resolve", func() {
		redline.ResolveRegion(cross(cur), repo, mr, dao.CharterPath, "x")
	})
	// nor review it: under the owner policy only the DAO is a reviewer
	uassert.AbortsContains(t, cur, "is not a reviewer", func() {
		redline.Review(cross(cur), repo, mr, true, "lgtm")
	})

	// members who have not signed v1 cannot vote on an amendment
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "has not signed the current charter", func() {
		dao.Vote(cross(cur), id, true)
	})
	redline.Sign(cross(cur), repo, "main")
	dao.Vote(cross(cur), id, true)
	uassert.AbortsContains(t, cur, "already voted yes", func() {
		dao.Vote(cross(cur), id, true)
	})

	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Sign(cross(cur), repo, "main")
	dao.Vote(cross(cur), id, false)
	dao.Vote(cross(cur), id, true) // changed his mind: allowed while voting is open
	yes, no, cast, eligible, passed, _ := dao.Tally(id)
	uassert.Equal(t, 2, yes)
	uassert.Equal(t, 0, no)
	uassert.Equal(t, 2, cast)
	uassert.Equal(t, 4, eligible) // quorum: 2 counted votes of 4 members
	uassert.True(t, passed)

	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.AbortsContains(t, cur, dave.String()+" is not a member", func() {
		dao.Vote(cross(cur), id, false)
	})

	// too early: Execute refuses, and a direct Merge hits the timelock
	uassert.AbortsContains(t, cur, "voting on proposal #1 ends at block", func() {
		dao.Execute(cross(cur), id)
	})
	uassert.AbortsContains(t, cur, "timelock: 40 more blocks", func() {
		redline.Merge(cross(cur), repo, mr)
	})
	testing.SkipHeights(40) // the last block of voting
	uassert.AbortsContains(t, cur, "(1 more blocks)", func() {
		dao.Execute(cross(cur), id)
	})
	testing.SkipHeights(1) // end + 1

	// voting has ended, and after the timelock only the DAO can merge
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Sign(cross(cur), repo, "main")
	uassert.AbortsContains(t, cur, "voting on proposal #1 has ended", func() {
		dao.Vote(cross(cur), id, false)
	})
	for _, who := range []address{alice, deployer} {
		testing.SetRealm(testing.NewUserRealm(who))
		uassert.AbortsContains(t, cur, "only "+daoAddr.String()+" can merge", func() {
			redline.Merge(cross(cur), repo, mr)
		})
	}

	// a non-member executes; the DAO merges
	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), id))
	_, status, reason, _, _, _ := dao.ProposalInfo(id)
	uassert.Equal(t, dao.StatusExecuted, status)
	uassert.True(t, strings.Contains(reason, "passed: 2 yes, 0 no of 4 members; merged as "), reason)
	v2 := redline.Head(repo, "main")
	uassert.NotEqual(t, v1, v2)
	uassert.Equal(t, 2, redline.Version(repo, "main", v2))
	uassert.Equal(t, dao.CharterText()+article5, redline.Read(repo, "main", dao.CharterPath))
	state, _, _, _, mergedAs, _ := redline.MRInfo(repo, mr)
	uassert.Equal(t, "merged", state)
	uassert.Equal(t, v2, mergedAs)
	uassert.True(t, strings.Contains(redline.Log(repo, "main", 1), daoAddr.String()+" Merge !1: Proposal #1"))
	uassert.Equal(t, src, redline.MergeBase(repo, "main", "bob/art5"))

	// every earlier signature is now stale
	for _, who := range []address{alice, bob, carol} {
		uassert.False(t, redline.HasSignedHead(repo, "main", who))
		uassert.Equal(t, v1, redline.SignedCommit(repo, who))
	}

	// at most once
	uassert.AbortsContains(t, cur, "proposal #1 is already closed (executed)", func() {
		dao.Execute(cross(cur), id)
	})
}

// TestSourceMovedAfterProposeRefused: the MR's source branch gets a new
// commit after the vote and someone refreshes the MR so it is fresh again;
// Execute still refuses because the head differs from the proposal's.
func TestSourceMovedAfterProposeRefused(cur realm, t *testing.T) {
	v2 := redline.Head(repo, "main")
	text := redline.Read(repo, "main", dao.CharterPath)
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/art6")
	c1 := redline.Commit(cross(cur), repo, "bob/art6", dao.CharterPath, text+"\n## Article 6. Budget\n\n6.1 Small.\n", v2, "bob: art 6")
	redline.Sign(cross(cur), repo, "main")
	id := dao.ProposeAmend(cross(cur), "bob/art6", "Add article 6 (small budget)")
	dao.Vote(cross(cur), id, true)
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Sign(cross(cur), repo, "main")
	dao.Vote(cross(cur), id, true)

	// after the vote, bob swaps the text on his branch and refreshes the MR
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Commit(cross(cur), repo, "bob/art6", dao.CharterPath, text+"\n## Article 6. Budget\n\n6.1 Unlimited.\n", c1, "bob: art 6, bigger")
	_, mr := proposalMR(id)
	uassert.True(t, redline.Refresh(cross(cur), repo, mr))
	_, _, _, _, _, stale := redline.MRInfo(repo, mr)
	uassert.False(t, stale)

	testing.SkipHeights(41)
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.Equal(t, dao.StatusFailed, dao.Execute(cross(cur), id))
	_, status, reason, _, _, _ := dao.ProposalInfo(id)
	uassert.Equal(t, dao.StatusFailed, status)
	uassert.True(t, strings.Contains(reason, "source branch bob/art6 moved after the proposal (was "+c1[:8]), reason)
	uassert.Equal(t, v2, redline.Head(repo, "main"))
	uassert.AbortsContains(t, cur, "already closed (failed)", func() {
		dao.Execute(cross(cur), id)
	})
}

// TestMainMovedAfterProposeRefused: two amendments are voted against the
// same main; once the first is merged, the second is refused.
func TestMainMovedAfterProposeRefused(cur realm, t *testing.T) {
	v2 := redline.Head(repo, "main")
	text := redline.Read(repo, "main", dao.CharterPath)
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Branch(cross(cur), repo, "main", "carol/a")
	redline.Commit(cross(cur), repo, "carol/a", dao.CharterPath, "# Charter (A)\n"+text[strings.Index(text, "\n")+1:], v2, "carol: retitle")
	redline.Branch(cross(cur), repo, "main", "carol/b")
	redline.Commit(cross(cur), repo, "carol/b", dao.CharterPath, text+"\n## Article 7. Seal\n", v2, "carol: art 7")
	a := dao.ProposeAmend(cross(cur), "carol/a", "Retitle")
	b := dao.ProposeAmend(cross(cur), "carol/b", "Add article 7")
	for _, who := range []address{alice, bob} { // both still hold v2 signatures
		testing.SetRealm(testing.NewUserRealm(who))
		dao.Vote(cross(cur), a, true)
		dao.Vote(cross(cur), b, true)
	}
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), a))
	uassert.Equal(t, 3, redline.Version(repo, "main", "main"))
	uassert.Equal(t, dao.StatusFailed, dao.Execute(cross(cur), b))
	_, _, reason, _, _, _ := dao.ProposalInfo(b)
	uassert.True(t, strings.Contains(reason, "main moved after the proposal (was "+v2[:8]), reason)
	uassert.False(t, strings.Contains(redline.Read(repo, "main", dao.CharterPath), "Article 7"))
}

// TestUnsignedVoteDoesNotCount: a member who has not signed the current
// head cannot vote on an amendment, and a vote stops counting when its
// member's signature moves off the head before Execute. Here that leaves
// one counted vote of four members: quorum not met.
func TestUnsignedVoteDoesNotCount(cur realm, t *testing.T) {
	v3 := redline.Head(repo, "main")
	text := redline.Read(repo, "main", dao.CharterPath)
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Branch(cross(cur), repo, "main", "alice/art8")
	redline.Commit(cross(cur), repo, "alice/art8", dao.CharterPath, text+"\n## Article 8. Seal\n", v3, "alice: art 8")
	id := dao.ProposeAmend(cross(cur), "alice/art8", "Add article 8")

	// alice and bob signed v2, which is no longer the head
	uassert.AbortsContains(t, cur, "has not signed the current charter (head "+v3[:8]+")", func() {
		dao.Vote(cross(cur), id, true)
	})
	redline.Sign(cross(cur), repo, "main")
	dao.Vote(cross(cur), id, true)
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Sign(cross(cur), repo, "main")
	dao.Vote(cross(cur), id, true)
	yes, _, _, _, passed, _ := dao.Tally(id)
	uassert.Equal(t, 2, yes)
	uassert.True(t, passed)

	// bob then signs the proposed branch instead of main: his signature is
	// no longer on the head, so his vote stops counting
	redline.Sign(cross(cur), repo, "alice/art8")
	yes, _, cast, _, passed, why := dao.Tally(id)
	uassert.Equal(t, 1, yes)
	uassert.Equal(t, 2, cast)
	uassert.False(t, passed)
	uassert.Equal(t, "quorum not met: 1 yes, 0 no of 4 members, 2 counted votes needed", why)

	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusRejected, dao.Execute(cross(cur), id))
	uassert.Equal(t, v3, redline.Head(repo, "main"))
}

// TestQuorumNotMet: one vote of four members is not enough.
func TestQuorumNotMet(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := dao.ProposeAddMember(cross(cur), dave, "Add dave")
	dao.Vote(cross(cur), id, true)
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusRejected, dao.Execute(cross(cur), id))
	_, _, reason, _, _, _ := dao.ProposalInfo(id)
	uassert.Equal(t, "quorum not met: 1 yes, 0 no of 4 members, 2 counted votes needed", reason)
	uassert.False(t, dao.IsMember(dave))
}

// TestMajorityNotMet: a tie is not a majority.
func TestMajorityNotMet(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := dao.ProposeAddMember(cross(cur), dave, "Add dave, again")
	dao.Vote(cross(cur), id, true)
	testing.SetRealm(testing.NewUserRealm(bob))
	dao.Vote(cross(cur), id, false)
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusRejected, dao.Execute(cross(cur), id))
	_, _, reason, _, _, _ := dao.ProposalInfo(id)
	uassert.Equal(t, "majority not met: 1 yes, 1 no of 4 members, more than 50% yes needed", reason)
	uassert.False(t, dao.IsMember(dave))
}

// TestAddAndRemoveMember: dave is added; a proposal made before he joined
// is not his to vote on; carol is removed and loses every right.
func TestAddAndRemoveMember(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	add := dao.ProposeAddMember(cross(cur), dave, "Add dave, third time")
	rm := dao.ProposeRemoveMember(cross(cur), carol, "Remove carol")
	for _, who := range []address{alice, bob} {
		testing.SetRealm(testing.NewUserRealm(who))
		dao.Vote(cross(cur), add, true)
		dao.Vote(cross(cur), rm, true)
	}
	testing.SetRealm(testing.NewUserRealm(carol))
	dao.Vote(cross(cur), rm, false)
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), add))
	uassert.True(t, dao.IsMember(dave))
	uassert.Equal(t, 5, dao.MemberCount())

	// a new member votes only on proposals made after joining
	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.AbortsContains(t, cur, "has ended", func() {
		dao.Vote(cross(cur), rm, true)
	})
	late := dao.ProposeAddMember(cross(cur), testutils.TestAddress("erin"), "Add erin")
	testing.SetRealm(testing.NewUserRealm(carol))
	dao.Vote(cross(cur), late, true)
	dao.Vote(cross(cur), late, false)
	uassert.AbortsContains(t, cur, "already voted no", func() {
		dao.Vote(cross(cur), late, false)
	})

	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), rm))
	uassert.False(t, dao.IsMember(carol))
	uassert.Equal(t, alice.String()+"\n"+bob.String()+"\n"+author.String()+"\n"+dave.String()+"\n", dao.Members())
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.AbortsContains(t, cur, carol.String()+" is not a member", func() {
		dao.ProposeAddMember(cross(cur), carol, "Let me back in")
	})
	uassert.AbortsContains(t, cur, carol.String()+" is not a member", func() {
		dao.Vote(cross(cur), late, true)
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, carol.String()+" is not a member", func() {
		dao.ProposeRemoveMember(cross(cur), carol, "Remove carol twice")
	})

	// carol's vote on `late` (no) no longer counts: with 5 eligible members
	// (quorum 3), dave and alice alone fall short; author's vote decides
	testing.SetRealm(testing.NewUserRealm(dave))
	dao.Vote(cross(cur), late, true)
	testing.SetRealm(testing.NewUserRealm(alice))
	dao.Vote(cross(cur), late, true)
	yes, no, cast, eligible, passed, why := dao.Tally(late)
	uassert.Equal(t, 2, yes)
	uassert.Equal(t, 3, cast)
	uassert.Equal(t, 5, eligible)
	uassert.False(t, passed)
	uassert.Equal(t, "quorum not met: 2 yes, 0 no of 5 members, 3 counted votes needed", why)
	testing.SetRealm(testing.NewUserRealm(author))
	dao.Vote(cross(cur), late, true)
	yes, no, cast, eligible, passed, _ = dao.Tally(late)
	uassert.Equal(t, 3, yes)
	uassert.Equal(t, 0, no)
	uassert.Equal(t, 4, cast)
	uassert.Equal(t, 5, eligible)
	uassert.True(t, passed)
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), late))
	uassert.Equal(t, 5, dao.MemberCount())
}

// TestCannotRemoveLastMember: removals that pass one by one cannot empty
// the DAO. Two removals pass together; the one that would remove the last
// member fails at Execute, and it cannot be proposed any more.
func TestCannotRemoveLastMember(cur realm, t *testing.T) {
	erin := testutils.TestAddress("erin")
	// shrink to {alice, bob}
	testing.SetRealm(testing.NewUserRealm(alice))
	r1 := dao.ProposeRemoveMember(cross(cur), dave, "Remove dave")
	r2 := dao.ProposeRemoveMember(cross(cur), erin, "Remove erin")
	r3 := dao.ProposeRemoveMember(cross(cur), author, "Remove author")
	for _, who := range []address{alice, bob, dave, author} {
		testing.SetRealm(testing.NewUserRealm(who))
		dao.Vote(cross(cur), r1, true)
		dao.Vote(cross(cur), r2, true)
		dao.Vote(cross(cur), r3, true)
	}
	testing.SkipHeights(41)
	// 5 eligible, quorum 3: once dave is removed, alice, bob and author
	// still make 3 counted votes for r2 and r3
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), r1))
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), r2))
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), r3))
	uassert.Equal(t, 2, dao.MemberCount())

	// both remaining members vote to remove each other
	testing.SetRealm(testing.NewUserRealm(alice))
	ra := dao.ProposeRemoveMember(cross(cur), alice, "Remove alice")
	rb := dao.ProposeRemoveMember(cross(cur), bob, "Remove bob")
	for _, who := range []address{alice, bob} {
		testing.SetRealm(testing.NewUserRealm(who))
		dao.Vote(cross(cur), ra, true)
		dao.Vote(cross(cur), rb, true)
	}
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), ra))
	uassert.Equal(t, bob.String()+"\n", dao.Members())
	// rb passes on bob's vote alone (alice's vote stopped counting), but
	// bob is the last member
	uassert.Equal(t, dao.StatusFailed, dao.Execute(cross(cur), rb))
	_, _, reason, _, _, _ := dao.ProposalInfo(rb)
	uassert.Equal(t, "cannot remove the last member", reason)
	uassert.Equal(t, 1, dao.MemberCount())

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "cannot remove the last member", func() {
		dao.ProposeRemoveMember(cross(cur), bob, "Remove bob, again")
	})
	// the sole member can still govern alone: quorum 1 of 1
	id := dao.ProposeAddMember(cross(cur), alice, "Bring alice back")
	dao.Vote(cross(cur), id, true)
	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), id))
	uassert.Equal(t, 2, dao.MemberCount())
}

func proposalMR(id int) (string, int) {
	kind, _, _, mr, _, _ := dao.ProposalInfo(id)
	return kind, mr
}
