package hello

import "strconv"

// Count greets name n times, numbered.
func Count(name string, n int) string {
	s := ""
	for i := 1; i <= n; i++ {
		s += strconv.Itoa(i) + ". " + Hello(name) + "\n"
	}
	return s
}
