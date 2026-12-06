// Package diff is a Go port of gno.land/p/<ns>/redline/diff
// (p/redline/diff/diff.gno and hunk.gno). It must stay byte-identical to
// the Gno package: same Myers search and backtracking tie-breaks, same
// hunk grouping, same "@@ -a,b +c,d @@" headers. golden_test.go checks
// that against the fixtures in p/redline/diff/golden_test.gno, which the
// Gno package checks too.
//
// Pipeline (as in the Gno package):
//  1. trim the common prefix and suffix;
//  2. intern the remaining lines to small ints;
//  3. greedy forward Myers search keeping one V snapshot per d, then
//     backtrack to an edit script.
package diff

import (
	"strconv"
	"strings"
)

// Op is the kind of a single edit.
type Op uint8

const (
	Equal  Op = iota // line present in both a and b
	Delete           // line only in a
	Insert           // line only in b
)

func (o Op) String() string {
	switch o {
	case Equal:
		return " "
	case Delete:
		return "-"
	case Insert:
		return "+"
	}
	return "?"
}

// Edit is one line of an edit script. A is the 0-based index in a
// (-1 for Insert), B the 0-based index in b (-1 for Delete).
type Edit struct {
	Op   Op
	A, B int
	Text string
}

// SplitLines splits s on "\n". A trailing newline does not produce an
// empty final line; the empty string yields no lines.
func SplitLines(s string) []string {
	if s == "" {
		return nil
	}
	var out []string
	start := 0
	for i := 0; i < len(s); i++ {
		if s[i] == '\n' {
			out = append(out, s[start:i])
			start = i + 1
		}
	}
	if start < len(s) {
		out = append(out, s[start:])
	}
	return out
}

// JoinLines is the inverse of SplitLines (adds a trailing newline when
// there is at least one line).
func JoinLines(lines []string) string {
	if len(lines) == 0 {
		return ""
	}
	var sb strings.Builder
	for _, l := range lines {
		sb.WriteString(l)
		sb.WriteByte('\n')
	}
	return sb.String()
}

// Myers returns a shortest edit script turning a into b.
func Myers(a, b []string) []Edit {
	n, m := len(a), len(b)
	pre := 0
	for pre < n && pre < m && a[pre] == b[pre] {
		pre++
	}
	suf := 0
	for suf < n-pre && suf < m-pre && a[n-1-suf] == b[m-1-suf] {
		suf++
	}

	edits := make([]Edit, 0, n+m-pre-suf)
	for i := 0; i < pre; i++ {
		edits = append(edits, Edit{Op: Equal, A: i, B: i, Text: a[i]})
	}

	ca, cb := a[pre:n-suf], b[pre:m-suf]
	ia, ib := intern(ca, cb)
	ops := myersOps(ia, ib)
	x, y := 0, 0
	for _, op := range ops {
		switch op {
		case Equal:
			edits = append(edits, Edit{Op: Equal, A: pre + x, B: pre + y, Text: ca[x]})
			x++
			y++
		case Delete:
			edits = append(edits, Edit{Op: Delete, A: pre + x, B: -1, Text: ca[x]})
			x++
		case Insert:
			edits = append(edits, Edit{Op: Insert, A: -1, B: pre + y, Text: cb[y]})
			y++
		}
	}

	for i := 0; i < suf; i++ {
		ai, bi := n-suf+i, m-suf+i
		edits = append(edits, Edit{Op: Equal, A: ai, B: bi, Text: a[ai]})
	}
	return edits
}

// intern maps every distinct line to a small int.
func intern(a, b []string) ([]int, []int) {
	ids := make(map[string]int, len(a)+len(b))
	ia := make([]int, len(a))
	for i, s := range a {
		id, ok := ids[s]
		if !ok {
			id = len(ids)
			ids[s] = id
		}
		ia[i] = id
	}
	ib := make([]int, len(b))
	for i, s := range b {
		id, ok := ids[s]
		if !ok {
			id = len(ids)
			ids[s] = id
		}
		ib[i] = id
	}
	return ia, ib
}

// myersOps returns the op sequence (forward order) for a -> b.
func myersOps(a, b []int) []Op {
	n, m := len(a), len(b)
	if n == 0 && m == 0 {
		return nil
	}
	if n == 0 {
		ops := make([]Op, m)
		for i := range ops {
			ops[i] = Insert
		}
		return ops
	}
	if m == 0 {
		ops := make([]Op, n)
		for i := range ops {
			ops[i] = Delete
		}
		return ops
	}

	max := n + m
	off := max
	v := make([]int, 2*max+2)
	trace := make([][]int, 0, 16)
	dEnd := -1

	for d := 0; d <= max && dEnd < 0; d++ {
		snap := make([]int, 2*d+1)
		copy(snap, v[off-d:off+d+1])
		trace = append(trace, snap)
		for k := -d; k <= d; k += 2 {
			var x int
			if k == -d || (k != d && v[off+k-1] < v[off+k+1]) {
				x = v[off+k+1]
			} else {
				x = v[off+k-1] + 1
			}
			y := x - k
			for x < n && y < m && a[x] == b[y] {
				x++
				y++
			}
			v[off+k] = x
			if x >= n && y >= m {
				dEnd = d
				break
			}
		}
	}

	// Backtrack from (n, m).
	rev := make([]Op, 0, n+m)
	x, y := n, m
	for d := dEnd; d > 0; d-- {
		vp := trace[d] // state after step d-1, indexed k+d
		k := x - y
		var pk int
		if k == -d || (k != d && vp[k-1+d] < vp[k+1+d]) {
			pk = k + 1
		} else {
			pk = k - 1
		}
		px := vp[pk+d]
		py := px - pk
		// snake back to the end of the previous edit
		for {
			if pk == k+1 {
				if x == px && y == py+1 {
					break
				}
			} else if x == px+1 && y == py {
				break
			}
			rev = append(rev, Equal)
			x--
			y--
		}
		if pk == k+1 {
			rev = append(rev, Insert)
		} else {
			rev = append(rev, Delete)
		}
		x, y = px, py
	}
	for x > 0 && y > 0 {
		rev = append(rev, Equal)
		x--
		y--
	}

	ops := make([]Op, len(rev))
	for i, op := range rev {
		ops[len(rev)-1-i] = op
	}
	return ops
}

// Stats counts inserted and deleted lines.
func Stats(edits []Edit) (ins, del int) {
	for _, e := range edits {
		switch e.Op {
		case Insert:
			ins++
		case Delete:
			del++
		}
	}
	return
}

// Apply rebuilds b from a and an edit script produced for (a, b).
func Apply(a []string, edits []Edit) []string {
	out := make([]string, 0, len(edits))
	for _, e := range edits {
		switch e.Op {
		case Equal:
			out = append(out, a[e.A])
		case Insert:
			out = append(out, e.Text)
		}
	}
	return out
}

// Hunk is a contiguous group of edits with surrounding context.
// AStart/BStart are 0-based line offsets of the first edit of the hunk
// in a and b; ALen/BLen count the lines the hunk spans in each side.
type Hunk struct {
	AStart, ALen int
	BStart, BLen int
	Edits        []Edit
}

// Hunks groups an edit script into hunks with ctx lines of context.
// Changes separated by at most 2*ctx equal lines share one hunk.
func Hunks(edits []Edit, ctx int) []Hunk {
	if ctx < 0 {
		ctx = 0
	}
	apos := make([]int, len(edits)+1)
	bpos := make([]int, len(edits)+1)
	for i, e := range edits {
		apos[i+1], bpos[i+1] = apos[i], bpos[i]
		if e.Op != Insert {
			apos[i+1]++
		}
		if e.Op != Delete {
			bpos[i+1]++
		}
	}

	var hunks []Hunk
	i := 0
	for i < len(edits) {
		for i < len(edits) && edits[i].Op == Equal {
			i++
		}
		if i >= len(edits) {
			break
		}
		start := i - ctx
		if start < 0 {
			start = 0
		}
		last := i
		j := i + 1
		for j < len(edits) {
			if edits[j].Op != Equal {
				last = j
				j++
				continue
			}
			k := j
			for k < len(edits) && edits[k].Op == Equal {
				k++
			}
			if k < len(edits) && k-j <= 2*ctx {
				j = k
				continue
			}
			break
		}
		end := last + 1 + ctx
		if end > len(edits) {
			end = len(edits)
		}
		hunks = append(hunks, Hunk{
			AStart: apos[start],
			BStart: bpos[start],
			ALen:   apos[end] - apos[start],
			BLen:   bpos[end] - bpos[start],
			Edits:  edits[start:end],
		})
		i = end
	}
	return hunks
}

// Header returns the "@@ -a,b +c,d @@" line (1-based starts, GNU style:
// a zero-length side reports the line before the hunk).
func (h Hunk) Header() string {
	as, bs := h.AStart+1, h.BStart+1
	if h.ALen == 0 {
		as = h.AStart
	}
	if h.BLen == 0 {
		bs = h.BStart
	}
	return "@@ -" + strconv.Itoa(as) + "," + strconv.Itoa(h.ALen) +
		" +" + strconv.Itoa(bs) + "," + strconv.Itoa(h.BLen) + " @@"
}

// Unified renders hunks in unified-diff body format (no file headers).
func Unified(hunks []Hunk) string {
	var sb strings.Builder
	for _, h := range hunks {
		sb.WriteString(h.Header())
		sb.WriteByte('\n')
		for _, e := range h.Edits {
			sb.WriteString(e.Op.String())
			sb.WriteString(e.Text)
			sb.WriteByte('\n')
		}
	}
	return sb.String()
}

// UnifiedText is Unified(Hunks(Myers(SplitLines(a), SplitLines(b)), ctx)),
// the expression the golden fixtures pin down.
func UnifiedText(a, b string, ctx int) string {
	return Unified(Hunks(Myers(SplitLines(a), SplitLines(b)), ctx))
}
