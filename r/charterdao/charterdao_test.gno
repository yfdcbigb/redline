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
	uassert.True(t, strings.Contains(r, "# charter"), r) // embedded redline.Render
}
