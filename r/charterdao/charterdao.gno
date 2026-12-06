// Package charterdao is a minimal consumer of Redline: members may vote
// only if they signed the exact current head of the DAO charter (branch
// "main" of a redline repo). When the charter changes, every signature
// goes stale until the member reviews the redline and signs again.
//
// Redline repo ids are "<creator>/<name>". The charter repo defaults to
// "<deployer>/charter" (the deployer is the origin caller at package init)
// and the deployer can point it elsewhere with SetCharter.
package charterdao

import (
	"chain/runtime/unsafe"
	"strconv"
	"strings"

	"gno.land/p/nt/markdown/sanitize/v0"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

const (
	CharterBranch = "main"
	CharterPath   = "CHARTER.md"
)

var (
	admin       = unsafe.OriginCaller()
	charterRepo = admin.String() + "/charter"
)

// CharterRepo returns the redline repo id of the charter.
func CharterRepo() string { return charterRepo }

// SetCharter points the DAO at another redline repo id (deployer only).
// A deployment always has an origin caller; only the `gno test` harness
// runs init without one, and then the first SetCharter caller becomes admin.
func SetCharter(cur realm, repoID string) {
	caller := cur.Previous().Address()
	if admin == "" {
		admin = caller
	}
	if caller != admin {
		panic("charterdao: only the deployer " + admin.String() + " can set the charter repo")
	}
	charterRepo = repoID
}

type Proposal struct {
	ID      int
	Title   string
	Author  address
	Charter string // charter head id when proposed
	Yes, No int
	voted   map[address]bool
}

var proposals []*Proposal

// Propose opens a proposal; the proposer must have signed the charter head.
func Propose(cur realm, title string) int {
	who := cur.Previous().Address()
	mustHaveSigned(who)
	if len(title) == 0 || len(title) > 120 {
		panic("charterdao: title must be 1..120 bytes")
	}
	p := &Proposal{ID: len(proposals) + 1, Title: title, Author: who,
		Charter: redline.Head(charterRepo, CharterBranch), voted: map[address]bool{}}
	proposals = append(proposals, p)
	return p.ID
}

// Vote records a yes/no vote. It is rejected unless the voter signed the
// current charter head (redline.HasSignedHead).
func Vote(cur realm, id int, yes bool) {
	who := cur.Previous().Address()
	mustHaveSigned(who)
	if id < 1 || id > len(proposals) {
		panic("charterdao: unknown proposal " + strconv.Itoa(id))
	}
	p := proposals[id-1]
	if p.voted[who] {
		panic("charterdao: already voted")
	}
	p.voted[who] = true
	if yes {
		p.Yes++
	} else {
		p.No++
	}
}

func mustHaveSigned(who address) {
	if redline.HasSignedHead(charterRepo, CharterBranch, who) {
		return
	}
	head := redline.Head(charterRepo, CharterBranch)
	signed := redline.SignedCommit(charterRepo, who)
	if signed == "" {
		panic("charterdao: " + who.String() + " has not signed the charter (head " + short(head) + ")")
	}
	panic("charterdao: " + who.String() + " signed " + short(signed) + " but the charter head is now " +
		short(head) + "; review the redline and sign again")
}

func short(id string) string {
	if len(id) > 8 {
		return id[:8]
	}
	return id
}

// Render lists proposals and embeds the charter page rendered by the
// redline realm (an on-chain cross-realm Render call).
func Render(path string) string {
	var sb strings.Builder
	sb.WriteString("# Charter DAO\n\n")
	sb.WriteString("Voting requires a signature on the exact current charter head (`redline.HasSignedHead`).\n\n")
	sb.WriteString("## Proposals\n\n")
	if len(proposals) == 0 {
		sb.WriteString("_None yet._\n\n")
	}
	for _, p := range proposals {
		sb.WriteString("- #" + strconv.Itoa(p.ID) + " " + sanitize.InlineText(p.Title) + ": " +
			strconv.Itoa(p.Yes) + " yes / " + strconv.Itoa(p.No) + " no (charter " + short(p.Charter) + ")\n")
	}
	if redline.Head(charterRepo, CharterBranch) != "" {
		sb.WriteString("\n---\n\n")
		sb.WriteString(redline.Render(charterRepo))
	}
	return sb.String()
}
