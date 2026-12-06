package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestComparePackages(t *testing.T) {
	a := map[string]string{
		"gnomod.toml": "module = \"x/v1\"\n",
		"same.gno":    "package x\n",
		"old.gno":     "package x\n\nfunc Old() {}\n",
		"eol.gno":     "package x",
	}
	b := map[string]string{
		"gnomod.toml": "module = \"x/v2\"\n",
		"same.gno":    "package x\n",
		"new.gno":     "package x\n",
		"eol.gno":     "package x\n",
	}
	diffs, sum := comparePackages(a, b, 3)
	var got []string
	for _, d := range diffs {
		got = append(got, fmt.Sprintf("%s:%s:+%d-%d", d.Name, d.Status, d.Ins, d.Del))
	}
	want := "eol.gno:changed:+0-0 gnomod.toml:changed:+1-1 new.gno:added:+1-0 old.gno:removed:+0-3 same.gno:unchanged:+0-0"
	if strings.Join(got, " ") != want {
		t.Errorf("pairing\ngot  %s\nwant %s", strings.Join(got, " "), want)
	}
	if s := sum.String(); s != "5 files: 1 added, 1 removed, 2 changed, 1 unchanged; +2 -4 lines" {
		t.Errorf("summary %q", s)
	}
	if !diffs[0].EOLOnly {
		t.Error("eol.gno should be flagged EOLOnly")
	}
}

func TestRenderPkgDiff(t *testing.T) {
	a := map[string]string{"a.gno": "package x\n\nfunc A() {}\n", "gone.gno": "package x\n"}
	b := map[string]string{"a.gno": "package x\n\nfunc A() int { return 1 }\n", "new.gno": "package x\n"}
	diffs, sum := comparePackages(a, b, 3)
	var out bytes.Buffer
	renderPkgDiff(&out, "gno.land/p/x/v1", "gno.land/p/x/v2", diffs, sum, false)
	want := `--- gno.land/p/x/v1/a.gno
+++ gno.land/p/x/v2/a.gno
@@ -1,3 +1,3 @@
 package x
` + " " + `
-func A() {}
+func A() int { return 1 }
--- gno.land/p/x/v1/gone.gno
+++ /dev/null
@@ -1,1 +0,0 @@
-package x
--- /dev/null
+++ gno.land/p/x/v2/new.gno
@@ -0,0 +1,1 @@
+package x
3 files: 1 added, 1 removed, 1 changed, 0 unchanged; +2 -2 lines
`
	if out.String() != want {
		t.Errorf("render\ngot:\n%s\nwant:\n%s", out.String(), want)
	}
	out.Reset()
	renderPkgDiff(&out, "p1", "p2", diffs, sum, true)
	wantStat := " changed   a.gno  +1 -1\n removed   gone.gno  +0 -1\n added     new.gno  +1 -0\n" +
		"3 files: 1 added, 1 removed, 1 changed, 0 unchanged; +2 -2 lines\n"
	if out.String() != wantStat {
		t.Errorf("stat\ngot:\n%q\nwant:\n%q", out.String(), wantStat)
	}
}

// fakeChain serves vm/qfile for the packages under testdata/pkgs, the
// way a node does (file list joined by "\n", raw bodies).
func fakeChain(t *testing.T, pkgs map[string]string) *httptest.Server {
	return httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var req struct {
			Params struct{ Path, Data string } `json:"params"`
		}
		body, _ := io.ReadAll(r.Body)
		if err := json.Unmarshal(body, &req); err != nil || req.Params.Path != "vm/qfile" {
			http.Error(w, "bad request", 400)
			return
		}
		raw, _ := base64.StdEncoding.DecodeString(req.Params.Data)
		arg := string(raw)
		answer, errMsg := "", ""
		if dir, ok := pkgs[arg]; ok {
			ents, _ := os.ReadDir(dir)
			var names []string
			for _, e := range ents {
				names = append(names, e.Name())
			}
			answer = strings.Join(names, "\n")
		} else if i := strings.LastIndex(arg, "/"); i > 0 && pkgs[arg[:i]] != "" {
			b, err := os.ReadFile(filepath.Join(pkgs[arg[:i]], arg[i+1:]))
			if err != nil {
				errMsg = "file is not available"
			}
			answer = string(b)
		} else {
			errMsg = fmt.Sprintf("package %q is not available", arg)
		}
		if errMsg != "" {
			fmt.Fprintf(w, `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":{"@type":"/abci.StringError","value":%q},"Data":null}}}}`, errMsg)
			return
		}
		fmt.Fprintf(w, `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":null,"Data":%q}}}}`,
			base64.StdEncoding.EncodeToString([]byte(answer)))
	}))
}

func TestPkgdiffCommand(t *testing.T) {
	const v1, v2 = "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/hello/v1", "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/hello/v2"
	srv := fakeChain(t, map[string]string{
		v1: filepath.Join("testdata", "pkgs", "v1"),
		v2: filepath.Join("testdata", "pkgs", "v2"),
	})
	defer srv.Close()
	var out, errb bytes.Buffer
	if code := run([]string{"pkgdiff", "-remote", srv.URL, v1, v2}, &out, &errb); code != 0 {
		t.Fatalf("exit %d: %s", code, errb.String())
	}
	s := out.String()
	for _, want := range []string{
		"--- /dev/null\n+++ " + v2 + "/format.gno\n",
		"--- " + v1 + "/gnomod.toml\n+++ " + v2 + "/gnomod.toml\n",
		"--- " + v1 + "/legacy.gno\n+++ /dev/null\n",
		"-\t\tname = \"world\"\n+\t\tname = \"everyone\"\n",
		"5 files: 1 added, 1 removed, 2 changed, 1 unchanged;",
	} {
		if !strings.Contains(s, want) {
			t.Errorf("output lacks %q\n%s", want, s)
		}
	}
	if strings.Contains(s, "doc.gno") {
		t.Error("unchanged doc.gno printed")
	}
	errb.Reset()
	if code := run([]string{"pkgdiff", "-remote", srv.URL, v1, "gno.land/p/nope"}, &out, &errb); code != 1 ||
		!strings.Contains(errb.String(), `package "gno.land/p/nope" is not available`) {
		t.Errorf("missing package: exit %d, %q", code, errb.String())
	}
}

func TestPkgdiffHelpMentionsIssue(t *testing.T) {
	var out, errb bytes.Buffer
	if code := run([]string{"pkgdiff", "-h"}, &out, &errb); code != 0 {
		t.Fatalf("exit %d", code)
	}
	if !strings.Contains(errb.String(), "#6455") || !strings.Contains(errb.String(), "https://github.com/gnolang/gno/issues/6455") {
		t.Error("help does not reference gnolang/gno#6455")
	}
}
