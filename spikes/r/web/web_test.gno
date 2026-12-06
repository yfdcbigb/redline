package web

import (
	"strings"
	"testing"
)

func TestRender(cur realm, t *testing.T) {
	r := Render("")
	if !strings.Contains(r, "gno-textarea") {
		t.Fatal(r)
	}
	DiffGas(cross(cur), 20, 10)
	StoreDoc(cross(cur), 16)
	Revise(cross(cur), 0, 1)
}
