package rpc

import (
	"encoding/base64"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// Responses captured from a local gnodev (gno v1.8.1).
const okEmptyHead = `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":null,"Data":"KCIiIHN0cmluZyk=","Events":null,"Info":""},"Key":null,"Value":null,"Proof":null,"Height":"0"}}}`

const okEmptyHeadJSON = `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":null,"Data":"eyJyZXN1bHRzIjpbeyJUIjp7IkB0eXBlIjoiL2duby5QcmltaXRpdmVUeXBlIiwidmFsdWUiOiIxNiJ9LCJWIjp7IkB0eXBlIjoiL2duby5TdHJpbmdWYWx1ZSIsInZhbHVlIjoiIn19XX0=","Events":null,"Info":""},"Key":null,"Value":null,"Proof":null,"Height":"0"}}}`

const errUnknownRepo = `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":{"@type":"/abci.StringError","value":"redline: unknown repo \"nobody/x\" (ids are <creator>/<name>)"},"Data":null,"Events":null,"Log":"--= Error =--\nData: ...","Info":""},"Key":null,"Value":null,"Proof":null,"Height":"0"}}}`

// A typed error: no "value", the text is in the Log's Msg Traces.
const errNoPackage = `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":{"@type":"/vm.InvalidPackageError"},"Data":null,"Events":null,"Log":"--= Error =--\nData: \u0026vm.InvalidPackageError{abciError:vm.abciError{}}\nMsg Traces:\n    0  C:/x/tm2/pkg/errors/errors.go:103 - package \"gno.land/p/nope/x\" is not available\nStack Trace:\n    0  C:/x/errors.go:93\n","Info":""},"Key":null,"Value":null,"Proof":null,"Height":"0"}}}`

func TestParseQueryResponse(t *testing.T) {
	b, err := parseQueryResponse("vm/qeval", 200, []byte(okEmptyHead))
	if err != nil || string(b) != `("" string)` {
		t.Fatalf("got %q, %v", b, err)
	}
	s, err := ParseEvalString(b)
	if err != nil || s != "" {
		t.Fatalf("ParseEvalString: %q %v", s, err)
	}
	b, err = parseQueryResponse("vm/qeval_json", 200, []byte(okEmptyHeadJSON))
	if err != nil {
		t.Fatal(err)
	}
	if s, err := ParseEvalJSONString(b); err != nil || s != "" {
		t.Fatalf("ParseEvalJSONString: %q %v", s, err)
	}
	_, err = parseQueryResponse("vm/qeval", 200, []byte(errUnknownRepo))
	var qe *QueryError
	if !errors.As(err, &qe) || qe.Msg != `redline: unknown repo "nobody/x" (ids are <creator>/<name>)` {
		t.Fatalf("error: %v", err)
	}
	_, err = parseQueryResponse("vm/qfile", 200, []byte(errNoPackage))
	if !errors.As(err, &qe) || qe.Msg != `package "gno.land/p/nope/x" is not available (vm.InvalidPackageError)` {
		t.Fatalf("typed error: %v", err)
	}
	if _, err := parseQueryResponse("vm/qeval", 502, []byte("<html>bad gateway</html>")); err == nil {
		t.Fatal("HTML accepted")
	}
	if _, err := parseQueryResponse("x", 200, []byte(`{"jsonrpc":"2.0","id":1,"error":{"code":-32602,"message":"Invalid params","data":"boom"}}`)); err == nil {
		t.Fatal("rpc error accepted")
	}
}

func TestParseEvalString(t *testing.T) {
	s, err := ParseEvalString([]byte(`("line 1\nit's \"q\"\n" string)`))
	if err != nil || s != "line 1\nit's \"q\"\n" {
		t.Fatalf("%q %v", s, err)
	}
	if _, err := ParseEvalString([]byte(`(3 int)`)); err == nil {
		t.Fatal("int accepted")
	}
	if _, err := ParseEvalJSONString([]byte(`{"results":[{"T":{},"V":{"@type":"/gno.PrimitiveValue","value":"3"}}]}`)); err == nil {
		t.Fatal("non-string accepted")
	}
}

func TestNormalizeRemote(t *testing.T) {
	cases := map[string]string{
		"127.0.0.1:26657":                         "http://127.0.0.1:26657",
		"https://rpc.onyx.testnets.gno.land:443/": "https://rpc.onyx.testnets.gno.land:443",
		"http://localhost:36657":                  "http://localhost:36657",
	}
	for in, want := range cases {
		if got := NormalizeRemote(in); got != want {
			t.Errorf("%s -> %s, want %s", in, got, want)
		}
	}
}

// fakeNode answers abci_query like a gno.land node, from a map of
// "path|data" to (data, error message).
func fakeNode(t *testing.T, answers map[string][2]string) *httptest.Server {
	return httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		var path, data string
		// tiny extraction, enough for our own requests
		path = between(string(body), `"path":"`, `"`)
		d64 := between(string(body), `"data":"`, `"`)
		raw, _ := base64.StdEncoding.DecodeString(d64)
		data = string(raw)
		a, ok := answers[path+"|"+data]
		if !ok {
			a = [2]string{"", "unknown vm query endpoint " + path}
		}
		if a[1] != "" {
			fmt.Fprintf(w, `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":{"@type":"/abci.StringError","value":%q},"Data":null}}}}`, a[1])
			return
		}
		fmt.Fprintf(w, `{"jsonrpc":"2.0","id":1,"result":{"response":{"ResponseBase":{"Error":null,"Data":%q}}}}`,
			base64.StdEncoding.EncodeToString([]byte(a[0])))
	}))
}

func between(s, a, b string) string {
	i := strings.Index(s, a)
	if i < 0 {
		return ""
	}
	s = s[i+len(a):]
	j := strings.Index(s, b)
	if j < 0 {
		return ""
	}
	return s[:j]
}

func TestClientFallbackToQeval(t *testing.T) {
	srv := fakeNode(t, map[string][2]string{
		`vm/qeval|gno.land/r/x.Head("a", "b")`: {`("abc\n" string)`, ""},
		`vm/qfile|gno.land/p/x`:                {"a.gno\ngnomod.toml", ""},
		`vm/qfile|gno.land/p/x/a.gno`:          {"package x\n", ""},
	})
	defer srv.Close()
	c := New(srv.URL)
	s, err := c.EvalString("gno.land/r/x", `Head("a", "b")`)
	if err != nil || s != "abc\n" {
		t.Fatalf("%q %v", s, err)
	}
	files, err := c.PackageFiles("gno.land/p/x")
	if err != nil || len(files) != 2 || files[1] != "gnomod.toml" {
		t.Fatalf("%q %v", files, err)
	}
	body, err := c.QFile("gno.land/p/x/a.gno")
	if err != nil || body != "package x\n" {
		t.Fatalf("%q %v", body, err)
	}
}
