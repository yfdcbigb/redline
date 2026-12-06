// Package hello is a tiny pure package used to try `redline pkgdiff`.
package hello

import "strings"

// Greeting is the default salutation.
const Greeting = "Hello"

// Hello greets name.
func Hello(name string) string {
	if name == "" {
		name = "world"
	}
	return Greeting + ", " + name + "!"
}

// Shout greets name in upper case.
func Shout(name string) string {
	return strings.ToUpper(Hello(name))
}
