// External test package. testing.SetRealm only affects the test function's
// own frame, so it is called inline before each action (closures passed to
// AbortsContains run as the caller set in the test body).
package charterdao_test

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
)

// TestNoCharterYet: before SetCharter points at an existing repo, Render
// explains what is missing instead of panicking with "redline: unknown
// repo", and Propose/Vote fail with the same message. Runs first, while
// no redline repo exists.
func TestNoCharterYet(cur realm, t *testing.T) {
	r := charterdao.Render("")
	uassert.True(t, strings.Contains(r, "# Charter DAO"), r)
	uassert.True(t, strings.Contains(r, "No charter set yet - the admin must call SetCharter"), r)
	uassert.False(t, strings.Contains(r, "## Signatures"), r)

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "No charter set yet", func() {
		charterdao.Propose(cross(cur), "Adopt budget")
	})
	uassert.AbortsContains(t, cur, "No charter set yet", func() {
		charterdao.Vote(cross(cur), 1, true)
	})
	// pointing at a repo that does not exist (yet) is just as graceful
	charterdao.SetCharter(cross(cur), alice.String()+"/charter")
	r = charterdao.Render("")
	uassert.True(t, strings.Contains(r, "No charter set yet"), r)
}

func TestVoteRequiresSignedHead(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	charter := redline.CreateRepo(cross(cur), "charter", "")
	uassert.Equal(t, alice.String()+"/charter", charter)
	charterdao.SetCharter(cross(cur), charter)
	uassert.Equal(t, charter, charterdao.CharterRepo())
	v3 := redline.Commit(cross(cur), charter, "main", "CHARTER.md", "Art 1. Be kind.\nArt 2. Vote.\n", "", "v3")
	redline.Sign(cross(cur), charter, "main")
	id := charterdao.Propose(cross(cur), "Adopt budget")

	// bob has not signed: vote rejected; he cannot repoint the DAO either
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only the deployer", func() {
		charterdao.SetCharter(cross(cur), bob.String()+"/charter")
	})
	uassert.AbortsContains(t, cur, "has not signed", func() {
		charterdao.Vote(cross(cur), id, true)
	})

	// bob signs v3 and votes
	redline.Sign(cross(cur), charter, "main")
	charterdao.Vote(cross(cur), id, true)
	uassert.AbortsContains(t, cur, "already voted", func() {
		charterdao.Vote(cross(cur), id, false)
	})

	// alice amends the charter (v4): bob's signature is stale
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), charter, "main", "CHARTER.md", "Art 1. Be kind.\nArt 2. Vote twice a year.\n", v3, "v4")
	uassert.AbortsContains(t, cur, "review the redline and sign again", func() {
		charterdao.Propose(cross(cur), "Hire auditor")
	})
	redline.Sign(cross(cur), charter, "main") // alice reviews v4 and re-signs
	uassert.Equal(t, 2, charterdao.Propose(cross(cur), "Hire auditor"))
}

func TestStaleSignatureMessage(cur realm, t *testing.T) {
	// continues from the state above: bob signed v3, the head is v4
	charter := charterdao.CharterRepo()
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.False(t, redline.HasSignedHead(charter, "main", bob))
	uassert.AbortsContains(t, cur, "review the redline and sign again", func() {
		charterdao.Vote(cross(cur), 2, false)
	})
	redline.Sign(cross(cur), charter, "main")
	charterdao.Vote(cross(cur), 2, false)
	r := charterdao.Render("")
	uassert.True(t, strings.Contains(r, "Adopt budget: 1 yes / 0 no"), r)
	uassert.True(t, strings.Contains(r, "Hire auditor: 0 yes / 1 no"), r)
	uassert.True(t, strings.Contains(r, "## Latest amendment: v1 → v2"), r) // embedded redline.Render
	uassert.True(t, strings.Contains(r, "+Art 2. Vote twice a year."), r)
	uassert.True(t, strings.Contains(r, "Adopt budget: 1 yes / 0 no (charter "), r)
	uassert.True(t, strings.Contains(r, "voted yes under v1"), r)
}

// TestMergedAmendmentRequiresResign: an amendment that lands through a
// merge request (not a direct commit) also voids every earlier signature.
func TestMergedAmendmentRequiresResign(cur realm, t *testing.T) {
	charter := charterdao.CharterRepo() // alice's, head v2, alice and bob signed v2
	v2 := redline.Head(charter, "main")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), charter, "main", "bob/art3")
	redline.Commit(cross(cur), charter, "bob/art3", "CHARTER.md",
		"Art 1. Be kind.\nArt 2. Vote twice a year.\nArt 3. Publish the minutes.\n", v2, "bob: add art 3")
	mr := redline.OpenMR(cross(cur), charter, "bob/art3", "main", "Add article 3")
	id := charterdao.Propose(cross(cur), "Fund the garden") // bob still holds a v2 signature

	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Review(cross(cur), charter, mr, true, "good") // the owner reviews under the owner policy
	merged := redline.Merge(cross(cur), charter, mr)
	uassert.Equal(t, merged, redline.Head(charter, "main"))
	uassert.Equal(t, 3, redline.Version(charter, "main", merged))

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "signed v2 ("+v2[:8]+") but the charter head is now v3 ("+merged[:8]+")", func() {
		charterdao.Vote(cross(cur), id, true)
	})
	r := charterdao.Render("")
	uassert.True(t, strings.Contains(r, "| ❌ no, must re-sign v3 | [redline v2 → v3]"), r)
	uassert.True(t, strings.Contains(r, "/-/diff/"+v2[:8]+"..main/CHARTER.md"), r)
	redline.Sign(cross(cur), charter, "main")
	charterdao.Vote(cross(cur), id, true)
	r = charterdao.Render("")
	uassert.True(t, strings.Contains(r, "voted yes under v3"), r)
	uassert.True(t, strings.Contains(r, "## Latest amendment: v2 → v3"), r)
	uassert.True(t, strings.Contains(r, "+Art 3. Publish the minutes."), r)
	uassert.True(t, strings.Contains(r, "\n- new 3: **Art 3\\. Publish the minutes\\.**\n"), r)
}
