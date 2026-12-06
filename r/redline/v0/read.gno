package redline

import (
	"strconv"
	"strings"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
)

// Read API: non-crossing, returns plain values only (strings, ints,
// bools, addresses), never pointers into realm state.

// Head returns the head commit id of a branch, or "" if it has none.
func Head(repo, branch string) string {
	b := mustBranch(mustRepo(repo), branch)
	if b.Head == nil {
		return ""
	}
	return b.Head.ID
}

// Read returns the content of path at ref (branch, commit id or prefix).
func Read(repo, ref, path string) string {
	r := mustRepo(repo)
	f, ok := findFile(r.resolve(ref), path)
	if !ok {
		panic("redline: no file " + strconv.Quote(path) + " at " + ref)
	}
	return diff.JoinLines(chunk.Texts(r.fileLines(f)))
}

// Files lists the paths present at ref.
func Files(repo, ref string) []string {
	c := mustRepo(repo).resolve(ref)
	out := make([]string, len(c.Files))
	for i, f := range c.Files {
		out[i] = f.Path
	}
	return out
}

// Log returns up to n commits reachable from ref along first parents,
// newest first, one per line: "<seq> <id> <author> <msg>".
func Log(repo, ref string, n int) string {
	var sb strings.Builder
	c := mustRepo(repo).resolve(ref)
	for i := 0; c != nil && i < n; i++ {
		sb.WriteString(strconv.Itoa(int(c.Seq)) + " " + c.ID + " " + c.Author.String() + " " + c.Msg + "\n")
		if len(c.Parents) == 0 {
			break
		}
		c = c.Parents[0]
	}
	return sb.String()
}

// Diff returns a unified diff of path between refs a and b (3 lines of
// context). A path missing on one side diffs against the empty file.
func Diff(repo, a, b, path string) string {
	r := mustRepo(repo)
	return diff.Unified(diff.Hunks(diff.Myers(r.linesAt(a, path), r.linesAt(b, path)), 3))
}

// Blame returns one line per file line: "<seq>\t<commit id>\t<text>".
func Blame(repo, ref, path string) string {
	r := mustRepo(repo)
	f, ok := findFile(r.resolve(ref), path)
	if !ok {
		panic("redline: no file " + strconv.Quote(path) + " at " + ref)
	}
	var sb strings.Builder
	for _, l := range r.fileLines(f) {
		id := ""
		if v := r.bySeq.Get(seqKey(l.Origin)); v != nil {
			id = v.(*CommitNode).ID
		}
		sb.WriteString(strconv.Itoa(int(l.Origin)) + "\t" + id + "\t" + l.Text + "\n")
	}
	return sb.String()
}

// SignedCommit returns the commit id `who` last signed in repo ("" if none).
func SignedCommit(repo string, who address) string {
	v := mustRepo(repo).sigs.Get(who.String())
	if v == nil {
		return ""
	}
	return v.(*Signature).Commit
}

// HasSignedHead reports whether `who` signed the current head of branch.
// Fails safe: unknown repo, branch or empty branch return false.
func HasSignedHead(repo, branch string, who address) bool {
	rv := repos.Get(repo)
	if rv == nil {
		return false
	}
	r := rv.(*Repo)
	bv := r.branches.Get(branch)
	if bv == nil || bv.(*BranchRef).Head == nil {
		return false
	}
	sv := r.sigs.Get(who.String())
	return sv != nil && sv.(*Signature).Commit == bv.(*BranchRef).Head.ID
}

// Stats returns repo-level numbers: commits, branches, stored chunks and
// chunk payload bytes.
func Stats(repo string) (commits, branches, chunks, bytes int) {
	r := mustRepo(repo)
	return r.commits.Size(), r.branches.Size(), r.chunks.Size(), r.chunkBytes
}

func (r *Repo) linesAt(ref, path string) []string {
	f, ok := findFile(r.resolve(ref), path)
	if !ok {
		return nil
	}
	return chunk.Texts(r.fileLines(f))
}

// CommitInfo returns the numbers recorded for a commit: sequence number,
// lines inserted/deleted vs first parent, chunks added, chunks shared and
// chunk payload bytes added.
func CommitInfo(repo, ref string) (seq, ins, del, newChunks, shared, newBytes int) {
	c := mustRepo(repo).resolve(ref)
	return int(c.Seq), c.Ins, c.Del, c.NewChunks, c.SharedChunks, c.NewBytes
}
