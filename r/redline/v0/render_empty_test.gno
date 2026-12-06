package redline

import (
	"strings"
	"testing"
)

// In-package test: a fresh realm renders the empty home page.
func TestRenderEmptyHome(t *testing.T) {
	if !strings.Contains(Render(""), "No repositories yet") {
		t.Fatal(Render(""))
	}
}
