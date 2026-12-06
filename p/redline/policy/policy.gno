// Package policy defines merge policies for Redline merge requests.
//
// Policies live in a /p/ package so they are immutable once deployed: a
// repo that says "2-of-3 reviewers" cannot have that rule silently
// rewritten by a realm upgrade.
package policy

import (
	"strconv"
	"strings"
)

// MRView is the read-only view of a merge request a policy decides on.
type MRView struct {
	Repo      string
	Owner     address   // repo owner
	Author    address   // who opened the MR
	Merger    address   // who is trying to merge now
	Approvals []address // distinct approving reviewers
	Rejects   []address // distinct rejecting reviewers
	OpenedAt  int64     // block height when opened (or last updated)
	Now       int64     // current block height
}

// Policy decides whether a merge request may be merged.
type Policy interface {
	CanMerge(v MRView) (bool, string)
	String() string
}

// ---- OwnerOnly

type ownerOnly struct{ owner address }

// OwnerOnly allows only `owner` to merge.
func OwnerOnly(owner address) Policy { return ownerOnly{owner} }

func (p ownerOnly) CanMerge(v MRView) (bool, string) {
	if v.Merger != p.owner {
		return false, "only " + p.owner.String() + " can merge"
	}
	return true, "merger is the owner"
}

func (p ownerOnly) String() string { return "owner(" + p.owner.String() + ")" }

// ---- NOfM

type nOfM struct {
	reviewers []address
	n         int
}

// NOfM requires at least n approvals from the reviewer set and no
// rejection from it. Anyone may press merge once that holds.
func NOfM(reviewers []address, n int) Policy {
	if n < 1 || n > len(reviewers) {
		panic("policy: NOfM needs 1 <= n <= len(reviewers)")
	}
	rs := make([]address, len(reviewers))
	copy(rs, reviewers)
	return nOfM{rs, n}
}

func (p nOfM) isReviewer(a address) bool {
	for _, r := range p.reviewers {
		if r == a {
			return true
		}
	}
	return false
}

func (p nOfM) CanMerge(v MRView) (bool, string) {
	seen := map[address]bool{}
	ok := 0
	for _, a := range v.Approvals {
		if p.isReviewer(a) && !seen[a] {
			seen[a] = true
			ok++
		}
	}
	for _, a := range v.Rejects {
		if p.isReviewer(a) {
			return false, "rejected by reviewer " + a.String()
		}
	}
	if ok < p.n {
		return false, strconv.Itoa(ok) + " of " + strconv.Itoa(p.n) + " required approvals"
	}
	return true, strconv.Itoa(ok) + " of " + strconv.Itoa(p.n) + " required approvals"
}

func (p nOfM) String() string {
	parts := make([]string, len(p.reviewers))
	for i, r := range p.reviewers {
		parts[i] = r.String()
	}
	return strconv.Itoa(p.n) + "-of-" + strconv.Itoa(len(p.reviewers)) + "(" + strings.Join(parts, ",") + ")"
}

// ---- Timelock

type timelock struct {
	blocks int64
	inner  Policy
}

// Timelock requires `blocks` blocks to pass since the MR was opened, then
// defers to inner.
func Timelock(blocks int64, inner Policy) Policy {
	if blocks < 0 || inner == nil {
		panic("policy: Timelock needs blocks >= 0 and an inner policy")
	}
	return timelock{blocks, inner}
}

func (p timelock) CanMerge(v MRView) (bool, string) {
	waited := v.Now - v.OpenedAt
	if waited < p.blocks {
		return false, "timelock: " + strconv.FormatInt(p.blocks-waited, 10) + " more blocks"
	}
	return p.inner.CanMerge(v)
}

func (p timelock) String() string {
	return "timelock(" + strconv.FormatInt(p.blocks, 10) + "," + p.inner.String() + ")"
}

// ---- All

type all struct{ ps []Policy }

// All passes only if every policy passes; the first failure's reason is
// returned.
func All(ps ...Policy) Policy {
	if len(ps) == 0 {
		panic("policy: All needs at least one policy")
	}
	cp := make([]Policy, len(ps))
	copy(cp, ps)
	return all{cp}
}

func (p all) CanMerge(v MRView) (bool, string) {
	reasons := make([]string, 0, len(p.ps))
	for _, q := range p.ps {
		ok, why := q.CanMerge(v)
		if !ok {
			return false, why
		}
		reasons = append(reasons, why)
	}
	return true, strings.Join(reasons, "; ")
}

func (p all) String() string {
	parts := make([]string, len(p.ps))
	for i, q := range p.ps {
		parts[i] = q.String()
	}
	return "all(" + strings.Join(parts, ",") + ")"
}

// ---- spec parsing (used by CreateRepo's policySpec argument)

// Parse builds a policy from a compact spec:
//
//	""  or "owner"            -> OwnerOnly(owner)
//	"nofm:2:g1a,g1b,g1c"      -> NOfM([g1a g1b g1c], 2)
//	"timelock:100:<spec>"     -> Timelock(100, <spec>)
//	"all:<spec>|<spec>|..."   -> All(...)  (no nested all)
func Parse(spec string, owner address) (Policy, error) {
	spec = strings.TrimSpace(spec)
	switch {
	case spec == "" || spec == "owner":
		return OwnerOnly(owner), nil
	case strings.HasPrefix(spec, "nofm:"):
		parts := strings.SplitN(spec[len("nofm:"):], ":", 2)
		if len(parts) != 2 {
			return nil, perr("nofm:N:addr,addr,...")
		}
		n, err := strconv.Atoi(parts[0])
		if err != nil {
			return nil, perr("nofm: bad N")
		}
		var rs []address
		for _, s := range strings.Split(parts[1], ",") {
			a := address(strings.TrimSpace(s))
			if !a.IsValid() {
				return nil, perr("nofm: bad address " + s)
			}
			rs = append(rs, a)
		}
		if n < 1 || n > len(rs) {
			return nil, perr("nofm: need 1 <= N <= reviewers")
		}
		return NOfM(rs, n), nil
	case strings.HasPrefix(spec, "timelock:"):
		parts := strings.SplitN(spec[len("timelock:"):], ":", 2)
		if len(parts) != 2 {
			return nil, perr("timelock:BLOCKS:<spec>")
		}
		b, err := strconv.ParseInt(parts[0], 10, 64)
		if err != nil || b < 0 {
			return nil, perr("timelock: bad BLOCKS")
		}
		inner, err := Parse(parts[1], owner)
		if err != nil {
			return nil, err
		}
		return Timelock(b, inner), nil
	case strings.HasPrefix(spec, "all:"):
		var ps []Policy
		for _, s := range strings.Split(spec[len("all:"):], "|") {
			if strings.HasPrefix(strings.TrimSpace(s), "all:") {
				return nil, perr("all: nesting not supported")
			}
			p, err := Parse(s, owner)
			if err != nil {
				return nil, err
			}
			ps = append(ps, p)
		}
		return All(ps...), nil
	}
	return nil, perr("unknown policy " + spec)
}

type parseError struct{ msg string }

func (e parseError) Error() string { return "policy: " + e.msg }

func perr(m string) error { return parseError{m} }
