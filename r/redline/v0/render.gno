package redline

import (
	"strconv"
	"strings"

	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk"
	"gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff"
	"gno.land/p/nt/markdown/sanitize/v0"
)

const realmURL = "/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0"

// Render routes:
//
//	""                              repo list
//	"{repo}"                        branches, files, numbers
//	"{repo}/blob/{ref}/{path}"      file at ref + patch form
//	"{repo}/log[/{ref}]"            first-parent history
//	"{repo}/commit/{id}"            commit + diff vs its parent
//	"{repo}/diff/{a}..{b}/{path}"   redline between two refs
//	"{repo}/blame/{ref}/{path}"     per-line origin commit
func Render(path string) string {
	if i := strings.Index(path, "?"); i >= 0 {
		path = path[:i]
	}
	path = strings.Trim(path, "/")
	if path == "" {
		return renderHome()
	}
	parts := strings.Split(path, "/")
	rv := repos.Get(parts[0])
	if rv == nil {
		return "# Not found\n\nNo repo " + sanitize.InlineCode(parts[0]) + ". [All repos](" + realmURL + ")\n"
	}
	r := rv.(*Repo)
	if len(parts) == 1 {
		return renderRepo(r)
	}
	rest := parts[2:]
	switch parts[1] {
	case "blob":
		if len(rest) >= 2 {
			return renderBlob(r, rest[0], strings.Join(rest[1:], "/"))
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
		if len(rest) >= 2 {
			return renderBlame(r, rest[0], strings.Join(rest[1:], "/"))
		}
	}
	return "# Not found\n\nUnknown route " + sanitize.InlineCode(path) + ".\n"
}

func link(text, p string) string {
	return "[" + text + "](" + realmURL + ":" + p + ")"
}

func short(id string) string {
	if len(id) > 8 {
		return id[:8]
	}
	return id
}

func itoa(n int) string { return strconv.Itoa(n) }

func renderHome() string {
	var sb strings.Builder
	sb.WriteString("# Redline\n\n")
	sb.WriteString("Versioned documents on gno.land: commit, branch, redline (diff), blame and sign exact versions. ")
	sb.WriteString("Diffs are computed on-chain by `p/…/redline/diff` (Myers O(ND)).\n\n")
	if repos.Size() == 0 {
		sb.WriteString("_No repositories yet._ Create one with `CreateRepo(name, policySpec)`.\n")
		return sb.String()
	}
	sb.WriteString("| repo | owner | commits | branches | chunks | chunk bytes |\n|---|---|---:|---:|---:|---:|\n")
	repos.Iterate("", "", func(k string, v any) bool {
		r := v.(*Repo)
		sb.WriteString("| " + link(r.Name, r.Name) + " | `" + short(r.Owner.String()) + "…` | " +
			itoa(r.commits.Size()) + " | " + itoa(r.branches.Size()) + " | " + itoa(r.chunks.Size()) +
			" | " + itoa(r.chunkBytes) + " |\n")
		return false
	})
	return sb.String()
}

func renderRepo(r *Repo) string {
	var sb strings.Builder
	sb.WriteString("# " + r.Name + "\n\n")
	sb.WriteString("Owner `" + r.Owner.String() + "` · merge policy `" + r.Policy.String() + "`\n\n")

	shared, fresh := 0, 0
	r.commits.Iterate("", "", func(k string, v any) bool {
		c := v.(*CommitNode)
		shared += c.SharedChunks
		fresh += c.NewChunks
		return false
	})
	sb.WriteString("**" + itoa(r.commits.Size()) + "** commits · **" + itoa(r.branches.Size()) +
		"** branches · **" + itoa(r.chunks.Size()) + "** chunks stored (" + itoa(r.chunkBytes) +
		" payload bytes) · **" + itoa(r.sigs.Size()) + "** signatures\n\n")
	if shared+fresh > 0 {
		sb.WriteString("Structural sharing: " + itoa(shared) + " of " + itoa(shared+fresh) +
			" chunk references reused an existing chunk (" + itoa(shared*100/(shared+fresh)) + "%).\n\n")
	}

	sb.WriteString("## Branches\n\n| branch | head | commit | creator |\n|---|---|---|---|\n")
	r.branches.Iterate("", "", func(k string, v any) bool {
		b := v.(*BranchRef)
		head, msg := "(empty)", ""
		if b.Head != nil {
			head = link(short(b.Head.ID), r.Name+"/commit/"+b.Head.ID)
			msg = sanitize.TableCell(b.Head.Msg)
		}
		sb.WriteString("| " + link(b.Name, r.Name+"/log/"+b.Name) + " | " + head + " | " + msg +
			" | `" + short(b.Creator.String()) + "…` |\n")
		return false
	})

	if mb := r.branches.Get(MainBranch); mb != nil && mb.(*BranchRef).Head != nil {
		h := mb.(*BranchRef).Head
		sb.WriteString("\n## Files on main\n\n| path | lines | bytes | chunks | |\n|---|---:|---:|---:|---|\n")
		for _, f := range h.Files {
			sb.WriteString("| " + link(f.Path, r.Name+"/blob/main/"+f.Path) + " | " + itoa(f.Lines) + " | " +
				itoa(f.Bytes) + " | " + itoa(len(f.Manifest)/chunk.IDSize) + " | " +
				link("blame", r.Name+"/blame/main/"+f.Path) + " |\n")
		}
	}
	sb.WriteString("\n" + link("History", r.Name+"/log") + "\n")
	return sb.String()
}

func renderBlob(r *Repo, ref, p string) string {
	c := r.resolve(ref)
	f, ok := findFile(c, p)
	if !ok {
		return "# Not found\n\nNo file " + sanitize.InlineCode(p) + " at " + sanitize.InlineCode(ref) + ".\n"
	}
	var sb strings.Builder
	sb.WriteString("# " + r.Name + " / " + sanitize.InlineText(p) + "\n\n")
	sb.WriteString("At " + sanitize.InlineCode(ref) + " = " + link(short(c.ID), r.Name+"/commit/"+c.ID) +
		" · " + itoa(f.Lines) + " lines · " + itoa(f.Bytes) + " bytes · " + itoa(len(f.Manifest)/chunk.IDSize) +
		" chunks · " + link("blame", r.Name+"/blame/"+ref+"/"+p) + " · " + link("history", r.Name+"/log/"+ref) + "\n\n")
	sb.WriteString(sanitize.CodeBlock(diff.JoinLines(chunk.Texts(r.fileLines(f)))))
	sb.WriteString("\n")
	if bv := r.branches.Get(ref); bv != nil {
		sb.WriteString("## Patch lines\n\nReplace lines `from`..`to` (1-based, inclusive; `to = from-1` inserts). ")
		sb.WriteString("Only the repo owner or the branch creator can commit directly.\n\n")
		sb.WriteString("<gno-form exec=\"Patch\">\n")
		sb.WriteString("<gno-input name=\"repo\" value=\"" + r.Name + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"branch\" value=\"" + ref + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"path\" value=\"" + p + "\" readonly=\"true\" />\n")
		sb.WriteString("<gno-input name=\"from\" type=\"number\" placeholder=\"from line\" />\n")
		sb.WriteString("<gno-input name=\"to\" type=\"number\" placeholder=\"to line\" />\n")
		sb.WriteString("<gno-textarea name=\"text\" rows=\"8\" placeholder=\"replacement lines\" />\n")
		sb.WriteString("<gno-input name=\"parentHash\" value=\"" + c.ID + "\" readonly=\"true\" />\n")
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
	for i := 0; c != nil && i < 50; i++ {
		sb.WriteString("| " + itoa(int(c.Seq)) + " | " + link(short(c.ID), r.Name+"/commit/"+c.ID) + " | " +
			sanitize.TableCell(c.Msg) + " | +" + itoa(c.Ins) + " −" + itoa(c.Del) + " | " + itoa(c.NewChunks) +
			" | " + itoa(c.SharedChunks) + " | " + itoa(c.NewBytes) + " | " + strconv.FormatInt(c.Height, 10) + " |\n")
		if len(c.Parents) == 0 {
			break
		}
		c = c.Parents[0]
	}
	return sb.String()
}

func renderCommit(r *Repo, ref string) string {
	c := r.resolve(ref)
	var sb strings.Builder
	sb.WriteString("# Commit " + short(c.ID) + "\n\n")
	sb.WriteString("> " + sanitize.InlineText(c.Msg) + "\n\n")
	sb.WriteString("- id: `" + c.ID + "`\n- seq: " + itoa(int(c.Seq)) + " · height: " + strconv.FormatInt(c.Height, 10) + "\n")
	sb.WriteString("- author: `" + c.Author.String() + "`")
	if c.AuthorPkg != "" {
		sb.WriteString(" (realm `" + c.AuthorPkg + "`)")
	}
	sb.WriteString("\n- changed: " + sanitize.InlineCode(c.Path) + " · +" + itoa(c.Ins) + " −" + itoa(c.Del) + " lines\n")
	sb.WriteString("- storage: " + itoa(c.NewChunks) + " new chunks (" + itoa(c.NewBytes) + " payload bytes), " +
		itoa(c.SharedChunks) + " chunks shared with earlier versions\n")
	if len(c.Parents) > 0 {
		p := c.Parents[0]
		sb.WriteString("- parent: " + link(short(p.ID), r.Name+"/commit/"+p.ID) + "\n\n")
		sb.WriteString(renderDiffBody(r, p.ID, c.ID, c.Path))
	} else {
		sb.WriteString("- root commit\n")
	}
	return sb.String()
}

func renderDiff(r *Repo, a, b, p string) string {
	ca, cb := r.resolve(a), r.resolve(b)
	var sb strings.Builder
	sb.WriteString("# Redline " + sanitize.InlineText(p) + "\n\n")
	sb.WriteString(link(short(ca.ID), r.Name+"/commit/"+ca.ID) + " → " + link(short(cb.ID), r.Name+"/commit/"+cb.ID) + "\n\n")
	sb.WriteString(renderDiffBody(r, ca.ID, cb.ID, p))
	return sb.String()
}

func renderDiffBody(r *Repo, a, b, p string) string {
	la, lb := r.linesAt(a, p), r.linesAt(b, p)
	edits := diff.Myers(la, lb)
	ins, del := diff.Stats(edits)
	hs := diff.Hunks(edits, 3)
	out := "**+" + itoa(ins) + " −" + itoa(del) + "** lines in " + itoa(len(hs)) + " hunks (" +
		itoa(len(la)) + " → " + itoa(len(lb)) + " lines)\n\n"
	if len(hs) == 0 {
		return out + "_No differences._\n"
	}
	return out + sanitize.LanguageCodeBlock("diff", diff.Unified(hs))
}

func renderBlame(r *Repo, ref, p string) string {
	c := r.resolve(ref)
	f, ok := findFile(c, p)
	if !ok {
		return "# Not found\n\nNo file " + sanitize.InlineCode(p) + ".\n"
	}
	var sb strings.Builder
	sb.WriteString("# Blame " + sanitize.InlineText(p) + " at " + sanitize.InlineCode(ref) + "\n\n")
	sb.WriteString("| # | commit | line |\n|---:|---|---|\n")
	for i, l := range r.fileLines(f) {
		cell := "?"
		if v := r.bySeq.Get(seqKey(l.Origin)); v != nil {
			oc := v.(*CommitNode)
			cell = link(short(oc.ID), r.Name+"/commit/"+oc.ID)
		}
		text := sanitize.TableCell(l.Text)
		if text == "" {
			text = " "
		}
		sb.WriteString("| " + itoa(i+1) + " | " + cell + " | " + text + " |\n")
	}
	return sb.String()
}
