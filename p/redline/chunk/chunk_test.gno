package chunk

import (
	"strconv"
	"strings"
	"testing"
)

func doc(n int, edit int) []Line {
	out := make([]Line, n)
	for i := 0; i < n; i++ {
		t := "Article " + strconv.Itoa(i) + ": the members agree to clause " + strconv.Itoa(i*7)
		if i == edit {
			t += " (amended)"
		}
		out[i] = Line{Text: t, Origin: uint32(i % 3)}
	}
	return out
}

func TestSplitCoversAllLines(t *testing.T) {
	lines := doc(200, -1)
	cs := Split(lines)
	var back []Line
	for _, c := range cs {
		if c.N < 1 || c.N > MaxLines {
			t.Fatalf("chunk size %d out of bounds", c.N)
		}
		back = append(back, c.Lines()...)
	}
	if len(back) != len(lines) {
		t.Fatalf("lines %d want %d", len(back), len(lines))
	}
	for i := range lines {
		if back[i] != lines[i] {
			t.Fatalf("line %d: %+v want %+v", i, back[i], lines[i])
		}
	}
	avg := float64(len(lines)) / float64(len(cs))
	t.Logf("200 lines -> %d chunks (avg %.1f lines)", len(cs), avg)
	if avg < 3 || avg > 20 {
		t.Errorf("average chunk size %.1f far from %d", avg, AvgLines)
	}
}

func TestEditIsLocal(t *testing.T) {
	a := Split(doc(200, -1))
	b := Split(doc(200, 100))
	have := map[string]bool{}
	for _, c := range a {
		have[c.ID] = true
	}
	changed := 0
	for _, c := range b {
		if !have[c.ID] {
			changed++
		}
	}
	t.Logf("1-line edit in 200 lines: %d of %d chunks new", changed, len(b))
	if changed < 1 || changed > 2 {
		t.Errorf("a one-line edit changed %d chunks, want 1..2", changed)
	}
}

func TestMinMaxBounds(t *testing.T) {
	// identical lines: either every line is a boundary or none is
	var same []Line
	for i := 0; i < 100; i++ {
		same = append(same, Line{Text: "x"})
	}
	for _, c := range Split(same) {
		if c.N > MaxLines {
			t.Fatalf("chunk of %d lines > MaxLines", c.N)
		}
	}
	cs := Split(same)
	for i, c := range cs {
		if i < len(cs)-1 && c.N < MinLines {
			t.Fatalf("chunk %d has %d lines < MinLines", i, c.N)
		}
	}
	if len(Split(nil)) != 0 {
		t.Error("nil input must give no chunks")
	}
	one := Split([]Line{{Text: ""}})
	if len(one) != 1 || one[0].N != 1 || len(one[0].Lines()) != 1 {
		t.Error("single empty line")
	}
}

func TestIDAndManifest(t *testing.T) {
	c := New([]Line{{Text: "abc", Origin: 1}})
	h := Hash(c)
	if Hex(c.ID) != "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" || string(h[:]) != c.ID {
		t.Fatalf("id %s", Hex(c.ID))
	}
	// origin does not affect identity
	if New([]Line{{Text: "abc", Origin: 9}}).ID != c.ID {
		t.Error("origin must not change id")
	}
	cs := Split(doc(50, -1))
	m := Manifest(cs)
	if len(m) != IDSize*len(cs) {
		t.Fatalf("manifest len %d", len(m))
	}
	ids := IDs(m)
	for i := range cs {
		if ids[i] != cs[i].ID {
			t.Fatalf("manifest id %d", i)
		}
	}
	if got := Texts(FromStrings([]string{"a", "b"}, 4)); strings.Join(got, "") != "ab" {
		t.Error("FromStrings/Texts")
	}
}

func TestOriginPacking(t *testing.T) {
	c := New([]Line{{Text: "a", Origin: 0x01020304}, {Text: "b", Origin: 4000000000}})
	ls := c.Lines()
	if ls[0].Origin != 0x01020304 || ls[1].Origin != 4000000000 {
		t.Fatalf("origins %v", ls)
	}
}
