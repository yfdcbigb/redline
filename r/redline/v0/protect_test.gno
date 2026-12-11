// Protected main (plan item D): ProtectMain is a one-way owner call after
// which main advances only by Merge and the policy is frozen.
package redline_test

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

// Option off: nothing changes, the owner commits and patches main directly
// and the repo page carries no lock.
func TestProtectOffIsOldBehaviour(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "prot-off", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(10, nil), "", "v1")
	v2 := redline.Patch(cross(cur), repo, "main", "C.md", 3, 3, "Article 3. Patched.", v1, "patch")
	uassert.Equal(t, v2, redline.Head(repo, "main"))
	uassert.False(t, redline.MainProtected(repo))
	redline.SetPolicy(cross(cur), repo, "nofm:1:"+bob.String())
	uassert.False(t, strings.Contains(redline.Render(repo), "main protected"))
}

// Protected: the initial commit on an empty main is allowed; after that
// owner Commit and Patch to main are rejected, other branches are not.
func TestProtectRejectsDirectWrites(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "prot-direct", "")
	redline.ProtectMain(cross(cur), repo)
	uassert.True(t, redline.MainProtected(repo))
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(10, nil), "", "initial")
	uassert.AbortsContains(t, cur, "is protected: it changes only by Merge", func() {
		redline.Commit(cross(cur), repo, "main", "C.md", charter(10, map[int]string{2: "x"}), v1, "direct")
	})
	uassert.AbortsContains(t, cur, "is protected: it changes only by Merge", func() {
		redline.Patch(cross(cur), repo, "main", "C.md", 2, 2, "x", v1, "direct patch")
	})
	uassert.Equal(t, v1, redline.Head(repo, "main"))
	// the owner's own branches are unaffected
	redline.Branch(cross(cur), repo, "main", "alice/edit")
	redline.Commit(cross(cur), repo, "alice/edit", "C.md", charter(10, map[int]string{2: "x"}), v1, "on a branch")
	page := redline.Render(repo)
	uassert.True(t, strings.Contains(page, "🔒 main protected"), page)
}

// Protected: SetPolicy is rejected (the policy is frozen), and the
// protection cannot be repeated, undone or set by anyone but the owner.
func TestProtectFreezesPolicyAndIsOneWay(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "prot-policy", "nofm:1:"+bob.String())

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only the owner", func() {
		redline.ProtectMain(cross(cur), repo)
	})
	uassert.False(t, redline.MainProtected(repo))

	testing.SetRealm(testing.NewUserRealm(alice))
	redline.ProtectMain(cross(cur), repo)
	uassert.AbortsContains(t, cur, "the merge policy is frozen", func() {
		redline.SetPolicy(cross(cur), repo, "owner")
	})
	uassert.AbortsContains(t, cur, "already protected", func() {
		redline.ProtectMain(cross(cur), repo)
	})
	uassert.True(t, redline.MainProtected(repo))
	uassert.True(t, strings.Contains(redline.Render(repo), "merge policy `1-of-1("), redline.Render(repo))
}

// Protected: a merge request still lands on main under the frozen policy,
// and only once the policy is satisfied.
func TestProtectMergeStillWorks(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "prot-merge", "nofm:1:"+bob.String())
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), "", "v1")
	redline.ProtectMain(cross(cur), repo)

	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Branch(cross(cur), repo, "main", "carol/a")
	redline.Commit(cross(cur), repo, "carol/a", "C.md", charter(20, map[int]string{4: "Article 4. Carol's text."}), v1, "carol: art 4")
	n := redline.OpenMR(cross(cur), repo, "carol/a", "main", "Amend article 4")

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "cannot merge", func() {
		redline.Merge(cross(cur), repo, n)
	})
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Review(cross(cur), repo, n, true, "ok")
	testing.SetRealm(testing.NewUserRealm(alice))
	mid := redline.Merge(cross(cur), repo, n)
	uassert.Equal(t, mid, redline.Head(repo, "main"))
	uassert.Equal(t, charter(20, map[int]string{4: "Article 4. Carol's text."}), redline.Read(repo, "main", "C.md"))
	// and main is still closed to direct writes after the merge
	uassert.AbortsContains(t, cur, "is protected", func() {
		redline.Commit(cross(cur), repo, "main", "C.md", charter(20, nil), mid, "revert directly")
	})
}
