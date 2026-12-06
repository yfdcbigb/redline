// Package push decides how to send a local file to a Redline branch:
// nothing, one Patch call (a single contiguous changed region), or a
// whole-file Commit, and renders the gnokey command for it.
package push

import (
	"fmt"
	"strconv"
	"strings"

	"redline/internal/diff"
)

// Realm limits, mirrored from r/redline/v0/redline.gno.
const (
	MaxFileBytes = 64 * 1024
	MaxFileLines = 1000
	MaxLineBytes = 2000
	MaxMsgBytes  = 200
	MaxPathBytes = 96
)

// Modes accepted by -mode.
const (
	ModeAuto   = "auto"
	ModePatch  = "patch"
	ModeCommit = "commit"
)

// Normalize is the realm's normalize: CR-LF and lone CR become LF
// (chain/markdown.NormalizeBreaks) and non-empty content ends with "\n".
func Normalize(s string) string {
	if strings.IndexByte(s, '\r') >= 0 {
		b := make([]byte, 0, len(s))
		for i := 0; i < len(s); i++ {
			if s[i] == '\r' {
				b = append(b, '\n')
				if i+1 < len(s) && s[i+1] == '\n' {
					i++
				}
				continue
			}
			b = append(b, s[i])
		}
		s = string(b)
	}
	if s != "" && s[len(s)-1] != '\n' {
		s += "\n"
	}
	return s
}

// Plan is the decision for one push.
type Plan struct {
	Func    string // "" (no changes), "Patch" or "Commit"
	From    int    // Patch: first old line replaced (1-based)
	To      int    // Patch: last old line replaced (inclusive); From-1 = pure insert
	Text    string // Patch: replacement lines (normalized, "" = delete)
	Content string // Commit: whole normalized file

	NewFile    bool
	Ins, Del   int
	Hunks      int // hunks with 0 lines of context (= separate changed regions)
	OldLines   int
	NewLines   int
	Reason     string
	Unified    string // unified diff (3 lines of context) old -> new
	OldContent string
}

// MakePlan compares the chain's content (old, exists=false when the file
// is not on the branch yet) with the local content (already normalized).
func MakePlan(old string, exists bool, local string, mode string) (Plan, error) {
	switch mode {
	case ModeAuto, ModePatch, ModeCommit:
	default:
		return Plan{}, fmt.Errorf("unknown -mode %q (want auto, patch or commit)", mode)
	}
	a, b := diff.SplitLines(old), diff.SplitLines(local)
	edits := diff.Myers(a, b)
	ins, del := diff.Stats(edits)
	h0 := diff.Hunks(edits, 0)
	p := Plan{NewFile: !exists, Ins: ins, Del: del, Hunks: len(h0), OldLines: len(a), NewLines: len(b),
		Unified: diff.Unified(diff.Hunks(edits, 3)), OldContent: old}

	if exists && old == local {
		p.Reason = "local file equals the branch head"
		return p, nil
	}
	if !exists {
		if mode == ModePatch {
			return p, fmt.Errorf("-mode patch: %s", "the file does not exist on the branch yet; use -mode auto or commit")
		}
		p.Func, p.Content = "Commit", local
		p.Reason = "new file: Commit with the whole content"
		return p, nil
	}
	if mode == ModeCommit {
		p.Func, p.Content = "Commit", local
		p.Reason = "forced by -mode commit"
		return p, nil
	}
	if mode == ModeAuto && len(h0) != 1 {
		p.Func, p.Content = "Commit", local
		p.Reason = strconv.Itoa(len(h0)) + " separate changed regions: one Patch cannot express them, Commit the whole file"
		return p, nil
	}
	// One Patch spanning the first to the last changed old line. In auto
	// mode there is exactly one region; -mode patch also covers the
	// unchanged lines between regions.
	first, last := h0[0], h0[len(h0)-1]
	aEnd := last.AStart + last.ALen // exclusive, 0-based
	bEnd := last.BStart + last.BLen
	p.Func = "Patch"
	p.From = first.AStart + 1
	p.To = aEnd
	p.Text = diff.JoinLines(b[first.BStart:bEnd])
	if got := ApplyPatch(old, p.From, p.To, p.Text); got != local {
		return p, fmt.Errorf("internal error: patch %d..%d does not reproduce the local file", p.From, p.To)
	}
	switch {
	case len(h0) > 1:
		p.Reason = "forced by -mode patch: one range spans " + strconv.Itoa(len(h0)) + " regions"
	case p.To < p.From:
		p.Reason = "single contiguous region: pure insertion of " + plural(bEnd-first.BStart, "line") +
			" before old line " + strconv.Itoa(p.From)
	case p.Text == "":
		p.Reason = "single contiguous region: delete old lines " + strconv.Itoa(p.From) + ".." + strconv.Itoa(p.To)
	default:
		p.Reason = "single contiguous region: old lines " + strconv.Itoa(p.From) + ".." + strconv.Itoa(p.To) +
			" -> " + plural(bEnd-first.BStart, "new line")
	}
	return p, nil
}

// ApplyPatch is what the realm's Patch does to a file's content: replace
// old lines from..to (1-based, inclusive) with the normalized text.
func ApplyPatch(old string, from, to int, text string) string {
	a := diff.SplitLines(old)
	if from < 1 || from > len(a)+1 || to < from-1 || to > len(a) {
		return "\x00out of range"
	}
	out := append([]string{}, a[:from-1]...)
	out = append(out, diff.SplitLines(Normalize(text))...)
	out = append(out, a[to:]...)
	return diff.JoinLines(out)
}

func plural(n int, w string) string {
	if n == 1 {
		return "1 " + w
	}
	return strconv.Itoa(n) + " " + w + "s"
}

// Summary is a short human description of the plan.
func (p Plan) Summary() string {
	if p.Func == "" {
		return "no changes (" + p.Reason + ")"
	}
	s := fmt.Sprintf("+%d -%d lines, %s (0 context), %d -> %d lines; mode %s: %s",
		p.Ins, p.Del, plural(p.Hunks, "hunk"), p.OldLines, p.NewLines, p.Func, p.Reason)
	return s
}

// Args are the -args values of the gnokey call, in realm parameter order.
func (p Plan) Args(repo, branch, path, parent, msg string) []string {
	switch p.Func {
	case "Patch":
		return []string{repo, branch, path, strconv.Itoa(p.From), strconv.Itoa(p.To), p.Text, parent, msg}
	case "Commit":
		return []string{repo, branch, path, p.Content, parent, msg}
	}
	return nil
}

// Validate checks the realm's limits client-side so a doomed tx is not sent.
func Validate(path, content, msg string) error {
	if !ValidPath(path) {
		return fmt.Errorf("invalid repo path %q: [A-Za-z0-9._/-], no leading/trailing '/', no '..' or '//', max %d bytes", path, MaxPathBytes)
	}
	if len(content) > MaxFileBytes {
		return fmt.Errorf("file is %d bytes, the realm accepts at most %d", len(content), MaxFileBytes)
	}
	lines := diff.SplitLines(content)
	if len(lines) > MaxFileLines {
		return fmt.Errorf("file has %d lines, the realm accepts at most %d", len(lines), MaxFileLines)
	}
	for i, l := range lines {
		if len(l) > MaxLineBytes {
			return fmt.Errorf("line %d is %d bytes, the realm accepts at most %d", i+1, len(l), MaxLineBytes)
		}
	}
	if len(msg) > MaxMsgBytes {
		return fmt.Errorf("message is %d bytes, the realm accepts at most %d", len(msg), MaxMsgBytes)
	}
	return nil
}

// ValidPath mirrors the realm's validPath.
func ValidPath(p string) bool {
	if len(p) == 0 || len(p) > MaxPathBytes || p[0] == '/' || p[len(p)-1] == '/' ||
		strings.Contains(p, "..") || strings.Contains(p, "//") {
		return false
	}
	for i := 0; i < len(p); i++ {
		c := p[i]
		if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') ||
			c == '.' || c == '-' || c == '_' || c == '/') {
			return false
		}
	}
	return true
}

// TxOptions are the gnokey flags besides the call itself.
type TxOptions struct {
	Realm, Remote, Home, Key, ChainID, GasFee, GasWanted string
}

// GnokeyArgs is the argv (without the program name) of
// `gnokey maketx call ...` for fn with the given -args values.
func GnokeyArgs(o TxOptions, fn string, args []string, passwordStdin bool) []string {
	argv := []string{"maketx", "call", "-pkgpath", o.Realm, "-func", fn}
	for _, a := range args {
		argv = append(argv, "-args", a)
	}
	argv = append(argv, "-gas-fee", o.GasFee, "-gas-wanted", o.GasWanted, "-chainid", o.ChainID,
		"-remote", o.Remote)
	if o.Home != "" {
		argv = append(argv, "-home", o.Home)
	}
	if passwordStdin {
		argv = append(argv, "-insecure-password-stdin")
	}
	argv = append(argv, "-broadcast", o.Key)
	return argv
}

// ShellCommand renders argv as one bash command line.
func ShellCommand(prog string, argv []string) string {
	var sb strings.Builder
	sb.WriteString(ShellQuote(prog))
	for _, a := range argv {
		sb.WriteByte(' ')
		sb.WriteString(ShellQuote(a))
	}
	return sb.String()
}

// ShellQuote quotes s for bash: bare when it only has safe characters,
// '...' when it has no single quote or control character, otherwise
// ANSI-C $'...' with \\, \', \n, \t, \r and \xHH escapes.
func ShellQuote(s string) string {
	if s == "" {
		return "''"
	}
	safe, plain := true, true
	for i := 0; i < len(s); i++ {
		c := s[i]
		if !isSafe(c) {
			safe = false
		}
		if c == '\'' || c < 0x20 || c == 0x7f {
			plain = false
		}
	}
	if safe {
		return s
	}
	if plain {
		return "'" + s + "'"
	}
	var sb strings.Builder
	sb.WriteString("$'")
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c == '\\':
			sb.WriteString(`\\`)
		case c == '\'':
			sb.WriteString(`\'`)
		case c == '\n':
			sb.WriteString(`\n`)
		case c == '\t':
			sb.WriteString(`\t`)
		case c == '\r':
			sb.WriteString(`\r`)
		case c < 0x20 || c == 0x7f:
			fmt.Fprintf(&sb, `\x%02x`, c)
		default:
			sb.WriteByte(c)
		}
	}
	sb.WriteByte('\'')
	return sb.String()
}

func isSafe(c byte) bool {
	return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') ||
		strings.IndexByte("_-./:@%+=,", c) >= 0
}
