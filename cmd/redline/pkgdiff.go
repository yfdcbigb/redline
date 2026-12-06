package main

import (
	"errors"
	"flag"
	"fmt"
	"io"
	"sort"
	"strings"

	"redline/internal/diff"
	"redline/internal/rpc"
)

const pkgdiffHelp = `USAGE
  redline pkgdiff [-remote <rpc>] [-ctx N] [-stat] <pkgpathA> <pkgpathB>

Unified line diff between two packages deployed on a gno.land chain, for
example two versions .../foo/v0 and .../foo/v1. For the motivation, see
gnolang/gno issue #6455: https://github.com/gnolang/gno/issues/6455

Each package's file list comes from the vm/qfile ABCI query (data =
pkgpath) and each file from vm/qfile (data = pkgpath/filename). Files are
paired by name; a file present on one side only is diffed against the
empty file (its other header is /dev/null). Output: per changed file
"--- <pkgA>/<file>" / "+++ <pkgB>/<file>" and the hunks (the Myers diff of
the Redline realm, ported to Go), then one summary line. Read-only: no
transaction is ever sent.

-remote accepts host:port or a full URL, e.g.
  https://rpc.onyx.testnets.gno.land:443

FLAGS
`

func runPkgdiff(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("pkgdiff", flag.ContinueOnError)
	fs.SetOutput(stderr)
	fs.Usage = func() {
		fmt.Fprint(stderr, pkgdiffHelp)
		fs.PrintDefaults()
	}
	remote := fs.String("remote", "127.0.0.1:26657", "node RPC, host:port or http(s) URL")
	ctx := fs.Int("ctx", 3, "lines of context")
	stat := fs.Bool("stat", false, "print only per-file counts and the summary")
	if err := fs.Parse(args); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			return 0
		}
		return 2
	}
	if fs.NArg() != 2 {
		fmt.Fprintln(stderr, "redline pkgdiff: need <pkgpathA> <pkgpathB>")
		fs.Usage()
		return 2
	}
	pkgA, pkgB := strings.TrimRight(fs.Arg(0), "/"), strings.TrimRight(fs.Arg(1), "/")
	c := rpc.New(*remote)
	filesA, err := fetchPackage(c, pkgA)
	if err != nil {
		fmt.Fprintln(stderr, "redline pkgdiff:", err)
		return 1
	}
	filesB, err := fetchPackage(c, pkgB)
	if err != nil {
		fmt.Fprintln(stderr, "redline pkgdiff:", err)
		return 1
	}
	diffs, sum := comparePackages(filesA, filesB, *ctx)
	renderPkgDiff(stdout, pkgA, pkgB, diffs, sum, *stat)
	return 0
}

// fetchPackage returns file name -> body for every file of pkg.
func fetchPackage(c *rpc.Client, pkg string) (map[string]string, error) {
	names, err := c.PackageFiles(pkg)
	if err != nil {
		return nil, fmt.Errorf("list %s: %w", pkg, err)
	}
	if len(names) == 0 {
		return nil, fmt.Errorf("list %s: no files", pkg)
	}
	out := make(map[string]string, len(names))
	for _, n := range names {
		body, err := c.QFile(pkg + "/" + n)
		if err != nil {
			return nil, fmt.Errorf("read %s/%s: %w", pkg, n, err)
		}
		out[n] = body
	}
	return out, nil
}

// File statuses.
const (
	statAdded     = "added"
	statRemoved   = "removed"
	statChanged   = "changed"
	statUnchanged = "unchanged"
)

type fileDiff struct {
	Name     string
	Status   string
	Ins, Del int
	Body     string // unified hunks
	EOLOnly  bool   // bytes differ but the lines are equal (final newline)
}

type pkgSummary struct {
	Added, Removed, Changed, Unchanged int
	Ins, Del                           int
}

func (s pkgSummary) String() string {
	return fmt.Sprintf("%d files: %d added, %d removed, %d changed, %d unchanged; +%d -%d lines",
		s.Added+s.Removed+s.Changed+s.Unchanged, s.Added, s.Removed, s.Changed, s.Unchanged, s.Ins, s.Del)
}

// comparePackages pairs files by name (sorted) and diffs each pair; a
// file missing on one side is diffed against "".
func comparePackages(a, b map[string]string, ctx int) ([]fileDiff, pkgSummary) {
	set := map[string]bool{}
	for n := range a {
		set[n] = true
	}
	for n := range b {
		set[n] = true
	}
	names := make([]string, 0, len(set))
	for n := range set {
		names = append(names, n)
	}
	sort.Strings(names)

	var out []fileDiff
	var sum pkgSummary
	for _, n := range names {
		ca, inA := a[n]
		cb, inB := b[n]
		edits := diff.Myers(diff.SplitLines(ca), diff.SplitLines(cb))
		ins, del := diff.Stats(edits)
		fd := fileDiff{Name: n, Ins: ins, Del: del, Body: diff.Unified(diff.Hunks(edits, ctx))}
		switch {
		case !inA:
			fd.Status = statAdded
			sum.Added++
		case !inB:
			fd.Status = statRemoved
			sum.Removed++
		case ca == cb:
			fd.Status = statUnchanged
			sum.Unchanged++
		default:
			fd.Status = statChanged
			fd.EOLOnly = ins == 0 && del == 0
			sum.Changed++
		}
		sum.Ins += ins
		sum.Del += del
		out = append(out, fd)
	}
	return out, sum
}

func renderPkgDiff(w io.Writer, pkgA, pkgB string, diffs []fileDiff, sum pkgSummary, stat bool) {
	for _, d := range diffs {
		if d.Status == statUnchanged {
			continue
		}
		if stat {
			fmt.Fprintf(w, " %-9s %s  +%d -%d\n", d.Status, d.Name, d.Ins, d.Del)
			continue
		}
		left, right := pkgA+"/"+d.Name, pkgB+"/"+d.Name
		if d.Status == statAdded {
			left = "/dev/null"
		}
		if d.Status == statRemoved {
			right = "/dev/null"
		}
		fmt.Fprintf(w, "--- %s\n+++ %s\n", left, right)
		if d.EOLOnly {
			fmt.Fprintln(w, "(only the final newline differs)")
		}
		fmt.Fprint(w, d.Body)
	}
	fmt.Fprintln(w, sum.String())
}
