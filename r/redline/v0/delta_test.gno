package redline

import (
	"math/rand"
	"strconv"
	"testing"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
)

// TestDeltaRoundTrip: applyDelta(base, encodeDelta(Myers(base, merged)))
// rebuilds merged exactly; kept lines keep base origins, inserted lines get
// their stored origin or seq when it is 0; only inserted text is stored.
func TestDeltaRoundTrip(t *testing.T) {
	rng := rand.New(rand.NewPCG(7, 11))
	for c := 0; c < 80; c++ {
		n := rng.IntN(30)
		base := make([]chunk.Line, n)
		for i := range base {
			base[i] = chunk.Line{Text: "line " + strconv.Itoa(rng.IntN(12)), Origin: uint32(1 + i)}
		}
		var merged []string
		for i := 0; i < n; i++ {
			switch rng.IntN(5) {
			case 0: // drop
			case 1: // replace
				merged = append(merged, "new "+strconv.Itoa(rng.IntN(6)))
			case 2: // insert before
				merged = append(merged, "ins "+strconv.Itoa(c), base[i].Text)
			default:
				merged = append(merged, base[i].Text)
			}
		}
		if rng.IntN(2) == 0 {
			merged = append(merged, "tail")
		}
		edits := diff.Myers(chunk.Texts(base), merged)
		origins := make([]uint32, len(merged))
		for i := range origins {
			origins[i] = uint32(rng.IntN(3)) * 100 // 0 = merge commit
		}
		got := applyDelta(base, encodeDelta(edits, merged, origins), 999)
		if len(got) != len(merged) {
			t.Fatalf("case %d: %d lines, want %d", c, len(got), len(merged))
		}
		for _, e := range edits {
			switch e.Op {
			case diff.Equal:
				if got[e.B] != base[e.A] {
					t.Fatalf("case %d: kept line %d = %v, want %v", c, e.B, got[e.B], base[e.A])
				}
			case diff.Insert:
				want := origins[e.B]
				if want == 0 {
					want = 999
				}
				if got[e.B].Text != merged[e.B] || got[e.B].Origin != want {
					t.Fatalf("case %d: inserted line %d = %v", c, e.B, got[e.B])
				}
			}
		}
	}
	// a one-line change in a 40-line region stores the new line, not the region
	base := make([]chunk.Line, 40)
	merged := make([]string, 40)
	for i := range base {
		base[i] = chunk.Line{Text: "Article " + strconv.Itoa(i) + ". The members agree that this clause applies.", Origin: 1}
		merged[i] = base[i].Text
	}
	merged[20] = "Article 20. Changed."
	d := encodeDelta(diff.Myers(chunk.Texts(base), merged), merged, nil)
	if len(d) > 40 {
		t.Errorf("delta for one changed line is %d bytes", len(d))
	}
}
