package pack

import "testing"

func TestRoundTrip(t *testing.T) {
	w := NewWriter(16)
	vals := []uint64{0, 1, 127, 128, 300, 16383, 16384, 1<<32 - 1, 1<<63 + 5}
	for _, v := range vals {
		w.Uvarint(v)
	}
	w.String("")
	w.String("hello\nworld")
	w.Byte(7)
	w.Raw("0123456789abcdef0123456789abcdef")
	w.Int(42)
	rec := w.Done()
	r := NewReader(rec)
	for _, v := range vals {
		if got := r.Uvarint(); got != v {
			t.Fatalf("uvarint: got %d want %d", got, v)
		}
	}
	if r.String() != "" || r.String() != "hello\nworld" || r.Byte() != 7 {
		t.Fatal("string/byte mismatch")
	}
	if r.Raw(32) != "0123456789abcdef0123456789abcdef" || r.Int() != 42 || !r.Done() {
		t.Fatal("raw/int/done mismatch")
	}
}

func TestVarintSizes(t *testing.T) {
	cases := []struct {
		v    uint64
		size int
	}{{0, 1}, {127, 1}, {128, 2}, {16383, 2}, {16384, 3}, {1 << 32, 5}}
	for _, c := range cases {
		w := NewWriter(0)
		w.Uvarint(c.v)
		if w.Len() != c.size {
			t.Errorf("%d: %d bytes, want %d", c.v, w.Len(), c.size)
		}
	}
}

func TestShortRecordPanics(t *testing.T) {
	for _, rec := range []string{"", "\x80", "\x05abc"} {
		func() {
			defer func() {
				if recover() == nil {
					t.Errorf("%q: expected panic", rec)
				}
			}()
			r := NewReader(rec)
			r.String()
		}()
	}
}
