package diff

import (
	"go/ast"
	"go/parser"
	"go/token"
	"path/filepath"
	"strconv"
	"testing"
)

// goldenFile is the Gno test file holding the shared fixtures. The Gno
// package checks them with `gno test ./p/redline/diff`; this test checks
// the Go port against the very same literals.
var goldenFile = filepath.Join("..", "..", "..", "..", "p", "redline", "diff", "golden_test.gno")

type goldenCase struct{ name, a, b, want string }

// loadGolden parses golden_test.gno (Gno syntax is Go syntax here) and
// returns the elements of `var goldenCases = []struct{...}{...}`.
func loadGolden(t *testing.T) []goldenCase {
	t.Helper()
	f, err := parser.ParseFile(token.NewFileSet(), goldenFile, nil, 0)
	if err != nil {
		t.Fatalf("parse %s: %v", goldenFile, err)
	}
	var lit *ast.CompositeLit
	ast.Inspect(f, func(n ast.Node) bool {
		vs, ok := n.(*ast.ValueSpec)
		if !ok || len(vs.Names) != 1 || vs.Names[0].Name != "goldenCases" || len(vs.Values) != 1 {
			return true
		}
		lit, _ = vs.Values[0].(*ast.CompositeLit)
		return false
	})
	if lit == nil {
		t.Fatalf("%s: no composite literal for goldenCases", goldenFile)
	}
	var out []goldenCase
	for i, el := range lit.Elts {
		cl, ok := el.(*ast.CompositeLit)
		if !ok || len(cl.Elts) != 4 {
			t.Fatalf("goldenCases[%d]: want a {name, a, b, want} literal", i)
		}
		var s [4]string
		for j, e := range cl.Elts {
			bl, ok := e.(*ast.BasicLit)
			if !ok || bl.Kind != token.STRING {
				t.Fatalf("goldenCases[%d] field %d: not a string literal", i, j)
			}
			v, err := strconv.Unquote(bl.Value)
			if err != nil {
				t.Fatalf("goldenCases[%d] field %d: %v", i, j, err)
			}
			s[j] = v
		}
		out = append(out, goldenCase{s[0], s[1], s[2], s[3]})
	}
	return out
}

func TestGoldenAgainstGno(t *testing.T) {
	cases := loadGolden(t)
	if len(cases) < 8 {
		t.Fatalf("only %d golden cases", len(cases))
	}
	for _, c := range cases {
		got := Unified(Hunks(Myers(SplitLines(c.a), SplitLines(c.b)), 3))
		if got != c.want {
			t.Errorf("%s:\ngot  %q\nwant %q", c.name, got, c.want)
		}
	}
	t.Logf("%d golden cases from %s", len(cases), goldenFile)
}
