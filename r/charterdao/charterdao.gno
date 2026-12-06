// Package charterdao is a minimal consumer of Redline: members may vote
// only if they signed the exact current head of the DAO charter
// (redline repo "charter", branch "main"). When the charter changes, every
// signature goes stale until the member reviews the redline and signs
// again.
package charterdao

import (
	"strconv"
	"strings"

	"gno.land/p/nt/markdown/sanitize/v0"
	redline "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"
)

const (
	CharterRepo   = "charter"
	CharterBranch = "main"
	CharterPath   = "CHARTER.md"
)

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
		Charter: redline.Head(CharterRepo, CharterBranch), voted: map[address]bool{}}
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
	if redline.HasSignedHead(CharterRepo, CharterBranch, who) {
		return
	}
	head := redline.Head(CharterRepo, CharterBranch)
	signed := redline.SignedCommit(CharterRepo, who)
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
	if redline.Head(CharterRepo, CharterBranch) != "" {
		sb.WriteString("\n---\n\n")
		sb.WriteString(redline.Render(CharterRepo))
	}
	return sb.String()
}
