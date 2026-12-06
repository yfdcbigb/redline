// Package hashgas is spike 3: sha256 vs pure-Gno FNV-64a gas.
package hashgas

import "crypto/sha256"

func Sha(b []byte) [32]byte { return sha256.Sum256(b) }

// Fnv64a is FNV-1a 64-bit in pure Gno.
func Fnv64a(b []byte) uint64 {
	h := uint64(14695981039346656037)
	for _, c := range b {
		h ^= uint64(c)
		h *= 1099511628211
	}
	return h
}
