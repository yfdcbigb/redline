# redline CLI

Off-chain companion for the Redline realm: `push` sends a local file to a branch as one Patch or Commit,
`pkgdiff` diffs two on-chain package versions. Go, stdlib only, no gno module dependency: it talks to the
node's JSON-RPC (`abci_query`) over HTTP and shells out to `gnokey` only to sign.

```sh
cd cmd/redline
go build -o redline .        # redline.exe on Windows
go test ./...                # offline
```

## `redline push`

```
redline push -repo <creator>/<name> [-branch main] [-path NAME] [-msg TEXT]
             [-remote 127.0.0.1:26657] [-realm gno.land/r/<ns>/redline/v0]
             [-key NAME] [-home DIR] [-chainid dev] [-gas-wanted N] [-gas-fee N]
             [-mode auto|patch|commit] [-diff] [-broadcast] [-gnokey PATH] <file>
```

1. Reads `Head(repo, branch)` and `Read(repo, head, path)` with `vm/qeval_json` (falls back to `vm/qeval`).
   Empty branch: parent `""`. Path not on the branch: new file. Unknown repo or branch: the realm's panic
   text, exit 1.
2. Normalizes the local file as the realm's `normalize` does (CR-LF and lone CR to LF, a final newline
   on non-empty content), so the diff is the one the chain will compute.
3. Diffs with `internal/diff`, a Go port of `p/redline/diff` that produces byte-identical hunks (see
   below), and decides:
   - identical: prints `no changes`, exit 0;
   - one contiguous changed region (one hunk with 0 lines of context): `Patch(repo, branch, path,
     from, to, text, parent, msg)`, old lines `from..to` (1-based, inclusive) replaced by `text`;
     a pure insertion uses `to = from-1`, a deletion an empty `text`. The plan is checked by
     replaying the realm's line replacement locally before anything is sent;
   - several regions, or a new file: `Commit(repo, branch, path, content, parent, msg)`.

   `-mode patch` forces one Patch spanning the first to the last change; `-mode commit` forces Commit.
4. Dry run (default): prints the plan as `# ` comment lines and the exact `gnokey maketx call ...`
   command in bash syntax. Multi-line arguments are ANSI-C quoted (`$'...'`, escaping `\`, `'`,
   newline, tab, CR and other control bytes as `\xHH`), so the output can be pasted or piped to bash.
   `-broadcast` runs gnokey directly (argv slice, no shell; empty password on stdin with
   `-insecure-password-stdin`, as for gnodev's `devtest` key), prints its output (GAS USED, STORAGE
   DELTA, returned commit id) and re-reads the file at the new commit to check it equals the local file.

The gnoweb form for `Patch` is a 10-row textarea; the CLI has no such limit. It sends anything the realm
accepts: 64 KiB, 1000 lines, 2000 bytes per line, 200-byte messages, checked client-side first.

Example (local gnodev, devtest key):

```sh
redline push -remote 127.0.0.1:26657 -repo g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter \
  -path CHARTER.md -key devtest -home .tools/gnohome -msg "rewrite articles 30-45" -broadcast CHARTER.md
```

Transcript with gas and storage for each step: [docs/push-local.txt](../../docs/push-local.txt).

## `redline pkgdiff`

```
redline pkgdiff [-remote <rpc>] [-ctx 3] [-stat] <pkgpathA> <pkgpathB>
```

Unified line diff between two packages deployed on a chain, typically two versions `.../foo/v0` and
`.../foo/v1`. For the motivation, see gnolang/gno issue
[#6455](https://github.com/gnolang/gno/issues/6455).

- File list: `vm/qfile` with data = pkgpath (newline-separated names, test files included); each file:
  `vm/qfile` with data = `pkgpath/filename` (raw body).
- Files are paired by name. A file on one side only is diffed against the empty file, with `/dev/null`
  as its other header (as `diff -N` and git do). Per changed file: `--- <pkgA>/<file>`,
  `+++ <pkgB>/<file>`, then the hunks. Unchanged files are skipped. Last line:
  `N files: A added, R removed, C changed, U unchanged; +X -Y lines`.
- `-remote` takes `host:port` or a URL (`https://rpc.onyx.testnets.gno.land:443`). `-ctx N` sets the
  context lines, `-stat` prints only per-file counts and the summary. Read-only queries; no transaction.
- On addpkg the chain rewrites `gnomod.toml` (it adds an `[addpkg]` section with creator and height),
  so that file always differs between two deployments.

Samples: [docs/pkgdiff-local.txt](../../docs/pkgdiff-local.txt) (two versions of
`testdata/pkgs` deployed to gnodev with `gnokey maketx addpkg`) and
[docs/pkgdiff-onyx.txt](../../docs/pkgdiff-onyx.txt) (two published package versions on onyx-1).

## RPC encoding (observed on gno v1.8.1)

`POST <remote>/` with `{"jsonrpc":"2.0","id":1,"method":"abci_query","params":{"path":"vm/qeval_json","data":"<base64>"}}`.
The answer is `result.response.ResponseBase` with `Data` (base64) and `Error` (`null`, or
`{"@type":"/abci.StringError","value":"<message>"}`; a realm panic arrives here as its text).

| path | data | Data decodes to |
|---|---|---|
| `vm/qeval` | `<pkgpath>.<expr>` | `("text" string)`, Go-quoted |
| `vm/qeval_json` | `<pkgpath>.<expr>` | `{"results":[{"T":{...},"V":{"@type":"/gno.StringValue","value":"text"}}]}` |
| `vm/qfile` | `<pkgpath>` | file names joined by `\n` |
| `vm/qfile` | `<pkgpath>/<file>` | the file body |
| `vm/qpaths?limit=N` | path prefix | package paths joined by `\n` |

Typed errors (for example `/vm.InvalidPackageError` for a missing package) have no `value`; the message
is only in `Log` under `Msg Traces:` (`package "..." is not available`), and the client reads it from there.

## Go port of `p/redline/diff` and the golden test

`internal/diff` mirrors `diff.gno` and `hunk.gno` line for line: prefix/suffix trim, interning, greedy
forward Myers with one V snapshot per `d`, the same backtracking tie-breaks, `Hunks(edits, ctx)` merging
changes at most `2*ctx` equal lines apart, GNU `@@ -a,b +c,d @@` headers (a zero-length side reports the
line before the hunk).

`p/redline/diff/golden_test.gno` holds 12 cases (identical, empty to text, text to empty, single line,
insert at top and end, delete block, multiple hunks, context merging at the `2*ctx` boundary, no final
newline, ABCABBA to CBABAC, unicode) with `want = Unified(Hunks(Myers(SplitLines(a), SplitLines(b)), 3))`.
The Gno package checks them with `gno test ./p/redline/diff`; `internal/diff/golden_test.go` parses the
same `.gno` file with `go/parser` and checks the Go port against the same literals. Both pass.
