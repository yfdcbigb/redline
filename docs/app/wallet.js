// wallet.js: thin adapter over the Adena extension (window.adena).
//
// Only the calls documented on docs.adena.app (read 2026-12-12) are used:
//   AddEstablish(name)              connect this site (4001 ALREADY_CONNECTED = ok)
//   GetAccount()                    {address, coins, chainId, ...}; NOT_CONNECTED if not
//   DoContract({messages, memo, networkInfo})   sign + broadcast; data.hash
//   On("changedAccount" | "changedNetwork", cb)
// No DOM here and no chain reads (those are in lib.js). Keys never reach the
// page: Adena signs in its own popup and broadcasts through its own RPC
// connection, so the page's CSP (connect-src = the gnoland-1 and onyx-1
// RPCs) is unchanged. The chain is whatever lib.js selected (L.CHAIN_ID,
// pinned in DoContract's networkInfo by L.txRequest).

import * as L from "./lib.js";

const LATE_INJECT_MS = 1500;

const adena = () => (typeof window !== "undefined" && window.adena && typeof window.adena === "object" ? window.adena : null);

// present reports whether the extension is injected right now.
export const present = () => !!adena();

// detect resolves to true when Adena is present now or within ~1.5 s
// (the content script can inject after our module ran).
export function detect(waitMs = LATE_INJECT_MS) {
  if (present()) return Promise.resolve(true);
  return new Promise((resolve) => {
    const done = () => resolve(present());
    if (document.readyState === "complete") setTimeout(done, waitMs);
    else window.addEventListener("load", () => setTimeout(done, waitMs), { once: true });
  });
}

function need() {
  const a = adena();
  if (!a) throw new Error("Adena not detected. Install it from " + L.ADENA_INSTALL_URL + " and reload.");
  return a;
}

// account resolves to {address, chainId, coins} when this site is
// connected, or null when it is not (no popup: GetAccount answers
// NOT_CONNECTED). Other failures (locked wallet, …) throw with plain text.
export async function account() {
  const a = adena();
  if (!a) return null;
  const res = await a.GetAccount();
  if (L.isSuccess(res) && res.data && res.data.address) {
    return { address: String(res.data.address), chainId: String(res.data.chainId || ""), coins: String(res.data.coins || "") };
  }
  if (res && (res.type === "NOT_CONNECTED" || res.code === 1000)) return null;
  throw new Error(L.describeAdena(res).text);
}

// connect asks Adena to connect this site (popup), then reads the account.
export async function connect() {
  const res = await need().AddEstablish(L.SITE_NAME);
  if (!L.isSuccess(res) && !L.isAlreadyConnected(res)) throw new Error(L.describeAdena(res).text);
  return account();
}

// send signs and broadcasts one message through Adena. Resolves to the
// describeAdena summary {ok, text, hash, hashHex}; never retries.
export async function send(message) {
  const a = need();
  try {
    return L.describeAdena(await a.DoContract(L.txRequest([message])));
  } catch (e) {
    return L.describeAdena(e instanceof Error ? e : new Error(String(e)));
  }
}

// onChange registers cb for Adena's account and network change events,
// if the extension supports On(). Returns whether it could subscribe.
export function onChange(cb) {
  const a = adena();
  if (!a || typeof a.On !== "function") return false;
  try {
    a.On("changedAccount", () => cb("account"));
    a.On("changedNetwork", () => cb("network"));
    return true;
  } catch {
    return false;
  }
}
