package main

import (
	"bytes"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"

	"redline/internal/push"
	"redline/internal/rpc"
)

const defaultRealm = "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"

const pushHelp = `USAGE
  redline push [flags] <file>

Fetches the head of -branch and the current content of -path over RPC,
normalizes the local file the way the realm does (CR-LF / CR -> LF, final
newline), diffs the two with the same Myers diff as the realm, and emits
one call:

  no change                     prints "no changes", exits 0
  one contiguous changed region Patch(repo, branch, path, from, to, text, parent, msg)
  several regions / new file    Commit(repo, branch, path, content, parent, msg)

Default is a dry run: the exact gnokey command is printed (bash syntax,
multi-line arguments as $'...'), with the plan as "# " comment lines, so
the output can be piped to bash. -broadcast runs gnokey itself (empty
password on stdin, as for gnodev's devtest key), prints its output and
checks that the content on chain now equals the local file.

There is no 10-line limit: the gnoweb form is a textarea, the CLI sends
any edit the realm accepts (64 KiB, 1000 lines, 2000 bytes per line).

FLAGS
`

func runPush(args []string, stdout, stderr io.Writer) int {
	fs := flag.NewFlagSet("push", flag.ContinueOnError)
	fs.SetOutput(stderr)
	fs.Usage = func() {
		fmt.Fprint(stderr, pushHelp)
		fs.PrintDefaults()
	}
	remote := fs.String("remote", "127.0.0.1:26657", "node RPC, host:port or http(s) URL")
	realm := fs.String("realm", defaultRealm, "Redline realm package path")
	repo := fs.String("repo", "", "repo id <creator>/<name> (required)")
	branch := fs.String("branch", "main", "branch")
	path := fs.String("path", "", "path in the repo (default: base name of <file>)")
	msg := fs.String("msg", "", "commit message (default: \"update <path>\")")
	key := fs.String("key", "", "gnokey key name or address (required with -broadcast)")
	home := fs.String("home", "", "gnokey home directory (default: gnokey's own default)")
	chainID := fs.String("chainid", "dev", "chain id")
	gasWanted := fs.String("gas-wanted", "3000000000", "gas wanted")
	gasFee := fs.String("gas-fee", "3000000ugnot", "gas fee")
	mode := fs.String("mode", push.ModeAuto, "auto | patch | commit")
	broadcast := fs.Bool("broadcast", false, "sign and send with gnokey instead of printing the command")
	gnokey := fs.String("gnokey", "gnokey", "gnokey binary")
	showDiff := fs.Bool("diff", false, "also print the unified diff (chain -> local) as comments")
	if err := fs.Parse(args); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			return 0
		}
		return 2
	}
	if fs.NArg() != 1 {
		fmt.Fprintln(stderr, "redline push: need exactly one <file>")
		fs.Usage()
		return 2
	}
	if *repo == "" {
		fmt.Fprintln(stderr, "redline push: -repo <creator>/<name> is required")
		return 2
	}
	if *broadcast && *key == "" {
		fmt.Fprintln(stderr, "redline push: -broadcast needs -key")
		return 2
	}
	file := fs.Arg(0)
	if *path == "" {
		*path = filepath.Base(file)
	}
	if *msg == "" {
		*msg = "update " + *path
	}
	raw, err := os.ReadFile(file)
	if err != nil {
		fmt.Fprintln(stderr, "redline push:", err)
		return 1
	}
	local := push.Normalize(string(raw))
	if err := push.Validate(*path, local, *msg); err != nil {
		fmt.Fprintln(stderr, "redline push:", err)
		return 1
	}

	c := rpc.New(*remote)
	head, err := c.EvalString(*realm, "Head("+strconv.Quote(*repo)+", "+strconv.Quote(*branch)+")")
	if err != nil {
		fmt.Fprintf(stderr, "redline push: cannot read the head of %s %s: %v\n", *repo, *branch, err)
		return 1
	}
	old, exists := "", false
	if head != "" {
		old, err = c.EvalString(*realm, "Read("+strconv.Quote(*repo)+", "+strconv.Quote(head)+", "+strconv.Quote(*path)+")")
		var qe *rpc.QueryError
		switch {
		case err == nil:
			exists = true
		case errors.As(err, &qe) && strings.Contains(qe.Msg, "redline: no file"):
			// new file on an existing branch
		default:
			fmt.Fprintf(stderr, "redline push: cannot read %s at %s: %v\n", *path, head, err)
			return 1
		}
	}

	plan, err := push.MakePlan(old, exists, local, *mode)
	if err != nil {
		fmt.Fprintln(stderr, "redline push:", err)
		return 1
	}

	headLabel := head
	if head == "" {
		headLabel = "(empty branch)"
	}
	chainState := fmt.Sprintf("%d lines on chain", plan.OldLines)
	if !exists {
		chainState = "not on the branch yet"
	}
	normNote := ""
	if local != string(raw) {
		normNote = ", normalized"
	}
	fmt.Fprintf(stdout, "# remote %s  realm %s\n", c.URL, *realm)
	fmt.Fprintf(stdout, "# repo %s  branch %s  head %s\n", *repo, *branch, headLabel)
	fmt.Fprintf(stdout, "# path %s: %s; local %s has %d lines, %d bytes%s\n",
		*path, chainState, file, plan.NewLines, len(local), normNote)
	fmt.Fprintf(stdout, "# %s\n", plan.Summary())
	if *showDiff && plan.Unified != "" {
		fmt.Fprintf(stdout, "# --- chain/%s\n# +++ local/%s\n", *path, *path)
		for _, l := range strings.SplitAfter(strings.TrimSuffix(plan.Unified, "\n"), "\n") {
			fmt.Fprintf(stdout, "# %s", strings.TrimSuffix(l, "\n")+"\n")
		}
	}
	if plan.Func == "" {
		fmt.Fprintln(stdout, "no changes")
		return 0
	}

	opts := push.TxOptions{Realm: *realm, Remote: *remote, Home: *home, Key: *key, ChainID: *chainID,
		GasFee: *gasFee, GasWanted: *gasWanted}
	callArgs := plan.Args(*repo, *branch, *path, head, *msg)
	if !*broadcast {
		if opts.Key == "" {
			opts.Key = "KEYNAME"
		}
		fmt.Fprintf(stdout, "# dry run: run this command (or rerun with -broadcast)\n")
		fmt.Fprintln(stdout, push.ShellCommand("gnokey", push.GnokeyArgs(opts, plan.Func, callArgs, false)))
		return 0
	}

	argv := push.GnokeyArgs(opts, plan.Func, callArgs, true)
	fmt.Fprintf(stdout, "# broadcasting %s with %s\n", plan.Func, *gnokey)
	cmd := exec.Command(*gnokey, argv...)
	cmd.Stdin = strings.NewReader("\n")
	var out bytes.Buffer
	cmd.Stdout, cmd.Stderr = &out, &out
	runErr := cmd.Run()
	text := strings.TrimPrefix(strings.ReplaceAll(out.String(), "\r\n", "\n"), "Enter password.\n")
	fmt.Fprint(stdout, text)
	if runErr != nil {
		fmt.Fprintln(stderr, "redline push: gnokey failed:", runErr)
		return 1
	}
	id := returnedString(text)
	if id == "" {
		fmt.Fprintln(stderr, "redline push: could not find the returned commit id in gnokey's output")
		return 1
	}
	fmt.Fprintf(stdout, "# commit %s\n", id)
	got, err := c.EvalString(*realm, "Read("+strconv.Quote(*repo)+", "+strconv.Quote(id)+", "+strconv.Quote(*path)+")")
	if err != nil {
		fmt.Fprintln(stderr, "redline push: verify:", err)
		return 1
	}
	if got != local {
		fmt.Fprintf(stderr, "redline push: verify FAILED: chain content (%d bytes) differs from the local file (%d bytes)\n", len(got), len(local))
		return 1
	}
	fmt.Fprintf(stdout, "# verified: %s at %s equals the local file (%d bytes)\n", *path, id[:12], len(got))
	return 0
}

var returnedRe = regexp.MustCompile(`(?m)^\("((?:[^"\\]|\\.)*)" string\)$`)

// returnedString extracts the first `("..." string)` result gnokey prints.
func returnedString(out string) string {
	m := returnedRe.FindStringSubmatch(out)
	if m == nil {
		return ""
	}
	s, err := strconv.Unquote(`"` + m[1] + `"`)
	if err != nil {
		return ""
	}
	return s
}
