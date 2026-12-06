package xb

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
)

func TestSelfCrossA_SetRealmOnly(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice")
	testing.SetRealm(testing.NewUserRealm(alice))
	Poke(cross(cur), "x")
	c, p, _, _ := Caller()
	t.Logf("SetRealm only: caller=%s path=%q (alice=%s)", c, p, alice)
}

func TestSelfCrossB_WithOrigin(cur realm, t *testing.T) {
	bob := testutils.TestAddress("bob")
	testing.SetOriginCaller(bob)
	testing.SetRealm(testing.NewUserRealm(bob))
	Poke(cross(cur), "x")
	c, p, _, _ := Caller()
	t.Logf("SetOriginCaller+SetRealm: caller=%s path=%q (bob=%s)", c, p, bob)
}

func TestSelfCrossC_Helper(cur realm, t *testing.T) {
	carol := testutils.TestAddress("carol")
	as(carol)
	Poke(cross(cur), "x")
	c, p, _, _ := Caller()
	t.Logf("helper as(): caller=%s path=%q (carol=%s)", c, p, carol)
}

func as(a address) {
	testing.SetRealm(testing.NewUserRealm(a))
}
