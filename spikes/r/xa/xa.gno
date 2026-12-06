// Package xa is spike 1/6: the caller realm. It cross-calls xb and
// embeds xb.Render() output inside its own Render().
package xa

import "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/spike/xb"

var lastResult string

// CallB crosses into xb with this realm's identity.
func CallB(cur realm, note string) string {
	lastResult = xb.Poke(cross(cur), note)
	return lastResult
}

// Render calls another realm's Render on-chain (static import).
func Render(path string) string {
	return "# xa\nlast: " + lastResult + "\n\n## embedded xb.Render(\"from-xa\")\n\n" + xb.Render("from-xa")
}
