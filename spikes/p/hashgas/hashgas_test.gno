package hashgas

import (
	"encoding/hex"
	"strings"
	"testing"
)

var buf10k = []byte(strings.Repeat("0123456789abcdef", 640)) // 10240 bytes

func TestBaseline(t *testing.T) {
	if len(buf10k) != 10240 {
		t.Fatal("len")
	}
}

func TestSha256_10KB(t *testing.T) {
	h := Sha(buf10k)
	if len(hex.EncodeToString(h[:])) != 64 {
		t.Fatal("hex")
	}
}

func TestSha256_10KB_x10(t *testing.T) {
	for i := 0; i < 10; i++ {
		Sha(buf10k)
	}
}

func TestSha256_160B_x300(t *testing.T) {
	line := buf10k[:160]
	for i := 0; i < 300; i++ {
		Sha(line)
	}
}

func TestFnv64_10KB(t *testing.T) {
	if Fnv64a(buf10k) == 0 {
		t.Fatal("zero")
	}
}

func TestShaKnownVector(t *testing.T) {
	h := Sha([]byte("abc"))
	if hex.EncodeToString(h[:]) != "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" {
		t.Fatal("vector")
	}
}
