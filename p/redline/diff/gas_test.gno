package diff

import (
	"strconv"
	"strings"
	"testing"
)

// Spike 4 fixtures: 300 lines x ~160 chars, 10% of lines changed
// (every 10th line rewritten), so D = 60 (30 deletes + 30 inserts).
// Each test prints "--- GAS:" under `gno test -v`; the diff cost is
// GasMyers300 minus GasBaseline300.

func fixture(n, every int) ([]string, []string) {
	pad := strings.Repeat("lorem ipsum dolor sit amet ", 6) // 162 chars
	a := make([]string, n)
	b := make([]string, n)
	for i := 0; i < n; i++ {
		a[i] = strconv.Itoa(i) + " " + pad
		if every > 0 && i%every == 5%every {
			b[i] = strconv.Itoa(i) + " EDITED " + pad
		} else {
			b[i] = a[i]
		}
	}
	return a, b
}

func TestGasBaseline300(t *testing.T) {
	a, b := fixture(300, 10)
	if len(a) != 300 || len(b) != 300 || len(a[0]) < 160 {
		t.Fatal("fixture")
	}
}

func TestGasMyers300(t *testing.T) {
	a, b := fixture(300, 10)
	e := Myers(a, b)
	ins, del := Stats(e)
	if ins != 30 || del != 30 {
		t.Fatalf("ins=%d del=%d", ins, del)
	}
}

func TestGasMyersHunks300(t *testing.T) {
	a, b := fixture(300, 10)
	u := Unified(Hunks(Myers(a, b), 3))
	if len(u) == 0 {
		t.Fatal("empty")
	}
}

// Worst realistic case for the demo: 300 lines, every 2nd line changed (D=300).
func TestGasMyers300Heavy(t *testing.T) {
	a, b := fixture(300, 2)
	e := Myers(a, b)
	ins, del := Stats(e)
	if ins != 150 || del != 150 {
		t.Fatalf("ins=%d del=%d", ins, del)
	}
}
