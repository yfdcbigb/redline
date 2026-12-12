// External test package. The charter is the one charterdao/v1 creates in
// its init; importing the DAO here runs that init. testing.SetRealm only
// affects the test function's own frame, so it is called inline.
package signgate_test

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"
	dao "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate"
)

var (
	// charterdao/v1 founding members (demo accounts alice, bob)
	alice = address("g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j")
	bob   = address("g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s")
	// the demo account dave: not a member; anyone may sign
	dave = address("g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv")
)

func TestRenderBeforePosts(t *testing.T) {
	uassert.Equal(t, dao.CharterRepo(), signgate.CharterRepo)
	r := signgate.Render("")
	uassert.True(t, strings.Contains(r, "# Sign-gated board"), r)
	uassert.True(t, strings.Contains(r, "`redline.HasSignedHead`"), r)
	uassert.True(t, strings.Contains(r, "_None yet._"), r)
}

func TestSignedAllowedUnsignedRejected(cur realm, t *testing.T) {
	repo := signgate.CharterRepo
	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.AbortsContains(t, cur, dave.String()+" has not signed the current head", func() {
		signgate.Post(cross(cur), "hi")
	})
	redline.Sign(cross(cur), repo, "main")
	uassert.Equal(t, 1, signgate.Post(cross(cur), "dave read v1 *and* agrees"))
	uassert.AbortsContains(t, cur, "message must be 1..140 bytes", func() {
		signgate.Post(cross(cur), strings.Repeat("x", 141))
	})
	uassert.AbortsContains(t, cur, "message must be 1..140 bytes", func() {
		signgate.Post(cross(cur), "")
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "has not signed", func() {
		signgate.Post(cross(cur), "alice has not signed")
	})
	r := signgate.Render("")
	uassert.True(t, strings.Contains(r, "- #1 `"+dave.String()+"` (signed "+redline.Head(repo, "main")[:8]+"): dave read v1 \\*and\\* agrees"), r)
	uassert.False(t, strings.Contains(r, "_None yet._"), r)
}

// TestStaleSignatureRejected: the DAO merges an amendment, so dave's v1
// signature no longer covers the head; he must sign v2 to post again.
func TestStaleSignatureRejected(cur realm, t *testing.T) {
	repo := signgate.CharterRepo
	v1 := redline.Head(repo, "main")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/minutes")
	redline.Commit(cross(cur), repo, "bob/minutes", dao.CharterPath, dao.CharterText()+"\n## Article 5. Minutes\n", v1, "minutes")
	redline.Sign(cross(cur), repo, "main")
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Sign(cross(cur), repo, "main")
	id := dao.ProposeAmend(cross(cur), "bob/minutes", "Add article 5")
	dao.Vote(cross(cur), id, true)
	testing.SetRealm(testing.NewUserRealm(bob))
	dao.Vote(cross(cur), id, true)
	testing.SkipHeights(dao.VotingPeriod + 1)
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), id))
	v2 := redline.Head(repo, "main")
	uassert.NotEqual(t, v1, v2)

	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.Equal(t, v1, redline.SignedCommit(repo, dave))
	uassert.AbortsContains(t, cur, dave.String()+" has not signed the current head", func() {
		signgate.Post(cross(cur), "still on v1")
	})
	redline.Sign(cross(cur), repo, "main")
	uassert.Equal(t, 2, signgate.Post(cross(cur), "read the redline, signed v2"))
	r := signgate.Render("")
	uassert.True(t, strings.Index(r, "- #2 ") < strings.Index(r, "- #1 "), r) // newest first
	uassert.True(t, strings.Contains(r, "(signed "+v2[:8]+"): read the redline, signed v2"), r)
}
