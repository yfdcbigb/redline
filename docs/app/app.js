// app.js: web page for Redline / charterdao v1 on Gno.land mainnet
// (gnoland-1) or the onyx-1 testnet.
//
// Notes (kept here instead of a README: docs/ is the GitHub Pages source).
// - Static files only: index.html, style.css, app.js (this, DOM), lib.js
//   (pure helpers + RPC client + wallet logic, no DOM; imported by
//   scripts/web-check.mjs), wallet.js (thin Adena adapter, no DOM).
// - Served from main /docs at https://yfdcbigb.github.io/redline/app/ ; no
//   build step, no external scripts, fonts or analytics. The CSP in
//   index.html allows connections only to the gnoland-1 and onyx-1 RPCs.
// - Network: ?chain=gnoland-1|onyx-1 (or ?net=mainnet|testnet); without
//   one, mainnet if its charterdao/v1 is live (one vm/qfile read, 4 s),
//   else onyx-1. Package paths are the same on both. If charterdao/v1 is
//   missing on the selected network the panels say so (re-checked on the
//   normal panel refresh) instead of loading.
// - Reads: /status (chain id, height) every 15 s while the tab is visible;
//   DAO and charter state via abci_query vm/qeval ("<pkg>.<expr>") on
//   charterdao/v1 and redline/v0, refreshed when the height moved and at
//   least 60 s passed, or on "Refresh". Requests time out after 10 s and
//   are retried once; at most 4 run at a time.
// - Chain text (charter, titles, reasons) is only ever inserted with
//   textContent / createElement, never innerHTML.
// - Proposal titles have no exported getter; they are read with
//   vm/qeval "proposals[i].Title" (package variable). If that ever fails
//   the row shows "(title unavailable)". The connected member's ballot and
//   eligibility are read the same way (proposals[i].Ballots / .Eligible).
// - Wallet: read-only unless Adena is injected (checked at load and again
//   ~1.5 s later). Writes go through Adena DoContract (its popup signs and
//   broadcasts); one request at a time, never resent automatically. After a
//   tx the page re-reads the chain after 5 s and 10 s.

import * as L from "./lib.js";
import * as wallet from "./wallet.js";

const POLL_MS = 15000;
const PANEL_MIN_MS = 60000;
const CONCURRENCY = 4;

const state = {
  height: null,
  chainId: null,
  lastPanels: 0,
  heightAtPanels: null,
  loading: false,
  proposals: [], // [{id, info, tally, title, error}]
  repo: null, // charter repo id, read from the DAO
  charterText: "",
  head: null, // head commit of main (full id)
  version: null,
  numProposals: 0,
  proposalsLoaded: false,
  timer: null,
  choice: null, // L.chooseNetwork result
  pkg: null, // charterdao/v1 on this network: "live" / "missing" / null (not known yet)
  w: {
    adena: false,
    account: null, // {address, chainId, coins}
    isMember: null, // true / false / null (unknown)
    memberError: null,
    checking: false, // IsMember read (with retries) in flight
    signedHead: null, // true / false / null (unknown)
    signedFor: null, // charter head that signedHead was read for
    signedBusy: null, // charter head a HasSignedHead read is running for
    error: null, // last wallet read error (plain text)
    pending: null, // label of the request waiting in Adena
    subscribed: false,
  },
};

const ws = () => L.walletState({ adena: state.w.adena, account: state.w.account, isMember: state.w.isMember });

// ---------------------------------------------------------------------------
// DOM helpers (textContent only)

const $ = (id) => document.getElementById(id);

function el(tag, attrs = {}, ...children) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (v == null || v === false) continue;
    if (k === "class") e.className = v;
    else if (k === "text") e.textContent = v;
    else if (k === "href") e.href = v;
    else e.setAttribute(k, v === true ? "" : v);
  }
  for (const c of children.flat()) {
    if (c == null || c === false) continue;
    e.append(c instanceof Node ? c : document.createTextNode(String(c)));
  }
  return e;
}

const link = (text, href) => el("a", { href, rel: "noopener" }, text);

function clear(node) { while (node.firstChild) node.removeChild(node.firstChild); }

function setBusy(panel, busy) { $(panel).setAttribute("aria-busy", busy ? "true" : "false"); }

// showError puts a visible, non-fatal error with a Retry button in a panel's
// message slot.
function showError(slotId, what, err, retry) {
  const slot = $(slotId);
  clear(slot);
  slot.append(el("div", { class: "error", role: "alert" },
    el("strong", { text: what + ": " }), String(err && err.message ? err.message : err), " ",
    retry ? el("button", { type: "button", class: "retry" }, "Retry") : null));
  if (retry) slot.querySelector("button.retry").addEventListener("click", retry);
}

function clearMsg(slotId) { clear($(slotId)); }

// gnoweb deep links
const repoPage = (repo, page = "") => L.gnowebURL(L.REDLINE_PKG, encodeURI(repo) + page);
const commitPage = (repo, id) => repoPage(repo, "/-/commit/" + encodeURIComponent(id));

// ---------------------------------------------------------------------------
// status strip

async function refreshStatus() {
  try {
    const s = await L.status();
    state.chainId = s.chainId;
    state.height = s.height;
    $("st-rpc").textContent = "connected";
    $("st-rpc").className = "ok";
    $("st-height").textContent = s.height.toLocaleString("en-US");
    const okChain = s.chainId === L.CHAIN_ID;
    $("st-chain").textContent = okChain ? s.chainId + " ✓" : s.chainId + " ≠ " + L.CHAIN_ID;
    $("st-chain").className = okChain ? "ok" : "bad";
    $("st-time").textContent = new Date().toLocaleTimeString();
    clearMsg("status-msg");
    updateCountdowns();
  } catch (e) {
    $("st-rpc").textContent = "unreachable";
    $("st-rpc").className = "bad";
    showError("status-msg", "RPC status failed", e, () => tick(true));
  }
}

// ---------------------------------------------------------------------------
// charter + members (both need the charter repo id)

async function loadCharterAndMembers() {
  setBusy("charter", true);
  setBusy("members", true);
  let repo, head;
  try {
    repo = await L.dao.charterRepo();
    state.repo = repo;
    head = await L.redline.head(repo, L.MAIN_BRANCH);
  } catch (e) {
    showError("charter-msg", "Could not read the charter repo", e, loadCharterAndMembers);
    showError("members-msg", "Could not read members", e, loadCharterAndMembers);
    setBusy("charter", false);
    setBusy("members", false);
    return;
  }
  await Promise.all([loadCharter(repo, head), loadMembers(repo, head)]);
}

async function loadCharter(repo, head) {
  try {
    const [version, text] = await Promise.all([
      head ? L.redline.version(repo, L.MAIN_BRANCH, head) : 0,
      head ? L.redline.read(repo, L.MAIN_BRANCH, L.CHARTER_PATH) : "",
    ]);
    state.head = head || null;
    state.version = head ? version : null;
    $("ch-version").textContent = head ? "v" + version : "(no commits)";
    const h = $("ch-head");
    clear(h);
    if (head) {
      h.append(link(L.shortHash(head), commitPage(repo, head)));
      h.title = head;
    } else h.textContent = "—";
    const r = $("ch-repo");
    clear(r);
    r.append(link(repo, repoPage(repo)));
    $("ch-links").replaceChildren(
      link("read", repoPage(repo, "/-/blob/main/" + L.CHARTER_PATH)), " · ",
      link("blame", repoPage(repo, "/-/blame/main/" + L.CHARTER_PATH)), " · ",
      link("history", repoPage(repo, "/-/log")), " · ",
      link("merge requests", repoPage(repo, "/-/mrs")));
    state.charterText = text;
    renderCharterText(text);
    clearMsg("charter-msg");
    $("w-repo-link").href = repoPage(repo);
    renderWallet();
    syncSigned(); // fill / refresh "charter signature" now that the head is known
  } catch (e) {
    showError("charter-msg", "Could not read the charter", e, loadCharterAndMembers);
  } finally {
    setBusy("charter", false);
  }
}

// renderCharterText: tiny safe Markdown subset built with DOM nodes:
// "# " / "## " headings, blank-line separated blocks (line breaks and
// indentation kept), `code` spans. Or plain preformatted text.
function renderCharterText(text) {
  const box = $("ch-text");
  clear(box);
  if (!text) { box.append(el("p", { class: "muted", text: "(empty)" })); return; }
  if (!$("ch-formatted").checked) {
    box.append(el("pre", { class: "charter-plain", text }));
    return;
  }
  const blocks = text.replace(/\r\n/g, "\n").split(/\n{2,}/);
  for (const b of blocks) {
    const m = /^(#{1,6}) (.*)$/.exec(b);
    if (m && !b.includes("\n")) {
      const level = Math.min(6, m[1].length + 2); // # -> h3 inside the panel
      box.append(el("h" + level, {}, inlineCode(m[2])));
    } else {
      box.append(el("p", { class: "charter-block" }, inlineCode(b)));
    }
  }
}

function inlineCode(s) {
  return s.split("`").map((part, i) => (i % 2 ? el("code", { text: part }) : document.createTextNode(part)));
}

async function loadMembers(repo, head) {
  try {
    const members = await L.dao.members();
    const rows = await L.mapLimit(members, CONCURRENCY, async (m) => {
      const [signedHead, sig] = await Promise.all([
        L.redline.hasSignedHead(repo, L.MAIN_BRANCH, m),
        L.redline.signedCommit(repo, m),
      ]);
      const sigVersion = sig ? await L.redline.version(repo, L.MAIN_BRANCH, sig) : 0;
      return { m, signedHead, sig, sigVersion };
    });
    const list = $("mb-list");
    clear(list);
    $("mb-count").textContent = String(members.length);
    rows.forEach((r, i) => {
      const addr = members[i];
      const label = L.DEMO_LABELS[addr];
      const li = el("li", { class: "member" },
        el("span", { class: "who" }, label ? el("strong", { text: label }) : null, label ? " " : null,
          el("code", { title: addr, text: addr })));
      if (r.error) {
        li.append(el("span", { class: "bad", text: "signature unknown (" + r.error + ")" }));
      } else {
        const mark = r.signedHead ? "✅" : "❌";
        const text = r.signedHead ? "signed the current head" : "has not signed the current head";
        const detail = el("span", { class: "sig" },
          el("span", { class: "mark", "aria-hidden": "true", text: mark }), " " + text);
        if (r.sig) {
          detail.append(" · last signed ", link("v" + r.sigVersion + " " + L.shortHash(r.sig), commitPage(repo, r.sig)));
          if (!r.signedHead && head) {
            detail.append(" · ", link("redline since", repoPage(repo,
              "/-/diff/" + L.shortHash(r.sig) + ".." + L.shortHash(head) + "/" + L.CHARTER_PATH)));
          }
        } else detail.append(" · never signed");
        li.append(detail);
      }
      list.append(li);
    });
    clearMsg("members-msg");
  } catch (e) {
    showError("members-msg", "Could not read members", e, loadCharterAndMembers);
  } finally {
    setBusy("members", false);
  }
}

// ---------------------------------------------------------------------------
// proposals

async function loadProposals() {
  setBusy("proposals", true);
  try {
    const n = await L.dao.numProposals();
    $("pr-count").textContent = String(n);
    const ids = L.proposalIds(n);
    state.proposals = await L.mapLimit(ids, CONCURRENCY, async (id) => {
      const [info, tally] = await Promise.all([L.dao.proposalInfo(id), L.dao.tally(id)]);
      let title = null;
      try { title = await L.dao.proposalTitle(id); } catch { /* shown as unavailable */ }
      return { id, info, tally, title };
    });
    state.proposals.forEach((p, i) => { p.id = ids[i]; });
    state.numProposals = n;
    state.proposalsLoaded = true;
    renderProposals(n);
    loadMine();
    clearMsg("proposals-msg");
  } catch (e) {
    showError("proposals-msg", "Could not read proposals", e, loadProposals);
  } finally {
    setBusy("proposals", false);
  }
}

const KIND = { amend: "Amend charter", "add-member": "Add member", "remove-member": "Remove member" };

// rerenderProposals redraws the cards (wallet or height changed) once the
// first load finished.
function rerenderProposals() {
  if (state.proposalsLoaded) renderProposals(state.numProposals);
}

function renderProposals(total) {
  const list = $("pr-list");
  clear(list);
  if (total === 0) {
    list.append(el("p", { class: "muted", text: "No proposals yet." }));
    return;
  }
  if (total > state.proposals.length) {
    list.append(el("p", { class: "muted", text: "Newest " + state.proposals.length + " of " + total + " proposals; older ones are on gnoweb (p/1 … p/" + (total - state.proposals.length) + ")." }));
  }
  for (const p of state.proposals) list.append(proposalCard(p));
}

function proposalCard(p) {
  const card = el("article", { class: "proposal", "aria-labelledby": "p" + p.id + "-h" });
  const pageURL = L.gnowebURL(L.DAO_PKG, "p/" + p.id);
  if (p.error) {
    card.append(el("h3", { id: "p" + p.id + "-h" }, link("#" + p.id, pageURL)),
      el("p", { class: "bad", text: "Could not read this proposal: " + p.error }));
    return card;
  }
  const { info, tally } = p;
  const title = p.title != null ? p.title : "(title unavailable)";
  card.append(el("h3", { id: "p" + p.id + "-h" },
    link("#" + p.id, pageURL), " ", el("span", { class: "title", text: title })));

  const status = el("span", { class: "badge s-" + info.status, text: info.status });
  // open: the live count; closed: ballots only (the final count is in the
  // verdict below, and a recount today can differ from it)
  const votes = info.status === "open"
    ? tally.yes + " yes · " + tally.no + " no counted of " + tally.eligible + " eligible (" + tally.cast + " cast)"
    : tally.cast + " of " + tally.eligible + " eligible voted";
  const win = el("span", { class: "window", "data-end": String(info.end), "data-status": info.status });
  const vw = L.votingWindow(info.status, info.end, state.height);
  win.textContent = vw.text;
  win.dataset.phase = vw.phase;

  const dl = el("dl", { class: "facts" },
    el("dt", { text: "kind" }), el("dd", { text: KIND[info.kind] || info.kind }),
    el("dt", { text: "status" }), el("dd", {}, status),
    el("dt", { text: "votes" }), el("dd", { text: votes }),
    el("dt", { text: "voting" }), el("dd", {}, win, el("span", { class: "muted", text: " · proposed at block " + info.created })));
  if (info.kind === "amend" && info.mr > 0) {
    dl.append(el("dt", { text: "merge request" }), el("dd", {}, mrLink(info.mr)));
  }
  card.append(dl);

  // detail: the verdict
  const det = el("div", { class: "verdict" });
  if (info.status === "open") {
    det.append(el("p", {},
      el("strong", { text: tally.passed ? "Would pass now: " : "Would not pass now: " }), tally.why));
  } else {
    det.append(el("p", {}, el("strong", { text: "Final: " }), info.reason || info.status));
    det.append(el("p", { class: "muted" },
      "Recount now (as Execute would see it today; signatures on older charter versions no longer count): " + tally.why));
  }
  card.append(det);
  card.append(proposalButtons(p));
  return card;
}

// proposalButtons: Vote yes / Vote no / Execute with the reason when off.
function proposalButtons(p) {
  const box = el("div", { class: "pactions" });
  const a = L.proposalActions({ ws: ws(), height: state.height, info: p.info, mine: p.mine || null, signedHead: state.w.signedHead });
  let lastWhy = "";
  const mk = (key, label, build) => {
    const r = a[key];
    if (!r.show) return;
    const b = el("button", { type: "button", class: "act", disabled: !r.ok || !!state.w.pending }, label);
    b.addEventListener("click", () => sendTx(label + " on #" + p.id, build));
    box.append(b);
    if (r.why && r.why !== lastWhy) box.append(el("span", { class: "why", text: r.why }));
    lastWhy = r.why;
  };
  mk("yes", "Vote yes", (c) => L.voteMsg(c, p.id, true));
  mk("no", "Vote no", (c) => L.voteMsg(c, p.id, false));
  mk("execute", "Execute", (c) => L.executeMsg(c, p.id));
  if (p.mine && p.mine.vote !== null && ws() === L.WS.MEMBER) {
    box.append(el("span", { class: "muted", text: "Your ballot: " + (p.mine.vote ? "yes" : "no") }));
  }
  return box.childNodes.length ? box : el("span");
}

// loadMine reads the connected member's ballot and eligibility for the
// proposals that are still in their voting window.
async function loadMine() {
  const who = state.w.account && state.w.account.address;
  const open = state.proposals.filter((p) => !p.error && p.info &&
    L.votingWindow(p.info.status, p.info.end, state.height).phase === "voting");
  if (ws() !== L.WS.MEMBER || !open.length) return;
  await L.mapLimit(open, 2, async (p) => {
    try { p.mine = await L.dao.myBallot(p.id, who); } catch { p.mine = null; }
  });
  if (state.w.account && state.w.account.address === who) rerenderProposals();
}

function mrLink(mr) {
  return state.repo ? link("!" + mr, repoPage(state.repo, "/-/mr/" + mr)) : el("span", { text: "!" + mr });
}

function updateCountdowns() {
  let phaseChanged = false;
  for (const w of document.querySelectorAll("#pr-list .window")) {
    const vw = L.votingWindow(w.dataset.status, Number(w.dataset.end), state.height);
    w.textContent = vw.text;
    if (w.dataset.phase !== vw.phase) phaseChanged = true;
  }
  if (phaseChanged) rerenderProposals(); // e.g. voting ended: swap Vote for Execute
}

// ---------------------------------------------------------------------------
// refresh loop

async function loadPanels() {
  if (state.loading) return;
  state.loading = true;
  state.lastPanels = Date.now();
  state.heightAtPanels = state.height;
  try {
    await loadCharterAndMembers(); // first: proposal MR links use the repo id
    await loadProposals();
  } finally {
    state.loading = false;
  }
}

async function tick(force = false) {
  await refreshStatus();
  const due = Date.now() - state.lastPanels >= PANEL_MIN_MS && state.height !== state.heightAtPanels;
  if (!(force || due)) return;
  if (state.pkg !== "live" && !(await checkDeployed())) return;
  await loadPanels();
}

// checkDeployed reads whether charterdao/v1 exists on this network (one
// vm/qfile). Returns false only when the node says it is missing; then the
// panels show a notice instead of loading (and stop "loading…"). When the
// RPC is unreachable it returns true so the panel reads report the error
// as usual.
async function checkDeployed() {
  const p = await L.packageStatus(L.DAO_PKG);
  if (p.status === "missing") {
    state.pkg = "missing";
    state.lastPanels = Date.now(); // re-check at the normal panel pace
    state.heightAtPanels = state.height;
    showNotDeployed();
    renderWallet();
    return false;
  }
  if (p.status === "live") {
    const was = state.pkg;
    state.pkg = "live";
    if (was === "missing") {
      for (const id of ["charter-msg", "members-msg", "proposals-msg"]) clearMsg(id);
      refreshWallet(); // membership can be read now
    }
  }
  return true;
}

function showNotDeployed() {
  const other = L.otherNetwork();
  for (const [panel, slot] of [["charter", "charter-msg"], ["members", "members-msg"], ["proposals", "proposals-msg"]]) {
    const box = $(slot);
    clear(box);
    box.append(el("div", { class: "notice", role: "status" },
      el("strong", { text: "Not deployed: " }), L.notDeployedText(), " ",
      link("Open the page on " + other.label, L.chainQuery(other.id)), "."));
    setBusy(panel, false);
  }
  for (const id of ["mb-count", "pr-count", "ch-version", "ch-head", "ch-repo", "ch-links"]) $(id).textContent = "—";
}

function schedule() {
  clearInterval(state.timer);
  state.timer = null;
  if (document.visibilityState === "visible") state.timer = setInterval(() => tick(false), POLL_MS);
}

// initNetwork fills the network-dependent copy and the network switch.
function initNetwork() {
  const net = L.NETWORK;
  document.title = "Redline · charterdao v1 on " + net.name;
  $("net-h1").textContent = " on " + net.name;
  for (const s of document.querySelectorAll(".net-name")) s.textContent = net.name + " (" + net.id + ")";
  const sw = $("net-switch");
  clear(sw);
  L.NETWORKS.forEach((n, i) => {
    if (i) sw.append(" · ");
    sw.append(n.id === net.id
      ? el("strong", { "aria-current": "page", text: n.label + " (in use)" })
      : link("switch to " + n.label, L.chainQuery(n.id)));
  });
  $("net-why").textContent = state.choice ? "— " + L.networkNote(state.choice) : "";
  $("net-foot").textContent = net.testnet
    ? net.id + " is a testnet and may be reset."
    : "On " + net.id + " every transaction you approve in Adena spends real GNOT.";
}

function initStatic() {
  initNetwork();
  $("st-endpoint").textContent = L.RPC_URL.replace(/^https:\/\//, "");
  $("lnk-dao").href = L.gnowebURL(L.DAO_PKG);
  $("lnk-redline").href = L.gnowebURL(L.REDLINE_PKG);
  $("ch-formatted").addEventListener("change", () => renderCharterText(state.charterText));
  $("refresh").addEventListener("click", () => tick(true));
  document.addEventListener("visibilitychange", () => {
    schedule();
    if (document.visibilityState === "visible") tick(false);
  });
  initWallet();
}

// ---------------------------------------------------------------------------
// wallet (Adena)

async function initWallet() {
  $("w-install").href = L.ADENA_INSTALL_URL;
  $("w-connect").addEventListener("click", onConnect);
  $("w-refresh").addEventListener("click", () => refreshWallet());
  $("w-sign").addEventListener("click", () =>
    sendTx("Sign v" + state.version, (c) => L.signMsg(c, state.repo, state.head)));
  $("f-amend").addEventListener("submit", (ev) => {
    ev.preventDefault();
    const src = $("f-amend-src").value.trim(), title = $("f-amend-title").value;
    sendTx("Propose amendment from " + src, (c) => L.proposeAmendMsg(c, src, title));
  });
  $("f-member").addEventListener("submit", (ev) => {
    ev.preventDefault();
    const add = $("f-member-kind").value === "add";
    const who = $("f-member-addr").value.trim(), title = $("f-member-title").value;
    sendTx((add ? "Propose adding " : "Propose removing ") + L.shortAddr(who),
      (c) => (add ? L.proposeAddMemberMsg : L.proposeRemoveMemberMsg)(c, who, title));
  });
  for (const id of ["f-amend-src", "f-amend-title", "f-member-addr", "f-member-title", "f-member-kind"]) {
    $(id).addEventListener("input", renderWallet);
  }
  state.w.adena = wallet.present();
  if (!state.w.adena) {
    renderWallet(); // "not detected" until the late check says otherwise
    state.w.adena = await wallet.detect();
  }
  await refreshWallet();
}

// refreshWallet re-reads the Adena account (no popup) and, on the page's
// network (when charterdao/v1 is not known to be missing there), the
// membership and charter signature of that address. Overlapping calls
// (Adena change events, post-tx timers, the button) are fine: only the
// latest one writes state. Reads are retried (L.retry: 3 tries, 2 s / 4 s
// apart) and always settle: member, not member, or "could not be checked".
let walletSeq = 0;
async function refreshWallet() {
  const seq = ++walletSeq, latest = () => seq === walletSeq;
  const w = state.w;
  w.adena = wallet.present();
  if (w.adena && !w.subscribed) w.subscribed = wallet.onChange(() => refreshWallet());
  let account = null, error = null;
  try {
    account = w.adena ? await wallet.account() : null;
  } catch (e) {
    error = e.message || String(e);
  }
  if (!latest()) return;
  const same = w.account && account && w.account.address === account.address && w.account.chainId === account.chainId;
  w.account = account; w.error = error; w.memberError = null;
  if (!same) { w.isMember = null; w.signedHead = null; w.signedFor = null; } // keep known values while re-checking
  const onNet = !!account && account.chainId === L.CHAIN_ID && state.pkg !== "missing";
  w.checking = onNet;
  renderWallet();
  if (onNet) {
    const who = account.address;
    syncSigned(true);
    let isMember = null, memberError = null;
    try { isMember = await L.retry(() => L.dao.isMember(who)); } catch (e) { memberError = e.message || String(e); }
    if (!latest()) return; // a newer refresh owns the state
    w.isMember = isMember; w.memberError = memberError;
  }
  w.checking = false;
  renderWallet();
  rerenderProposals();
  loadMine();
}

// syncSigned (re)reads HasSignedHead for the account connected on the
// page's network once
// the charter head is known: when forced, when still unknown, or when the
// head changed since the last read. Only the latest read writes.
let signedSeq = 0;
async function syncSigned(force = false) {
  const w = state.w, a = w.account, repo = state.repo, head = state.head;
  if (!a || a.chainId !== L.CHAIN_ID || !repo || !head) return;
  if (!force && w.signedFor === head) return;
  if (!force && w.signedBusy === head) return; // already reading for this head
  const seq = ++signedSeq, who = a.address;
  w.signedBusy = head;
  if (w.signedFor !== head) { w.signedHead = null; renderWallet(); }
  let v = null;
  try { v = await L.retry(() => L.redline.hasSignedHead(repo, L.MAIN_BRANCH, who)); } catch { /* stays unknown */ }
  if (seq !== signedSeq) return;
  w.signedBusy = null;
  if (!w.account || w.account.address !== who || state.head !== head) return; // stale
  w.signedHead = v; w.signedFor = v === null ? null : head;
  renderWallet();
  rerenderProposals();
}

async function onConnect() {
  const b = $("w-connect");
  b.disabled = true;
  showResult(null);
  try {
    state.w.account = await wallet.connect();
    if (!state.w.account) showResult({ ok: false, text: "Connected, but Adena returned no account. Unlock Adena and click Refresh wallet." });
  } catch (e) {
    showResult({ ok: false, text: e.message || String(e) });
  } finally {
    b.disabled = false;
  }
  await refreshWallet();
}

// renderWallet draws the banner, account facts and the enabled state of
// the global actions. Text only (textContent).
function renderWallet() {
  const w = state.w, s = ws();
  const unknown = s === L.WS.NOT_MEMBER && w.isMember === null;
  const notDeployed = s === L.WS.NOT_MEMBER && state.pkg === "missing";
  const t = L.bannerText(s, w.account, { checking: unknown && w.checking, memberUnknown: unknown && !w.checking, notDeployed });
  const banner = $("w-banner");
  banner.className = "banner b-" + s;
  $("w-title").textContent = t.title;
  $("w-body").textContent = w.error ? "Adena: " + w.error
    : unknown && w.memberError && !w.checking && !notDeployed ? t.body + " (" + w.memberError + ")" : t.body;
  $("w-install").hidden = s !== L.WS.ABSENT;
  $("w-connect").hidden = s !== L.WS.DISCONNECTED;
  $("w-refresh").hidden = s === L.WS.ABSENT;

  const acct = $("w-account");
  acct.hidden = !w.account;
  if (w.account) {
    $("w-address").textContent = w.account.address;
    $("w-address").title = w.account.address;
    $("w-balance").textContent = L.ugnotToGnot(w.account.coins);
    $("w-chain").textContent = w.account.chainId === L.CHAIN_ID ? w.account.chainId + " ✓" : w.account.chainId + " ≠ " + L.CHAIN_ID;
    $("w-chain").className = w.account.chainId === L.CHAIN_ID ? "ok" : "bad";
    $("w-signed").textContent = w.signedHead === true ? "signed the current head (v" + state.version + ")"
      : w.signedHead === false ? "has not signed the current head" : "—";
  }

  const busy = !!w.pending;
  const sign = L.signAction({ ws: s, head: state.head, version: state.version, signedHead: w.signedHead });
  $("w-sign").textContent = "Sign current version" + (state.version ? " (v" + state.version + ")" : "");
  $("w-sign").disabled = !sign.ok || busy;
  $("w-sign-why").textContent = sign.why;

  const prop = L.proposeAction({ ws: s });
  const amendErr = prop.ok ? (L.branchError($("f-amend-src").value.trim()) || L.titleError($("f-amend-title").value)) : prop.why;
  $("f-amend-go").disabled = !!amendErr || busy;
  $("f-amend-why").textContent = prop.ok && !$("f-amend-src").value && !$("f-amend-title").value ? "" : amendErr;
  const memberErr = prop.ok ? (L.addressError($("f-member-addr").value.trim()) || L.titleError($("f-member-title").value)) : prop.why;
  $("f-member-go").disabled = !!memberErr || busy;
  $("f-member-why").textContent = prop.ok && !$("f-member-addr").value && !$("f-member-title").value ? "" : memberErr;
  $("w-actions").setAttribute("aria-disabled", s === L.WS.MEMBER ? "false" : "true");
}

// showResult shows the outcome of the last request (or clears it).
function showResult(r, label = "") {
  const slot = $("w-result");
  clear(slot);
  if (!r) return;
  const box = el("div", { class: r.pending ? "result pending" : r.ok ? "result okbox" : "error", role: r.ok || r.pending ? "status" : "alert" },
    el("strong", { text: r.pending ? "Waiting for Adena: " : r.ok ? "Success: " : "Failed: " }),
    label ? label + " — " : "", r.text);
  if (r.hashHex || r.hash) {
    box.append(el("br"), "tx hash ", el("code", { title: r.hash || "", text: r.hashHex || r.hash }));
  }
  if (r.ok) box.append(el("br"), el("span", { class: "muted", text: "Re-reading the chain in 5 s and 10 s." }));
  slot.append(box);
}

// sendTx builds the message, sends it through Adena once, shows the result
// and re-reads the chain after 5 s and 10 s.
async function sendTx(label, build) {
  if (state.w.pending) return;
  const caller = state.w.account && state.w.account.address;
  let msg;
  try {
    if (!caller) throw new Error("Connect Adena first.");
    msg = build(caller);
  } catch (e) {
    showResult({ ok: false, text: e.message || String(e) }, label);
    return;
  }
  state.w.pending = label;
  showResult({ pending: true, text: "approve or reject the request in the Adena popup." }, label);
  renderWallet();
  rerenderProposals();
  let r;
  try {
    r = await wallet.send(msg);
  } finally {
    state.w.pending = null;
  }
  showResult(r, label);
  renderWallet();
  rerenderProposals();
  if (r.ok) {
    if (msg.value.func.startsWith("Propose")) { $("f-amend-title").value = ""; $("f-member-title").value = ""; }
    for (const ms of [5000, 10000]) setTimeout(async () => { await tick(true); await refreshWallet(); }, ms);
  }
}

// start: pick the network first (query string, else the mainnet probe), then
// run the page exactly as before on that network.
async function start() {
  state.choice = await L.chooseNetwork(location.search);
  L.setNetwork(state.choice.net.id);
  if (state.choice.how === "default") state.pkg = "live"; // the probe just found it
  initStatic();
  await tick(true);
  schedule();
}

start();
