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
  isMember: async (who, o) => {
    if (!isAddress(who)) throw new Error("not an address");
    return asBool((await qeval(DAO_PKG, "IsMember(address(" + goString(who) + "))", o))[0]);
  },
  // myBallot reads proposal id's ballots and eligible list (package
  // variables, like the title) and returns {eligible, vote} for `who`:
  // vote is true / false, or null without a ballot.
  myBallot: async (id, who, o) => {
    const p = "proposals[" + (Number(id) - 1) + "]";
    const nb = asInt((await qeval(DAO_PKG, "len(" + p + ".Ballots)", o))[0]);
    let vote = null;
    for (let i = 0; i < nb && vote === null; i++) {
      if (asStr((await qeval(DAO_PKG, p + ".Ballots[" + i + "].Voter.String()", o))[0]) === who) {
        vote = asBool((await qeval(DAO_PKG, p + ".Ballots[" + i + "].Yes", o))[0]);
      }
    }
    const ne = asInt((await qeval(DAO_PKG, "len(" + p + ".Eligible)", o))[0]);
    let eligible = vote !== null; // a ballot implies eligibility
    for (let i = 0; i < ne && !eligible; i++) {
      eligible = asStr((await qeval(DAO_PKG, p + ".Eligible[" + i + "].String()", o))[0]) === who;
    }
    return { eligible, vote };
  },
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

// retry calls fn until it resolves: one try, then one more after each delay
// (default 3 tries, waiting 2 s then 4 s). Throws the last error. `sleep` is
// injectable for tests.
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export async function retry(fn, delays = [2000, 4000], wait = sleep) {
  for (let i = 0; ; i++) {
    try { return await fn(i); } catch (e) {
      if (i >= delays.length) throw e;
      await wait(delays[i]);
    }
  }
}

// ---------------------------------------------------------------------------
// wallet logic (pure; the Adena calls themselves are in wallet.js)
//
// Adena API used (docs.adena.app, read 2026-12-12): AddEstablish(name),
// GetAccount() -> data {address, coins "<n>ugnot", chainId, ...},
// DoContract({messages, memo, networkInfo:{chainId, rpcUrl}}) -> data.hash
// (base64), On("changedAccount" | "changedNetwork", cb). Responses are
// {code, status, type, message, data}; match on `type`, codes are shared.

export const ADENA_INSTALL_URL = "https://adena.app";
export const SITE_NAME = "Redline";
// networkInfo for DoContract (Adena wants the RPC URL with the port).
export const ADENA_RPC_URL = "https://rpc.onyx.testnets.gno.land:443";
export const TX_MEMO = "redline web";
export const MAX_TITLE_BYTES = 120; // charterdao/v1 MaxTitleBytes
export const MAX_BRANCH_BYTES = 40; // redline/v0 Branch: validName(name, 40, true)

// Wallet banner states, in the order a visitor moves through them.
export const WS = {
  ABSENT: "absent", // no window.adena
  DISCONNECTED: "disconnected", // Adena present, this site not connected
  WRONG_NETWORK: "wrong-network", // connected, account chainId != onyx-1
  NOT_MEMBER: "not-member", // connected on onyx-1, IsMember false (or unknown)
  MEMBER: "member", // connected on onyx-1 and a DAO member
};

// walletState maps what we know to one banner state.
//   adena: window.adena exists; account: {address, chainId} or null;
//   isMember: true / false / null (not read yet or the read failed).
export function walletState({ adena, account, isMember }) {
  if (!adena) return WS.ABSENT;
  if (!account || !account.address) return WS.DISCONNECTED;
  if (account.chainId !== CHAIN_ID) return WS.WRONG_NETWORK;
  return isMember === true ? WS.MEMBER : WS.NOT_MEMBER;
}

// bannerText returns {title, body} for a state (plain text, set with
// textContent). checking: the IsMember read is still running;
// memberUnknown: it failed (after retries).
export function bannerText(ws, account, { checking = false, memberUnknown = false } = {}) {
  const who = account && account.address ? shortAddr(account.address) : "";
  switch (ws) {
    case WS.ABSENT:
      return { title: "Adena not detected — read-only", body: "Install the Adena wallet extension to sign from this page; everything else works without it." };
    case WS.DISCONNECTED:
      return { title: "Adena detected but not connected", body: "Connect to see your account. Connecting only shares your address; every transaction still needs your approval in Adena." };
    case WS.WRONG_NETWORK:
      return { title: "Wrong network: Adena is on " + (account.chainId || "an unknown chain"), body: "Switch Adena to the Onyx testnet (Testnet Mode → Onyx). Read-only until then." };
    case WS.NOT_MEMBER:
      if (checking) return { title: "Connected as " + who + ": checking membership…", body: "Reading IsMember from onyx-1." };
      return memberUnknown
        ? { title: "Connected as " + who + ": membership could not be checked (RPC error)", body: "Writes stay disabled until the membership check succeeds; click Refresh wallet to try again. Execute works for anyone." }
        : { title: "Connected as " + who + ": you can view and Execute, but only members can propose or vote", body: "Members are listed in the Members panel below; anyone connected on onyx-1 may Execute a proposal whose voting has ended." };
    case WS.MEMBER:
      return { title: "Connected as " + who + " (" + (DEMO_LABELS[account.address] || "member") + "): member actions enabled", body: "Each button opens an Adena approval popup; nothing is sent until you approve it there." };
  }
  return { title: "", body: "" };
}

// ---- validation (mirrors the realms; the chain re-checks everything) ----

const utf8Len = (s) => new TextEncoder().encode(s).length;

// titleError mirrors charterdao/v1 mustTitle: 1..120 bytes, no control
// characters (bytes < 0x20 or 0x7f; UTF-8 continuation bytes are >= 0x80,
// so checking UTF-16 code units is equivalent). Returns "" when valid.
export function titleError(t) {
  t = String(t);
  const n = utf8Len(t);
  if (n === 0) return "Enter a title.";
  if (n > MAX_TITLE_BYTES) return "Title is " + n + " bytes; at most " + MAX_TITLE_BYTES + " bytes.";
  for (let i = 0; i < t.length; i++) {
    const c = t.charCodeAt(i);
    if (c < 0x20 || c === 0x7f) return "Title must not contain control characters (line breaks, tabs).";
  }
  return "";
}

// branchError mirrors redline/v0 validName(name, 40, slash=true) and
// ProposeAmend's "not main" rule.
export function branchError(b) {
  b = String(b);
  if (!b) return "Enter the source branch name.";
  if (b === MAIN_BRANCH) return "The source branch must not be main.";
  if (b.length > MAX_BRANCH_BYTES) return "Branch names are at most " + MAX_BRANCH_BYTES + " characters.";
  if (!/^[a-z0-9][a-z0-9\-/]*$/.test(b)) return "Branch names use a-z, 0-9, '-' and '/' (not first).";
  return "";
}

// addressError accepts a bech32 gno address (g1 + 38 data characters).
export function addressError(a) {
  return /^g1[02-9ac-hj-np-z]{38}$/.test(String(a)) ? "" : "Enter a g1… address (40 characters, lower case).";
}

export const isAddress = (a) => addressError(a) === "";

export function commitIdError(id) {
  return /^[0-9a-f]{64}$/.test(String(id)) ? "" : "not a full commit id";
}

// ---- message builders ----

// msgCall builds one /vm.m_call message as Adena's DoContract expects it.
// Every arg is a string (gnokey -args encoding: ints in decimal, bools as
// "true"/"false", addresses as g1…).
export function msgCall(caller, pkgPath, func, args) {
  if (!isAddress(caller)) throw new Error("caller is not an address");
  return {
    type: "/vm.m_call",
    value: { caller, send: "", pkg_path: pkgPath, func, args: args.map((a) => String(a)) },
  };
}

function idArg(id) {
  const n = Number(id);
  if (!Number.isInteger(n) || n < 1) throw new Error("bad proposal id " + id);
  return String(n);
}

function must(err) { if (err) throw new Error(err); }

// redline/v0 Sign(repo, ref): ref is the full head commit id the page
// showed, so the wallet signs exactly that version even if main moves
// before the tx lands (redline resolves a 64-hex ref to that commit).
export function signMsg(caller, repo, commitId) {
  must(commitIdError(commitId));
  if (!repo) throw new Error("charter repo unknown");
  return msgCall(caller, REDLINE_PKG, "Sign", [repo, commitId]);
}

export function proposeAmendMsg(caller, src, title) {
  must(branchError(src)); must(titleError(title));
  return msgCall(caller, DAO_PKG, "ProposeAmend", [src, title]);
}

export function proposeAddMemberMsg(caller, member, title) {
  must(addressError(member)); must(titleError(title));
  return msgCall(caller, DAO_PKG, "ProposeAddMember", [member, title]);
}

export function proposeRemoveMemberMsg(caller, member, title) {
  must(addressError(member)); must(titleError(title));
  return msgCall(caller, DAO_PKG, "ProposeRemoveMember", [member, title]);
}

export function voteMsg(caller, id, yes) {
  if (typeof yes !== "boolean") throw new Error("vote must be a boolean");
  return msgCall(caller, DAO_PKG, "Vote", [idArg(id), yes ? "true" : "false"]);
}

export function executeMsg(caller, id) {
  return msgCall(caller, DAO_PKG, "Execute", [idArg(id)]);
}

// txRequest wraps messages for DoContract. networkInfo pins onyx-1 (the
// page only offers writes when Adena already reports onyx-1).
export function txRequest(messages) {
  return { messages, memo: TX_MEMO, networkInfo: { chainId: CHAIN_ID, rpcUrl: ADENA_RPC_URL } };
}

// ---- allowed actions ----

// signAction: may the connected account sign the current head?
//   ctx: {ws, head, version, signedHead (true/false/null)}
export function signAction({ ws, head, version, signedHead }) {
  if (ws !== WS.MEMBER) return { ok: false, why: "Only members sign the charter for voting." };
  if (!head) return { ok: false, why: "Charter head not loaded yet." };
  if (signedHead === true) return { ok: false, why: "You already signed v" + version + " (the current head)." };
  return { ok: true, why: signedHead === null ? "Signature status unknown; signing again is harmless." : "Needed before you can vote on an amendment." };
}

export function proposeAction({ ws }) {
  if (ws === WS.MEMBER) return { ok: true, why: "" };
  return { ok: false, why: "Only members can propose." };
}

// proposalActions: buttons for one proposal card.
//   ctx: {ws, height, info:{kind, status, end}, mine:{eligible, vote} | null,
//         signedHead (true/false/null)}
//   mine.vote: true (voted yes), false (voted no), null (no ballot);
//   mine === null when the ballot could not be read.
// Returns {yes, no, execute}: each {ok, why}; show == false hides it.
export function proposalActions({ ws, height, info, mine, signedHead }) {
  const off = (why, show = true) => ({ ok: false, why, show });
  const on = (why = "") => ({ ok: true, why, show: true });
  const phase = votingWindow(info.status, info.end, height).phase;
  const onChain = ws === WS.MEMBER || ws === WS.NOT_MEMBER;
  const notReady = ws === WS.ABSENT ? "Read-only: Adena not detected."
    : ws === WS.DISCONNECTED ? "Connect Adena first."
      : ws === WS.WRONG_NETWORK ? "Switch Adena to onyx-1 first." : "";

  let execute;
  if (phase === "closed") execute = off("Closed.", false);
  else if (phase === "voting") execute = off("Voting is still open; Execute from block " + (info.end + 1) + ".");
  else if (!onChain) execute = off(notReady);
  else execute = on("Voting ended; anyone connected may execute.");

  let yes, no;
  if (phase !== "voting") {
    const why = phase === "closed" ? "Closed." : "Voting has ended.";
    yes = off(why, false); no = off(why, false);
  } else if (!onChain) {
    yes = off(notReady); no = off(notReady);
  } else if (ws !== WS.MEMBER) {
    yes = off("Only members can vote."); no = off("Only members can vote.");
  } else if (mine && mine.eligible === false) {
    yes = off("You joined after this proposal; you cannot vote on it."); no = yes;
  } else if (info.kind === "amend" && signedHead === false) {
    yes = off("Sign the current charter head first (Sign button above); only signers vote on amendments."); no = yes;
  } else {
    const v = mine ? mine.vote : null;
    yes = v === true ? off("You already voted yes.") : on(v === false ? "Change your vote to yes." : "");
    no = v === false ? off("You already voted no.") : on(v === true ? "Change your vote to no." : "");
  }
  return { yes, no, execute };
}

// ---- wallet responses ----

// ugnotToGnot("3618115104ugnot") -> "3,618.115104 GNOT" (exact, no floats).
export function ugnotToGnot(coins) {
  const m = /(\d+)ugnot/.exec(String(coins || ""));
  if (!m) return "0 GNOT";
  const digits = m[1].replace(/^0+(?=\d)/, "").padStart(7, "0");
  const whole = digits.slice(0, -6).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  const frac = digits.slice(-6).replace(/0+$/, "");
  return whole + (frac ? "." + frac : "") + " GNOT";
}

// b64ToHex turns Adena's base64 tx hash into the usual hex form.
export function b64ToHex(b64) {
  const bin = atob(String(b64 || ""));
  let out = "";
  for (let i = 0; i < bin.length; i++) out += bin.charCodeAt(i).toString(16).padStart(2, "0");
  return out.toUpperCase();
}

const ADENA_ERRORS = {
  TRANSACTION_REJECTED: "You rejected the request in Adena.",
  CONNECTION_REJECTED: "You rejected the connection in Adena.",
  SIGN_REJECTED: "You rejected the request in Adena.",
  NOT_CONNECTED: "This site is not connected to Adena. Click Connect.",
  WALLET_LOCKED: "Adena is locked. Unlock it and try again.",
  NO_ACCOUNT: "Adena has no account (or no network) selected.",
  ACCOUNT_MISMATCH: "The account selected in Adena is not the one this page shows. Click Refresh wallet, then try again.",
  UNRESOLVED_TRANSACTION_EXISTS: "Another Adena request is still open. Finish or close it in the Adena popup first.",
  INVALID_FORMAT: "Adena rejected the request format (a bug in this page; please report it).",
  UNSUPPORTED_TYPE: "Adena does not allow this request from the selected account (session accounts cannot sign contract calls).",
  UNADDED_NETWORK: "Adena does not have the Onyx network. Switch Adena to the Onyx testnet (Testnet Mode → Onyx).",
  NOT_INITIALIZED_NETWORK: "Adena's network is not ready. Switch Adena to the Onyx testnet (Testnet Mode → Onyx).",
  NETWORK_TIMEOUT: "Adena timed out talking to the network. The transaction may or may not have landed; check the page after a refresh before retrying.",
  UNEXPECTED_ERROR: "Adena reported an unexpected error.",
};

// describeAdena turns an Adena response (or a thrown error) into
// {ok, text, hash, hashHex}. Plain text only.
export function describeAdena(res) {
  if (res instanceof Error) return { ok: false, text: res.message, hash: null, hashHex: null };
  if (!res || typeof res !== "object") return { ok: false, text: "No response from Adena.", hash: null, hashHex: null };
  const data = res.data || {};
  const hash = typeof data.hash === "string" && data.hash ? data.hash : null;
  let hashHex = null;
  if (hash) { try { hashHex = b64ToHex(hash); } catch { /* keep base64 */ } }
  if (res.status === "success" || (res.code === 0 && res.status !== "failure")) {
    return { ok: true, text: res.message || "Done.", hash, hashHex };
  }
  if (res.type === "TRANSACTION_FAILED" || res.type === "SIGN_FAILED") {
    const log = String(data.log || data.error || res.message || "");
    let why;
    if (/insufficient (funds|fee|coins)|insufficientfunds|insufficientfee/i.test(log)) why = "Not enough GNOT for the fee. Get testnet GNOT for this account first.";
    else if (/out of gas/i.test(log)) why = "The transaction ran out of gas. Raise the gas in the Adena popup and try again.";
    else why = "The chain rejected the transaction: " + errorSummary(log || "no log");
    return { ok: false, text: why, hash, hashHex };
  }
  return { ok: false, text: ADENA_ERRORS[res.type] || (res.message || res.type || "Adena request failed") + (res.code != null ? " (code " + res.code + ")" : ""), hash, hashHex };
}

// isAlreadyConnected: AddEstablish's "already connected" answer counts as
// success (code 4001 is shared, so match the type).
export const isAlreadyConnected = (res) => !!res && (res.type === "ALREADY_CONNECTED" || (res.code === 4001 && !res.type));
export const isSuccess = (res) => !!res && (res.status === "success" || res.code === 0);
