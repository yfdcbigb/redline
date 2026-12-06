package main

import (
	"bytes"
	"strings"
	"testing"
)

func TestReturnedString(t *testing.T) {
	out := "(\"0a1b2c\" string)\n\n\nOK!\nGAS WANTED: 3000000000\nGAS USED:   18079904\n"
	if got := returnedString(out); got != "0a1b2c" {
		t.Errorf("got %q", got)
	}
	if got := returnedString("OK!\n"); got != "" {
		t.Errorf("got %q", got)
	}
}

func TestPushUsageErrors(t *testing.T) {
	var out, errb bytes.Buffer
	if code := run([]string{"push", "x.md"}, &out, &errb); code != 2 || !strings.Contains(errb.String(), "-repo") {
		t.Errorf("missing -repo: code %d, %q", code, errb.String())
	}
	errb.Reset()
	if code := run([]string{"push", "-repo", "a/b", "-broadcast", "x.md"}, &out, &errb); code != 2 || !strings.Contains(errb.String(), "-key") {
		t.Errorf("missing -key: code %d, %q", code, errb.String())
	}
	errb.Reset()
	if code := run([]string{"nope"}, &out, &errb); code != 2 {
		t.Errorf("unknown command: code %d", code)
	}
}
