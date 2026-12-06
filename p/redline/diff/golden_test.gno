package diff

import "testing"

// goldenCases pin the exact output of
// Unified(Hunks(Myers(SplitLines(a), SplitLines(b)), 3)).
// cmd/redline/internal/diff/golden_test.go parses this file with go/parser
// and checks the Go port against the same cases, so both passing means
// the off-chain CLI and the realm produce byte-identical hunks. Keep the
// fields plain string literals.
var goldenCases = []struct{ name, a, b, want string }{
	{
		"identical",
		"a\nb\nc\n",
		"a\nb\nc\n",
		"",
	},
	{
		"empty to text",
		"",
		"one\ntwo\n",
		"@@ -0,0 +1,2 @@\n+one\n+two\n",
	},
	{
		"text to empty",
		"one\ntwo\n",
		"",
		"@@ -1,2 +0,0 @@\n-one\n-two\n",
	},
	{
		"single line change",
		"line 1\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9\nline 10\n",
		"line 1\nline 2\nline 3\nline 4\nline five\nline 6\nline 7\nline 8\nline 9\nline 10\n",
		"@@ -2,7 +2,7 @@\n line 2\n line 3\n line 4\n-line 5\n+line five\n line 6\n line 7\n line 8\n",
	},
	{
		"insert at top",
		"b\nc\nd\ne\n",
		"a\nb\nc\nd\ne\n",
		"@@ -1,3 +1,4 @@\n+a\n b\n c\n d\n",
	},
	{
		"insert at end",
		"a\nb\nc\nd\ne\n",
		"a\nb\nc\nd\ne\nf\ng\n",
		"@@ -3,3 +3,5 @@\n c\n d\n e\n+f\n+g\n",
	},
	{
		"delete block",
		"line 1\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9\nline 10\nline 11\nline 12\n",
		"line 1\nline 2\nline 3\nline 8\nline 9\nline 10\nline 11\nline 12\n",
		"@@ -1,10 +1,6 @@\n line 1\n line 2\n line 3\n-line 4\n-line 5\n-line 6\n-line 7\n line 8\n line 9\n line 10\n",
	},
	{
		"multiple hunks",
		"line 1\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9\nline 10\nline 11\nline 12\nline 13\nline 14\nline 15\nline 16\nline 17\nline 18\nline 19\nline 20\n",
		"line 1\nline two\nline 3\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9\nline 10\nline 11\nline 12\nline 13\nline 14\nline 15\nline 16\nline 17\nline 18a\nline 18b\nline 19\nline 20\n",
		"@@ -1,5 +1,5 @@\n line 1\n-line 2\n+line two\n line 3\n line 4\n line 5\n@@ -15,6 +15,7 @@\n line 15\n line 16\n line 17\n-line 18\n+line 18a\n+line 18b\n line 19\n line 20\n",
	},
	{
		// gaps of 5 and 6 (= 2*ctx) equal lines merge, a gap of 7 splits
		"ctx merging",
		"line 1\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7\nline 8\nline 9\nline 10\nline 11\nline 12\nline 13\nline 14\nline 15\nline 16\nline 17\nline 18\nline 19\nline 20\nline 21\nline 22\nline 23\nline 24\nline 25\nline 26\nline 27\nline 28\nline 29\nline 30\n",
		"line 1\nline 2\nx3\nline 4\nline 5\nline 6\nline 7\nline 8\nx9\nline 10\nline 11\nline 12\nline 13\nline 14\nline 15\nx16\nline 17\nline 18\nline 19\nline 20\nline 21\nline 22\nline 23\nx24\nline 25\nline 26\nline 27\nline 28\nline 29\nline 30\n",
		"@@ -1,19 +1,19 @@\n line 1\n line 2\n-line 3\n+x3\n line 4\n line 5\n line 6\n line 7\n line 8\n-line 9\n+x9\n line 10\n line 11\n line 12\n line 13\n line 14\n line 15\n-line 16\n+x16\n line 17\n line 18\n line 19\n@@ -21,7 +21,7 @@\n line 21\n line 22\n line 23\n-line 24\n+x24\n line 25\n line 26\n line 27\n",
	},
	{
		"no final newline",
		"a\nb\nc",
		"a\nB\nc\nd",
		"@@ -1,3 +1,4 @@\n a\n-b\n+B\n c\n+d\n",
	},
	{
		// ABCABBA -> CBABAC (Myers 1986, D=5): pins the backtracking tie-breaks
		"myers paper",
		"A\nB\nC\nA\nB\nB\nA\n",
		"C\nB\nA\nB\nA\nC\n",
		"@@ -1,7 +1,6 @@\n-A\n-B\n C\n+B\n A\n B\n-B\n A\n+C\n",
	},
	{
		"unicode",
		"héllo\n世界\n🙂\n",
		"héllo\n世界!\n🙂\nnaïve\n",
		"@@ -1,3 +1,4 @@\n héllo\n-世界\n+世界!\n 🙂\n+naïve\n",
	},
}

func TestGolden(t *testing.T) {
	for _, c := range goldenCases {
		got := Unified(Hunks(Myers(SplitLines(c.a), SplitLines(c.b)), 3))
		if got != c.want {
			t.Errorf("%s:\ngot  %q\nwant %q", c.name, got, c.want)
		}
	}
}
