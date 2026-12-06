package push

import (
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
)

func numbered(n int, edit map[int]string) string {
	var sb strings.Builder
	for i := 1; i <= n; i++ {
		if t, ok := edit[i]; ok {
			sb.WriteString(t)
		} else {
			sb.WriteString("Article " + strconv.Itoa(i) + ".\n")
		}
	}
	return sb.String()
}

func TestNormalize(t *testing.T) {
	cases := []struct{ in, want string }{
		{"", ""},
		{"a", "a\n"},
		{"a\n", "a\n"},
		{"a\r\nb\r\n", "a\nb\n"},
		{"a\rb", "a\nb\n"},
		{"a\r\r\nb", "a\n\nb\n"},
		{"\r", "\n"},
		{"\n\n", "\n\n"},
	}
	for _, c := range cases {
		if got := Normalize(c.in); got != c.want {
			t.Errorf("Normalize(%q) = %q, want %q", c.in, got, c.want)
		}
	}
}

func TestPlan(t *testing.T) {
	base := numbered(120, nil)
	big := map[int]string{}
	for i := 30; i <= 45; i++ { // 16 contiguous lines, more than the 10-row form
		big[i] = "Article " + strconv.Itoa(i) + ". Rewritten.\n"
	}
	cases := []struct {
		name          string
		old           string
		exists        bool
		local         string
		mode          string
		fn            string
		from, to      int
		text          string
		ins, del, hks int
	}{
		{name: "identical", old: base, exists: true, local: base, mode: ModeAuto},
		{name: "empty branch", old: "", exists: false, local: base, mode: ModeAuto, fn: "Commit", ins: 120},
		{name: "single line", old: base, exists: true, local: numbered(120, map[int]string{4: "Article 4. Amended.\n"}),
			mode: ModeAuto, fn: "Patch", from: 4, to: 4, text: "Article 4. Amended.\n", ins: 1, del: 1, hks: 1},
		{name: "16-line block", old: base, exists: true, local: numbered(120, big), mode: ModeAuto, fn: "Patch",
			from: 30, to: 45, ins: 16, del: 16, hks: 1},
		{name: "insert at top", old: base, exists: true, local: "Preamble.\n" + base, mode: ModeAuto, fn: "Patch",
			from: 1, to: 0, text: "Preamble.\n", ins: 1, hks: 1},
		{name: "insert at end", old: base, exists: true, local: base + "Signed.\nDated.\n", mode: ModeAuto, fn: "Patch",
			from: 121, to: 120, text: "Signed.\nDated.\n", ins: 2, hks: 1},
		{name: "insert in middle", old: base, exists: true, local: numbered(120, map[int]string{60: "Article 60.\nArticle 60a.\n"}),
			mode: ModeAuto, fn: "Patch", from: 61, to: 60, text: "Article 60a.\n", ins: 1, hks: 1},
		{name: "delete block", old: base, exists: true, local: numbered(120, map[int]string{10: "", 11: "", 12: ""}),
			mode: ModeAuto, fn: "Patch", from: 10, to: 12, text: "", del: 3, hks: 1},
		{name: "delete last line", old: base, exists: true, local: numbered(119, nil), mode: ModeAuto, fn: "Patch",
			from: 120, to: 120, text: "", del: 1, hks: 1},
		{name: "delete everything", old: "a\nb\n", exists: true, local: "", mode: ModeAuto, fn: "Patch",
			from: 1, to: 2, text: "", del: 2, hks: 1},
		{name: "empty line inserted", old: "a\nb\n", exists: true, local: "a\n\nb\n", mode: ModeAuto, fn: "Patch",
			from: 2, to: 1, text: "\n", ins: 1, hks: 1},
		{name: "two regions", old: base, exists: true,
			local: numbered(120, map[int]string{4: "Article 4. Amended.\n", 100: "Article 100. Amended.\n"}),
			mode:  ModeAuto, fn: "Commit", ins: 2, del: 2, hks: 2},
		{name: "two regions forced patch", old: base, exists: true,
			local: numbered(120, map[int]string{4: "Article 4. Amended.\n", 6: "Article 6. Amended.\n"}),
			mode:  ModePatch, fn: "Patch", from: 4, to: 6,
			text: "Article 4. Amended.\nArticle 5.\nArticle 6. Amended.\n", ins: 2, del: 2, hks: 2},
		{name: "forced commit", old: base, exists: true, local: numbered(120, map[int]string{4: "x\n"}),
			mode: ModeCommit, fn: "Commit", ins: 1, del: 1, hks: 1},
		{name: "new file on branch", old: "", exists: false, local: "hello\n", mode: ModeAuto, fn: "Commit", ins: 1},
	}
	for _, c := range cases {
		p, err := MakePlan(c.old, c.exists, c.local, c.mode)
		if err != nil {
			t.Errorf("%s: %v", c.name, err)
			continue
		}
		if p.Func != c.fn {
			t.Errorf("%s: func %q want %q (%s)", c.name, p.Func, c.fn, p.Reason)
			continue
		}
		if p.Ins != c.ins || p.Del != c.del || (c.hks != 0 && p.Hunks != c.hks) {
			t.Errorf("%s: +%d -%d %d hunks, want +%d -%d %d", c.name, p.Ins, p.Del, p.Hunks, c.ins, c.del, c.hks)
		}
		switch p.Func {
		case "Patch":
			if p.From != c.from || p.To != c.to {
				t.Errorf("%s: range %d..%d want %d..%d", c.name, p.From, p.To, c.from, c.to)
			}
			if c.text != "" || c.name == "delete block" {
				if p.Text != c.text {
					t.Errorf("%s: text %q want %q", c.name, p.Text, c.text)
				}
			}
			if got := ApplyPatch(c.old, p.From, p.To, p.Text); got != c.local {
				t.Errorf("%s: patch does not rebuild the local file", c.name)
			}
			if a := p.Args("r", "main", "f", "parent", "m"); len(a) != 8 || a[3] != strconv.Itoa(p.From) || a[4] != strconv.Itoa(p.To) {
				t.Errorf("%s: args %q", c.name, a)
			}
		case "Commit":
			if p.Content != c.local {
				t.Errorf("%s: commit content differs from local", c.name)
			}
			if a := p.Args("r", "main", "f", "parent", "m"); len(a) != 6 || a[3] != c.local || a[4] != "parent" {
				t.Errorf("%s: args %q", c.name, a)
			}
		}
	}
}

func TestPlanErrors(t *testing.T) {
	if _, err := MakePlan("", false, "x\n", ModePatch); err == nil {
		t.Error("patch on a missing file should fail")
	}
	if _, err := MakePlan("a\n", true, "b\n", "fast"); err == nil {
		t.Error("unknown mode should fail")
	}
}

// Every single-region edit of a random file must become a Patch that
// the realm's line replacement turns into exactly the local file.
func TestPlanRandomPatches(t *testing.T) {
	s := uint64(7)
	next := func(n int) int {
		s = s*6364136223846793005 + 1442695040888963407
		return int((s >> 33) % uint64(n))
	}
	for it := 0; it < 500; it++ {
		n := next(30)
		a := make([]string, n)
		for i := range a {
			a[i] = "l" + strconv.Itoa(next(6))
		}
		from := next(n + 1) // 0-based start of replaced region
		cnt := next(n - from + 1)
		var repl []string
		for i := next(12); i > 0; i-- {
			repl = append(repl, "new"+strconv.Itoa(next(4)))
		}
		b := append(append(append([]string{}, a[:from]...), repl...), a[from+cnt:]...)
		old, local := join(a), join(b)
		for _, mode := range []string{ModeAuto, ModePatch} {
			p, err := MakePlan(old, true, local, mode)
			if err != nil {
				t.Fatalf("iter %d: %v", it, err)
			}
			if old == local {
				if p.Func != "" {
					t.Fatalf("iter %d: identical but %s", it, p.Func)
				}
				continue
			}
			if p.Func == "Patch" && ApplyPatch(old, p.From, p.To, p.Text) != local {
				t.Fatalf("iter %d: patch %d..%d wrong", it, p.From, p.To)
			}
			if mode == ModePatch && p.Func != "Patch" {
				t.Fatalf("iter %d: -mode patch gave %s", it, p.Func)
			}
			if p.Func == "Commit" && p.Hunks < 2 {
				t.Fatalf("iter %d: auto chose Commit for %d hunk", it, p.Hunks)
			}
		}
	}
}

func join(l []string) string {
	if len(l) == 0 {
		return ""
	}
	return strings.Join(l, "\n") + "\n"
}

func TestShellQuote(t *testing.T) {
	cases := []struct{ in, want string }{
		{"", "''"},
		{"main", "main"},
		{"g1jg8/charter", "g1jg8/charter"},
		{"3000000ugnot", "3000000ugnot"},
		{"two words", "'two words'"},
		{`C:\Users\x\gnohome`, `'C:\Users\x\gnohome'`},
		{"a\nb\n", `$'a\nb\n'`},
		{"it's", `$'it\'s'`},
		{"tab\there", `$'tab\there'`},
		{`back\slash` + "\n", `$'back\\slash\n'`},
		{"bell\x07", `$'bell\x07'`},
		{"$HOME `x`", "'$HOME `x`'"},
		{"héllo\n", "$'héllo\\n'"},
	}
	for _, c := range cases {
		if got := ShellQuote(c.in); got != c.want {
			t.Errorf("ShellQuote(%q) = %s, want %s", c.in, got, c.want)
		}
	}
}

// If bash is available, check that bash reads every quoted word back
// byte for byte.
func TestShellQuoteBash(t *testing.T) {
	bash, err := exec.LookPath("bash")
	if err != nil {
		t.Skip("bash not on PATH")
	}
	words := []string{"", "plain", "a b", "a\nb\n", "it's \"quoted\"", `\n literal`, "tab\tcr\r", "x\x01\x1fy\x7f",
		"$(echo no) `no` $HOME !x", "héllo 世界\n", "Article 4.\n\nArticle 5's text\\\n"}
	dir := t.TempDir()
	for i, w := range words {
		// a script file, not `bash -c`: on Windows the -c argument goes
		// through the MSYS command-line parser, which eats backslashes
		script := filepath.Join(dir, "q"+strconv.Itoa(i)+".sh")
		if err := os.WriteFile(script, []byte("printf '%s' "+ShellQuote(w)+"\n"), 0o644); err != nil {
			t.Fatal(err)
		}
		out, err := exec.Command(bash, script).Output()
		if err != nil {
			t.Fatalf("bash on %q: %v", w, err)
		}
		if string(out) != w {
			t.Errorf("bash read %q back as %q (quoted %s)", w, out, ShellQuote(w))
		}
	}
}

func TestGnokeyArgs(t *testing.T) {
	o := TxOptions{Realm: "gno.land/r/x/redline/v0", Remote: "127.0.0.1:26657", Home: `C:\h`, Key: "devtest",
		ChainID: "dev", GasFee: "3000000ugnot", GasWanted: "3000000000"}
	p, _ := MakePlan("a\nb\nc\n", true, "a\nB\nc\n", ModeAuto)
	argv := GnokeyArgs(o, p.Func, p.Args("g1x/charter", "main", "doc.md", "abc", "fix b"), false)
	got := ShellCommand("gnokey", argv)
	want := `gnokey maketx call -pkgpath gno.land/r/x/redline/v0 -func Patch -args g1x/charter -args main -args doc.md ` +
		`-args 2 -args 2 -args $'B\n' -args abc -args 'fix b' -gas-fee 3000000ugnot -gas-wanted 3000000000 ` +
		`-chainid dev -remote 127.0.0.1:26657 -home 'C:\h' -broadcast devtest`
	if got != want {
		t.Errorf("command\ngot  %s\nwant %s", got, want)
	}
	argv = GnokeyArgs(o, "Commit", []string{"r"}, true)
	if argv[len(argv)-3] != "-insecure-password-stdin" || argv[len(argv)-1] != "devtest" {
		t.Errorf("password-stdin argv: %q", argv)
	}
}

func TestValidate(t *testing.T) {
	if err := Validate("CHARTER.md", "a\n", "m"); err != nil {
		t.Error(err)
	}
	for _, p := range []string{"", "/a", "a/", "a//b", "../a", "a b", "é.md"} {
		if Validate(p, "a\n", "m") == nil {
			t.Errorf("path %q accepted", p)
		}
	}
	if Validate("a", strings.Repeat("x", 2001)+"\n", "m") == nil {
		t.Error("long line accepted")
	}
	if Validate("a", strings.Repeat("x\n", 1001), "m") == nil {
		t.Error("1001 lines accepted")
	}
	if Validate("a", "x\n", strings.Repeat("m", 201)) == nil {
		t.Error("long message accepted")
	}
}
