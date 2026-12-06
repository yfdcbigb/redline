// Package web is spike 2/4/5/8: gnoweb rendering + on-chain diff gas +
// storage deposit per commit.
package web

import (
	"strconv"
	"strings"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
)

type Line struct{ Text string }

type Chunk struct {
	Lines []*Line
}

type Doc struct {
	Chunks []*Chunk
}

var (
	docs     []*Doc
	lastStat string
	note     string
)

func pad() string { return strings.Repeat("lorem ipsum dolor sit amet ", 6) }

func gen(n, every int, tag string) []string {
	out := make([]string, n)
	p := pad()
	for i := 0; i < n; i++ {
		if every > 0 && i%every == 5%every {
			out[i] = strconv.Itoa(i) + " " + tag + " " + p
		} else {
			out[i] = strconv.Itoa(i) + " " + p
		}
	}
	return out
}

// DiffGas diffs two generated n-line docs with every `every`-th line changed.
func DiffGas(cur realm, n, every int) string {
	a := gen(n, 0, "")
	b := gen(n, every, "EDITED")
	e := diff.Myers(a, b)
	ins, del := diff.Stats(e)
	lastStat = "n=" + strconv.Itoa(n) + " ins=" + strconv.Itoa(ins) + " del=" + strconv.Itoa(del)
	return lastStat
}

// GenOnly is the baseline for DiffGas (same generation, no diff).
func GenOnly(cur realm, n, every int) string {
	a := gen(n, 0, "")
	b := gen(n, every, "EDITED")
	lastStat = "gen " + strconv.Itoa(len(a)+len(b))
	return lastStat
}

// StoreDoc stores an n-line doc in chunks of 8 lines (fresh objects).
func StoreDoc(cur realm, n int) int {
	lines := gen(n, 0, "")
	d := &Doc{}
	for i := 0; i < len(lines); i += 8 {
		c := &Chunk{}
		for j := i; j < i+8 && j < len(lines); j++ {
			c.Lines = append(c.Lines, &Line{Text: lines[j]})
		}
		d.Chunks = append(d.Chunks, c)
	}
	docs = append(docs, d)
	return len(docs) - 1
}

// Revise creates a new doc version sharing all chunks of doc `from`
// except those containing the `k` edited lines (one edit per chunk,
// starting at chunk 0, every 5th chunk).
func Revise(cur realm, from, k int) int {
	src := docs[from]
	d := &Doc{Chunks: make([]*Chunk, len(src.Chunks))}
	copy(d.Chunks, src.Chunks)
	edited := 0
	for ci := 0; ci < len(d.Chunks) && edited < k; ci += 5 {
		old := d.Chunks[ci]
		nc := &Chunk{Lines: make([]*Line, len(old.Lines))}
		copy(nc.Lines, old.Lines)
		nc.Lines[0] = &Line{Text: "EDITED " + old.Lines[0].Text}
		d.Chunks[ci] = nc
		edited++
	}
	docs = append(docs, d)
	return len(docs) - 1
}

func SetNote(cur realm, text string) {
	note = text
}

func Render(path string) string {
	var sb strings.Builder
	sb.WriteString("# spike web\n\n")
	sb.WriteString("docs stored: " + strconv.Itoa(len(docs)) + " | last: " + lastStat + "\n\n")
	sb.WriteString("~~struck through~~ and **bold**\n\n")
	sb.WriteString("```diff\n@@ -1,3 +1,3 @@\n a\n-b\n+B\n c\n```\n\n")
	sb.WriteString("svg data uri: ![svg](data:image/svg+xml;utf8,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%2240%22%20height%3D%2240%22%3E%3Ccircle%20cx%3D%2220%22%20cy%3D%2220%22%20r%3D%2218%22%20fill%3D%22red%22%2F%3E%3C%2Fsvg%3E)\n\n")
	sb.WriteString("note:\n\n```\n" + note + "\n```\n\n")
	sb.WriteString("<gno-form exec=\"SetNote\">\n")
	sb.WriteString("  <gno-textarea name=\"text\" rows=\"8\" placeholder=\"multi-line text\" value=\"line1\\nline2\" />\n")
	sb.WriteString("</gno-form>\n")
	return sb.String()
}

// ---- variant 2: one object per chunk (lines as []string), per-line
// origin as a commit sequence number instead of a pointer.
type Chunk2 struct {
	Lines  []string
	Origin []uint32
}

type Doc2 struct {
	Chunks []*Chunk2
}

var docs2 []*Doc2

func StoreDoc2(cur realm, n, per int) int {
	lines := gen(n, 0, "")
	d := &Doc2{}
	for i := 0; i < len(lines); i += per {
		c := &Chunk2{}
		for j := i; j < i+per && j < len(lines); j++ {
			c.Lines = append(c.Lines, lines[j])
			c.Origin = append(c.Origin, 1)
		}
		d.Chunks = append(d.Chunks, c)
	}
	docs2 = append(docs2, d)
	return len(docs2) - 1
}

func Revise2(cur realm, from, k int) int {
	src := docs2[from]
	d := &Doc2{Chunks: make([]*Chunk2, len(src.Chunks))}
	copy(d.Chunks, src.Chunks)
	edited := 0
	for ci := 0; ci < len(d.Chunks) && edited < k; ci += 5 {
		old := d.Chunks[ci]
		nc := &Chunk2{Lines: make([]string, len(old.Lines)), Origin: make([]uint32, len(old.Origin))}
		copy(nc.Lines, old.Lines)
		copy(nc.Origin, old.Origin)
		nc.Lines[0] = "EDITED " + old.Lines[0]
		nc.Origin[0] = uint32(len(docs2) + 1)
		d.Chunks[ci] = nc
		edited++
	}
	docs2 = append(docs2, d)
	return len(docs2) - 1
}

// RawStore stores one 300-line doc as a single string (lower bound).
var raw []string

func RawStore(cur realm, n int) int {
	raw = append(raw, strings.Join(gen(n, 0, ""), "\n"))
	return len(raw)
}

// ---- variant 3: chunk = one struct with two strings (joined text +
// packed origins); doc = flat []*Chunk3. Variant 4: doc = one string of
// concatenated 32-byte chunk hashes (chunks found via a map index).
type Chunk3 struct {
	Text   string
	Origin string
}

type Doc3 struct {
	Chunks []*Chunk3
}

var (
	docs3 []*Doc3
	docs4 []string
	idx4  = map[string]*Chunk3{}
)

func mk3(lines []string, o byte) *Chunk3 {
	ob := make([]byte, len(lines)*4)
	for i := range ob {
		ob[i] = o
	}
	return &Chunk3{Text: strings.Join(lines, "\n"), Origin: string(ob)}
}

func StoreDoc3(cur realm, n, per int) int {
	lines := gen(n, 0, "")
	d := &Doc3{}
	for i := 0; i < len(lines); i += per {
		j := i + per
		if j > len(lines) {
			j = len(lines)
		}
		d.Chunks = append(d.Chunks, mk3(lines[i:j], 1))
	}
	docs3 = append(docs3, d)
	return len(docs3) - 1
}

func Revise3(cur realm, from, k int) int {
	src := docs3[from]
	d := &Doc3{Chunks: make([]*Chunk3, len(src.Chunks))}
	copy(d.Chunks, src.Chunks)
	edited := 0
	for ci := 0; ci < len(d.Chunks) && edited < k; ci += 5 {
		old := d.Chunks[ci]
		d.Chunks[ci] = &Chunk3{Text: "EDITED " + old.Text, Origin: old.Origin}
		edited++
	}
	docs3 = append(docs3, d)
	return len(docs3) - 1
}

func key(i int, tag string) string {
	s := tag + strconv.Itoa(i)
	for len(s) < 32 {
		s += "."
	}
	return s
}

func StoreDoc4(cur realm, n, per int) int {
	lines := gen(n, 0, "")
	var sb strings.Builder
	for i := 0; i < len(lines); i += per {
		j := i + per
		if j > len(lines) {
			j = len(lines)
		}
		k := key(i, "c")
		idx4[k] = mk3(lines[i:j], 1)
		sb.WriteString(k)
	}
	docs4 = append(docs4, sb.String())
	return len(docs4) - 1
}

func Revise4(cur realm, from, k int) int {
	src := docs4[from]
	out := []byte(src)
	edited := 0
	for ci := 0; ci*32 < len(src) && edited < k; ci += 5 {
		old := idx4[src[ci*32:ci*32+32]]
		nk := key(len(docs4)*1000+ci, "e")
		idx4[nk] = &Chunk3{Text: "EDITED " + old.Text, Origin: old.Origin}
		copy(out[ci*32:], nk)
		edited++
	}
	docs4 = append(docs4, string(out))
	return len(docs4) - 1
}
