// External test package: calls cross into the realm exactly like a user
// transaction does. NOTE: testing.SetRealm only affects the test function's
// own frame: call it inline in the test body (not in a helper, not inside an
// AbortsContains closure); closures run as the caller set in the test body.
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
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	carol = testutils.TestAddress("carol")
)

func rid(a address, name string) string { return a.String() + "/" + name }

// repo ids: "<creator address>/<name>"
var (
	charterID = rid(alice, "charter")
	tosID     = rid(alice, "tos")
	licID     = rid(alice, "lic")
	daoID     = rid(alice, "dao")
	siteID    = rid(alice, "site")
	spreadID  = rid(alice, "spread")
)

func charter(n int, amend map[int]string) string {
	var sb strings.Builder
	for i := 1; i <= n; i++ {
		line := "Article " + strconv.Itoa(i) + ". Members agree to clause " + strconv.Itoa(i*7) + " of the charter."
		if s, ok := amend[i]; ok {
			line = s
		}
		sb.WriteString(line + "\n")
	}
	return sb.String()
}

func TestCommitReadLogDiff(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "charter", "")
	uassert.Equal(t, "", redline.Head(charterID, "main"))

	v1 := charter(40, nil)
	id1 := redline.Commit(cross(cur), charterID, "main", "CHARTER.md", v1, "", "v1: initial charter")
	uassert.Equal(t, 64, len(id1))
	uassert.Equal(t, id1, redline.Head(charterID, "main"))
	uassert.Equal(t, v1, redline.Read(charterID, "main", "CHARTER.md"))
	uassert.Equal(t, v1, redline.Read(charterID, id1[:10], "CHARTER.md"))

	testing.SkipHeights(1)
	v2 := charter(40, map[int]string{4: "Article 4. Members agree to clause 28, amended by vote."})
	id2 := redline.Commit(cross(cur), charterID, "main", "CHARTER.md", v2, id1, "v2: amend article 4")
	uassert.Equal(t, v2, redline.Read(charterID, "main", "CHARTER.md"))
	uassert.Equal(t, v1, redline.Read(charterID, id1, "CHARTER.md"))

	// structural sharing: the 1-line edit must reuse most chunks
	_, ins, del, newChunks, shared, newBytes := redline.CommitInfo(charterID, id2)
	uassert.Equal(t, 1, ins)
	uassert.Equal(t, 1, del)
	uassert.True(t, newChunks >= 1 && newChunks <= 2, "new chunks: "+strconv.Itoa(newChunks))
	uassert.True(t, shared >= 2, "shared chunks: "+strconv.Itoa(shared))
	t.Logf("v2: %d new chunks (%d bytes), %d shared", newChunks, newBytes, shared)

	// log: newest first
	log := redline.Log(charterID, "main", 10)
	lines := strings.Split(strings.TrimSpace(log), "\n")
	uassert.Equal(t, 2, len(lines))
	uassert.True(t, strings.HasPrefix(lines[0], "2 "+id2))
	uassert.True(t, strings.HasPrefix(lines[0], "2 "+id2+" "+alice.String()+" v2: amend article 4"), lines[0])
	uassert.True(t, strings.HasPrefix(lines[1], "1 "+id1))

	// diff between the two commits
	d := redline.Diff(charterID, id1, id2, "CHARTER.md")
	uassert.True(t, strings.Contains(d, "-Article 4. Members agree to clause 28 of the charter."), d)
	uassert.True(t, strings.Contains(d, "+Article 4. Members agree to clause 28, amended by vote."), d)
	uassert.True(t, strings.HasPrefix(d, "@@ -1,7 +1,7 @@"), d)

	// blame: line 4 comes from commit 2, line 5 from commit 1
	bl := strings.Split(redline.Blame(charterID, "main", "CHARTER.md"), "\n")
	uassert.True(t, strings.HasPrefix(bl[3], "2\t"+id2), bl[3])
	uassert.True(t, strings.HasPrefix(bl[4], "1\t"+id1), bl[4])
}

func TestConcurrencyAndAuth(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "tos", "")
	id1 := redline.Commit(cross(cur), tosID, "main", "TOS.md", "a\nb\n", "", "v1")

	// stale parent is rejected
	uassert.AbortsContains(t, cur, "stale parent", func() {
		redline.Commit(cross(cur), tosID, "main", "TOS.md", "a\nc\n", "", "racing edit")
	})
	// no-op commit is rejected
	uassert.AbortsContains(t, cur, "no changes", func() {
		redline.Commit(cross(cur), tosID, "main", "TOS.md", "a\nb\n", id1, "noop")
	})
	// bad path
	uassert.AbortsContains(t, cur, "invalid path", func() {
		redline.Commit(cross(cur), tosID, "main", "../x", "a\n", id1, "bad")
	})

	// bob cannot commit to main...
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "may not commit", func() {
		redline.Commit(cross(cur), tosID, "main", "TOS.md", "a\nB\n", id1, "bob edit")
	})
	// ...but can branch and commit to his branch
	redline.Branch(cross(cur), tosID, "main", "bob/fix")
	idb := redline.Commit(cross(cur), tosID, "bob/fix", "TOS.md", "a\nB\n", id1, "bob edit")
	uassert.Equal(t, idb, redline.Head(tosID, "bob/fix"))
	uassert.Equal(t, id1, redline.Head(tosID, "main"))
	uassert.Equal(t, "a\nB\n", redline.Read(tosID, "bob/fix", "TOS.md"))
	uassert.Equal(t, "a\nb\n", redline.Read(tosID, "main", "TOS.md"))

	// alice cannot commit to bob's branch? she is the repo owner, so she can.
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), tosID, "bob/fix", "TOS.md", "a\nB\nc\n", idb, "owner follow-up")

	// carol (neither owner nor creator) cannot
	testing.SetRealm(testing.NewUserRealm(carol))
	uassert.AbortsContains(t, cur, "may not commit", func() {
		redline.Commit(cross(cur), tosID, "bob/fix", "TOS.md", "x\n", redline.Head(tosID, "bob/fix"), "carol")
	})
	// carol may create her own "tos": repo ids are namespaced by creator
	uassert.Equal(t, rid(carol, "tos"), redline.CreateRepo(cross(cur), "tos", ""))
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "already exists", func() {
		redline.CreateRepo(cross(cur), "tos", "")
	})
	uassert.AbortsContains(t, cur, "not implemented", func() {
		redline.OpenMR(cross(cur), tosID, "bob/fix", "main", "fix")
	})
}

func TestPatchAndMultiFile(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "lic", "")
	id1 := redline.Commit(cross(cur), licID, "main", "LICENSE", "l1\nl2\nl3\nl4\n", "", "v1")
	id2 := redline.Patch(cross(cur), licID, "main", "LICENSE", 2, 3, "L2\nL2b\nL3", id1, "patch 2..3")
	uassert.Equal(t, "l1\nL2\nL2b\nL3\nl4\n", redline.Read(licID, "main", "LICENSE"))
	id3 := redline.Patch(cross(cur), licID, "main", "LICENSE", 1, 0, "top", id2, "insert at top")
	uassert.Equal(t, "top\nl1\nL2\nL2b\nL3\nl4\n", redline.Read(licID, "main", "LICENSE"))
	id4 := redline.Patch(cross(cur), licID, "main", "LICENSE", 6, 6, "", id3, "delete last")
	uassert.Equal(t, "top\nl1\nL2\nL2b\nL3\n", redline.Read(licID, "main", "LICENSE"))
	uassert.AbortsContains(t, cur, "outside", func() {
		redline.Patch(cross(cur), licID, "main", "LICENSE", 9, 9, "x", id4, "bad range")
	})
	// second file; first file is carried over
	id5 := redline.Commit(cross(cur), licID, "main", "NOTICE", "notice\n", id4, "add notice")
	files := redline.Files(licID, id5)
	uassert.Equal(t, 2, len(files))
	uassert.Equal(t, "LICENSE", files[0])
	uassert.Equal(t, "NOTICE", files[1])
	uassert.Equal(t, "top\nl1\nL2\nL2b\nL3\n", redline.Read(licID, id5, "LICENSE"))
	// CRLF is normalized
	id6 := redline.Commit(cross(cur), licID, "main", "NOTICE", "notice\r\nmore\r\n", id5, "crlf")
	uassert.Equal(t, "notice\nmore\n", redline.Read(licID, id6, "NOTICE"))
}

func TestSignHasSignedHead(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "dao", "")
	id1 := redline.Commit(cross(cur), daoID, "main", "CHARTER.md", charter(10, nil), "", "v3")
	uassert.False(t, redline.HasSignedHead(daoID, "main", bob))

	testing.SetRealm(testing.NewUserRealm(bob))
	sid := redline.Sign(cross(cur), daoID, "main")
	uassert.Equal(t, redline.Head(daoID, "main"), sid)
	uassert.True(t, redline.HasSignedHead(daoID, "main", bob))
	uassert.Equal(t, id1, redline.SignedCommit(daoID, bob))

	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), daoID, "main", "CHARTER.md", charter(10, map[int]string{4: "Article 4 changed."}), id1, "v4")
	uassert.False(t, redline.HasSignedHead(daoID, "main", bob), "signature must not carry over to v4")

	// fail-safe on unknown inputs
	uassert.False(t, redline.HasSignedHead("nope", "main", bob))
	uassert.False(t, redline.HasSignedHead(daoID, "nope", bob))
}

func TestRenderRoutes(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "site", "")
	id1 := redline.Commit(cross(cur), siteID, "main", "CHARTER.md", charter(30, nil), "", "v1: initial")
	id2 := redline.Commit(cross(cur), siteID, "main", "CHARTER.md",
		charter(30, map[int]string{4: "Article 4. Amended | with a pipe."}), id1, "v2: amend art. 4")

	home := redline.Render("")
	uassert.True(t, strings.Contains(home, "["+siteID+"](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:"+siteID+")"), home)

	repo := redline.Render(siteID)
	uassert.True(t, strings.Contains(repo, "**2** commits"), repo)
	uassert.True(t, strings.Contains(repo, "Structural sharing:"), repo)
	uassert.True(t, strings.Contains(repo, "CHARTER.md"), repo)

	blob := redline.Render(siteID + "/-/blob/main/CHARTER.md")
	uassert.True(t, strings.Contains(blob, "30 lines"), blob)
	uassert.True(t, strings.Contains(blob, "<gno-form exec=\"Patch\">"), blob)
	uassert.True(t, strings.Contains(blob, "value=\""+id2+"\""), blob)

	log := redline.Render(siteID + "/-/log")
	uassert.True(t, strings.Contains(log, "v2: amend art"), log)
	uassert.True(t, strings.Contains(log, "| +1 −1 |"), log)

	cm := redline.Render(siteID + "/-/commit/" + id2)
	uassert.True(t, strings.Contains(cm, "```diff"), cm)
	uassert.True(t, strings.Contains(cm, "+Article 4. Amended | with a pipe."), cm)

	df := redline.Render(siteID + "/-/diff/" + id1[:8] + ".." + id2[:8] + "/CHARTER.md")
	uassert.True(t, strings.Contains(df, "**+1 −1** lines in 1 hunks"), df)

	bl := redline.Render(siteID + "/-/blame/main/CHARTER.md")
	uassert.True(t, strings.Contains(bl, "| 4 | ["+id2[:8]+"]"), bl)
	uassert.True(t, strings.Contains(bl, "| 5 | ["+id1[:8]+"]"), bl)
	uassert.True(t, strings.Contains(bl, "Amended \\| with a pipe"), bl)

	uassert.True(t, strings.Contains(redline.Render("nope"), "No repo"))
	uassert.True(t, strings.Contains(redline.Render(siteID+"/-/zzz"), "Unknown route"))
	t.Log(cm)
}

// Edits far apart: only the chunks whose id changed are decoded, and blame
// and +/- counts must still be exact.
func TestSpreadEditsBlame(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.CreateRepo(cross(cur), "spread", "")
	id1 := redline.Commit(cross(cur), spreadID, "main", "DOC.md", charter(100, nil), "", "v1")
	amend := map[int]string{5: "Article 5 changed.", 50: "Article 50 changed.", 95: "Article 95 changed."}
	id2 := redline.Commit(cross(cur), spreadID, "main", "DOC.md", charter(100, amend), id1, "v2")
	uassert.Equal(t, charter(100, amend), redline.Read(spreadID, "main", "DOC.md"))
	_, ins, del, newChunks, shared, _ := redline.CommitInfo(spreadID, id2)
	uassert.Equal(t, 3, ins)
	uassert.Equal(t, 3, del)
	uassert.True(t, newChunks >= 3 && newChunks <= 6, "new chunks: "+strconv.Itoa(newChunks))
	uassert.True(t, shared >= 6, "shared: "+strconv.Itoa(shared))
	bl := strings.Split(strings.TrimSpace(redline.Blame(spreadID, "main", "DOC.md")), "\n")
	uassert.Equal(t, 100, len(bl))
	for i, l := range bl {
		want := "1\t" + id1
		if _, ok := amend[i+1]; ok {
			want = "2\t" + id2
		}
		uassert.True(t, strings.HasPrefix(l, want), "line "+strconv.Itoa(i+1)+": "+l)
	}
	// insert 3 lines and delete 2 elsewhere: origins of the moved-down lines are kept
	lines := strings.Split(strings.TrimSuffix(charter(100, amend), "\n"), "\n")
	var out []string
	for i, l := range lines {
		if i == 20 {
			out = append(out, "new A", "new B", "new C")
		}
		if i == 70 || i == 71 {
			continue
		}
		out = append(out, l)
	}
	v3 := strings.Join(out, "\n") + "\n"
	id3 := redline.Commit(cross(cur), spreadID, "main", "DOC.md", v3, id2, "v3")
	uassert.Equal(t, v3, redline.Read(spreadID, "main", "DOC.md"))
	_, ins, del, _, _, _ = redline.CommitInfo(spreadID, id3)
	uassert.Equal(t, 3, ins)
	uassert.Equal(t, 2, del)
	bl = strings.Split(strings.TrimSpace(redline.Blame(spreadID, "main", "DOC.md")), "\n")
	uassert.True(t, strings.HasPrefix(bl[20], "3\t"+id3), bl[20])
	uassert.True(t, strings.HasPrefix(bl[23], "1\t"+id1), bl[23])
	uassert.True(t, strings.HasPrefix(bl[52], "2\t"+id2), bl[52]) // article 50 moved from line 50 to 53
	uassert.True(t, strings.HasSuffix(bl[52], "Article 50 changed."), bl[52])
}

// Goal B: repo ids are "<creator>/<name>"; a realm creator uses its pkgpath.
func TestNamespaces(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	a := redline.CreateRepo(cross(cur), "bylaws", "")
	uassert.Equal(t, alice.String()+"/bylaws", a)
	redline.Commit(cross(cur), a, "main", "B.md", "alice v1\n", "", "v1")

	testing.SetRealm(testing.NewUserRealm(bob))
	b := redline.CreateRepo(cross(cur), "bylaws", "")
	uassert.Equal(t, bob.String()+"/bylaws", b)
	redline.Commit(cross(cur), b, "main", "B.md", "bob v1\n", "", "v1")
	// bob cannot write to alice's repo of the same name
	uassert.AbortsContains(t, cur, "may not commit", func() {
		redline.Commit(cross(cur), a, "main", "B.md", "x\n", redline.Head(a, "main"), "x")
	})
	uassert.Equal(t, "alice v1\n", redline.Read(a, "main", "B.md"))
	uassert.Equal(t, "bob v1\n", redline.Read(b, "main", "B.md"))
	uassert.AbortsContains(t, cur, "unknown repo", func() {
		redline.Read("bylaws", "main", "B.md")
	})

	// a realm creating a repo gets its package path as namespace
	const dao = "gno.land/r/demo/somedao"
	testing.SetRealm(testing.NewCodeRealm(dao))
	d := redline.CreateRepo(cross(cur), "bylaws", "")
	uassert.Equal(t, dao+"/bylaws", d)
	redline.Commit(cross(cur), d, "main", "B.md", "dao v1\n", "", "v1")

	// Render: repo page, "/-/" pages and namespace listings
	uassert.True(t, strings.Contains(redline.Render(d), "Repo `"+d+"`"), redline.Render(d))
	uassert.True(t, strings.Contains(redline.Render(d), "(realm `"+dao+"`)"))
	uassert.True(t, strings.Contains(redline.Render(d+"/-/blob/main/B.md"), "dao v1"))
	ns := redline.Render(bob.String())
	uassert.True(t, strings.Contains(ns, "# Repos of `"+bob.String()+"`"), ns)
	uassert.True(t, strings.Contains(ns, b), ns)
	uassert.False(t, strings.Contains(ns, a), ns)
	uassert.True(t, strings.Contains(redline.Render(dao), d))
	uassert.True(t, strings.Contains(redline.Render("g1nobody/x"), "No repo"))
}

// SetPolicy is owner-only and validates the spec.
func TestSetPolicy(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := redline.CreateRepo(cross(cur), "pol", "")
	redline.SetPolicy(cross(cur), id, "nofm:1:"+bob.String())
	uassert.True(t, strings.Contains(redline.Render(id), "1-of-1("+bob.String()+")"), redline.Render(id))
	uassert.AbortsContains(t, cur, "unknown policy", func() {
		redline.SetPolicy(cross(cur), id, "bogus")
	})
	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only the owner", func() {
		redline.SetPolicy(cross(cur), id, "owner")
	})
}
