package redline

import (
	"strconv"
	"strings"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
	"gno.land/p/nt/markdown/sanitize/v0"
)

const realmURL = "/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"

// Render routes. A repo id is "<namespace>/<name>" where the namespace is
// the creator's address (users) or package path (realms), so ids contain
// "/"; "/-/" separates the id from the page (as on GitLab):
//
//	""                                  repo list
//	"{namespace}"                       repos of one creator
//	"{repo}"                            branches, files, numbers
//	"{repo}/-/blob/{ref}/{path}"        file at ref + patch form
//	"{repo}/-/log[/{ref}]"              first-parent history
//	"{repo}/-/commit/{id}"              commit + diff vs its parent
//	"{repo}/-/diff/{a}..{b}/{path}"     redline between two refs
//	"{repo}/-/blame/{ref}/{path}"       per-line origin commit
func Render(path string) string {
	if i := strings.Index(path, "?"); i >= 0 {
		path = path[:i]
	}
	path = strings.Trim(path, "/")
	if path == "" {
		return renderHome("")
	}
	id, page := path, ""
	if i := strings.Index(path, "/-/"); i >= 0 {
		id, page = path[:i], path[i+3:]
	}
	r, ok := repos[id]
	if !ok {
		if page == "" && hasNamespace(id) {
			return renderHome(id)
		}
		return "# Not found\n\nNo repo " + sanitize.InlineCode(id) + ". [All repos](" + realmURL + ")\n"
	}
	if page == "" {
		return renderRepo(r)
	}
	parts := strings.Split(page, "/")
	rest := parts[1:]
	switch parts[0] {
	case "blob":
		if ref, p, ok := r.splitRef(rest); ok {
			return renderBlob(r, ref, p)
		}
	case "log":
		ref := MainBranch
		if len(rest) >= 1 {
			ref = strings.Join(rest, "/")
		}
		return renderLog(r, ref)
	case "commit":
		if len(rest) == 1 {
			return renderCommit(r, rest[0])
		}
	case "diff":
		if len(rest) >= 2 {
			ab := strings.SplitN(rest[0], "..", 2)
			if len(ab) == 2 {
				return renderDiff(r, ab[0], ab[1], strings.Join(rest[1:], "/"))
			}
		}
	case "blame":
		if ref, p, ok := r.splitRef(rest); ok {
			return renderBlame(r, ref, p)
		}
	}
	return "# Not found\n\nUnknown route " + sanitize.InlineCode(path) + ".\n"
}

// splitRef splits "ref.../path..." where the ref may itself contain "/"
// (branch "alice/fees"): the longest leading run naming a branch wins,
// else the first segment is the ref.
func (r *Repo) splitRef(rest []string) (string, string, bool) {
	if len(rest) < 2 {
		return "", "", false
	}
	for k := len(rest) - 1; k >= 2; k-- {
		if _, ok := r.refs[strings.Join(rest[:k], "/")]; ok {
			return strings.Join(rest[:k], "/"), strings.Join(rest[k:], "/"), true
		}
	}
	return rest[0], strings.Join(rest[1:], "/"), true
}

func link(text, p string) string {
	return "[" + text + "](" + realmURL + ":" + p + ")"
}

func itoa(n int) string { return strconv.Itoa(n) }

func hasNamespace(ns string) bool {
	for _, id := range repoOrder {
		if repos[id].Namespace == ns {
			return true
		}
	}
	return false
}

// renderHome lists every repo, or only those of namespace ns.
func renderHome(ns string) string {
	var sb strings.Builder
	if ns == "" {
		sb.WriteString("# Redline\n\n")
		sb.WriteString("Versioned documents on gno.land: commit, branch, redline (diff), blame and sign exact versions. ")
		sb.WriteString("Diffs are computed on-chain by `p/…/redline/diff` (Myers O(ND)).\n\n")
		sb.WriteString("Repo ids are `<creator>/<name>`: the creator's address, or its package path when a realm creates the repo.\n\n")
	} else {
		sb.WriteString("# Repos of " + sanitize.InlineCode(ns) + "\n\n" + link("All repos", "") + "\n\n")
	}
	if len(repoOrder) == 0 {
		sb.WriteString("_No repositories yet._ Create one with `CreateRepo(name, policySpec)`.\n")
		return sb.String()
	}
	sb.WriteString("| repo | owner | commits | branches | chunks | chunk bytes |\n|---|---|---:|---:|---:|---:|\n")
	for _, id := range repoOrder {
		r := repos[id]
		if ns != "" && r.Namespace != ns {
			continue
		}
		sb.WriteString("| " + link(r.ID, r.ID) + " | `" + short(r.Owner.String()) + "…` | " +
			itoa(r.seq) + " | " + itoa(len(r.refs)) + " | " + itoa(r.nChunks) +
			" | " + itoa(r.chunkBytes) + " |\n")
	}
	return sb.String()
}

func renderRepo(r *Repo) string {
	var sb strings.Builder
	sb.WriteString("# " + r.Name + "\n\n")
	sb.WriteString("Repo `" + r.ID + "` · owner `" + r.Owner.String() + "`")
	if r.Namespace != r.Owner.String() {
		sb.WriteString(" (realm `" + r.Namespace + "`)")
	}
	sb.WriteString(" · merge policy `" + r.Policy.String() + "`\n\n")
	sb.WriteString("**" + itoa(r.seq) + "** commits · **" + itoa(len(r.refs)) +
		"** branches · **" + itoa(r.nChunks) + "** chunks stored (" + itoa(r.chunkBytes) +
		" record bytes) · **" + itoa(len(r.sigs)) + "** signatures\n\n")
	if total := r.refsShared + r.refsNew; total > 0 {
		sb.WriteString("Structural sharing: " + itoa(r.refsShared) + " of " + itoa(total) +
			" chunk references reused an existing chunk (" + itoa(r.refsShared*100/total) + "%).\n\n")
	}

	sb.WriteString("## Branches\n\n| branch | head | commit | creator |\n|---|---|---|---|\n")
	for _, name := range sortedKeys(r.refs) {
		b, _ := r.branch(name)
		head, msg := "(empty)", ""
		if b.Head != "" {
			c := r.loadCommit(b.Head)
			head = link(short(hexID(c.ID)), r.ID+"/-/commit/"+hexID(c.ID))
			msg = sanitize.TableCell(c.Msg)
		}
		sb.WriteString("| " + link(b.Name, r.ID+"/-/log/"+b.Name) + " | " + head + " | " + msg +
			" | `" + short(b.Creator.String()) + "…` |\n")
	}

	if mb, ok := r.branch(MainBranch); ok && mb.Head != "" {
		h := r.loadCommit(mb.Head)
		sb.WriteString("\n## Files on main\n\n| path | lines | bytes | chunks | |\n|---|---:|---:|---:|---|\n")
		for _, f := range h.Files {
			sb.WriteString("| " + link(f.Path, r.ID+"/-/blob/main/"+f.Path) + " | " + itoa(f.Lines) + " | " +
				itoa(f.Bytes) + " | " + itoa(len(r.manifest(f))/chunk.EntrySize) + " | " +
				link("blame", r.ID+"/-/blame/main/"+f.Path) + " |\n")
		}
	}
	sb.WriteString("\n" + link("History", r.ID+"/-/log") + "\n")
	return sb.String()
}

func renderBlob(r *Repo, ref, p string) string {
	c := r.resolve(ref)
	f, ok := c.file(p)
	if !ok {
		return "# Not found\n\nNo file " + sanitize.InlineCode(p) + " at " + sanitize.InlineCode(ref) + ".\n"
	}
	es := chunk.Entries(r.manifest(f))
	id := hexID(c.ID)
	var sb strings.Builder
	sb.WriteString("# " + r.Name + " / " + sanitize.InlineText(p) + "\n\n")
	sb.WriteString("At " + sanitize.InlineCode(ref) + " = " + link(short(id), r.ID+"/-/commit/"+id) +
		" · " + itoa(f.Lines) + " lines · " + itoa(f.Bytes) + " bytes · " + itoa(len(es)) +
		" chunks · " + link("blame", r.ID+"/-/blame/"+ref+"/"+p) + " · " + link("history", r.ID+"/-/log/"+ref) + "\n\n")
	sb.WriteString(sanitize.CodeBlock(r.textOf(es)))
	sb.WriteString("\n")
	if _, isBranch := r.branch(ref); isBranch {
		sb.WriteString("## Patch lines\n\nReplace lines `from`..`to` (1-based, inclusive; `to = from-1` inserts). ")
		sb.WriteString("Only the repo owner or the branch creator can commit directly.\n\n")
		sb.WriteString("<gno-form exec=\"Patch\">\n")
		sb.WriteString("<gno-input name=\"repo\" value=\"" + r.ID + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"branch\" value=\"" + ref + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"path\" value=\"" + p + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"from\" type=\"number\" placeholder=\"from line\" />\n")
		sb.WriteString("<gno-input name=\"to\" type=\"number\" placeholder=\"to line\" />\n")
		sb.WriteString("<gno-textarea name=\"text\" rows=\"8\" placeholder=\"replacement lines\" />\n")
		sb.WriteString("<gno-input name=\"parentHash\" value=\"" + id + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"msg\" placeholder=\"commit message\" />\n")
		sb.WriteString("</gno-form>\n")
	}
	return sb.String()
}

func renderLog(r *Repo, ref string) string {
	var sb strings.Builder
	sb.WriteString("# " + r.Name + " history: " + sanitize.InlineCode(ref) + "\n\n")
	sb.WriteString("| seq | commit | message | lines | new chunks | shared | new bytes | height |\n")
	sb.WriteString("|---:|---|---|---|---:|---:|---:|---:|\n")
	c := r.resolve(ref)
	for i := 0; i < 50; i++ {
		id := hexID(c.ID)
		sb.WriteString("| " + itoa(c.Seq) + " | " + link(short(id), r.ID+"/-/commit/"+id) + " | " +
			sanitize.TableCell(c.Msg) + " | +" + itoa(c.Ins) + " −" + itoa(c.Del) + " | " + itoa(c.NewChunks) +
			" | " + itoa(c.Shared) + " | " + itoa(c.NewBytes) + " | " + strconv.FormatInt(c.Height, 10) + " |\n")
		if len(c.Parents) == 0 {
			break
		}
		c = r.loadCommit(c.Parents[0])
	}
	return sb.String()
}

func renderCommit(r *Repo, ref string) string {
	c := r.resolve(ref)
	id := hexID(c.ID)
	var sb strings.Builder
	sb.WriteString("# Commit " + short(id) + "\n\n")
	sb.WriteString("> " + sanitize.InlineText(c.Msg) + "\n\n")
	sb.WriteString("- id: `" + id + "`\n- seq: " + itoa(c.Seq) + " · height: " + strconv.FormatInt(c.Height, 10) + "\n")
	sb.WriteString("- author: `" + c.Author.String() + "`")
	if c.AuthorPkg != "" {
		sb.WriteString(" (realm `" + c.AuthorPkg + "`)")
	}
	sb.WriteString("\n- changed: " + sanitize.InlineCode(c.Path) + " · +" + itoa(c.Ins) + " −" + itoa(c.Del) + " lines\n")
	sb.WriteString("- storage: " + itoa(c.NewChunks) + " new chunks (" + itoa(c.NewBytes) + " record bytes), " +
		itoa(c.Shared) + " chunks shared with earlier versions\n")
	if len(c.Parents) > 0 {
		p := r.loadCommit(c.Parents[0])
		sb.WriteString("- parent: " + link(short(hexID(p.ID)), r.ID+"/-/commit/"+hexID(p.ID)) + "\n\n")
		sb.WriteString(renderDiffBody(r, p, c, c.Path))
	} else {
		sb.WriteString("- root commit\n")
	}
	return sb.String()
}

func renderDiff(r *Repo, a, b, p string) string {
	ca, cb := r.resolve(a), r.resolve(b)
	ia, ib := hexID(ca.ID), hexID(cb.ID)
	var sb strings.Builder
	sb.WriteString("# Redline " + sanitize.InlineText(p) + "\n\n")
	sb.WriteString(link(short(ia), r.ID+"/-/commit/"+ia) + " → " + link(short(ib), r.ID+"/-/commit/"+ib) + "\n\n")
	sb.WriteString(renderDiffBody(r, ca, cb, p))
	return sb.String()
}

func renderDiffBody(r *Repo, a, b *commit, p string) string {
	ea, _ := r.entries(a, p)
	eb, _ := r.entries(b, p)
	hs, ins, del := r.diffEntries(ea, eb)
	out := "**+" + itoa(ins) + " −" + itoa(del) + "** lines in " + itoa(len(hs)) + " hunks (" +
		itoa(chunk.CountLines(ea)) + " → " + itoa(chunk.CountLines(eb)) + " lines)\n\n"
	if len(hs) == 0 {
		return out + "_No differences._\n"
	}
	return out + sanitize.LanguageCodeBlock("diff", diff.Unified(hs))
}

func renderBlame(r *Repo, ref, p string) string {
	c := r.resolve(ref)
	es, ok := r.entries(c, p)
	if !ok {
		return "# Not found\n\nNo file " + sanitize.InlineCode(p) + ".\n"
	}
	var sb strings.Builder
	sb.WriteString("# Blame " + sanitize.InlineText(p) + " at " + sanitize.InlineCode(ref) + "\n\n")
	sb.WriteString("| # | commit | line |\n|---:|---|---|\n")
	for i, l := range r.linesOf(es) {
		cell := "?"
		if id := r.idAtSeq(int(l.Origin)); id != "" {
			cell = link(short(hexID(id)), r.ID+"/-/commit/"+hexID(id))
		}
		text := sanitize.TableCell(l.Text)
		if text == "" {
			text = " "
		}
		sb.WriteString("| " + itoa(i+1) + " | " + cell + " | " + text + " |\n")
	}
	return sb.String()
}

// sortedKeys returns map keys in byte order (insertion sort: maps here
// hold a handful of branches or signers).
func sortedKeys(m map[string]string) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		i := len(out)
		out = append(out, k)
		for i > 0 && out[i-1] > k {
			out[i] = out[i-1]
			i--
		}
		out[i] = k
	}
	return out
}
