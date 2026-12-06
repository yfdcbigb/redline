package diff

import (
	"strconv"
	"testing"
)

func script(edits []Edit) string {
	s := ""
	for _, e := range edits {
		s += e.Op.String() + e.Text + "|"
	}
	return s
}

// Same table as p/redline/diff/diff_test.gno TestMyersTable.
func TestMyersTable(t *testing.T) {
	cases := []struct{ name, a, b, want string }{
		{"both empty", "", "", ""},
		{"insert all", "", "x\ny\n", "+x|+y|"},
		{"delete all", "x\ny\n", "", "-x|-y|"},
		{"equal", "a\nb\n", "a\nb\n", " a| b|"},
		{"replace middle", "a\nb\nc\n", "a\nB\nc\n", " a|-b|+B| c|"},
		{"append", "a\nb\n", "a\nb\nc\n", " a| b|+c|"},
		{"prepend", "b\nc\n", "a\nb\nc\n", "+a| b| c|"},
		{"delete first", "a\nb\nc\n", "b\nc\n", "-a| b| c|"},
		{"myers paper", "A\nB\nC\nA\nB\nB\nA\n", "C\nB\nA\nB\nA\nC\n", "-A|-B| C|+B| A| B|-B| A|+C|"},
	}
	for _, c := range cases {
		a, b := SplitLines(c.a), SplitLines(c.b)
		e := Myers(a, b)
		if got := script(e); got != c.want {
			t.Errorf("%s: got %q want %q", c.name, got, c.want)
		}
		if JoinLines(Apply(a, e)) != JoinLines(b) {
			t.Errorf("%s: Apply mismatch", c.name)
		}
	}
}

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

func TestMyersRandomMinimal(t *testing.T) {
	r := &rng{s: 42}
	for it := 0; it < 300; it++ {
		a := make([]string, r.next(40))
		for i := range a {
			a[i] = strconv.Itoa(r.next(5))
		}
		b := make([]string, r.next(40))
		for i := range b {
			b[i] = strconv.Itoa(r.next(5))
		}
		e := Myers(a, b)
		ins, del := Stats(e)
		if want := len(a) + len(b) - 2*lcsLen(a, b); ins+del != want {
			t.Fatalf("iter %d: D=%d want %d", it, ins+del, want)
		}
		if JoinLines(Apply(a, e)) != JoinLines(b) {
			t.Fatalf("iter %d: Apply mismatch", it)
		}
	}
}

func TestHeaderZeroLength(t *testing.T) {
	cases := []struct {
		h    Hunk
		want string
	}{
		{Hunk{AStart: 0, ALen: 0, BStart: 0, BLen: 2}, "@@ -0,0 +1,2 @@"},
		{Hunk{AStart: 4, ALen: 0, BStart: 4, BLen: 1}, "@@ -4,0 +5,1 @@"},
		{Hunk{AStart: 4, ALen: 2, BStart: 4, BLen: 0}, "@@ -5,2 +4,0 @@"},
		{Hunk{AStart: 9, ALen: 7, BStart: 11, BLen: 6}, "@@ -10,7 +12,6 @@"},
	}
	for _, c := range cases {
		if got := c.h.Header(); got != c.want {
			t.Errorf("got %q want %q", got, c.want)
		}
	}
}

func TestSplitJoin(t *testing.T) {
	cases := []struct {
		in string
		n  int
	}{{"", 0}, {"\n", 1}, {"a", 1}, {"a\n", 1}, {"a\n\n", 2}, {"a\nb", 2}}
	for _, c := range cases {
		if got := len(SplitLines(c.in)); got != c.n {
			t.Errorf("SplitLines(%q): %d lines, want %d", c.in, got, c.n)
		}
	}
	if JoinLines([]string{"a", ""}) != "a\n\n" || JoinLines(nil) != "" {
		t.Error("JoinLines")
	}
}
