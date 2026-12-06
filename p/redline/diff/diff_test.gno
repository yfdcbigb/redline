package diff

import (
	"strings"
	"testing"
)

func lines(s string) []string { return SplitLines(s) }

func script(edits []Edit) string {
	var sb strings.Builder
	for _, e := range edits {
		sb.WriteString(e.Op.String())
		sb.WriteString(e.Text)
		sb.WriteString("|")
	}
	return sb.String()
}

func TestMyersTable(t *testing.T) {
	cases := []struct {
		name, a, b, want string
	}{
		{"both empty", "", "", ""},
		{"insert all", "", "x\ny\n", "+x|+y|"},
		{"delete all", "x\ny\n", "", "-x|-y|"},
		{"equal", "a\nb\n", "a\nb\n", " a| b|"},
		{"replace middle", "a\nb\nc\n", "a\nB\nc\n", " a|-b|+B| c|"},
		{"append", "a\nb\n", "a\nb\nc\n", " a| b|+c|"},
		{"prepend", "b\nc\n", "a\nb\nc\n", "+a| b| c|"},
		{"delete first", "a\nb\nc\n", "b\nc\n", "-a| b| c|"},
		// classic example from the Myers paper: ABCABBA -> CBABAC, D=5
		{"myers paper", "A\nB\nC\nA\nB\nB\nA\n", "C\nB\nA\nB\nA\nC\n", ""},
	}
	for _, c := range cases {
		a, b := lines(c.a), lines(c.b)
		e := Myers(a, b)
		got := script(e)
		if c.want != "" && got != c.want {
			t.Errorf("%s: got %q want %q", c.name, got, c.want)
		}
		if c.want == "" && c.a == "" && c.b == "" && got != "" {
			t.Errorf("%s: expected empty script, got %q", c.name, got)
		}
		if JoinLines(Apply(a, e)) != JoinLines(b) {
			t.Errorf("%s: Apply mismatch", c.name)
		}
	}
	// paper example: edit distance must be 5
	e := Myers(lines("A\nB\nC\nA\nB\nB\nA\n"), lines("C\nB\nA\nB\nA\nC\n"))
	ins, del := Stats(e)
	if ins+del != 5 {
		t.Errorf("myers paper: D=%d want 5", ins+del)
	}
}

// lcsLen is an O(nm) reference used to check minimality.
func lcsLen(a, b []string) int {
	prev := make([]int, len(b)+1)
	cur := make([]int, len(b)+1)
	for i := 1; i <= len(a); i++ {
		for j := 1; j <= len(b); j++ {
			if a[i-1] == b[j-1] {
				cur[j] = prev[j-1] + 1
			} else if prev[j] >= cur[j-1] {
				cur[j] = prev[j]
			} else {
				cur[j] = cur[j-1]
			}
		}
		prev, cur = cur, prev
	}
	return prev[len(b)]
}

type rng struct{ s uint64 }

func (r *rng) next(n int) int {
	r.s = r.s*6364136223846793005 + 1442695040888963407
	return int((r.s >> 33) % uint64(n))
}

func randLines(r *rng, n, alphabet int) []string {
	out := make([]string, n)
	for i := range out {
		out[i] = string(rune('a' + r.next(alphabet)))
	}
	return out
}

func TestMyersRandomMinimal(t *testing.T) {
	r := &rng{s: 42}
	for iter := 0; iter < 60; iter++ {
		a := randLines(r, r.next(12), 4)
		b := randLines(r, r.next(12), 4)
		e := Myers(a, b)
		if JoinLines(Apply(a, e)) != JoinLines(b) {
			t.Fatalf("iter %d: Apply mismatch a=%v b=%v", iter, a, b)
		}
		ins, del := Stats(e)
		want := len(a) + len(b) - 2*lcsLen(a, b)
		if ins+del != want {
			t.Fatalf("iter %d: D=%d want %d (a=%v b=%v)", iter, ins+del, want, a, b)
		}
		// indices must be consistent
		for _, ed := range e {
			if ed.Op != Insert && a[ed.A] != ed.Text {
				t.Fatalf("iter %d: bad A index", iter)
			}
			if ed.Op != Delete && b[ed.B] != ed.Text {
				t.Fatalf("iter %d: bad B index", iter)
			}
		}
	}
}

func TestHunksAndUnified(t *testing.T) {
	var a []string
	for i := 0; i < 20; i++ {
		a = append(a, "l"+string(rune('a'+i)))
	}
	b := make([]string, len(a))
	copy(b, a)
	b[2] = "CHANGED2"
	b[15] = "CHANGED15"
	e := Myers(a, b)
	hs := Hunks(e, 3)
	if len(hs) != 2 {
		t.Fatalf("want 2 hunks got %d", len(hs))
	}
	if hs[0].Header() != "@@ -1,6 +1,6 @@" {
		t.Errorf("hunk0 header %q", hs[0].Header())
	}
	if hs[1].Header() != "@@ -13,7 +13,7 @@" {
		t.Errorf("hunk1 header %q", hs[1].Header())
	}
	u := Unified(hs[:1])
	want := "@@ -1,6 +1,6 @@\n la\n lb\n-lc\n+CHANGED2\n ld\n le\n lf\n"
	if u != want {
		t.Errorf("unified:\n%s\nwant:\n%s", u, want)
	}
	// with a big context the two changes merge into one hunk
	if n := len(Hunks(e, 7)); n != 1 {
		t.Errorf("ctx=7: want 1 hunk got %d", n)
	}
	// pure insertion into empty
	h := Hunks(Myers(nil, []string{"x"}), 3)
	if len(h) != 1 || h[0].Header() != "@@ -0,0 +1,1 @@" {
		t.Errorf("insert-into-empty header: %v", h)
	}
	if len(Hunks(Myers(a, a), 3)) != 0 {
		t.Errorf("identical inputs must give no hunks")
	}
}

func TestSplitJoin(t *testing.T) {
	if len(SplitLines("")) != 0 {
		t.Error("empty")
	}
	if got := SplitLines("a\nb\n"); len(got) != 2 || got[1] != "b" {
		t.Errorf("trailing newline: %v", got)
	}
	if got := SplitLines("a\n\nb"); len(got) != 3 || got[1] != "" {
		t.Errorf("blank line kept: %v", got)
	}
	if JoinLines([]string{"a", "b"}) != "a\nb\n" {
		t.Error("join")
	}
}
