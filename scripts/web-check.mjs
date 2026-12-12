#!/usr/bin/env node
// web-check.mjs: checks the pure helpers of the web page (docs/app/lib.js)
// and does a few live, read-only queries against onyx-1.
//
// usage: node scripts/web-check.mjs [--offline]
// No dependencies, no keys, no transactions.

import assert from "node:assert/strict";
import { fileURLToPath, pathToFileURL } from "node:url";
import path from "node:path";

const here = path.dirname(fileURLToPath(import.meta.url));
const L = await import(pathToFileURL(path.join(here, "..", "docs", "app", "lib.js")).href);

let n = 0;
const ok = (name, fn) => { fn(); n++; console.log("ok   " + name); };

// --- encoding ---------------------------------------------------------------
ok("base64 utf-8 round trip", () => {
  for (const s of ["", "abc", "gno.land/r/x:p/1", "Größe · ✅ 日本"]) {
    assert.equal(L.b64decodeUtf8(L.b64encodeUtf8(s)), s);
  }
  assert.equal(L.b64encodeUtf8("hi"), "aGk=");
});

ok("abci body and query data", () => {
  const b = JSON.parse(L.abciBody("vm/qeval", L.qevalData("gno.land/r/a/b", "NumProposals()")));
  assert.equal(b.method, "abci_query");
  assert.equal(b.params.path, "vm/qeval");
  assert.equal(L.b64decodeUtf8(b.params.data), "gno.land/r/a/b.NumProposals()");
  assert.equal(L.qrenderData("gno.land/r/a/b", "p/1"), "gno.land/r/a/b:p/1");
});

ok("decodeAbci data and errors", () => {
  const good = { result: { response: { ResponseBase: { Error: null, Data: L.b64encodeUtf8("(1 int)"), Log: "" } } } };
  assert.deepEqual(L.decodeAbci(good), { data: "(1 int)", error: null });
  const bad = { result: { response: { ResponseBase: { Error: { "@type": "/std.InternalError" },
    Log: 'Data: errors.FmtError{format:"charterdao: unknown proposal #99", args:[]interface {}(nil)}\nMsg Traces:\n ...' } } } };
  assert.equal(L.decodeAbci(bad).error, "charterdao: unknown proposal #99");
  assert.match(L.decodeAbci({ error: { message: "Internal error" } }).error, /Internal error/);
});

// --- qeval parsing ------------------------------------------------------------
ok("parseQeval ints, bools, strings", () => {
  const r = L.parseQeval('(1 int)\n(0 int)\n(true bool)\n("quorum not met: 1 yes, 0 no" string)\n(1797572 int64)');
  assert.deepEqual(r.map((x) => x.type), ["int", "int", "bool", "string", "int64"]);
  assert.equal(L.asInt(r[0]), 1);
  assert.equal(L.asBool(r[2]), true);
  assert.equal(L.asStr(r[3]), "quorum not met: 1 yes, 0 no");
  assert.equal(L.asInt(r[4]), 1797572);
});

ok("parseQeval escaped strings", () => {
  const r = L.parseQeval('("a\\nb\\n" string)\n("q\\"(x) y\\" \\\\ \\t\\u00e9 \\xc3\\xa9" string)');
  assert.equal(r[0].value, "a\nb\n");
  assert.equal(r[1].value, 'q"(x) y" \\ \té é');
  assert.deepEqual(L.parseMembers(r[0].value), ["a", "b"]);
  assert.equal(L.parseQeval("").length, 0);
  assert.throws(() => L.parseQeval("nope"));
});

ok("unquoteGo matches JSON for plain text", () => {
  const s = "# Charter\n\n`code` \"q\" ✅";
  assert.equal(L.unquoteGo(JSON.stringify(s)), s);
});

// --- countdown math -------------------------------------------------------------
ok("votingWindow", () => {
  assert.equal(L.votingWindow("open", 100, 60).blocksLeft, 40);
  assert.equal(L.votingWindow("open", 100, 60).phase, "voting");
  assert.equal(L.votingWindow("open", 100, 99).text, "1 block left (ends at block 100)");
  assert.equal(L.votingWindow("open", 100, 100).blocksLeft, 0); // last block votes are still accepted
  assert.equal(L.votingWindow("open", 100, 100).phase, "voting");
  assert.equal(L.votingWindow("open", 100, 101).phase, "executable");
  assert.equal(L.votingWindow("executed", 100, 60).phase, "closed");
  assert.equal(L.votingWindow("open", 100, null).blocksLeft, null);
});

ok("proposalIds newest first, capped", () => {
  assert.deepEqual(L.proposalIds(0), []);
  assert.deepEqual(L.proposalIds(3), [3, 2, 1]);
  assert.equal(L.proposalIds(120).length, 50);
  assert.equal(L.proposalIds(120)[49], 71);
});

ok("shortHash, shortAddr, gnowebURL", () => {
  assert.equal(L.shortHash("02be04366fe42a58"), "02be0436");
  assert.equal(L.shortAddr("g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j"), "g1u59f…s42j");
  assert.equal(L.gnowebURL(L.DAO_PKG, "p/1"),
    "https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1");
});

console.log(n + " offline checks passed");

// --- live, read-only ------------------------------------------------------------
if (!process.argv.includes("--offline")) {
  const st = await L.status();
  assert.equal(st.chainId, L.CHAIN_ID);
  const members = await L.dao.members();
  const count = await L.dao.memberCount();
  const np = await L.dao.numProposals();
  const repo = await L.dao.charterRepo();
  const head = await L.redline.head(repo, L.MAIN_BRANCH);
  const version = await L.redline.version(repo, L.MAIN_BRANCH, head);
  console.log("live chain=" + st.chainId + " height=" + st.height);
  console.log("live members=" + members.length + " (MemberCount=" + count + ")");
  for (const m of members) {
    console.log("  " + (L.DEMO_LABELS[m] || "-") + " " + m + " signedHead=" + await L.redline.hasSignedHead(repo, L.MAIN_BRANCH, m));
  }
  console.log("live NumProposals=" + np);
  console.log("live charter repo=" + repo + " head=" + L.shortHash(head) + " version=" + version);
  for (const id of L.proposalIds(np, 5)) {
    const info = await L.dao.proposalInfo(id);
    const t = await L.dao.tally(id);
    console.log("  #" + id + " " + info.kind + " " + info.status + " end=" + info.end + " | " + info.reason + " | now: " + t.why);
  }
  assert.equal(members.length, count);
}
