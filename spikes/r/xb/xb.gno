// Package xb is spike 1/6: the callee realm.
package xb

import (
	"chain/runtime"
	"chain/runtime/unsafe"
)

var (
	lastCaller     address
	lastCallerPath string
	lastOrigin     address
	calls          int
)

// Poke is a crossing function: first param is `cur realm`.
func Poke(cur realm, note string) string {
	prev := cur.Previous()
	lastCaller = prev.Address()
	lastCallerPath = prev.PkgPath()
	lastOrigin = unsafe.OriginCaller()
	calls++
	return "poked by " + prev.String() + " origin=" + lastOrigin.String() +
		" height=" + itoa(int(runtime.ChainHeight())) + " note=" + note
}

// Caller returns plain values only.
func Caller() (address, string, address, int) {
	return lastCaller, lastCallerPath, lastOrigin, calls
}

func Render(path string) string {
	return "# xb\ncalls: " + itoa(calls) + "\nlast caller: " + lastCaller.String() +
		"\nlast caller pkgpath: `" + lastCallerPath + "`\npath arg: " + path
}

func itoa(n int) string {
	if n == 0 {
		return "0"
	}
	neg := n < 0
	if neg {
		n = -n
	}
	s := ""
	for n > 0 {
		s = string(rune('0'+n%10)) + s
		n /= 10
	}
	if neg {
		s = "-" + s
	}
	return s
}
