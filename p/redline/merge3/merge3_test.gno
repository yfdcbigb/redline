package merge3

import (
	"strings"
	"testing"
)

func L(s string) []string {
	if s == "" {
		return nil
	}
	return strings.Split(s, ",")
}

func J(l []string) string { return strings.Join(l, ",") }

func TestMergeTable(t *testing.T) {
	cases := []struct {
		name               string
		base, ours, theirs string
		want               string // merged, comma-joined (with markers)
		conflicts          int
	}{
		{"no changes", "a,b,c", "a,b,c", "a,b,c", "a,b,c", 0},
		{"only ours", "a,b,c", "a,B,c", "a,b,c", "a,B,c", 0},
		{"only theirs", "a,b,c", "a,b,c", "a,b,C", "a,b,C", 0},
		{"disjoint edits", "a,b,c,d,e", "A,b,c,d,e", "a,b,c,d,E", "A,b,c,d,E", 0},
		{"same edit both sides", "a,b,c", "a,X,c", "a,X,c", "a,X,c", 0},
		{"ours delete, theirs far edit", "a,b,c,d,e", "a,c,d,e", "a,b,c,d,E", "a,c,d,E", 0},
		{"both append same", "a", "a,b", "a,b", "a,b", 0},
		{"insert ours top, theirs bottom", "m", "t,m", "m,b", "t,m,b", 0},
		{"empty base, both add same", "", "x", "x", "x", 0},
		{"conflict same line", "a,b,c", "a,B1,c", "a,B2,c",
			"a," + MarkOurs + ",B1," + MarkBase + ",b," + MarkSep + ",B2," + MarkTheirs + ",c", 1},
		{"conflict both insert same spot", "a,c", "a,x,c", "a,y,c",
			"a," + MarkOurs + ",x," + MarkBase + "," + MarkSep + ",y," + MarkTheirs + ",c", 1},
		{"conflict delete vs modify", "a,b,c", "a,c", "a,B,c",
			"a," + MarkOurs + "," + MarkBase + ",b," + MarkSep + ",B," + MarkTheirs + ",c", 1},
		// classic diff3 behaviour: changes on adjacent lines conflict
		{"adjacent edits conflict", "a,b,c,d", "a,B,c,d", "a,b,C,d",
			"a," + MarkOurs + ",B,c," + MarkBase + ",b,c," + MarkSep + ",b,C," + MarkTheirs + ",d", 1},
		{"two conflicts", "a,b,c,d,e", "a,B1,c,D1,e", "a,B2,c,D2,e", "", 2},
		{"empty base, both add different", "", "x", "y",
			MarkOurs + ",x," + MarkBase + "," + MarkSep + ",y," + MarkTheirs, 1},
	}
	for _, c := range cases {
		got, cs := Merge(L(c.base), L(c.ours), L(c.theirs))
		if len(cs) != c.conflicts {
			t.Errorf("%s: conflicts=%d want %d (got %q)", c.name, len(cs), c.conflicts, J(got))
			continue
		}
		if c.want != "" && J(got) != c.want {
			t.Errorf("%s:\n got  %q\n want %q", c.name, J(got), c.want)
		}
		for _, cf := range cs {
			if got[cf.Start] != MarkOurs || got[cf.End-1] != MarkTheirs {
				t.Errorf("%s: conflict range [%d,%d) does not frame markers", c.name, cf.Start, cf.End)
			}
		}
	}
}

func TestConflictDetails(t *testing.T) {
	_, cs := Merge(L("a,b,c,d,e"), L("a,B1,c,D1,e"), L("a,B2,c,D2,e"))
	if len(cs) != 2 {
		t.Fatalf("want 2 conflicts, got %d", len(cs))
	}
	if cs[0].BaseAt != 1 || J(cs[0].Ours) != "B1" || J(cs[0].Theirs) != "B2" || J(cs[0].Base) != "b" {
		t.Errorf("conflict 0: %+v", cs[0])
	}
	if cs[1].BaseAt != 3 || J(cs[1].Ours) != "D1" || J(cs[1].Theirs) != "D2" {
		t.Errorf("conflict 1: %+v", cs[1])
	}
}

type rng struct{ s uint64 }

func (r *rng) next(n int) int {
	r.s = r.s*6364136223846793005 + 1442695040888963407
	return int((r.s >> 33) % uint64(n))
}

// mutate rewrites, deletes or inserts lines in a window [lo, hi).
func mutate(r *rng, base []string, lo, hi int, tag string) []string {
	var out []string
	for i, l := range base {
		if i >= lo && i < hi {
			switch r.next(4) {
			case 0:
				out = append(out, tag+l)
			case 1: // delete
			case 2:
				out = append(out, l, tag+"new")
			default:
				out = append(out, l)
			}
			continue
		}
		out = append(out, l)
	}
	return out
}

// Property: edits confined to non-overlapping, non-adjacent windows always
// merge cleanly, and merging is symmetric (ours/theirs swapped gives the
// same clean result).
func TestMergeRandomDisjoint(t *testing.T) {
	r := &rng{s: 7}
	for iter := 0; iter < 25; iter++ {
		var base []string
		for i := 0; i < 20; i++ {
			base = append(base, "L"+string(rune('a'+i)))
		}
		ours := mutate(r, base, 0, 8, "o")
		theirs := mutate(r, base, 11, 20, "t")
		m1, c1 := Merge(base, ours, theirs)
		m2, c2 := Merge(base, theirs, ours)
		if len(c1) != 0 || len(c2) != 0 {
			t.Fatalf("iter %d: unexpected conflict\nours=%v\ntheirs=%v", iter, ours, theirs)
		}
		if J(m1) != J(m2) {
			t.Fatalf("iter %d: asymmetric merge\n%v\n%v", iter, m1, m2)
		}
		// merged must contain ours' window and theirs' window
		if !strings.HasPrefix(J(m1), J(ours[:len(ours)-12])) {
			t.Fatalf("iter %d: ours window lost", iter)
		}
	}
}

// Property: Merge(base, x, base) == x and Merge(base, x, x) == x.
func TestMergeIdentities(t *testing.T) {
	r := &rng{s: 99}
	for iter := 0; iter < 25; iter++ {
		var base []string
		for i := 0; i < 12; i++ {
			base = append(base, string(rune('a'+r.next(5))))
		}
		x := mutate(r, base, 0, 12, "x")
		if m, c := Merge(base, x, base); len(c) != 0 || J(m) != J(x) {
			t.Fatalf("iter %d: Merge(base,x,base) != x: %v", iter, m)
		}
		if m, c := Merge(base, base, x); len(c) != 0 || J(m) != J(x) {
			t.Fatalf("iter %d: Merge(base,base,x) != x: %v", iter, m)
		}
		if m, c := Merge(base, x, x); len(c) != 0 || J(m) != J(x) {
			t.Fatalf("iter %d: Merge(base,x,x) != x: %v", iter, m)
		}
	}
}
