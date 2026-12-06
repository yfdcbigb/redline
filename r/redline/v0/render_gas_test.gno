// Render cost probe (Phase 3): TestGasSetup builds a repo shaped like the
// live demo (120-line charter, 11 commits, 2 merge requests, 2 merges, a
// conflicting open MR, signatures); every following test renders ONE page,
// so its `--- GAS:` line (gno test -v) is the cost of that Render call.
// Each test also logs the page size in bytes.
package redline_test

import (
	"strconv"
	"testing"

	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

var gasRepo, gasV1, gasV2 string

func gasCharter(amend map[int]string) string {
	out := ""
	for i := 1; i <= 120; i++ {
		l := "Article " + strconv.Itoa(i) + ". The members of the Example Cooperative agree that clause " +
			strconv.Itoa(i*7) + " applies to every working group."
		if s, ok := amend[i]; ok {
			l = s
		}
		out += l + "\n"
	}
	return out
}

func TestGasSetup(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	gasRepo = redline.CreateRepo(cross(cur), "gascharter", "")
	am := map[int]string{}
	h := redline.Commit(cross(cur), gasRepo, "main", "CHARTER.md", gasCharter(am), "", "v1: initial charter")
	gasV1 = h
	am[4] = "Article 4. Amended: quorum is 2/3 of members."
	h = redline.Commit(cross(cur), gasRepo, "main", "CHARTER.md", gasCharter(am), h, "v2: amend article 4")
	gasV2 = h
	am[20], am[50], am[80], am[110] = "Article 20. New.", "Article 50. New.", "Article 80. New.", "Article 110. New."
	h = redline.Commit(cross(cur), gasRepo, "main", "CHARTER.md", gasCharter(am), h, "v3: amend 4 more articles")
	redline.Sign(cross(cur), gasRepo, "main")

	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), gasRepo, "main", "bob/fees")
	bm := map[int]string{60: "Article 60. Fees are 1% of turnover."}
	for k, v := range am {
		bm[k] = v
	}
	redline.Commit(cross(cur), gasRepo, "bob/fees", "CHARTER.md", gasCharter(bm), h, "bob: set fees")
	testing.SetRealm(testing.NewUserRealm(alice))
	am[100] = "Article 100. Meetings are monthly."
	redline.Commit(cross(cur), gasRepo, "main", "CHARTER.md", gasCharter(am), h, "v4: monthly meetings")
	testing.SetRealm(testing.NewUserRealm(bob))
	n := redline.OpenMR(cross(cur), gasRepo, "bob/fees", "main", "Set fees (article 60)")
	testing.SetRealm(testing.NewUserRealm(alice))
	redline.Review(cross(cur), gasRepo, n, true, "fees look right")
	m1 := redline.Merge(cross(cur), gasRepo, n)
	am[60] = bm[60]

	testing.SetRealm(testing.NewUserRealm(bob))
	redline.Branch(cross(cur), gasRepo, "main", "bob/notice")
	bm = map[int]string{30: "Article 30. Notice period is 14 days."}
	for k, v := range am {
		bm[k] = v
	}
	redline.Commit(cross(cur), gasRepo, "bob/notice", "CHARTER.md", gasCharter(bm), m1, "bob: notice 14 days")
	testing.SetRealm(testing.NewUserRealm(alice))
	am[30] = "Article 30. Notice period is 30 days."
	redline.Commit(cross(cur), gasRepo, "main", "CHARTER.md", gasCharter(am), m1, "v6: notice 30 days")
	testing.SetRealm(testing.NewUserRealm(bob))
	redline.OpenMR(cross(cur), gasRepo, "bob/notice", "main", "Notice period 14 days")
	redline.Sign(cross(cur), gasRepo, "main")
}

func gasPage(t *testing.T, page string) {
	out := redline.Render(page)
	t.Log("bytes", len(out))
}

func TestGasRenderHome(t *testing.T)  { gasPage(t, "") }
func TestGasRenderRepo(t *testing.T)  { gasPage(t, gasRepo) }
func TestGasRenderGraph(t *testing.T) { gasPage(t, gasRepo+"/-/graph") }
func TestGasRenderBlob(t *testing.T)  { gasPage(t, gasRepo+"/-/blob/main/CHARTER.md") }
func TestGasRenderBlame(t *testing.T) { gasPage(t, gasRepo+"/-/blame/main/CHARTER.md") }
func TestGasRenderLog(t *testing.T)   { gasPage(t, gasRepo+"/-/log") }
func TestGasRenderDiffV1Head(t *testing.T) {
	gasPage(t, gasRepo+"/-/diff/"+gasV1[:8]+"..main/CHARTER.md")
}
func TestGasRenderCommitV2(t *testing.T)   { gasPage(t, gasRepo+"/-/commit/"+gasV2) }
func TestGasRenderMRs(t *testing.T)        { gasPage(t, gasRepo+"/-/mrs") }
func TestGasRenderMRMerged(t *testing.T)   { gasPage(t, gasRepo+"/-/mr/1") }
func TestGasRenderMRConflict(t *testing.T) { gasPage(t, gasRepo+"/-/mr/2") }
