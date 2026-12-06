// Package chunk splits a document's lines into content-defined chunks
// (the rsync/restic idea applied to lines) and identifies each chunk by
// sha256 of its text.
//
// A chunk ends after a line whose sha256 first byte satisfies
// b&(AvgLines-1) == 0 (expected AvgLines lines per chunk), bounded by
// MinLines and MaxLines. Because boundaries depend only on line content,
// editing one line changes only the chunk(s) around it, and every other
// chunk keeps its id and can be shared between versions.
//
// Spike 5 (SPIKES.md) measured why chunks store text as one string and
// per-line origins as a packed string: each separate object costs ~2 KB
// and each stored pointer ~290 bytes of storage deposit.
package chunk

import (
	"crypto/sha256"
	"encoding/hex"
	"strings"
)

const (
	AvgLines = 8  // power of two
	MinLines = 2  // never cut before this many lines (unless EOF)
	MaxLines = 32 // always cut at this many lines
	IDSize   = 32 // bytes in a chunk id
)

// Line is one line of a document with the sequence number of the commit
// that introduced it (used for blame).
type Line struct {
	Text   string
	Origin uint32
}

// Chunk is an immutable run of lines. ID is sha256(Text) as raw bytes in a
// string so it can be used directly as an avl key and concatenated into a
// file manifest.
type Chunk struct {
	ID     string // 32 raw bytes
	Text   string // lines joined with "\n"
	Origin string // 4 bytes (big-endian uint32) per line
	N      int    // number of lines
}

// IsBoundary reports whether a chunk may end after this line.
func IsBoundary(line string) bool {
	h := sha256.Sum256([]byte(line))
	return h[0]&(AvgLines-1) == 0
}

// Split cuts lines into chunks.
func Split(lines []Line) []*Chunk {
	var out []*Chunk
	start := 0
	for i := range lines {
		n := i - start + 1
		last := i == len(lines)-1
		if last || n >= MaxLines || (n >= MinLines && IsBoundary(lines[i].Text)) {
			out = append(out, New(lines[start:i+1]))
			start = i + 1
		}
	}
	return out
}

// New builds a chunk from lines.
func New(lines []Line) *Chunk {
	texts := make([]string, len(lines))
	ob := make([]byte, 4*len(lines))
	for i, l := range lines {
		texts[i] = l.Text
		ob[4*i] = byte(l.Origin >> 24)
		ob[4*i+1] = byte(l.Origin >> 16)
		ob[4*i+2] = byte(l.Origin >> 8)
		ob[4*i+3] = byte(l.Origin)
	}
	text := strings.Join(texts, "\n")
	return &Chunk{ID: idOf(text), Text: text, Origin: string(ob), N: len(lines)}
}

// Hash returns sha256 of the chunk text.
func Hash(c *Chunk) [32]byte {
	return sha256.Sum256([]byte(c.Text))
}

func idOf(text string) string {
	h := sha256.Sum256([]byte(text))
	return string(h[:])
}

// Lines unpacks the chunk.
func (c *Chunk) Lines() []Line {
	texts := strings.Split(c.Text, "\n")
	out := make([]Line, len(texts))
	for i, t := range texts {
		var o uint32
		if 4*i+3 < len(c.Origin) {
			o = uint32(c.Origin[4*i])<<24 | uint32(c.Origin[4*i+1])<<16 |
				uint32(c.Origin[4*i+2])<<8 | uint32(c.Origin[4*i+3])
		}
		out[i] = Line{Text: t, Origin: o}
	}
	return out
}

// Hex returns the hex form of a raw id.
func Hex(id string) string { return hex.EncodeToString([]byte(id)) }

// Manifest concatenates chunk ids; a file version is stored as this string
// (32 bytes per chunk, no pointers).
func Manifest(cs []*Chunk) string {
	var sb strings.Builder
	for _, c := range cs {
		sb.WriteString(c.ID)
	}
	return sb.String()
}

// IDs splits a manifest back into chunk ids.
func IDs(manifest string) []string {
	n := len(manifest) / IDSize
	out := make([]string, n)
	for i := 0; i < n; i++ {
		out[i] = manifest[i*IDSize : (i+1)*IDSize]
	}
	return out
}

// FromStrings wraps plain lines with a single origin.
func FromStrings(lines []string, origin uint32) []Line {
	out := make([]Line, len(lines))
	for i, l := range lines {
		out[i] = Line{Text: l, Origin: origin}
	}
	return out
}

// Texts drops origins.
func Texts(lines []Line) []string {
	out := make([]string, len(lines))
	for i, l := range lines {
		out[i] = l.Text
	}
	return out
}
