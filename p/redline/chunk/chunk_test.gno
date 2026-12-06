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

func content(lines []Line) string {
	var sb strings.Builder
	for _, l := range lines {
		sb.WriteString(l.Text + "\n")
	}
	return sb.String()
}

func TestSplitCoversAllLines(t *testing.T) {
	lines := doc(200, -1)
	cs := Split(lines)
	var back []Line
	for _, c := range cs {
		if c.N() < 1 || c.N() > MaxLines {
			t.Fatalf("chunk size %d out of bounds", c.N())
		}
		back = append(back, Decode(c.Record())...)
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
	var same []Line
	for i := 0; i < 100; i++ {
		same = append(same, Line{Text: "x"})
	}
	cs := Split(same)
	for i, c := range cs {
		if c.N() > MaxLines {
			t.Fatalf("chunk of %d lines > MaxLines", c.N())
		}
		if i < len(cs)-1 && c.N() < MinLines {
			t.Fatalf("chunk %d has %d lines < MinLines", i, c.N())
		}
	}
	if len(Split(nil)) != 0 {
		t.Error("nil input must give no chunks")
	}
	one := Split([]Line{{Text: ""}})
	if len(one) != 1 || one[0].N() != 1 || len(Decode(one[0].Record())) != 1 {
		t.Error("single empty line")
	}
}

func TestIDAndManifest(t *testing.T) {
	c := New([]Line{{Text: "abc", Origin: 1}})
	if Hex(c.ID) != "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" {
		t.Fatalf("id %s", Hex(c.ID))
	}
	if New([]Line{{Text: "abc", Origin: 9}}).ID != c.ID {
		t.Error("origin must not change id")
	}
	cs := Split(doc(50, -1))
	m := Manifest(cs)
	if len(m) != EntrySize*len(cs) {
		t.Fatalf("manifest len %d", len(m))
	}
	es := Entries(m)
	total := 0
	for i := range cs {
		if es[i].ID != cs[i].ID || es[i].Bytes != len(cs[i].Text) || es[i].Lines != cs[i].N() {
			t.Fatalf("entry %d: %+v", i, es[i])
		}
		total += es[i].Lines
	}
	if total != 50 || CountLines(es) != 50 {
		t.Fatalf("lines %d", total)
	}
	if got := Texts(FromStrings([]string{"a", "b"}, 4)); strings.Join(got, "") != "ab" {
		t.Error("FromStrings/Texts")
	}
}

func TestRecordRunLength(t *testing.T) {
	ls := []Line{{"a", 7}, {"b", 7}, {"c", 7}, {"", 9}, {"e", 7}, {"f", 4000000000}}
	c := New(ls)
	rec := c.Record()
	// 1 (lines) + 1 (runs) + 3 runs*(1+1) + 1 run*(1+5) + text
	want := 1 + 1 + 3*2 + (1 + 5) + len("a\nb\nc\n\ne\nf")
	if len(rec) != want {
		t.Errorf("record %d bytes, want %d", len(rec), want)
	}
	back := Decode(rec)
	for i := range ls {
		if back[i] != ls[i] {
			t.Fatalf("line %d: %+v", i, back[i])
		}
	}
	if RecordText(rec) != c.Text {
		t.Error("RecordText")
	}
	if len(SplitText("")) != 1 || len(SplitText("a\n")) != 2 {
		t.Error("SplitText")
	}
}

// rebuild runs the incremental path (MatchEnds + Resplit) for a new
// version and returns the resulting entries.
func rebuild(t *testing.T, old []*Chunk, newLines []Line) []Entry {
	store := map[string]*Chunk{}
	for _, c := range old {
		store[c.ID] = c
	}
	oldE := make([]Entry, len(old))
	for i, c := range old {
		oldE[i] = c.Entry()
	}
	text := content(newLines)
	pk, off, sk, end := MatchEnds(text, oldE)
	if off > end || pk > sk {
		t.Fatalf("MatchEnds crossed: pk=%d off=%d sk=%d end=%d", pk, off, sk, end)
	}
	if CountLines(oldE[:pk]) != len(SplitText(text[:off]))-1 {
		t.Fatalf("prefix line count mismatch")
	}
	midStart := CountLines(oldE[:pk])
	midN := len(newLines) - midStart - CountLines(oldE[sk:])
	mid := newLines[midStart : midStart+midN]
	cs, consumed := Resplit(mid, oldE[sk:], func(e Entry) []Line { return store[e.ID].Lines })
	out := append([]Entry{}, oldE[:pk]...)
	for _, c := range cs {
		out = append(out, c.Entry())
	}
	return append(out, oldE[sk+consumed:]...)
}

func TestResplitIsCanonical(t *testing.T) {
	seed := uint32(12345)
	rnd := func(n int) int {
		seed = seed*1664525 + 1013904223
		return int((seed >> 8) % uint32(n))
	}
	for iter := 0; iter < 60; iter++ {
		n := 1 + rnd(120)
		base := make([]Line, n)
		for i := range base {
			base[i] = Line{Text: "line " + strconv.Itoa(rnd(40)), Origin: 1}
		}
		next := append([]Line{}, base...)
		for e := 0; e < 1+rnd(4); e++ {
			at := rnd(len(next) + 1)
			switch rnd(3) {
			case 0: // insert
				l := Line{Text: "new " + strconv.Itoa(rnd(1000)), Origin: 2}
				next = append(next[:at], append([]Line{l}, next[at:]...)...)
			case 1: // delete
				if at < len(next) {
					next = append(next[:at], next[at+1:]...)
				}
			default: // replace
				if at < len(next) {
					next[at] = Line{Text: "chg " + strconv.Itoa(rnd(1000)), Origin: 2}
				}
			}
		}
		got := EncodeEntries(rebuild(t, Split(base), next))
		want := Manifest(Split(next))
		if got != want {
			t.Fatalf("iter %d: incremental manifest differs from canonical (%d vs %d entries)",
				iter, len(got)/EntrySize, len(want)/EntrySize)
		}
	}
}

func TestMatchEndsOneLineEdit(t *testing.T) {
	old := Split(doc(120, -1))
	oldE := make([]Entry, len(old))
	for i, c := range old {
		oldE[i] = c.Entry()
	}
	text := content(doc(120, 60))
	pk, off, sk, end := MatchEnds(text, oldE)
	if sk-pk != 1 {
		t.Errorf("1-line edit: %d old chunks in the middle, want 1 (pk=%d sk=%d of %d)", sk-pk, pk, sk, len(oldE))
	}
	t.Logf("120 lines, %d chunks: middle = %d bytes of %d", len(oldE), end-off, len(text))
	// unchanged text: everything matches
	same := content(doc(120, -1))
	pk, off, sk, end = MatchEnds(same, oldE)
	if pk != len(oldE) || off != len(same) || sk != pk || end != off {
		t.Errorf("identical: pk=%d off=%d sk=%d end=%d", pk, off, sk, end)
	}
	// append a line: the old last chunk (cut by EOF) must not count as prefix
	more := same + "appended\n"
	pk, _, _, _ = MatchEnds(more, oldE)
	if pk == len(oldE) {
		t.Error("EOF chunk matched as a leading chunk")
	}
}

func TestCommonEnds(t *testing.T) {
	a := Split(doc(120, -1))
	b := Split(doc(120, 60))
	ea, eb := make([]Entry, len(a)), make([]Entry, len(b))
	for i := range a {
		ea[i] = a[i].Entry()
	}
	for i := range b {
		eb[i] = b[i].Entry()
	}
	pre, suf := CommonEnds(ea, eb)
	if len(ea)-pre-suf != 1 || len(eb)-pre-suf != 1 {
		t.Errorf("pre=%d suf=%d of %d/%d", pre, suf, len(ea), len(eb))
	}
}
