// Package store2 measures the storage deposit of index layouts (Phase 2,
// SPIKES.md "Phase 2 optimization"). Every Put inserts one key (33 bytes)
// with a value of `size` bytes into one layout.
package store2

import (
	"crypto/sha256"
	"strconv"
	"strings"

	"gno.land/p/nt/avl/v0"
)

type bucketed struct {
	b [16]map[string]string
}

type holder struct {
	m map[string]string
}

var (
	tr   avl.Tree          // avl, string values
	m    map[string]string // one flat map
	bk   = &bucketed{}     // 16 lazily created maps
	hd   = &holder{m: map[string]string{}}
	strs []string // slice of strings
	seq  int
)

func key(i int) string {
	h := sha256.Sum256([]byte(strconv.Itoa(i)))
	return "k" + string(h[:])
}

func val(size int) string { return strings.Repeat("x", size) }

func put(kind string, k, v string) {
	switch kind {
	case "avl":
		tr.Set(k, v)
	case "map":
		if m == nil {
			m = map[string]string{}
		}
		m[k] = v
	case "bucket":
		i := int(k[1] & 15)
		if bk.b[i] == nil {
			bk.b[i] = map[string]string{}
		}
		bk.b[i][k] = v
	case "holder":
		hd.m[k] = v
	case "slice":
		strs = append(strs, v)
	default:
		panic("kind")
	}
}

// Fill inserts n entries of `size` bytes.
func Fill(cur realm, kind string, n, size int) {
	v := val(size)
	for i := 0; i < n; i++ {
		seq++
		put(kind, key(seq), v)
	}
}

// Put inserts one entry of `size` bytes.
func Put(cur realm, kind string, size int) {
	seq++
	put(kind, key(seq), val(size))
}

func Render(string) string { return strconv.Itoa(seq) }
