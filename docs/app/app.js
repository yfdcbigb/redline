// app.js: read-only web page for Redline / charterdao v1 on onyx-1.
//
// Notes (kept here instead of a README: docs/ is the GitHub Pages source).
// - Static files only: index.html, style.css, app.js (this, DOM), lib.js
//   (pure helpers + RPC client, no DOM; imported by scripts/web-check.mjs),
//   wallet.js (stub; G4b adds Adena writes there and fills #wallet).
// - Served from main /docs at https://yfdcbigb.github.io/redline/app/ ; no
//   build step, no external scripts, fonts or analytics. The CSP in
//   index.html allows connections only to the onyx-1 RPC.
// - Reads: /status (chain id, height) every 15 s while the tab is visible;
//   DAO and charter state via abci_query vm/qeval ("<pkg>.<expr>") on
//   charterdao/v1 and redline/v0, refreshed when the height moved and at
//   least 60 s passed, or on "Refresh". Requests time out after 10 s and
//   are retried once; at most 4 run at a time.
// - Chain text (charter, titles, reasons) is only ever inserted with
//   textContent / createElement, never innerHTML.
// - Proposal titles have no exported getter; they are read with
//   vm/qeval "proposals[i].Title" (package variable). If that ever fails
//   the row shows "(title unavailable)".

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
  timer: null,
};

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
    renderProposals(n);
    clearMsg("proposals-msg");
  } catch (e) {
    showError("proposals-msg", "Could not read proposals", e, loadProposals);
  } finally {
    setBusy("proposals", false);
  }
}

const KIND = { amend: "Amend charter", "add-member": "Add member", "remove-member": "Remove member" };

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
  win.textContent = L.votingWindow(info.status, info.end, state.height).text;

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
  return card;
}

function mrLink(mr) {
  return state.repo ? link("!" + mr, repoPage(state.repo, "/-/mr/" + mr)) : el("span", { text: "!" + mr });
}

function updateCountdowns() {
  for (const w of document.querySelectorAll("#pr-list .window")) {
    w.textContent = L.votingWindow(w.dataset.status, Number(w.dataset.end), state.height).text;
  }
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
  if (force || due) await loadPanels();
}

function schedule() {
  clearInterval(state.timer);
  state.timer = null;
  if (document.visibilityState === "visible") state.timer = setInterval(() => tick(false), POLL_MS);
}

function initStatic() {
  $("st-endpoint").textContent = L.RPC_URL.replace(/^https:\/\//, "");
  $("lnk-dao").href = L.gnowebURL(L.DAO_PKG);
  $("lnk-redline").href = L.gnowebURL(L.REDLINE_PKG);
  $("ch-formatted").addEventListener("change", () => renderCharterText(state.charterText));
  $("refresh").addEventListener("click", () => tick(true));
  document.addEventListener("visibilitychange", () => {
    schedule();
    if (document.visibilityState === "visible") tick(false);
  });
  // Wallet placeholder: G4b replaces this section's contents.
  const w = $("wallet-body");
  w.textContent = wallet.walletAvailable() ? "" : "Wallet actions arrive in the next step.";
}

initStatic();
tick(true).then(schedule);
