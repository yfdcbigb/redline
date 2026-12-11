package charterdao

import "strconv"

// Render is a minimal placeholder; the full UI (charter link, members with
// signature status, proposals, forms) comes in the next sprint step. It
// never panics: unknown paths fall back to the summary.
func Render(path string) string {
	return "# Charter DAO v1\n\nCharter repo `" + charterRepo + "` · " + strconv.Itoa(len(members)) +
		" members · " + strconv.Itoa(len(proposals)) + " proposals\n"
}
