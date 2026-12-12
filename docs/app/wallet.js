// wallet.js: STUB. Wallet (Adena) writes arrive in the next step (G4b).
//
// Only the signatures are fixed here so app.js can be wired up without
// changes to its read-only panels. Every function rejects until G4b
// implements it; nothing in this file talks to a wallet or the chain yet.
// Adena injects window.adena from its extension and broadcasts through its
// own connection, so the page's CSP (connect-src = the RPC only) should not
// need to change for G4b; verify that when implementing.

const NOT_YET = "Wallet actions arrive in the next step";

const notYet = async () => { throw new Error(NOT_YET); };

// walletAvailable reports whether wallet actions are enabled in this build.
export function walletAvailable() { return false; }

// detectAdena resolves to true when the Adena extension is present.
export async function detectAdena() { return notYet(); }

// connect asks Adena for access; resolves to {address, chainId}.
export async function connect() { return notYet(); }

// account resolves to the connected {address, chainId}, or null.
export async function account() { return notYet(); }

// The DAO write calls (charterdao/v1). Each resolves to {hash, result}.
export async function proposeAmend(_src, _title) { return notYet(); }
export async function proposeAddMember(_member, _title) { return notYet(); }
export async function proposeRemoveMember(_member, _title) { return notYet(); }
export async function vote(_id, _yes) { return notYet(); }
export async function execute(_id) { return notYet(); }

// Signing the charter head happens on redline/v0 (Sign(repo, ref)).
export async function signCharter(_repo, _ref) { return notYet(); }
