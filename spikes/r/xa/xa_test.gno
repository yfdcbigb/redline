package xa

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/spike/xb"
)

func TestCrossing(cur realm, t *testing.T) {
	alice := testutils.TestAddress("alice")
	testing.SetOriginCaller(alice)
	testing.SetRealm(testing.NewUserRealm(alice))
	out := CallB(cross(cur), "hi")
	t.Log(out)
	caller, path, origin, n := xb.Caller()
	if path != "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/spike/xa" {
		t.Fatalf("expected xb to see xa as previous realm, got %q (%s)", path, caller)
	}
	if origin != alice {
		t.Fatalf("origin %s", origin)
	}
	if n != 1 {
		t.Fatalf("calls %d", n)
	}
	// direct user call into xb: previous = user realm, pkgpath ""
	xb.Poke(cross(cur), "direct")
	caller, path, _, _ = xb.Caller()
	t.Log("direct:", caller, "path=", path)
	if path != "" || caller != alice {
		t.Fatalf("direct call: want alice/'', got %s/%q", caller, path)
	}
	r := Render("")
	if !strings.Contains(r, "embedded xb.Render") || !strings.Contains(r, "calls: 2") {
		t.Fatalf("render: %s", r)
	}
	t.Log(r)
}
