// Package rpc is a minimal client for a gno.land node's JSON-RPC
// abci_query endpoint (stdlib only).
//
// Wire format, observed against gnodev and onyx-1 (gno v1.8.1):
//
//	POST <remote>/  {"jsonrpc":"2.0","id":1,"method":"abci_query",
//	                 "params":{"path":"vm/qeval","data":"<base64>"}}
//	-> {"result":{"response":{"ResponseBase":{"Error":null|{"@type":..,"value":"msg"},
//	                 "Data":"<base64>","Log":".."},"Value":null,...}}}
//
// Request and response bytes are base64 (amino JSON []byte). On failure
// ResponseBase.Error.value carries the message (e.g. a realm panic text)
// and Data is null.
//
//   - vm/qeval      data "<pkgpath>.<expr>" -> `("text" string)` (Go-quoted)
//   - vm/qeval_json data "<pkgpath>.<expr>" -> {"results":[{"T":..,"V":{"@type":"/gno.StringValue","value":"text"}}]}
//   - vm/qfile      data "<pkgpath>"           -> file names, "\n"-separated
//     data "<pkgpath>/<file>"    -> raw file body
package rpc

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// Client talks to one node.
type Client struct {
	URL  string // e.g. http://127.0.0.1:26657
	HTTP *http.Client
}

// New accepts "host:port" (http assumed) or a full http(s) URL.
func New(remote string) *Client {
	return &Client{URL: NormalizeRemote(remote), HTTP: &http.Client{Timeout: 60 * time.Second}}
}

// NormalizeRemote turns "host:port" into "http://host:port" and strips a
// trailing slash.
func NormalizeRemote(remote string) string {
	r := strings.TrimSpace(remote)
	if !strings.Contains(r, "://") {
		r = "http://" + r
	}
	return strings.TrimRight(r, "/")
}

// QueryError is a query the node answered with an error (for example a
// panic inside the evaluated expression).
type QueryError struct {
	Path string
	Msg  string
}

func (e *QueryError) Error() string { return e.Path + ": " + e.Msg }

type rpcRequest struct {
	JSONRPC string      `json:"jsonrpc"`
	ID      int         `json:"id"`
	Method  string      `json:"method"`
	Params  interface{} `json:"params"`
}

type rpcResponse struct {
	Error *struct {
		Code    int    `json:"code"`
		Message string `json:"message"`
		Data    string `json:"data"`
	} `json:"error"`
	Result *struct {
		Response struct {
			ResponseBase struct {
				Error json.RawMessage `json:"Error"`
				Data  []byte          `json:"Data"` // base64 in JSON
				Log   string          `json:"Log"`
			} `json:"ResponseBase"`
		} `json:"response"`
	} `json:"result"`
}

// ABCIQuery runs an abci_query and returns the decoded Data bytes.
func (c *Client) ABCIQuery(path string, data []byte) ([]byte, error) {
	body, _ := json.Marshal(rpcRequest{
		JSONRPC: "2.0", ID: 1, Method: "abci_query",
		Params: map[string]string{"path": path, "data": base64.StdEncoding.EncodeToString(data)},
	})
	resp, err := c.HTTP.Post(c.URL+"/", "application/json", bytes.NewReader(body))
	if err != nil {
		return nil, fmt.Errorf("rpc %s: %w", c.URL, err)
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("rpc %s: %w", c.URL, err)
	}
	return parseQueryResponse(path, resp.StatusCode, raw)
}

func parseQueryResponse(path string, status int, raw []byte) ([]byte, error) {
	var r rpcResponse
	if err := json.Unmarshal(raw, &r); err != nil {
		snip := string(raw)
		if len(snip) > 200 {
			snip = snip[:200] + "..."
		}
		return nil, fmt.Errorf("%s: HTTP %d, not a JSON-RPC response: %q", path, status, snip)
	}
	if r.Error != nil {
		return nil, fmt.Errorf("%s: rpc error %d: %s %s", path, r.Error.Code, r.Error.Message, r.Error.Data)
	}
	if r.Result == nil {
		return nil, fmt.Errorf("%s: empty JSON-RPC result", path)
	}
	rb := r.Result.Response.ResponseBase
	if len(rb.Error) > 0 && string(rb.Error) != "null" {
		// A StringError carries its text in "value"; typed errors such as
		// /vm.InvalidPackageError have no value and the text is only in
		// the Log's "Msg Traces" section.
		var e struct {
			Type  string          `json:"@type"`
			Value json.RawMessage `json:"value"`
		}
		_ = json.Unmarshal(rb.Error, &e)
		var msg string
		if json.Unmarshal(e.Value, &msg) != nil || msg == "" {
			msg = traceMessage(rb.Log)
			if msg == "" {
				msg = firstLine(rb.Log)
			}
			if t := strings.TrimPrefix(e.Type, "/"); t != "" {
				if msg == "" {
					msg = t
				} else {
					msg += " (" + t + ")"
				}
			}
		}
		return nil, &QueryError{Path: path, Msg: msg}
	}
	return rb.Data, nil
}

// traceMessage returns the message of the first "Msg Traces:" entry of a
// tm2 error log ("    0  /path/errors.go:103 - <message>").
func traceMessage(log string) string {
	_, rest, ok := strings.Cut(log, "Msg Traces:\n")
	if !ok {
		return ""
	}
	line, _, _ := strings.Cut(rest, "\n")
	if _, msg, ok := strings.Cut(line, " - "); ok {
		return strings.TrimSpace(msg)
	}
	return ""
}

func firstLine(s string) string {
	s = strings.TrimPrefix(s, "--= Error =--\n")
	if i := strings.IndexByte(s, '\n'); i >= 0 {
		s = s[:i]
	}
	return s
}

// EvalString evaluates expr in pkgPath (read-only) and returns its single
// string result. It uses vm/qeval_json and falls back to vm/qeval.
func (c *Client) EvalString(pkgPath, expr string) (string, error) {
	data := []byte(pkgPath + "." + expr)
	out, err := c.ABCIQuery("vm/qeval_json", data)
	if err == nil {
		return ParseEvalJSONString(out)
	}
	var qe *QueryError
	if errors.As(err, &qe) && !strings.Contains(qe.Msg, "unknown vm query endpoint") {
		return "", err
	}
	out, err = c.ABCIQuery("vm/qeval", data)
	if err != nil {
		return "", err
	}
	return ParseEvalString(out)
}

// ParseEvalJSONString extracts the string from a vm/qeval_json answer.
func ParseEvalJSONString(b []byte) (string, error) {
	var r struct {
		Results []struct {
			V struct {
				Type  string `json:"@type"`
				Value string `json:"value"`
			} `json:"V"`
		} `json:"results"`
	}
	if err := json.Unmarshal(b, &r); err != nil {
		return "", fmt.Errorf("qeval_json: %w in %q", err, trunc(b))
	}
	if len(r.Results) != 1 {
		return "", fmt.Errorf("qeval_json: want 1 result, got %d", len(r.Results))
	}
	if r.Results[0].V.Type != "/gno.StringValue" {
		return "", fmt.Errorf("qeval_json: result is %s, not a string", r.Results[0].V.Type)
	}
	return r.Results[0].V.Value, nil
}

// ParseEvalString extracts the string from a vm/qeval answer
// `("text" string)`; the text is Go-quoted.
func ParseEvalString(b []byte) (string, error) {
	s := strings.TrimSpace(string(b))
	if !strings.HasPrefix(s, "(") || !strings.HasSuffix(s, " string)") {
		return "", fmt.Errorf("qeval: not a single string result: %q", trunc(b))
	}
	q := s[1 : len(s)-len(" string)")]
	v, err := strconv.Unquote(q)
	if err != nil {
		return "", fmt.Errorf("qeval: %w in %q", err, trunc(b))
	}
	return v, nil
}

func trunc(b []byte) string {
	if len(b) > 200 {
		return string(b[:200]) + "..."
	}
	return string(b)
}

// QFile runs vm/qfile: pkgPath alone lists file names, pkgPath+"/"+name
// returns a file body.
func (c *Client) QFile(arg string) (string, error) {
	b, err := c.ABCIQuery("vm/qfile", []byte(arg))
	if err != nil {
		return "", err
	}
	return string(b), nil
}

// PackageFiles lists the files of a package (sorted as the node returns them).
func (c *Client) PackageFiles(pkgPath string) ([]string, error) {
	s, err := c.QFile(pkgPath)
	if err != nil {
		return nil, err
	}
	var out []string
	for _, l := range strings.Split(s, "\n") {
		if l = strings.TrimSpace(l); l != "" {
			out = append(out, l)
		}
	}
	return out, nil
}

// Paths runs vm/qpaths with a prefix (or "@user"), limit 0 = node default.
func (c *Client) Paths(prefix string, limit int) ([]string, error) {
	p := "vm/qpaths"
	if limit > 0 {
		p += "?limit=" + strconv.Itoa(limit)
	}
	b, err := c.ABCIQuery(p, []byte(prefix))
	if err != nil {
		return nil, err
	}
	var out []string
	for _, l := range strings.Split(string(b), "\n") {
		if l != "" {
			out = append(out, l)
		}
	}
	return out, nil
}
