// lib.js: pure helpers and the read-only RPC client for the Redline web page.
// No DOM access here, so scripts/web-check.mjs can import this file in Node.
// Everything is a read (ABCI query or /status); nothing here signs or sends a
// transaction.

export const CHAIN_ID = "onyx-1";
export const RPC_URL = "https://rpc.onyx.testnets.gno.land";
export const GNOWEB = "https://onyx.testnets.gno.land";
export const NS = "g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt";
export const DAO_PKG = "gno.land/r/" + NS + "/charterdao/v1";
export const REDLINE_PKG = "gno.land/r/" + NS + "/redline/v0";
export const MAIN_BRANCH = "main";
export const CHARTER_PATH = "CHARTER.md";
export const MAX_PROPOSALS = 50;
export const TIMEOUT_MS = 10000;

// gnoweb URL of a realm path ("gno.land/r/..." -> "https://.../r/..."),
// with an optional Render path after ":".
export function gnowebURL(pkgPath, renderPath = "") {
  const p = pkgPath.replace(/^gno\.land/, "");
  return GNOWEB + p + (renderPath ? ":" + renderPath : "");
}

// ---------------------------------------------------------------------------
// encoding

export function b64encodeUtf8(s) {
  const bytes = new TextEncoder().encode(s);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin);
}

export function b64decodeUtf8(b64) {
  const bin = atob(b64 || "");
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder("utf-8").decode(bytes);
}

// JSON-RPC body of an abci_query. vm/qrender data is "<pkgpath>:<renderpath>",
// vm/qeval data is "<pkgpath>.<expression>" (the node rejects other forms).
export function abciBody(path, data, id = 1) {
  return JSON.stringify({
    jsonrpc: "2.0", id, method: "abci_query",
    params: { path, data: b64encodeUtf8(data) },
  });
}

export const qrenderData = (pkg, renderPath) => pkg + ":" + renderPath;
export const qevalData = (pkg, expr) => pkg + "." + expr;

// decodeAbci turns a parsed JSON-RPC response of abci_query into
// {data, error}: data is the UTF-8 payload, error the node's log (first line
// that says something) when the query failed.
export function decodeAbci(json) {
  if (!json || typeof json !== "object") return { data: null, error: "empty RPC response" };
  if (json.error) return { data: null, error: "RPC error: " + (json.error.message || JSON.stringify(json.error)) + (json.error.data ? " " + json.error.data : "") };
  const res = json.result && json.result.response;
  if (!res) return { data: null, error: "RPC response without result.response" };
  const base = res.ResponseBase || res;
  if (base.Error) return { data: null, error: errorSummary(base.Log || JSON.stringify(base.Error)) };
  return { data: b64decodeUtf8(base.Data || ""), error: null };
}

// errorSummary picks the readable line out of a gno error log (a panic
// message or a "recovered:" trace line) instead of the whole stack trace.
export function errorSummary(log) {
  const m = /format:"((?:[^"\\]|\\.)*)"/.exec(String(log)); // panic("...") from a realm
  if (m) {
    try { return unquoteGo('"' + m[1] + '"').slice(0, 300); } catch { /* fall through */ }
  }
  const lines = String(log).split("\n").map((l) => l.trim()).filter(Boolean);
  const hit = lines.find((l) => /panic|recovered:|not found|unknown|invalid/i.test(l));
  return (hit || lines[0] || "query failed").replace(/^\d+\s+\S+:\d+ - /, "").slice(0, 300);
}

// ---------------------------------------------------------------------------
// vm/qeval result parsing
//
// vm/qeval prints one result per line as "(<value> <type>)", e.g.
//   (3 int)   ("amend" string)   (true bool)   (1797572 int64)
// Strings are Go-quoted, so a newline inside a string is "\n" and every
// result stays on one line. parseQeval returns [{value, type}] with value as
// a JS string (unquoted for strings) and convenience accessors below.

export function parseQeval(text) {
  const out = [];
  let i = 0;
  const s = String(text);
  while (i < s.length) {
    while (i < s.length && /\s/.test(s[i])) i++;
    if (i >= s.length) break;
    if (s[i] !== "(") throw new Error("qeval: expected '(' at " + i + " in " + s.slice(0, 80));
    i++;
    let value;
    if (s[i] === '"') {
      const end = endOfGoString(s, i);
      value = unquoteGo(s.slice(i, end));
      i = end;
    } else {
      const sp = s.indexOf(" ", i);
      if (sp < 0) throw new Error("qeval: no type in " + s.slice(i, i + 80));
      value = s.slice(i, sp);
      i = sp;
    }
    const close = s.indexOf(")", i);
    if (close < 0) throw new Error("qeval: unterminated result");
    const type = s.slice(i, close).trim();
    out.push({ value, type });
    i = close + 1;
  }
  return out;
}

function endOfGoString(s, start) {
  for (let i = start + 1; i < s.length; i++) {
    if (s[i] === "\\") { i++; continue; }
    if (s[i] === '"') return i + 1;
  }
  throw new Error("qeval: unterminated string");
}

// unquoteGo decodes a Go double-quoted string literal (strconv.Quote output).
export function unquoteGo(q) {
  if (q.length < 2 || q[0] !== '"' || q[q.length - 1] !== '"') throw new Error("not a quoted string: " + q.slice(0, 40));
  const body = q.slice(1, -1);
  const bytes = [];
  const enc = new TextEncoder();
  const pushStr = (str) => { for (const b of enc.encode(str)) bytes.push(b); };
  const simple = { n: 10, t: 9, r: 13, a: 7, b: 8, f: 12, v: 11, "\\": 92, '"': 34, "'": 39 };
  for (let i = 0; i < body.length; i++) {
    const c = body[i];
    if (c !== "\\") {
      // copy a run of plain characters (may be multi-byte UTF-8)
      let j = i;
      while (j < body.length && body[j] !== "\\") j++;
      pushStr(body.slice(i, j));
      i = j - 1;
      continue;
    }
    const e = body[++i];
    if (e in simple) { bytes.push(simple[e]); continue; }
    if (e === "x") { bytes.push(parseInt(body.slice(i + 1, i + 3), 16)); i += 2; continue; }
    if (e === "u" || e === "U") {
      const n = e === "u" ? 4 : 8;
      pushStr(String.fromCodePoint(parseInt(body.slice(i + 1, i + 1 + n), 16)));
      i += n;
      continue;
    }
    if (e >= "0" && e <= "7") { bytes.push(parseInt(body.slice(i, i + 3), 8)); i += 2; continue; }
    throw new Error("bad escape \\" + e);
  }
  return new TextDecoder("utf-8").decode(new Uint8Array(bytes));
}

export const asInt = (r) => {
  const n = Number(r.value);
  if (!Number.isFinite(n)) throw new Error("not a number: " + r.value);
  return n;
};
export const asBool = (r) => r.value === "true";
export const asStr = (r) => r.value;

// ---------------------------------------------------------------------------
// domain helpers

// parseMembers splits Members() output (one address per line).
export const parseMembers = (s) => String(s).split("\n").map((l) => l.trim()).filter(Boolean);

export const shortHash = (id, n = 8) => (id ? String(id).slice(0, n) : "");

export function shortAddr(a) {
  a = String(a);
  return a.length < 12 ? a : a.slice(0, 6) + "…" + a.slice(-4);
}

// Labels for the project's demo accounts (the founding members). Display
// only: membership itself is always read from the chain.
export const DEMO_LABELS = {
  g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j: "alice",
  g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s: "bob",
  g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z: "carol",
};

// votingWindow describes a proposal's voting window at block `height`.
// Votes are accepted while height <= end (dao.gno Vote); Execute works from
// end+1. Returns {phase, blocksLeft, text}; phase is "voting", "executable"
// (open but voting over) or "closed".
export function votingWindow(status, end, height) {
  if (status !== "open") return { phase: "closed", blocksLeft: 0, text: "closed" };
  if (height == null || !Number.isFinite(height)) return { phase: "voting", blocksLeft: null, text: "ends at block " + end };
  if (height <= end) {
    const left = end - height;
    return { phase: "voting", blocksLeft: left, text: left === 0 ? "last block to vote (" + end + ")" : left + (left === 1 ? " block" : " blocks") + " left (ends at block " + end + ")" };
  }
  return { phase: "executable", blocksLeft: 0, text: "voting ended at block " + end + "; anyone may Execute" };
}

// proposalIds returns the ids to show, newest first, capped.
export function proposalIds(count, cap = MAX_PROPOSALS) {
  const ids = [];
  for (let id = count; id >= 1 && ids.length < cap; id--) ids.push(id);
  return ids;
}

// ---------------------------------------------------------------------------
// RPC client (fetch only; works in browsers and Node 18+)

export class RpcError extends Error {}

// rpcFetch POSTs a JSON-RPC body (or GETs when body is null) with a timeout
// and one retry on network errors / timeouts / 5xx.
export async function rpcFetch(body, { url = RPC_URL, timeoutMs = TIMEOUT_MS, retries = 1, path = "" } = {}) {
  let lastErr;
  for (let attempt = 0; attempt <= retries; attempt++) {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), timeoutMs);
    try {
      const init = body == null
        ? { method: "GET", signal: ctl.signal }
        : { method: "POST", headers: { "Content-Type": "application/json" }, body, signal: ctl.signal };
      const r = await fetch(url + path, init);
      if (!r.ok) {
        const err = new RpcError("RPC HTTP " + r.status);
        err.final = r.status < 500; // no retry on 4xx
        throw err;
      }
      return await r.json();
    } catch (e) {
      lastErr = e.name === "AbortError" ? new RpcError("RPC timed out after " + timeoutMs / 1000 + " s") : e;
      if (e.final) break;
    } finally {
      clearTimeout(timer);
    }
  }
  throw lastErr instanceof RpcError ? lastErr : new RpcError("RPC unreachable: " + (lastErr && lastErr.message));
}

export async function abciQuery(path, data, opts) {
  const { data: out, error } = decodeAbci(await rpcFetch(abciBody(path, data), opts));
  if (error) throw new RpcError(error);
  return out;
}

export const qrender = (pkg, renderPath, opts) => abciQuery("vm/qrender", qrenderData(pkg, renderPath), opts);
export const qeval = async (pkg, expr, opts) => parseQeval(await abciQuery("vm/qeval", qevalData(pkg, expr), opts));

// Go string literal for building qeval expressions from our own constants
// or chain-provided values (addresses, repo ids).
export const goString = (s) => JSON.stringify(String(s));

// status returns {chainId, height} from the node's /status.
export async function status(opts) {
  const j = await rpcFetch(JSON.stringify({ jsonrpc: "2.0", id: 1, method: "status", params: {} }), opts);
  const r = j && j.result;
  if (!r) throw new RpcError("status: unexpected response");
  return { chainId: r.node_info.network, height: Number(r.sync_info.latest_block_height) };
}

// ---------------------------------------------------------------------------
// typed reads of charterdao/v1 and redline/v0

export const dao = {
  charterRepo: async (o) => asStr((await qeval(DAO_PKG, "CharterRepo()", o))[0]),
  members: async (o) => parseMembers(asStr((await qeval(DAO_PKG, "Members()", o))[0])),
  memberCount: async (o) => asInt((await qeval(DAO_PKG, "MemberCount()", o))[0]),
  numProposals: async (o) => asInt((await qeval(DAO_PKG, "NumProposals()", o))[0]),
  proposalInfo: async (id, o) => {
    const r = await qeval(DAO_PKG, "ProposalInfo(" + Number(id) + ")", o);
    return { kind: asStr(r[0]), status: asStr(r[1]), reason: asStr(r[2]), mr: asInt(r[3]), created: asInt(r[4]), end: asInt(r[5]) };
  },
  tally: async (id, o) => {
    const r = await qeval(DAO_PKG, "Tally(" + Number(id) + ")", o);
    return { yes: asInt(r[0]), no: asInt(r[1]), cast: asInt(r[2]), eligible: asInt(r[3]), passed: asBool(r[4]), why: asStr(r[5]) };
  },
  // The title has no exported getter; qeval can read the package variable
  // directly. Callers treat a failure here as "title unavailable".
  proposalTitle: async (id, o) => asStr((await qeval(DAO_PKG, "proposals[" + (Number(id) - 1) + "].Title", o))[0]),
};

export const redline = {
  head: async (repo, branch, o) => asStr((await qeval(REDLINE_PKG, "Head(" + goString(repo) + "," + goString(branch) + ")", o))[0]),
  version: async (repo, branch, ref, o) => asInt((await qeval(REDLINE_PKG, "Version(" + goString(repo) + "," + goString(branch) + "," + goString(ref) + ")", o))[0]),
  read: async (repo, ref, path, o) => asStr((await qeval(REDLINE_PKG, "Read(" + goString(repo) + "," + goString(ref) + "," + goString(path) + ")", o))[0]),
  hasSignedHead: async (repo, branch, who, o) => asBool((await qeval(REDLINE_PKG, "HasSignedHead(" + goString(repo) + "," + goString(branch) + ",address(" + goString(who) + "))", o))[0]),
  signedCommit: async (repo, who, o) => asStr((await qeval(REDLINE_PKG, "SignedCommit(" + goString(repo) + ",address(" + goString(who) + "))", o))[0]),
};

// mapLimit runs fn over items with at most `limit` in flight (keeps the
// public RPC load low). Results keep input order; a failed item yields
// {error}.
export async function mapLimit(items, limit, fn) {
  const out = new Array(items.length);
  let next = 0;
  async function worker() {
    while (next < items.length) {
      const i = next++;
      try { out[i] = await fn(items[i], i); } catch (e) { out[i] = { error: e && e.message ? e.message : String(e) }; }
    }
  }
  await Promise.all(Array.from({ length: Math.min(limit, items.length) }, worker));
  return out;
}
