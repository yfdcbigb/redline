// Command redline is an off-chain companion for the Redline realm
// (gno.land/r/<ns>/redline/v0): push a local file to a branch as the
// smallest Patch or Commit call, and diff two on-chain package versions.
package main

import (
	"fmt"
	"io"
	"os"
)

const usage = `redline: off-chain CLI for Redline on gno.land

USAGE
  redline <command> [flags] [args]

COMMANDS
  push      send a local file to a Redline branch as one Patch or Commit call
  pkgdiff   unified diff between two on-chain package versions (gnolang/gno#6455)

Run "redline <command> -h" for the flags of a command.
`

func main() {
	os.Exit(run(os.Args[1:], os.Stdout, os.Stderr))
}

func run(args []string, stdout, stderr io.Writer) int {
	if len(args) == 0 {
		fmt.Fprint(stderr, usage)
		return 2
	}
	switch args[0] {
	case "push":
		return runPush(args[1:], stdout, stderr)
	case "pkgdiff":
		return runPkgdiff(args[1:], stdout, stderr)
	case "-h", "-help", "--help", "help":
		fmt.Fprint(stdout, usage)
		return 0
	}
	fmt.Fprintf(stderr, "redline: unknown command %q\n\n%s", args[0], usage)
	return 2
}
