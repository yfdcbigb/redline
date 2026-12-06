// Merge request tests (Phase 2 C). As everywhere in this package,
// testing.SetRealm is called inline in the test body before each action.
package redline_test

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

var (
	dave  = testutils.TestAddress("dave")
	erin  = testutils.TestAddress("erin")
	frank = testutils.TestAddress("frank")
)

func blameLine(repo, ref, path string, n int) string {
	return strings.Split(redline.Blame(repo, ref, path), "\n")[n-1]
}

func TestMRCleanMerge(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "mr-clean", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(40, nil), "", "v1")

	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/a")
	b1 := redline.Commit(cross(cur), repo, "bob/a", "C.md", charter(40, map[int]string{5: "Article 5. Bob's text."}), v1, "bob: art 5")

	// main moves on before the MR is opened: a real three-way merge
	testing.SetRealm(testing.NewUserRealm(alice))
	a2 := redline.Commit(cross(cur), repo, "main", "C.md", charter(40, map[int]string{30: "Article 30. Alice's text."}), v1, "alice: art 30")

	testing.SetRealm(testing.NewUserRealm(bob))
	n := redline.OpenMR(cross(cur), repo, "bob/a", "main", "Amend article 5")
	uassert.Equal(t, 1, n)
	uassert.Equal(t, v1, redline.MergeBase(repo, "main", "bob/a"))
	state, conflicts, approvals, _, _, stale := redline.MRInfo(repo, n)
	uassert.Equal(t, "open", state)
	uassert.Equal(t, 0, conflicts)
	uassert.Equal(t, 0, approvals)
	uassert.False(t, stale)
	page := redline.Render(repo + "/-/mr/1")
	uassert.True(t, strings.Contains(page, "| C\\.md | merged | 40 | +1 −1 | 0 |"), page)
	uassert.True(t, strings.Contains(page, "Article 5. Bob's text."), page)
	uassert.True(t, strings.Contains(page, "can the owner merge now? **yes**"), page)
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mrs"), "Amend article 5"))

	// owner-only policy: bob may not merge, the owner may
	uassert.AbortsContains(t, cur, "only "+alice.String()+" can merge", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	mid := redline.Merge(cross(cur), repo, n)
	uassert.Equal(t, mid, redline.Head(repo, "main"))
	want := charter(40, map[int]string{5: "Article 5. Bob's text.", 30: "Article 30. Alice's text."})
	uassert.Equal(t, want, redline.Read(repo, "main", "C.md"))
	// blame survives the merge: each line points at the commit that wrote it
	uassert.True(t, strings.HasPrefix(blameLine(repo, "main", "C.md", 5), "2\t"+b1), blameLine(repo, "main", "C.md", 5))
	uassert.True(t, strings.HasPrefix(blameLine(repo, "main", "C.md", 30), "3\t"+a2), blameLine(repo, "main", "C.md", 30))
	uassert.True(t, strings.HasPrefix(blameLine(repo, "main", "C.md", 6), "1\t"+v1))
	state, _, _, _, mergedAs, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, "merged", state)
	uassert.Equal(t, mid, mergedAs)
	cm := redline.Render(repo + "/-/commit/" + mid)
	uassert.True(t, strings.Contains(cm, "merges [!1]"), cm)
	uassert.True(t, strings.Contains(cm, "+Article 5. Bob's text."), cm)
	// merging a merged MR fails; the merge base of the branches is now bob's head
	uassert.AbortsContains(t, cur, "is merged", func() {
		redline.Merge(cross(cur), repo, n)
	})
	uassert.Equal(t, b1, redline.MergeBase(repo, "main", "bob/a"))
	uassert.AbortsContains(t, cur, "nothing to merge", func() {
		redline.OpenMR(cross(cur), repo, "bob/a", "main", "again")
	})
}

func TestMRConflictResolve(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "mr-conflict", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(30, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/q")
	redline.Commit(cross(cur), repo, "bob/q", "C.md", charter(30, map[int]string{10: "Article 10. Quorum is 1/2."}), v1, "bob: quorum")
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), repo, "main", "C.md", charter(30, map[int]string{10: "Article 10. Quorum is 2/3."}), v1, "alice: quorum")

	testing.SetRealm(testing.NewUserRealm(bob))
	n := redline.OpenMR(cross(cur), repo, "bob/q", "main", "Quorum")
	_, conflicts, _, _, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, 1, conflicts)
	page := redline.Render(repo + "/-/mr/" + strconv.Itoa(n))
	for _, s := range []string{"| C\\.md | conflict |", "can the owner merge now? **no** (1 unresolved conflicts)", "<<<<<<< ours", "Article 10. Quorum is 2/3.", "||||||| base",
		"=======", "Article 10. Quorum is 1/2.", ">>>>>>> theirs", "**1** unresolved conflicts"} {
		uassert.True(t, strings.Contains(page, s), s+"\n"+page)
	}

	// the owner approves the conflicted MR; Merge still refuses
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Review(cross(cur), repo, n, true, "fine once resolved")
	uassert.AbortsContains(t, cur, "1 unresolved conflicts", func() {
		redline.Merge(cross(cur), repo, n)
	})
	// only author or owner may resolve; markers are rejected
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.AbortsContains(t, cur, "only the author or the repo owner", func() {
		redline.Resolve(cross(cur), repo, n, "C.md", charter(30, nil))
	})
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "is a conflict marker", func() {
		redline.Resolve(cross(cur), repo, n, "C.md", charter(30, map[int]string{10: "<<<<<<< ours"}))
	})
	uassert.AbortsContains(t, cur, "is not part of", func() {
		redline.Resolve(cross(cur), repo, n, "OTHER.md", "x\n")
	})
	resolved := charter(30, map[int]string{10: "Article 10. Quorum is 3/5."})
	redline.Resolve(cross(cur), repo, n, "C.md", resolved)
	_, conflicts, approvals, _, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, 0, conflicts)
	uassert.Equal(t, 0, approvals) // resolving cleared the earlier approval
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mr/"+strconv.Itoa(n)), "| C\\.md | resolved |"))

	testing.SetRealm(testing.NewUserRealm(alice))
	mid := redline.Merge(cross(cur), repo, n)
	uassert.Equal(t, resolved, redline.Read(repo, "main", "C.md"))
	// the resolved line was written by the merge commit (seq 4)
	uassert.True(t, strings.HasPrefix(blameLine(repo, "main", "C.md", 10), "4\t"+mid), blameLine(repo, "main", "C.md", 10))
	uassert.True(t, strings.HasPrefix(blameLine(repo, "main", "C.md", 11), "1\t"+v1))
}

func TestMRStale(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "mr-stale", "nofm:1:"+carol.String())
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(30, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/s")
	b1 := redline.Commit(cross(cur), repo, "bob/s", "C.md", charter(30, map[int]string{3: "Article 3. Bob."}), v1, "bob")
	n := redline.OpenMR(cross(cur), repo, "bob/s", "main", "Stale test")
	uassert.False(t, redline.Refresh(cross(cur), repo, n)) // up to date: nothing to do
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "")

	// the target moves: Review and Merge refuse until Refresh
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), repo, "main", "C.md", charter(30, map[int]string{25: "Article 25. Alice."}), v1, "alice")
	_, _, _, _, _, stale := redline.MRInfo(repo, n)
	uassert.True(t, stale)
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mr/"+strconv.Itoa(n)), "**stale**: target main moved"))
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.AbortsContains(t, cur, "is stale (target main moved", func() {
		redline.Merge(cross(cur), repo, n)
	})
	uassert.AbortsContains(t, cur, "is stale", func() {
		redline.Review(cross(cur), repo, n, false, "")
	})
	uassert.True(t, redline.Refresh(cross(cur), repo, n))
	_, conflicts, approvals, _, _, stale := redline.MRInfo(repo, n)
	uassert.False(t, stale)
	uassert.Equal(t, 0, conflicts)
	uassert.Equal(t, 1, approvals) // a target move keeps approvals

	// the source moves: Refresh clears approvals
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Commit(cross(cur), repo, "bob/s", "C.md", charter(30, map[int]string{3: "Article 3. Bob v2."}), b1, "bob v2")
	uassert.True(t, redline.Refresh(cross(cur), repo, n))
	_, _, approvals, _, _, _ = redline.MRInfo(repo, n)
	uassert.Equal(t, 0, approvals)
	uassert.AbortsContains(t, cur, "0 of 1 required approvals", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "v2 ok")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Merge(cross(cur), repo, n) // NOfM: anyone may press merge
	uassert.Equal(t, charter(30, map[int]string{3: "Article 3. Bob v2.", 25: "Article 25. Alice."}),
		redline.Read(repo, "main", "C.md"))
}

func TestMRPolicyNOfM(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "pol-nofm", "nofm:2:"+bob.String()+","+carol.String()+","+dave.String())
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(erin))
	redline.Branch(cross(cur), repo, "main", "erin/x")
	redline.Commit(cross(cur), repo, "erin/x", "C.md", charter(20, map[int]string{2: "Article 2. Erin."}), v1, "erin")
	n := redline.OpenMR(cross(cur), repo, "erin/x", "main", "Erin's change")

	uassert.AbortsContains(t, cur, "authors cannot review", func() {
		redline.Review(cross(cur), repo, n, true, "")
	})
	testing.SetRealm(testing.NewUserRealm(frank))
	uassert.AbortsContains(t, cur, "is not a reviewer under policy 2-of-3", func() {
		redline.Review(cross(cur), repo, n, true, "")
	})
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Review(cross(cur), repo, n, true, "ok")
	uassert.AbortsContains(t, cur, "already approved !"+strconv.Itoa(n), func() {
		redline.Review(cross(cur), repo, n, true, "again")
	})
	uassert.AbortsContains(t, cur, "1 of 2 required approvals", func() {
		redline.Merge(cross(cur), repo, n)
	})
	// a reviewer's rejection blocks even with enough approvals
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "")
	testing.SetRealm(testing.NewUserRealm(dave))
	redline.Review(cross(cur), repo, n, false, "wording")
	uassert.AbortsContains(t, cur, "already requested changes", func() {
		redline.Review(cross(cur), repo, n, false, "")
	})
	_, _, approvals, rejects, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, 2, approvals)
	uassert.Equal(t, 1, rejects)
	uassert.AbortsContains(t, cur, "rejected by reviewer "+dave.String(), func() {
		redline.Merge(cross(cur), repo, n)
	})
	// dave flips his verdict (replaces his review); anyone may merge now
	redline.Review(cross(cur), repo, n, true, "fixed")
	_, _, approvals, rejects, _, _ = redline.MRInfo(repo, n)
	uassert.Equal(t, 3, approvals)
	uassert.Equal(t, 0, rejects)
	testing.SetRealm(testing.NewUserRealm(frank))
	redline.Merge(cross(cur), repo, n)
	uassert.True(t, strings.Contains(redline.Read(repo, "main", "C.md"), "Article 2. Erin."))
}

func TestMRPolicyUnanimous(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "pol-all", "unanimous:"+bob.String()+","+carol.String())
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(erin))
	redline.Branch(cross(cur), repo, "main", "erin/u")
	redline.Commit(cross(cur), repo, "erin/u", "C.md", charter(20, map[int]string{7: "Article 7. Erin."}), v1, "erin")
	n := redline.OpenMR(cross(cur), repo, "erin/u", "main", "Unanimous")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Review(cross(cur), repo, n, true, "")
	uassert.AbortsContains(t, cur, "1 of 2 reviewers approved (unanimous)", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "")
	redline.Merge(cross(cur), repo, n)
	state, _, _, _, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, "merged", state)
}

func TestMRPolicyTimelock(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "pol-lock", "timelock:10:owner")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(erin))
	redline.Branch(cross(cur), repo, "main", "erin/t")
	redline.Commit(cross(cur), repo, "erin/t", "C.md", charter(20, map[int]string{9: "Article 9. Erin."}), v1, "erin")
	n := redline.OpenMR(cross(cur), repo, "erin/t", "main", "Timelocked")
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "timelock: 10 more blocks", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SkipHeights(4)
	uassert.AbortsContains(t, cur, "timelock: 6 more blocks", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SkipHeights(6)
	testing.SetRealm(testing.NewUserRealm(erin))
	uassert.AbortsContains(t, cur, "only "+alice.String()+" can merge", func() { // the inner policy still applies
		redline.Merge(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Merge(cross(cur), repo, n)

	// seconds of block time (testing.SkipHeights advances 5 s per block)
	redline.SetPolicy(cross(cur), repo, "timelock:60s:owner")
	testing.SetRealm(testing.NewUserRealm(erin))
	redline.Commit(cross(cur), repo, "erin/t", "C.md", charter(20, map[int]string{9: "Article 9. Erin.", 11: "Article 11. Erin."}),
		redline.Head(repo, "erin/t"), "erin 2")
	n2 := redline.OpenMR(cross(cur), repo, "erin/t", "main", "Timelocked in seconds")
	testing.SkipHeights(5)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "timelock: 35 more seconds", func() {
		redline.Merge(cross(cur), repo, n2)
	})
	testing.SkipHeights(7)
	redline.Merge(cross(cur), repo, n2)
	uassert.True(t, strings.Contains(redline.Read(repo, "main", "C.md"), "Article 11. Erin."))
}

// The demo scenario: every approval is in, but the timelock (counted from
// the MR's last content change, not from the approvals) has not run out,
// so Merge is refused with the blocks still to wait; after the delay the
// same Merge goes through. Reviews do not restart the timelock.
func TestMRTimelockAfterApprovals(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	spec := "allof:timelock:40:nofm:2:" + alice.String() + "," + bob.String() + "," + carol.String()
	repo := redline.CreateRepo(cross(cur), "pol-lock-approved", spec)
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(dave))
	redline.Branch(cross(cur), repo, "main", "dave/t")
	redline.Commit(cross(cur), repo, "dave/t", "C.md", charter(20, map[int]string{4: "Article 4. Dave."}), v1, "dave")
	n := redline.OpenMR(cross(cur), repo, "dave/t", "main", "Timelocked after approvals")
	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Review(cross(cur), repo, n, true, "ok")
	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "ok")
	testing.SkipHeights(1)
	_, _, approvals, _, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, 2, approvals)

	page := redline.Render(repo + "/-/mr/" + strconv.Itoa(n))
	uassert.True(t, strings.Contains(page, "37 more blocks"), page)
	uassert.True(t, strings.Contains(page, "2 of 2 required approvals"), page)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "redline: cannot merge !"+strconv.Itoa(n)+" yet: timelock: 37 more blocks (policy allof(timelock(40,", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SkipHeights(36)
	uassert.AbortsContains(t, cur, "timelock: 1 more blocks", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SkipHeights(1)
	redline.Merge(cross(cur), repo, n)
	state, _, _, _, merged, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, "merged", state)
	uassert.Equal(t, redline.Head(repo, "main"), merged)
	uassert.True(t, strings.Contains(redline.Read(repo, "main", "C.md"), "Article 4. Dave."))
}

func TestMRClose(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "mr-close", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(10, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/c")
	redline.Commit(cross(cur), repo, "bob/c", "C.md", charter(10, map[int]string{1: "x"}), v1, "bob")
	n := redline.OpenMR(cross(cur), repo, "bob/c", "main", "To be closed")
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.AbortsContains(t, cur, "only the author or the repo owner can close", func() {
		redline.Close(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Close(cross(cur), repo, n)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "!"+strconv.Itoa(n)+" is closed", func() {
		redline.Merge(cross(cur), repo, n)
	})
	uassert.AbortsContains(t, cur, "is closed", func() {
		redline.Review(cross(cur), repo, n, true, "")
	})
	uassert.Equal(t, v1, redline.Head(repo, "main"))
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mr/"+strconv.Itoa(n)), "closed by `"+bob.String()+"`"))
	// a branch with nothing new cannot be proposed
	redline.Branch(cross(cur), repo, "main", "empty")
	uassert.AbortsContains(t, cur, "nothing to merge", func() {
		redline.OpenMR(cross(cur), repo, "empty", "main", "nothing")
	})
}

// Several files: one changed on both sides (diff3), one added on src
// (taken as is, no new chunks), one added on dst (kept).
func TestMRMultiFile(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "mr-multi", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(30, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/m")
	b1 := redline.Commit(cross(cur), repo, "bob/m", "C.md", charter(30, map[int]string{2: "Article 2. Bob."}), v1, "bob c")
	redline.Commit(cross(cur), repo, "bob/m", "NOTES.md", "bob's notes\n", b1, "bob notes")
	testing.SetRealm(testing.NewUserRealm(alice))
	a2 := redline.Commit(cross(cur), repo, "main", "C.md", charter(30, map[int]string{28: "Article 28. Alice."}), v1, "alice c")
	redline.Commit(cross(cur), repo, "main", "OTHER.md", "alice's other\n", a2, "alice other")
	testing.SetRealm(testing.NewUserRealm(bob))
	n := redline.OpenMR(cross(cur), repo, "bob/m", "main", "Two files")
	page := redline.Render(repo + "/-/mr/" + strconv.Itoa(n))
	uassert.True(t, strings.Contains(page, `| NOTES\.md | take src | 1 | +1 −0 | 0 |`), page)
	uassert.True(t, strings.Contains(page, `| C\.md | merged |`), page)
	testing.SetRealm(testing.NewUserRealm(alice))
	mid := redline.Merge(cross(cur), repo, n)
	files := redline.Files(repo, "main")
	uassert.Equal(t, 3, len(files))
	uassert.Equal(t, "C.md,NOTES.md,OTHER.md", strings.Join(files, ","))
	uassert.Equal(t, "bob's notes\n", redline.Read(repo, mid, "NOTES.md"))
	uassert.Equal(t, "alice's other\n", redline.Read(repo, mid, "OTHER.md"))
	uassert.Equal(t, charter(30, map[int]string{2: "Article 2. Bob.", 28: "Article 28. Alice."}), redline.Read(repo, mid, "C.md"))
	cm := redline.Render(repo + "/-/commit/" + mid)
	uassert.True(t, strings.Contains(cm, `### NOTES\.md`), cm)
	uassert.True(t, strings.Contains(cm, "+bob's notes"), cm)
}
