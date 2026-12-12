#!/usr/bin/env node
// web-check.mjs: checks the pure helpers of the web page (docs/app/lib.js)
// and does a few live, read-only queries against onyx-1.
//
// usage: node scripts/web-check.mjs [--offline]
// No dependencies, no keys, no transactions.

import assert from "node:assert/strict";
import { fileURLToPath, pathToFileURL } from "node:url";
import path from "node:path";
import { readFileSync } from "node:fs";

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

// --- wallet: banner state machine -----------------------------------------------
const ALICE = "g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j";
const OTHER = "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5"; // any valid non-member address

ok("walletState: the 5 banner states", () => {
  const on = { address: ALICE, chainId: "onyx-1" };
  assert.equal(L.walletState({ adena: false, account: null, isMember: null }), L.WS.ABSENT);
  assert.equal(L.walletState({ adena: false, account: on, isMember: true }), L.WS.ABSENT); // no extension wins
  assert.equal(L.walletState({ adena: true, account: null, isMember: null }), L.WS.DISCONNECTED);
  assert.equal(L.walletState({ adena: true, account: { address: "", chainId: "onyx-1" }, isMember: null }), L.WS.DISCONNECTED);
  assert.equal(L.walletState({ adena: true, account: { address: ALICE, chainId: "gnoland-1" }, isMember: true }), L.WS.WRONG_NETWORK);
  assert.equal(L.walletState({ adena: true, account: { address: ALICE, chainId: "" }, isMember: true }), L.WS.WRONG_NETWORK);
  assert.equal(L.walletState({ adena: true, account: on, isMember: false }), L.WS.NOT_MEMBER);
  assert.equal(L.walletState({ adena: true, account: on, isMember: null }), L.WS.NOT_MEMBER); // unknown is not member
  assert.equal(L.walletState({ adena: true, account: on, isMember: true }), L.WS.MEMBER);
});

ok("bannerText wording per state", () => {
  const on = { address: OTHER, chainId: "onyx-1" };
  assert.equal(L.bannerText(L.WS.ABSENT, null).title, "Adena not detected — read-only");
  assert.equal(L.bannerText(L.WS.DISCONNECTED, null).title, "Adena detected but not connected");
  assert.match(L.bannerText(L.WS.WRONG_NETWORK, { address: OTHER, chainId: "gnoland-1" }).body, /Switch Adena to the Onyx testnet \(Testnet Mode → Onyx\)/);
  assert.equal(L.bannerText(L.WS.NOT_MEMBER, on).title,
    "Connected as g1jg8m…sqf5: you can view and Execute, but only members can propose or vote");
  assert.doesNotMatch(JSON.stringify(L.bannerText(L.WS.NOT_MEMBER, on)), /alice|bob|carol/);
  assert.equal(L.bannerText(L.WS.NOT_MEMBER, on, { checking: true }).title, "Connected as g1jg8m…sqf5: checking membership…");
  const unk = L.bannerText(L.WS.NOT_MEMBER, on, { memberUnknown: true });
  assert.equal(unk.title, "Connected as g1jg8m…sqf5: membership could not be checked (RPC error)");
  assert.match(unk.body, /Refresh wallet/);
  assert.match(L.bannerText(L.WS.MEMBER, { address: ALICE, chainId: "onyx-1" }).title, /\(alice\): member actions enabled/);
});

{ // retry: the settle logic behind the wallet's IsMember / HasSignedHead reads
  const waits = [];
  const wait = async (ms) => { waits.push(ms); };
  let calls = 0;
  const flaky = async () => { if (++calls < 3) throw new Error("RPC timed out after 10 s"); return true; };
  assert.equal(await L.retry(flaky, [2000, 4000], wait), true);
  assert.deepEqual([calls, waits], [3, [2000, 4000]]);
  calls = 0; waits.length = 0;
  await assert.rejects(L.retry(async () => { calls++; throw new Error("down"); }, [2000, 4000], wait), /down/);
  assert.deepEqual([calls, waits], [3, [2000, 4000]]); // 3 tries, then settles with the error
  calls = 0; waits.length = 0;
  assert.equal(await L.retry(async () => { calls++; return false; }, [2000, 4000], wait), false);
  assert.deepEqual([calls, waits], [1, []]); // no wait on success
  n++; console.log("ok   retry: 3 tries with 2 s / 4 s backoff, then settles");
}

ok("page copy does not hard-code the member list", () => {
  const html = readFileSync(path.join(here, "..", "docs", "app", "index.html"), "utf8");
  assert.doesNotMatch(html, /alice|bob|carol/);
  assert.match(html, /Members panel below \(read live from the chain\)/);
});

// --- wallet: validation -------------------------------------------------------------
ok("titleError mirrors mustTitle", () => {
  assert.equal(L.titleError("Raise quorum to 60%"), "");
  assert.equal(L.titleError("é".repeat(60)), ""); // 120 bytes
  assert.match(L.titleError("é".repeat(60) + "x"), /121 bytes/);
  assert.match(L.titleError(""), /Enter a title/);
  for (const bad of ["a\nb", "a\tb", "a\rb", "x\u007f", "\u0000"]) assert.match(L.titleError(bad), /control characters/);
});

ok("branchError mirrors validName(40, slash) and not-main", () => {
  for (const good of ["quorum-60", "a", "fix/typo-1", "x".repeat(40)]) assert.equal(L.branchError(good), "", good);
  assert.match(L.branchError("main"), /must not be main/);
  assert.match(L.branchError(""), /Enter/);
  assert.match(L.branchError("x".repeat(41)), /at most 40/);
  for (const bad of ["-a", "/a", "Upper", "a b", "a_b", "a.b", "ä"]) assert.notEqual(L.branchError(bad), "", bad);
});

ok("addressError", () => {
  assert.equal(L.addressError(ALICE), "");
  assert.notEqual(L.addressError(ALICE.toUpperCase()), "");
  assert.notEqual(L.addressError(ALICE.slice(0, -1)), "");
  assert.notEqual(L.addressError("g1" + "b".repeat(38)), ""); // 'b' is not bech32
  assert.notEqual(L.addressError('g1") || true || ("'), "");
});

// --- wallet: message builder -----------------------------------------------------------
const HEAD = "ab".repeat(32);
const REPO = L.DAO_PKG + "/charter";

function checkCall(m, pkg, func, args) {
  assert.deepEqual(Object.keys(m), ["type", "value"]);
  assert.equal(m.type, "/vm.m_call");
  assert.deepEqual(Object.keys(m.value), ["caller", "send", "pkg_path", "func", "args"]);
  assert.equal(m.value.caller, ALICE);
  assert.equal(m.value.send, "");
  assert.equal(m.value.pkg_path, pkg);
  assert.equal(m.value.func, func);
  assert.deepEqual(m.value.args, args);
  for (const a of m.value.args) assert.equal(typeof a, "string");
}

ok("msg builders: func names, arg order, strings, pkg paths", () => {
  assert.equal(L.DAO_PKG, "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1");
  assert.equal(L.REDLINE_PKG, "gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0");
  checkCall(L.signMsg(ALICE, REPO, HEAD), L.REDLINE_PKG, "Sign", [REPO, HEAD]);
  checkCall(L.proposeAmendMsg(ALICE, "quorum-60", "Raise quorum"), L.DAO_PKG, "ProposeAmend", ["quorum-60", "Raise quorum"]);
  checkCall(L.proposeAddMemberMsg(ALICE, OTHER, "Add dave"), L.DAO_PKG, "ProposeAddMember", [OTHER, "Add dave"]);
  checkCall(L.proposeRemoveMemberMsg(ALICE, OTHER, "Remove dave"), L.DAO_PKG, "ProposeRemoveMember", [OTHER, "Remove dave"]);
  checkCall(L.voteMsg(ALICE, 3, true), L.DAO_PKG, "Vote", ["3", "true"]);
  checkCall(L.voteMsg(ALICE, "12", false), L.DAO_PKG, "Vote", ["12", "false"]);
  checkCall(L.executeMsg(ALICE, 7), L.DAO_PKG, "Execute", ["7"]);
});

ok("msg builders reject bad input", () => {
  assert.throws(() => L.signMsg(ALICE, REPO, "main"), /commit id/); // never a moving ref
  assert.throws(() => L.signMsg(ALICE, REPO, HEAD.slice(0, 8)), /commit id/);
  assert.throws(() => L.signMsg(ALICE, "", HEAD), /repo/);
  assert.throws(() => L.proposeAmendMsg(ALICE, "main", "t"), /main/);
  assert.throws(() => L.proposeAmendMsg(ALICE, "b", "a\nb"), /control/);
  assert.throws(() => L.proposeAddMemberMsg(ALICE, "nope", "t"), /address/);
  assert.throws(() => L.voteMsg(ALICE, 0, true), /proposal id/);
  assert.throws(() => L.voteMsg(ALICE, 1.5, true), /proposal id/);
  assert.throws(() => L.voteMsg(ALICE, 1, "true"), /boolean/);
  assert.throws(() => L.executeMsg("", 1), /caller/);
});

ok("txRequest: memo and networkInfo", () => {
  const m = L.executeMsg(ALICE, 1);
  assert.deepEqual(L.txRequest([m]), {
    messages: [m], memo: "redline web",
    networkInfo: { chainId: "onyx-1", rpcUrl: "https://rpc.onyx.testnets.gno.land:443" },
  });
});

// --- wallet: allowed actions -----------------------------------------------------------
ok("signAction / proposeAction", () => {
  assert.equal(L.signAction({ ws: L.WS.MEMBER, head: HEAD, version: 2, signedHead: false }).ok, true);
  assert.equal(L.signAction({ ws: L.WS.MEMBER, head: HEAD, version: 2, signedHead: null }).ok, true);
  assert.match(L.signAction({ ws: L.WS.MEMBER, head: HEAD, version: 2, signedHead: true }).why, /already signed v2/);
  assert.equal(L.signAction({ ws: L.WS.MEMBER, head: null, version: null, signedHead: false }).ok, false);
  for (const s of [L.WS.ABSENT, L.WS.DISCONNECTED, L.WS.WRONG_NETWORK, L.WS.NOT_MEMBER]) {
    assert.equal(L.signAction({ ws: s, head: HEAD, version: 2, signedHead: false }).ok, false, s);
    assert.equal(L.proposeAction({ ws: s }).ok, false, s);
  }
  assert.equal(L.proposeAction({ ws: L.WS.MEMBER }).ok, true);
});

ok("proposalActions: vote and execute rules", () => {
  const amend = { kind: "amend", status: "open", end: 100 };
  const add = { kind: "add-member", status: "open", end: 100 };
  const pa = (o) => L.proposalActions({ ws: L.WS.MEMBER, height: 90, info: amend, mine: { eligible: true, vote: null }, signedHead: true, ...o });
  let a = pa({});
  assert.deepEqual([a.yes.ok, a.no.ok, a.execute.ok], [true, true, false]);
  assert.match(a.execute.why, /Execute from block 101/);
  a = pa({ height: 100 }); // last voting block
  assert.equal(a.yes.ok, true);
  a = pa({ mine: { eligible: true, vote: true } });
  assert.deepEqual([a.yes.ok, a.no.ok], [false, true]);
  assert.match(a.yes.why, /already voted yes/);
  a = pa({ mine: { eligible: true, vote: false } });
  assert.deepEqual([a.yes.ok, a.no.ok], [true, false]);
  a = pa({ mine: { eligible: false, vote: null } });
  assert.match(a.yes.why, /joined after/);
  a = pa({ signedHead: false });
  assert.deepEqual([a.yes.ok, a.no.ok], [false, false]);
  assert.match(a.yes.why, /Sign the current charter head first/);
  a = pa({ signedHead: false, info: add }); // signature only matters for amendments
  assert.equal(a.yes.ok, true);
  a = pa({ ws: L.WS.NOT_MEMBER });
  assert.deepEqual([a.yes.ok, a.no.ok], [false, false]);
  assert.match(a.yes.why, /Only members/);
  // voting over: anyone connected on onyx-1 may execute, members or not
  for (const s of [L.WS.MEMBER, L.WS.NOT_MEMBER]) {
    a = pa({ ws: s, height: 101 });
    assert.deepEqual([a.yes.show, a.no.show, a.execute.ok], [false, false, true], s);
  }
  for (const s of [L.WS.ABSENT, L.WS.DISCONNECTED, L.WS.WRONG_NETWORK]) {
    a = pa({ ws: s, height: 101 });
    assert.equal(a.execute.ok, false, s);
    a = pa({ ws: s });
    assert.equal(a.yes.ok, false, s);
  }
  a = pa({ info: { ...amend, status: "executed" }, height: 200 });
  assert.deepEqual([a.yes.show, a.no.show, a.execute.show], [false, false, false]);
});

// --- wallet: responses ----------------------------------------------------------------
ok("ugnotToGnot and b64ToHex", () => {
  assert.equal(L.ugnotToGnot("3618115104ugnot"), "3,618.115104 GNOT");
  assert.equal(L.ugnotToGnot("1000000ugnot"), "1 GNOT");
  assert.equal(L.ugnotToGnot("5ugnot"), "0.000005 GNOT");
  assert.equal(L.ugnotToGnot("0ugnot"), "0 GNOT");
  assert.equal(L.ugnotToGnot(""), "0 GNOT");
  assert.equal(L.ugnotToGnot("123456789012345678901ugnot"), "123,456,789,012,345.678901 GNOT");
  assert.equal(L.b64ToHex("AAEC/w=="), "000102FF");
});

ok("describeAdena maps codes to plain English", () => {
  const ok1 = L.describeAdena({ code: 0, status: "success", type: "TRANSACTION_SUCCESS", message: "Transaction has been successfully executed.", data: { hash: "AAEC/w==", height: "5" } });
  assert.deepEqual([ok1.ok, ok1.hashHex, ok1.hash], [true, "000102FF", "AAEC/w=="]);
  const rej = L.describeAdena({ code: 4000, status: "failure", type: "TRANSACTION_REJECTED", message: "x", data: {} });
  assert.deepEqual([rej.ok, rej.text], [false, "You rejected the request in Adena."]);
  assert.match(L.describeAdena({ code: 1000, status: "failure", type: "NOT_CONNECTED", data: {} }).text, /not connected/);
  assert.match(L.describeAdena({ code: 4001, status: "failure", type: "UNADDED_NETWORK", data: {} }).text, /Onyx testnet/);
  assert.match(L.describeAdena({ code: 2000, status: "failure", type: "WALLET_LOCKED", data: {} }).text, /locked/);
  assert.match(L.describeAdena({ code: 4001, status: "failure", type: "TRANSACTION_FAILED", data: { log: "insufficient funds to pay for fees; 1ugnot < 2ugnot" } }).text, /Not enough GNOT/);
  assert.equal(L.describeAdena({ code: 4001, status: "failure", type: "TRANSACTION_FAILED",
    data: { log: 'errors.FmtError{format:"charterdao: g1x is not a member", args:[]interface {}(nil)}' } }).text,
  "The chain rejected the transaction: charterdao: g1x is not a member");
  assert.match(L.describeAdena({ code: 9999, status: "failure", type: "SOMETHING_NEW", message: "huh" }).text, /huh \(code 9999\)/);
  assert.equal(L.describeAdena(new Error("boom")).text, "boom");
  assert.equal(L.describeAdena(undefined).ok, false);
  assert.equal(L.isAlreadyConnected({ code: 4001, status: "failure", type: "ALREADY_CONNECTED" }), true);
  assert.equal(L.isAlreadyConnected({ code: 4001, status: "failure", type: "TRANSACTION_FAILED" }), false);
  assert.equal(L.isSuccess({ code: 0, status: "success", type: "CONNECTION_SUCCESS" }), true);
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
  // wallet reads
  assert.match(head, /^[0-9a-f]{64}$/); // Sign gets the full id
  assert.equal(await L.dao.isMember(ALICE), true);
  assert.equal(await L.dao.isMember(OTHER), false);
  if (np >= 1) {
    const mine = await L.dao.myBallot(1, ALICE);
    console.log("live alice on #1: eligible=" + mine.eligible + " vote=" + mine.vote);
    assert.equal(typeof mine.eligible, "boolean");
    assert.deepEqual(await L.dao.myBallot(1, OTHER), { eligible: false, vote: null });
  }
  console.log("live wallet reads ok");
}
