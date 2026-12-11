// Render tests. They run after dao_test.gno (files run in name order) and
// continue its story: the realm then holds proposals in every final
// status, members alice and bob, and charter v3 on main.
package charterdao_test

import (
	"chain/runtime"
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
	dao "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

const (
	daoURL = "/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1"
	rlURL  = "/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

func voteForm(id int, yes bool) string {
	return "<gno-form exec=\"Vote\">\n<gno-input name=\"id\" value=\"" + strconv.Itoa(id) + "\" readonly=\"true\" />\n" +
		"<gno-input name=\"yes\" value=\"" + strconv.FormatBool(yes) + "\" readonly=\"true\" />\n</gno-form>\n"
}

func executeForm(id int) string {
	return "<gno-form exec=\"Execute\">\n<gno-input name=\"id\" value=\"" + strconv.Itoa(id) + "\" readonly=\"true\" />\n</gno-form>\n"
}

func mustContain(t *testing.T, page string, wants ...string) {
	t.Helper()
	for _, w := range wants {
		if !strings.Contains(page, w) {
			t.Errorf("missing %q in:\n%s", w, page)
		}
	}
}

func mustNotContain(t *testing.T, page string, nots ...string) {
	t.Helper()
	for _, w := range nots {
		if strings.Contains(page, w) {
			t.Errorf("unexpected %q in:\n%s", w, page)
		}
	}
}

// TestRenderHomeAfterStory: members with their signature status, and the
// proposals table (newest first) with every final status.
func TestRenderHomeAfterStory(t *testing.T) {
	head := redline.Head(repo, "main")
	home := dao.Render("")
	mustContain(t, home,
		"Current version **v3** · head [`"+head[:8]+"`]("+rlURL+":"+repo+"/-/commit/"+head+")",
		"Merge policy `timelock:40:owner`",
		"[Sign form on the repo page]("+rlURL+":"+repo+")",
		"## Members (2)",
		// alice re-signed v3 in TestUnsignedVoteDoesNotCount
		"| `"+alice.String()+"` | ✅ | v3 [`"+head[:8]+"`]",
		// bob's signature moved to an unmerged branch commit
		"| `"+bob.String()+"` | ❌ | unmerged commit [`",
		"| [#1]("+daoURL+":p/1) | amend [!1]("+rlURL+":"+repo+"/-/mr/1) | [Add article 5 \\(minutes\\)]("+daoURL+":p/1) |",
		"✅ executed", "⚠️ failed", "❌ rejected",
		"| add `"+alice.String()[:6]+"…",
		"| remove `"+bob.String()[:6]+"…",
		"closed at block ",
	)
	mustNotContain(t, home, "⏳ open", "exec=\"Vote\"", "exec=\"Execute\"")
	uassert.True(t, strings.Index(home, ":p/15)") < strings.Index(home, ":p/1)"), "newest first")
}

// TestRenderClosedProposals: final status, reason, merge link and ballots;
// no forms.
func TestRenderClosedProposals(t *testing.T) {
	p1 := dao.Render("p/1")
	_, mr := proposalMR(1)
	uassert.Equal(t, 1, mr)
	mustContain(t, p1,
		"[Charter DAO v1]("+daoURL+") / proposal #1",
		"# Proposal #1: Add article 5 \\(minutes\\)",
		"**amendment** · ✅ executed · proposed by `"+alice.String()+"`",
		"merge request [!1]("+rlURL+":"+repo+"/-/mr/1): branch `bob/art5` → `main`",
		"merged as v2 [`",
		"Closed at block ",
		"passed: 2 yes, 0 no of 3 members; merged as ",
		"| `"+alice.String()+"` | yes |",
		"| `"+carol.String()+"` | — |  |",
	)
	mustNotContain(t, p1, "<gno-form", "## Act", "counts now", "unchanged")

	mustContain(t, dao.Render("p/2"), "⚠️ failed", "source branch bob/art6 moved after the proposal")
	mustContain(t, dao.Render("p/5"), "❌ rejected", "quorum not met: 1 yes, 0 no of 3 members")
	p14 := dao.Render("p/14")
	mustContain(t, p14, "**remove member** · ⚠️ failed", "member `"+bob.String()+"` (currently a member)",
		"cannot remove the last member")
	mustNotContain(t, p14, "<gno-form")
}

// TestRenderOpenProposal follows one proposal through its window: the
// countdown, the live tally and per-member "counts now", the vote forms
// while voting is open, then the execute form, then the closed page.
func TestRenderOpenProposal(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := dao.ProposeAddMember(cross(cur), dave, "Add dave (render)")
	_, _, _, _, created, end := dao.ProposalInfo(id)
	page := dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page,
		"**add member** · ⏳ open",
		"member `"+dave.String()+"` (currently not a member)",
		"⏳ Voting is open until block **"+strconv.FormatInt(end, 10)+"** (now "+strconv.FormatInt(created, 10)+": **40** more blocks)",
		"| ballots cast | 0 of 2 members |",
		"| if executed now | ❌ would not pass (quorum not met",
		"| `"+bob.String()+"` | — |  | can vote |",
		voteForm(id, true), voteForm(id, false),
		"-func Vote -args \""+strconv.Itoa(id)+"\" -args \"true\"",
	)
	mustNotContain(t, page, "exec=\"Execute\"", "Only members who signed")
	mustContain(t, dao.Render(""), "⏳ open", "| 0 yes · 0 no counted · 0 of 2 voted | 40 blocks left (ends "+strconv.FormatInt(end, 10)+") |")

	testing.SetRealm(testing.NewUserRealm(bob))
	dao.Vote(cross(cur), id, true)
	testing.SkipHeights(20)
	page = dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page,
		"**20** more blocks",
		"| yes (counted) | 1 |",
		"| quorum | 1 of 1 counted votes needed |",
		"| if executed now | ✅ would pass (passed: 1 yes, 0 no of 2 members) |",
		"| `"+bob.String()+"` | yes | "+strconv.FormatInt(created, 10)+" | ✅ |",
		"| `"+alice.String()+"` | — |  | can vote |",
	)

	testing.SkipHeights(21) // end + 1
	uassert.Equal(t, end+1, runtime.ChainHeight())
	page = dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page, "⌛ Voting ended at block "+strconv.FormatInt(end, 10)+". Anyone can execute it now.", executeForm(id))
	mustNotContain(t, page, "exec=\"Vote\"")
	mustContain(t, dao.Render(""), "ended "+strconv.FormatInt(end, 10)+", [execute]("+daoURL+":p/"+strconv.Itoa(id)+")")

	testing.SetRealm(testing.NewUserRealm(dave))
	uassert.Equal(t, dao.StatusExecuted, dao.Execute(cross(cur), id))
	page = dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page, "✅ executed", "(currently a member)", "passed: 1 yes, 0 no of 2 members; added "+dave.String())
	mustNotContain(t, page, "<gno-form")
	mustContain(t, dao.Render(""), "## Members (3)", "| `"+dave.String()+"` | ❌ | never signed |")
}

// TestRenderOpenAmend: the amendment page tracks the recorded heads, tells
// unsigned members to sign on redline first, and warns once the source
// branch moves.
func TestRenderOpenAmend(cur realm, t *testing.T) {
	head := redline.Head(repo, "main")
	text := redline.Read(repo, "main", dao.CharterPath)
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Sign(cross(cur), repo, "main")
	redline.Branch(cross(cur), repo, "main", "bob/art9")
	c1 := redline.Commit(cross(cur), repo, "bob/art9", dao.CharterPath, text+"\n## Article 9. Render\n", head, "bob: art 9")
	id := dao.ProposeAmend(cross(cur), "bob/art9", "Add article 9")
	_, mr := proposalMR(id)
	dao.Vote(cross(cur), id, true)
	page := dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page,
		"**amendment** · ⏳ open",
		"merge request [!"+strconv.Itoa(mr)+"]("+rlURL+":"+repo+"/-/mr/"+strconv.Itoa(mr)+"): branch `bob/art9` → `main`",
		"[redline main → bob/art9]("+rlURL+":"+repo+"/-/diff/"+head[:8]+".."+c1[:8]+"/"+dao.CharterPath+")",
		"source head when proposed [`"+c1[:8]+"`]("+rlURL+":"+repo+"/-/commit/"+c1+") · ✅ unchanged",
		"main when proposed v3 [`"+head[:8]+"`]("+rlURL+":"+repo+"/-/commit/"+head+") · ✅ unchanged",
		"Only members who signed the current charter (v3) can vote on an amendment: [sign it on the repo page]("+rlURL+":"+repo+")",
		"| `"+bob.String()+"` | yes | ",
		"| `"+alice.String()+"` | — |  | can vote |",
		"| `"+dave.String()+"` | — |  | ❌ has not signed the current head |",
		voteForm(id, true),
	)
	home := dao.Render("")
	mustContain(t, home, "| `"+bob.String()+"` | ✅ | v3 [`", "amend [!"+strconv.Itoa(mr)+"](")

	redline.Commit(cross(cur), repo, "bob/art9", dao.CharterPath, text+"\n## Article 9. Render, changed\n", c1, "bob: art 9 v2")
	page = dao.Render("p/" + strconv.Itoa(id))
	mustContain(t, page, "· ⚠️ moved to [`", ": execution will fail")

	testing.SkipHeights(41)
	uassert.Equal(t, dao.StatusFailed, dao.Execute(cross(cur), id))
	mustContain(t, dao.Render("p/"+strconv.Itoa(id)), "⚠️ failed", "source branch bob/art9 moved after the proposal")
}

// TestRenderEscapesTitles: a title cannot inject markup, forms or table
// cells into either page.
func TestRenderEscapesTitles(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	evil := "<gno-form exec=\"ProposeAddMember\"> | [x](javascript:alert(1)) **b** # h"
	id := dao.ProposeAddMember(cross(cur), testutils.TestAddress("frank"), evil)
	for _, page := range []string{dao.Render(""), dao.Render("p/" + strconv.Itoa(id))} {
		mustNotContain(t, page, "<gno-form exec=\"ProposeAddMember\"> |", "[x](javascript", "**b**")
		mustContain(t, page, "\\<gno\\-form exec=\"ProposeAddMember\"\\>")
	}
	mustContain(t, dao.Render(""), "\\> \\| \\[x\\]")
	testing.SkipHeights(41)
	dao.Execute(cross(cur), id) // close it: quorum not met
}

// TestRenderNeverPanics: odd paths fall back to a page.
func TestRenderNeverPanics(t *testing.T) {
	n := strconv.Itoa(dao.NumProposals())
	for path, want := range map[string]string{
		"":                       "# Charter DAO v1",
		"?":                      "# Charter DAO v1",
		"/":                      "# Charter DAO v1",
		"p/1?tab=x":              "# Proposal #1:",
		"/p/2/":                  "# Proposal #2:",
		"p/" + n:                 "# Proposal #" + n + ":",
		"p/0":                    "# Not found",
		"p/-1":                   "# Not found",
		"p/999":                  "# Not found",
		"p/99999999999999999999": "# Not found",
		"p/abc":                  "# Not found",
		"p/1/extra":              "# Not found",
		"p":                      "# Not found",
		"x/y/z":                  "# Not found",
		"/-/":                    "# Not found",
		"`<b>`":                  "# Not found",
	} {
		uassert.True(t, strings.Contains(dao.Render(path), want), path)
	}
}
