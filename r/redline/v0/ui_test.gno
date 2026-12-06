// Phase 3 UI tests: graph, word-level redline, blame authors, merge checks
// and reviewer status, signatures, ResolveRegion. As everywhere in this
// package, testing.SetRealm is called inline before each action.
package redline_test

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

var gina = testutils.TestAddress("gina")

func short8(id string) string { return id[:8] }

func shortA(a address) string { s := a.String(); return s[:6] + "…" + s[len(s)-4:] }

func TestUIGraphRedlineBlameChecks(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	spec := "allof:timelock:5:nofm:2:" + bob.String() + "," + carol.String() + "," + gina.String() + "|owner"
	repo := redline.CreateRepo(cross(cur), "ui", spec)
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(30, nil), "", "v1")
	redline.Sign(cross(cur), repo, "main")

	testing.SetRealm(testing.NewUserRealm(dave))
	redline.Branch(cross(cur), repo, "main", "dave/x")
	d1 := redline.Commit(cross(cur), repo, "dave/x", "C.md",
		charter(30, map[int]string{5: "Article 5. Members agree to clause 35 of the charter, twice a year."}), v1, "dave: art 5")

	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), repo, "main", "C.md", charter(30, map[int]string{20: "Article 20. Alice & co <rewrote> 100% #1."}), v1, "alice: art 20 & more")

	// word-level redline on the commit page: only the inserted words are bold
	cm := redline.Render(repo + "/-/commit/" + d1)
	uassert.True(t, strings.Contains(cm, "\n- 5 → 5: Article 5\\. Members agree to clause 35 of the charter**, twice a year**\\.\n"), cm)
	uassert.True(t, strings.Contains(cm, "```diff"), cm)
	uassert.True(t, strings.Contains(cm, "[Redline](/r/"), cm) // breadcrumbs

	testing.SetRealm(testing.NewUserRealm(dave))
	n := redline.OpenMR(cross(cur), repo, "dave/x", "main", "Twice a year")
	page := redline.Render(repo + "/-/mr/1")
	for _, s := range []string{
		"## Merge checks",
		"| ❌ | wait 5 blocks after the last change | until block ",
		"| ❌ | 2 of 3 reviewers approve, none rejects | 0 of 2 required approvals |",
		"| ✅ | no unresolved conflicts | 0 unresolved conflicts |",
		"| `" + carol.String() + "` | ⏳ pending | | |",
		"| `" + alice.String() + "` (owner) | ⏳ pending | | |",
		"<gno-form exec=\"Review\">",
		"-func Merge -args \"" + repo + "\" -args \"1\"",
	} {
		uassert.True(t, strings.Contains(page, s), s+"\n"+page)
	}
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mrs"), "| no: until block "), redline.Render(repo+"/-/mrs"))

	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Review(cross(cur), repo, n, true, "ok")
	testing.SetRealm(testing.NewUserRealm(carol))
	redline.Review(cross(cur), repo, n, true, "fine")
	testing.SkipHeights(5)
	page = redline.Render(repo + "/-/mr/1")
	uassert.True(t, strings.Contains(page, "| `"+bob.String()+"` | ✅ approved |"), page)
	uassert.True(t, strings.Contains(page, "can the owner merge now? **yes** (all checks pass)"), page)
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mrs"), "| **yes** |"))
	testing.SetRealm(testing.NewUserRealm(alice))
	m := redline.Merge(cross(cur), repo, n)

	// graph: an SVG data URI with a merge, percent-encoded, no raw '#'
	rp := redline.Render(repo)
	i := strings.Index(rp, "![commit graph](data:image/svg+xml;utf8,%3Csvg")
	uassert.True(t, i >= 0, rp)
	img := rp[i+len("![commit graph](") : i+strings.Index(rp[i:], ")\n")]
	uassert.False(t, strings.ContainsAny(img, "# <>\"'()"), img)
	uassert.True(t, strings.Contains(img, "%26amp;"), img)   // "alice: art 20 & more", XML-escaped
	uassert.True(t, strings.Contains(img, "r=%276%27"), img) // the merge commit is a big dot
	uassert.True(t, strings.Contains(img, short8(m)), img)
	uassert.True(t, strings.Contains(img, "font-weight=%27bold%27%3E%20main"), img) // head label
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/graph"), "Newest 4 of 4 commits"))

	// signatures: alice signed v1, which is now stale; links to the redline since
	uassert.True(t, strings.Contains(rp, "| `"+shortA(alice)+"` | ["+short8(v1)+"]"), rp)
	uassert.True(t, strings.Contains(rp, "| v1 | ⚠️ stale: [redline since signed]"), rp)
	uassert.True(t, strings.Contains(rp, "/-/diff/"+short8(v1)+"..main/C.md"), rp)
	uassert.Equal(t, 1, redline.Version(repo, "main", v1))
	uassert.Equal(t, 3, redline.Version(repo, "main", "main"))
	uassert.Equal(t, 0, redline.Version(repo, "main", d1)) // second parent only
	uassert.True(t, strings.HasPrefix(redline.Signatures(repo), alice.String()+"\t"+v1+"\t"), redline.Signatures(repo))

	// blame: authors table and per-run author column
	bl := redline.Render(repo + "/-/blame/main/C.md")
	uassert.True(t, strings.Contains(bl, "30 lines from 3 commits"), bl)
	uassert.True(t, strings.Contains(bl, "| ["+short8(d1)+"]("), bl) // authors table
	uassert.True(t, strings.Contains(bl, "| `"+shortA(dave)+"` | 1 | dave: art 5 |"), bl)
	uassert.True(t, strings.Contains(bl, "\n 5  "+short8(d1)+"  "+shortA(dave)+"  Article 5. Members"), bl)
	uassert.True(t, strings.Contains(bl, "\n 6  "+short8(v1)+"  "+shortA(alice)+"  Article 6."), bl)
	uassert.True(t, strings.Contains(bl, "\n 7"+strings.Repeat(" ", 25)+"Article 7."), bl) // same run: commit not repeated
}

// TestResolveRegion resolves a conflict through the form-sized region:
// the text keeps "theirs" and drops the markers.
func TestResolveRegion(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "region", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(40, nil), "", "v1")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), repo, "main", "bob/q")
	redline.Commit(cross(cur), repo, "bob/q", "C.md", charter(40, map[int]string{12: "Article 12. Quorum is 1/2."}), v1, "bob")
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Commit(cross(cur), repo, "main", "C.md", charter(40, map[int]string{12: "Article 12. Quorum is 3/4."}), v1, "alice")
	testing.SetRealm(testing.NewUserRealm(bob))
	n := redline.OpenMR(cross(cur), repo, "bob/q", "main", "Quorum")
	page := redline.Render(repo + "/-/mr/1")
	uassert.True(t, strings.Contains(page, "<gno-form exec=\"ResolveRegion\">"), page)
	uassert.True(t, strings.Contains(page, `value="Article`), page)
	uassert.True(t, strings.Contains(page, `\n&lt;&lt;&lt;&lt;&lt;&lt;&lt; ours\nArticle 12. Quorum is 3/4.\n`), page)
	uassert.True(t, strings.Contains(page, "Conflict lines: 12–18."), page)

	// rebuild the region text from the page: keep theirs, drop ours, base and markers
	i := strings.Index(page, "### C\\.md: conflict")
	j := i + strings.Index(page[i:], "```\n") + 4
	k := j + strings.Index(page[j:], "```")
	var keep []string
	side := ""
	for _, l := range strings.Split(strings.TrimSuffix(page[j:k], "\n"), "\n") {
		switch {
		case strings.HasPrefix(l, "<<<<<<<"):
			side = "ours"
		case strings.HasPrefix(l, "|||||||"):
			side = "base"
		case strings.HasPrefix(l, "======="):
			side = "theirs"
		case strings.HasPrefix(l, ">>>>>>>"):
			side = ""
		case side == "" || side == "theirs":
			keep = append(keep, l)
		}
	}
	uassert.AbortsContains(t, cur, "is a conflict marker", func() {
		redline.ResolveRegion(cross(cur), repo, n, "C.md", "<<<<<<< ours\n")
	})
	redline.ResolveRegion(cross(cur), repo, n, "C.md", strings.Join(keep, "\n"))
	_, conflicts, _, _, _, _ := redline.MRInfo(repo, n)
	uassert.Equal(t, 0, conflicts)
	uassert.True(t, strings.Contains(redline.Render(repo+"/-/mr/1"), "| C\\.md | resolved | 40 | +1 −1 | 0 |"))
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Merge(cross(cur), repo, n)
	uassert.Equal(t, charter(40, map[int]string{12: "Article 12. Quorum is 1/2."}), redline.Read(repo, "main", "C.md"))
}

// Every action page carries a gnokey command line with the realm's pkgpath
// and the $CHAINID / $REMOTE placeholders, plus a link to gnoweb's form.
func TestUIGnokeyCommands(cur realm, t *testing.T) {
	const rl = "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
	const tail = " -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY"
	testing.SetRealm(testing.NewUserRealm(alice))
	repo := redline.CreateRepo(cross(cur), "cmds", "")
	v1 := redline.Commit(cross(cur), repo, "main", "C.md", charter(10, nil), "", "v1")
	env := "# gnodev: CHAINID=dev REMOTE=127.0.0.1:26657 · onyx: CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443"
	pages := map[string][]string{
		"": {env, "$help&func=Branch)", "$help&func=OpenMR)", "$help&func=Patch)",
			"gnokey maketx call -pkgpath " + rl + " -func Branch -args \"<creator>/charter\" -args \"main\" -args \"yourname/topic\"" + tail,
			"-func OpenMR -args \"<creator>/charter\" -args \"yourname/topic\" -args \"main\" -args \"what it changes\"" + tail,
			"-func Patch -args \"<creator>/charter\" -args \"main\" -args \"CHARTER.md\" -args \"12\" -args \"13\""},
		repo: {env, "$help&func=Branch)", "$help&func=Sign)",
			"gnokey maketx call -pkgpath " + rl + " -func Branch -args \"" + repo + "\" -args \"main\" -args \"yourname/topic\"" + tail,
			"gnokey maketx call -pkgpath " + rl + " -func Sign -args \"" + repo + "\" -args \"main\"" + tail},
		repo + "/-/mrs": {env, "$help&func=OpenMR)",
			"gnokey maketx call -pkgpath " + rl + " -func OpenMR -args \"" + repo + "\" -args \"yourname/topic\" -args \"main\" -args \"what it changes\"" + tail},
		repo + "/-/blob/main/C.md": {env, "$help&func=Patch)",
			"gnokey maketx call -pkgpath " + rl + " -func Patch -args \"" + repo + "\" -args \"main\" -args \"C.md\" -args \"<from>\" -args \"<to>\" -args \"<new lines>\" -args \"" + v1 + "\" -args \"<message>\"" + tail},
	}
	for path, wants := range pages {
		page := redline.Render(path)
		for _, w := range wants {
			uassert.True(t, strings.Contains(page, w), path+": "+w+"\n"+page)
		}
		uassert.False(t, strings.Contains(page, "-remote 127.0.0.1:26657 YOURKEY"), path)
	}
}
