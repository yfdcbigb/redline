// Package hello is a tiny pure package used to try `redline pkgdiff`.
package hello

import "strings"

// Greeting is the default salutation.
const Greeting = "Hello"

// Hello greets name. An empty name greets everyone.
func Hello(name string) string {
	if name == "" {
		name = "everyone"
	}
	return Greeting + ", " + name + "!"
}

// HelloAll greets every name, one per line.
func HelloAll(names []string) string {
	out := make([]string, len(names))
	for i, n := range names {
		out[i] = Hello(n)
	}
	return strings.Join(out, "\n")
}

// Shout greets name in upper case.
func Shout(name string) string {
	return strings.ToUpper(Hello(name))
}
