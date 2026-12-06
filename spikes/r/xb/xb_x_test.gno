package xb_test

import (
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/spike/xb"
)

func TestXtestCross(cur realm, t *testing.T) {
	dave := testutils.TestAddress("dave")
	testing.SetRealm(testing.NewUserRealm(dave))
	xb.Poke(cross(cur), "x")
	c, p, _, _ := xb.Caller()
	t.Logf("xtest SetRealm: caller=%s path=%q (dave=%s)", c, p, dave)
}
