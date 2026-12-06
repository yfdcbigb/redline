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
	if !p.IsReviewer(owner) || p.IsReviewer(alice) {
		t.Error("owner is the only reviewer")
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
	if !p.IsReviewer(bob) || p.IsReviewer(dave) {
		t.Error("IsReviewer")
	}
}

func TestUnanimous(t *testing.T) {
	p := Unanimous([]address{alice, bob, alice})
	if ok, why := p.CanMerge(MRView{Approvals: []address{alice}}); ok || why != "1 of 2 reviewers approved (unanimous)" {
		t.Errorf("one of two: %v %q", ok, why)
	}
	if ok, _ := p.CanMerge(MRView{Approvals: []address{alice, bob}}); !ok {
		t.Error("both approved must pass")
	}
	if ok, why := p.CanMerge(MRView{Approvals: []address{alice, bob}, Rejects: []address{bob}}); ok || !strings.Contains(why, "rejected") {
		t.Errorf("reject: %v %q", ok, why)
	}
	if p.String() != "unanimous("+alice.String()+","+bob.String()+")" {
		t.Errorf("string %s", p.String())
	}
}

func TestTimelockAndAllOf(t *testing.T) {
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
	s := TimelockSeconds(60, OwnerOnly(owner))
	if ok, why := s.CanMerge(MRView{Merger: owner, OpenedTime: 1000, NowTime: 1045}); ok || why != "timelock: 15 more seconds" {
		t.Errorf("seconds early: %v %q", ok, why)
	}
	if ok, _ := s.CanMerge(MRView{Merger: owner, OpenedTime: 1000, NowTime: 1060}); !ok {
		t.Error("seconds: after lock owner must merge")
	}
	if !s.IsReviewer(owner) || s.IsReviewer(alice) {
		t.Error("timelock reviewers come from inner")
	}
	a := AllOf(OwnerOnly(owner), NOfM([]address{alice, bob}, 1))
	if ok, _ := a.CanMerge(MRView{Merger: owner}); ok {
		t.Error("allof: missing approval must fail")
	}
	if ok, why := a.CanMerge(MRView{Merger: owner, Approvals: []address{bob}}); !ok {
		t.Errorf("allof: %s", why)
	}
	if !a.IsReviewer(owner) || !a.IsReviewer(alice) || a.IsReviewer(dave) {
		t.Error("allof reviewers are the union")
	}
}

func TestParse(t *testing.T) {
	o := "owner(" + owner.String() + ")"
	cases := []struct{ spec, want string }{
		{"", o},
		{"owner", o},
		{"nofm:2:" + alice.String() + "," + bob.String() + "," + carol.String(),
			"2-of-3(" + alice.String() + "," + bob.String() + "," + carol.String() + ")"},
		{"unanimous:" + alice.String() + "," + bob.String(), "unanimous(" + alice.String() + "," + bob.String() + ")"},
		{"timelock:5:owner", "timelock(5," + o + ")"},
		{"timelock:3600s:owner", "timelock(3600s," + o + ")"},
		{"allof:owner|timelock:3:owner", "allof(" + o + ",timelock(3," + o + "))"},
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
	bad := []string{"nope", "all:owner", "nofm:3:" + alice.String(), "nofm:2:" + alice.String() + "," + alice.String(),
		"nofm:x:" + alice.String(), "nofm:1:notanaddr", "unanimous:", "timelock:-1:owner", "timelock:5",
		"timelock:xs:owner", "allof:owner|allof:owner"}
	for _, s := range bad {
		if _, err := Parse(s, owner); err == nil {
			t.Errorf("%q: expected error", s)
		}
	}
}
