package policy

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
)

var (
	owner = testutils.TestAddress("owner")
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	carol = testutils.TestAddress("carol")
	dave  = testutils.TestAddress("dave")
)

func TestOwnerOnly(t *testing.T) {
	p := OwnerOnly(owner)
	if ok, _ := p.CanMerge(MRView{Merger: owner}); !ok {
		t.Error("owner must merge")
	}
	if ok, why := p.CanMerge(MRView{Merger: alice}); ok || !strings.Contains(why, "only") {
		t.Errorf("non-owner merged: %s", why)
	}
}

func TestNOfM(t *testing.T) {
	p := NOfM([]address{alice, bob, carol}, 2)
	cases := []struct {
		name     string
		appr     []address
		rej      []address
		want     bool
		contains string
	}{
		{"none", nil, nil, false, "0 of 2"},
		{"one", []address{alice}, nil, false, "1 of 2"},
		{"dup approvals count once", []address{alice, alice}, nil, false, "1 of 2"},
		{"outsider ignored", []address{alice, dave}, nil, false, "1 of 2"},
		{"two", []address{alice, bob}, nil, true, "2 of 2"},
		{"three", []address{alice, bob, carol}, nil, true, "3 of 2"},
		{"reviewer reject blocks", []address{alice, bob}, []address{carol}, false, "rejected"},
		{"outsider reject ignored", []address{alice, bob}, []address{dave}, true, ""},
	}
	for _, c := range cases {
		ok, why := p.CanMerge(MRView{Merger: dave, Approvals: c.appr, Rejects: c.rej})
		if ok != c.want || !strings.Contains(why, c.contains) {
			t.Errorf("%s: got (%v, %q)", c.name, ok, why)
		}
	}
	if p.String() != "2-of-3("+alice.String()+","+bob.String()+","+carol.String()+")" {
		t.Errorf("string %s", p.String())
	}
}

func TestTimelockAndAll(t *testing.T) {
	p := Timelock(10, OwnerOnly(owner))
	if ok, why := p.CanMerge(MRView{Merger: owner, OpenedAt: 100, Now: 105}); ok || why != "timelock: 5 more blocks" {
		t.Errorf("early: %v %q", ok, why)
	}
	if ok, _ := p.CanMerge(MRView{Merger: owner, OpenedAt: 100, Now: 110}); !ok {
		t.Error("after lock owner must merge")
	}
	if ok, _ := p.CanMerge(MRView{Merger: alice, OpenedAt: 100, Now: 200}); ok {
		t.Error("timelock must defer to inner")
	}
	a := All(OwnerOnly(owner), NOfM([]address{alice, bob}, 1))
	if ok, _ := a.CanMerge(MRView{Merger: owner}); ok {
		t.Error("all: missing approval must fail")
	}
	if ok, why := a.CanMerge(MRView{Merger: owner, Approvals: []address{bob}}); !ok {
		t.Errorf("all: %s", why)
	}
}

func TestParse(t *testing.T) {
	cases := []struct{ spec, want string }{
		{"", "owner(" + owner.String() + ")"},
		{"owner", "owner(" + owner.String() + ")"},
		{"nofm:2:" + alice.String() + "," + bob.String() + "," + carol.String(),
			"2-of-3(" + alice.String() + "," + bob.String() + "," + carol.String() + ")"},
		{"timelock:5:owner", "timelock(5,owner(" + owner.String() + "))"},
		{"all:owner|timelock:3:owner", "all(owner(" + owner.String() + "),timelock(3,owner(" + owner.String() + ")))"},
	}
	for _, c := range cases {
		p, err := Parse(c.spec, owner)
		if err != nil {
			t.Errorf("%q: %v", c.spec, err)
			continue
		}
		if p.String() != c.want {
			t.Errorf("%q: got %s want %s", c.spec, p.String(), c.want)
		}
	}
	bad := []string{"nope", "nofm:3:" + alice.String(), "nofm:x:" + alice.String(), "nofm:1:notanaddr",
		"timelock:-1:owner", "timelock:5", "all:owner|all:owner"}
	for _, s := range bad {
		if _, err := Parse(s, owner); err == nil {
			t.Errorf("%q: expected error", s)
		}
	}
}
