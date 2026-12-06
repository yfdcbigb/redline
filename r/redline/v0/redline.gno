// Package redline is an on-chain document repository: commit, branch,
// diff, blame and sign exact versions of a text (a DAO charter, terms of
// service, a license), with the version graph and content stored in the
// realm and diffs computed by the contract itself.
//
// Storage model (chosen from the measurements in SPIKES.md, spike 5):
//   - a file version is a manifest string of 32-byte sha256 chunk ids;
//   - chunks (content-defined, ~8 lines) are stored once per repo in an avl
//     index and shared by every version that contains them;
//   - every line carries the sequence number of the commit that introduced
//     it (packed in the chunk), which is what blame reads;
//   - commits point to their parents with real pointers (the DAG).
package redline

import (
	"chain"
	"chain/runtime"
	"crypto/sha256"
	"encoding/hex"
	"strconv"
	"strings"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy"
	"gno.land/p/nt/avl/v0"
)

// Limits keep every transaction well inside the 3B gas block limit
// (Myers on 300 lines, D=60, costs ~38M gas; see SPIKES.md spike 4).
const (
	MaxFileBytes = 64 * 1024
	MaxFileLines = 1000
	MaxLineBytes = 2000
	MaxMsgBytes  = 200
	MaxPathBytes = 96
	MainBranch   = "main"
)

// Repo is one document repository.
type Repo struct {
	Name       string
	Owner      address
	PolicySpec string
	Policy     policy.Policy
	CreatedAt  int64

	chunks   avl.Tree // raw chunk id -> *chunk.Chunk
	commits  avl.Tree // hex commit id -> *CommitNode
	bySeq    avl.Tree // seqKey(seq) -> *CommitNode
	branches avl.Tree // name -> *BranchRef
	sigs     avl.Tree // signer address -> *Signature

	seq        uint32
	chunkBytes int // payload bytes of all stored chunks (text + origins + id)
}

// BranchRef is a named, movable pointer to a commit.
type BranchRef struct {
	Name      string
	Head      *CommitNode // nil until the first commit
	Creator   address
	CreatedAt int64
}

// File is one path in a commit's tree.
type File struct {
	Path     string
	Manifest string // concatenated 32-byte chunk ids
	Lines    int
	Bytes    int
}

// CommitNode is an immutable snapshot of a repo's files.
type CommitNode struct {
	ID        string // hex sha256(parents | root | meta)
	Seq       uint32
	Parents   []*CommitNode
	Gen       int // 1 + max(parent.Gen); used for merge-base search
	Author    address
	AuthorPkg string // "" for a user, else the calling realm's pkgpath
	Msg       string
	Height    int64
	Files     []File // sorted by Path
	Path      string // the path this commit changed

	Ins, Del     int // line stats vs first parent
	NewChunks    int // chunks this commit added to the index
	SharedChunks int // chunks reused from the index
	NewBytes     int // chunk payload bytes added (text + origins + ids)
}

// Signature records the commit a signer last signed.
type Signature struct {
	Signer  address
	PkgPath string
	Commit  string
	Height  int64
}

var repos avl.Tree // name -> *Repo

// ---------------------------------------------------------------------------
// Write API (crossing functions)

// CreateRepo creates a repository owned by the caller, with an empty
// "main" branch. policySpec is parsed by policy.Parse ("" = owner only).
func CreateRepo(cur realm, name, policySpec string) string {
	caller := cur.Previous().Address()
	if !validName(name, 32, false) {
		panic("redline: repo name must match [a-z0-9][a-z0-9-]{0,31}")
	}
	if repos.Has(name) {
		panic("redline: repo " + name + " already exists")
	}
	p, err := policy.Parse(policySpec, caller)
	if err != nil {
		panic("redline: " + err.Error())
	}
	h := runtime.ChainHeight()
	r := &Repo{Name: name, Owner: caller, PolicySpec: policySpec, Policy: p, CreatedAt: h}
	r.branches.Set(MainBranch, &BranchRef{Name: MainBranch, Creator: caller, CreatedAt: h})
	repos.Set(name, r)
	chain.Emit("RepoCreated", "repo", name, "owner", caller.String(), "policy", p.String())
	return name
}

// Commit writes `content` to `path` on `branch`. parentHash must equal the
// branch's current head id ("" for an empty branch): optimistic
// concurrency, so two editors can never silently overwrite each other.
// Returns the new commit id.
func Commit(cur realm, repo, branch, path, content, parentHash, msg string) string {
	prev := cur.Previous()
	return commitFile(prev.Address(), prev.PkgPath(), repo, branch, path, content, parentHash, msg)
}

// Patch replaces lines from..to (1-based, inclusive) of `path` with
// `text` (may be empty to delete; use to = from-1 to insert before
// `from`). It is the form-friendly way to edit a long file.
func Patch(cur realm, repo, branch, path string, from, to int, text, parentHash, msg string) string {
	prev := cur.Previous()
	r := mustRepo(repo)
	b := mustBranch(r, branch)
	var old []string
	if b.Head != nil {
		if f, ok := findFile(b.Head, path); ok {
			old = chunk.Texts(r.fileLines(f))
		}
	}
	if from < 1 || from > len(old)+1 || to < from-1 || to > len(old) {
		panic("redline: patch range " + strconv.Itoa(from) + ".." + strconv.Itoa(to) +
			" outside 1.." + strconv.Itoa(len(old)))
	}
	repl := diff.SplitLines(normalize(text))
	out := make([]string, 0, len(old)-(to-from+1)+len(repl))
	out = append(out, old[:from-1]...)
	out = append(out, repl...)
	out = append(out, old[to:]...)
	return commitFile(prev.Address(), prev.PkgPath(), repo, branch, path, diff.JoinLines(out), parentHash, msg)
}

// Branch creates branch `name` at `from` (a branch name or commit id).
// Anyone may create a branch; its creator may commit to it directly.
func Branch(cur realm, repo, from, name string) {
	caller := cur.Previous().Address()
	r := mustRepo(repo)
	if !validName(name, 40, true) {
		panic("redline: branch name must match [a-z0-9][a-z0-9/-]{0,39}")
	}
	if r.branches.Has(name) {
		panic("redline: branch " + name + " already exists")
	}
	c := r.resolve(from)
	r.branches.Set(name, &BranchRef{Name: name, Head: c, Creator: caller, CreatedAt: runtime.ChainHeight()})
	chain.Emit("BranchCreated", "repo", repo, "branch", name, "at", c.ID)
}

// Sign records that the caller (a user or a realm) agrees to an exact
// commit. A later commit on the branch does not carry the signature over.
func Sign(cur realm, repo, ref string) string {
	prev := cur.Previous()
	r := mustRepo(repo)
	c := r.resolve(ref)
	r.sigs.Set(prev.Address().String(), &Signature{
		Signer: prev.Address(), PkgPath: prev.PkgPath(), Commit: c.ID, Height: runtime.ChainHeight(),
	})
	chain.Emit("Signed", "repo", repo, "commit", c.ID, "signer", prev.Address().String())
	return c.ID
}

// OpenMR opens a merge request from src into dst. TODO(D5).
func OpenMR(cur realm, repo, src, dst, title string) uint64 {
	panic("redline: merge requests are not implemented yet (TODO D5)")
}

// Review approves or rejects a merge request. TODO(D5).
func Review(cur realm, repo string, mr uint64, approve bool, note string) {
	panic("redline: merge requests are not implemented yet (TODO D5)")
}

// Resolve submits a conflict resolution for a merge request. TODO(D5).
func Resolve(cur realm, repo string, mr uint64, path, content string) {
	panic("redline: merge requests are not implemented yet (TODO D5)")
}

// Merge merges an approved merge request under the repo policy. TODO(D5).
func Merge(cur realm, repo string, mr uint64) string {
	panic("redline: merge requests are not implemented yet (TODO D5)")
}

// ---------------------------------------------------------------------------
// internals

func commitFile(author address, authorPkg, repo, branch, path, content, parentHash, msg string) string {
	r := mustRepo(repo)
	b := mustBranch(r, branch)
	if author != r.Owner && author != b.Creator {
		panic("redline: " + author.String() + " may not commit to " + repo + "/" + branch +
			" (create a branch and open a merge request)")
	}
	head := ""
	if b.Head != nil {
		head = b.Head.ID
	}
	if parentHash != head {
		panic("redline: stale parent: " + branch + " head is " + displayID(head) + ", got " + displayID(parentHash))
	}
	if !validPath(path) {
		panic("redline: invalid path " + strconv.Quote(path))
	}
	if len(msg) == 0 || len(msg) > MaxMsgBytes {
		panic("redline: commit message must be 1.." + strconv.Itoa(MaxMsgBytes) + " bytes")
	}
	content = normalize(content)
	if len(content) > MaxFileBytes {
		panic("redline: file larger than " + strconv.Itoa(MaxFileBytes) + " bytes")
	}
	newTexts := diff.SplitLines(content)
	if len(newTexts) > MaxFileLines {
		panic("redline: file longer than " + strconv.Itoa(MaxFileLines) + " lines")
	}
	for i, l := range newTexts {
		if len(l) > MaxLineBytes {
			panic("redline: line " + strconv.Itoa(i+1) + " longer than " + strconv.Itoa(MaxLineBytes) + " bytes")
		}
	}

	seq := r.seq + 1
	var oldLines []chunk.Line
	oldManifest, hadFile := "", false
	if b.Head != nil {
		if f, ok := findFile(b.Head, path); ok {
			oldLines = r.fileLines(f)
			oldManifest, hadFile = f.Manifest, true
		}
	}

	// carry blame origins over unchanged lines
	edits := diff.Myers(chunk.Texts(oldLines), newTexts)
	lines := make([]chunk.Line, 0, len(newTexts))
	for _, e := range edits {
		switch e.Op {
		case diff.Equal:
			lines = append(lines, oldLines[e.A])
		case diff.Insert:
			lines = append(lines, chunk.Line{Text: e.Text, Origin: seq})
		}
	}
	ins, del := diff.Stats(edits)

	cs := chunk.Split(lines)
	c := &CommitNode{Seq: seq, Author: author, AuthorPkg: authorPkg, Msg: msg,
		Height: runtime.ChainHeight(), Path: path, Ins: ins, Del: del}
	for _, ch := range cs {
		if r.chunks.Has(ch.ID) {
			c.SharedChunks++
			continue
		}
		r.chunks.Set(ch.ID, ch)
		c.NewChunks++
		c.NewBytes += len(ch.ID) + len(ch.Text) + len(ch.Origin)
	}
	manifest := chunk.Manifest(cs)
	if hadFile && manifest == oldManifest {
		panic("redline: no changes to " + path)
	}

	nf := File{Path: path, Manifest: manifest, Lines: len(lines), Bytes: len(content)}
	if b.Head != nil {
		c.Parents = []*CommitNode{b.Head}
		c.Gen = b.Head.Gen + 1
		c.Files = withFile(b.Head.Files, nf)
	} else {
		c.Gen = 1
		c.Files = []File{nf}
	}
	c.ID = commitID(c)

	r.chunkBytes += c.NewBytes
	r.seq = seq
	r.commits.Set(c.ID, c)
	r.bySeq.Set(seqKey(seq), c)
	b.Head = c
	chain.Emit("Commit", "repo", repo, "branch", branch, "id", c.ID, "path", path,
		"ins", strconv.Itoa(ins), "del", strconv.Itoa(del), "newBytes", strconv.Itoa(c.NewBytes))
	return c.ID
}

// commitID = sha256(parent ids | 0 | root | 0 | meta), root = sha256 of
// every (path, manifest) pair.
func commitID(c *CommitNode) string {
	var root strings.Builder
	for _, f := range c.Files {
		root.WriteString(f.Path)
		root.WriteByte(0)
		root.WriteString(f.Manifest)
		root.WriteByte(0)
	}
	rh := sha256.Sum256([]byte(root.String()))

	var sb strings.Builder
	for _, p := range c.Parents {
		sb.WriteString(p.ID)
	}
	sb.WriteByte(0)
	sb.Write(rh[:])
	sb.WriteByte(0)
	sb.WriteString(c.Author.String())
	sb.WriteByte(0)
	sb.WriteString(c.Msg)
	sb.WriteByte(0)
	sb.WriteString(strconv.FormatInt(c.Height, 10))
	sb.WriteByte(0)
	sb.WriteString(strconv.Itoa(int(c.Seq)))
	h := sha256.Sum256([]byte(sb.String()))
	return hex.EncodeToString(h[:])
}

func withFile(files []File, nf File) []File {
	out := make([]File, 0, len(files)+1)
	placed := false
	for _, f := range files {
		if !placed && f.Path >= nf.Path {
			out = append(out, nf)
			placed = true
			if f.Path == nf.Path {
				continue
			}
		}
		out = append(out, f)
	}
	if !placed {
		out = append(out, nf)
	}
	return out
}

func findFile(c *CommitNode, path string) (File, bool) {
	for _, f := range c.Files {
		if f.Path == path {
			return f, true
		}
	}
	return File{}, false
}

func (r *Repo) fileLines(f File) []chunk.Line {
	out := make([]chunk.Line, 0, f.Lines)
	for _, id := range chunk.IDs(f.Manifest) {
		v := r.chunks.Get(id)
		if v == nil {
			panic("redline: missing chunk " + chunk.Hex(id))
		}
		out = append(out, v.(*chunk.Chunk).Lines()...)
	}
	return out
}

// resolve turns a branch name, full commit id or unique id prefix (>= 7
// hex chars) into a commit.
func (r *Repo) resolve(ref string) *CommitNode {
	if v := r.branches.Get(ref); v != nil {
		b := v.(*BranchRef)
		if b.Head == nil {
			panic("redline: branch " + ref + " has no commits")
		}
		return b.Head
	}
	if v := r.commits.Get(ref); v != nil {
		return v.(*CommitNode)
	}
	if len(ref) >= 7 && isHex(ref) {
		var found *CommitNode
		n := 0
		r.commits.Iterate(ref, ref+"g", func(k string, v any) bool {
			n++
			found = v.(*CommitNode)
			return n > 1
		})
		if n == 1 {
			return found
		}
		if n > 1 {
			panic("redline: ambiguous commit prefix " + ref)
		}
	}
	panic("redline: unknown ref " + strconv.Quote(ref))
}

func mustRepo(name string) *Repo {
	v := repos.Get(name)
	if v == nil {
		panic("redline: unknown repo " + strconv.Quote(name))
	}
	return v.(*Repo)
}

func mustBranch(r *Repo, name string) *BranchRef {
	v := r.branches.Get(name)
	if v == nil {
		panic("redline: unknown branch " + strconv.Quote(name))
	}
	return v.(*BranchRef)
}

func normalize(s string) string {
	s = strings.ReplaceAll(s, "\r\n", "\n")
	return strings.ReplaceAll(s, "\r", "\n")
}

func seqKey(s uint32) string {
	k := strconv.Itoa(int(s))
	for len(k) < 10 {
		k = "0" + k
	}
	return k
}

func validName(s string, max int, slash bool) bool {
	if len(s) == 0 || len(s) > max {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		ok := (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || (i > 0 && (c == '-' || (slash && c == '/')))
		if !ok {
			return false
		}
	}
	return true
}

func validPath(p string) bool {
	if len(p) == 0 || len(p) > MaxPathBytes || p[0] == '/' || p[len(p)-1] == '/' || strings.Contains(p, "..") || strings.Contains(p, "//") {
		return false
	}
	for i := 0; i < len(p); i++ {
		c := p[i]
		if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-' || c == '_' || c == '/') {
			return false
		}
	}
	return true
}

func isHex(s string) bool {
	for i := 0; i < len(s); i++ {
		c := s[i]
		if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) {
			return false
		}
	}
	return true
}

func displayID(id string) string {
	if id == "" {
		return "(none)"
	}
	if len(id) > 12 {
		return id[:12]
	}
	return id
}
