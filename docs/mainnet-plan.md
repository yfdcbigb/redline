# Mainnet (gnoland-1) deployment plan

Status 2026-12-13: **not deployed**. Nothing has been sent to gnoland-1. The scripts were rehearsed end to end on a
local gnodev ([mainnet-rehearsal.md](mainnet-rehearsal.md)). Read-only checks against mainnet passed: the
deployer holds 50 GNOT at sequence 0, all 8 paths are free, `p/nt/markdown/sanitize/v0` is live and
`vm/qpkgmeta_json` answers.

- Chain `gnoland-1`, RPC `https://rpc.gno.land:443`, gnoweb `https://gno.land`, package status `https://gpas.gno.land`.
- Deployer key `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt` (its personal namespace: no registered name
  needed; CLA enforcement is off).
- Scripts: [`scripts/mainnet/deploy.sh`](../scripts/mainnet/deploy.sh), [`scripts/mainnet/demo.sh`](../scripts/mainnet/demo.sh)
  (shared code in `common.sh` and `waitlib.sh`, offline test `test-wait.sh`). Both send nothing to gnoland-1
  without `CONFIRM=gnoland-1`, and every `gnokey maketx` call checks it again. `scripts/onyx/*` refuse to run on
  gnoland-1.
- Log: `docs/mainnet-log.md` (北京时间), created by the first real run.

## Packages, order, paths

Source HEAD, production files only (`gnomod.toml` and `*.gno`, without `*_test.gno`). `NS` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`.

| # | level | package path | imports (ours) | files | bytes | max-deposit (GNOT) | deposit, gnodev (GNOT) |
|---:|---:|---|---|---:|---:|---:|---:|
| 1 | 0 | `gno.land/p/NS/redline/pack` | | 2 | 2,978 | 0.89 | 0.331 |
| 2 | 0 | `gno.land/p/NS/redline/diff` | | 3 | 8,799 | 2.64 | 1.295 |
| 3 | 0 | `gno.land/p/NS/redline/policy` | | 2 | 12,561 | 3.77 | 1.526 |
| 4 | 1 | `gno.land/p/NS/redline/merge3` | diff | 2 | 4,070 | 1.22 | 0.646 |
| 5 | 1 | `gno.land/p/NS/redline/chunk` | pack | 2 | 10,540 | 3.16 | 2.082 |
| 6 | 2 | `gno.land/r/NS/redline/v0` | all five `p/` + `p/nt/markdown/sanitize/v0` | 8 | 105,562 | 31.67 | 10.055 |
| 7 | 3 | `gno.land/r/NS/charterdao/v1` | redline/v0, sanitize | 5 | 35,867 | 10.76 | 6.017 |
| 8 | 3 | `gno.land/r/NS/signgate` | redline/v0, sanitize | 2 | 2,256 | 0.68 | 0.408 |

max-deposit = file bytes × 100 × 3 (the same rule as on onyx). Each cap is at least 1.5 times the measured
deposit, and the script refuses one under 1.2 times. The caps are not escrowed: under the inert policy the chain
charges only the real deposit, at enable. The old `r/charterdao` is not deployed on mainnet.
charterdao/v1 has 4 founding members: alice, bob, carol (demo accounts) and `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`,
the project author's Adena account. On onyx-1 that account became the 4th member through proposal #2.

## gnoweb links (once live)

- Redline: https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0
- Charter DAO v1: https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1, its charter repo
  https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter,
  proposal 1 (after the demo) https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1
- signgate: https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate
- Demo repo (after the demo): https://gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook
  and its merge request `…/handbook/-/mr/1`
- Libraries: https://gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack (likewise `diff`, `policy`, `merge3`, `chunk`)
- Review status: https://gpas.gno.land/?path=gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0

## How the deploy works, and timing

Mainnet's `code_submission_policy` is `inert`. An `addpkg` only parks the bytes: no type check, no `init`, no
deposit. The gpao oracle then reviews the package. gpas shows "in review queue", then "passed, enabling at T+1 h",
and gpao sends `MsgEnablePackage`, which runs `init` and charges the storage deposit to the creator. A package
whose import is still parked stays pending and is re-checked about every 10 min.

`deploy.sh` therefore **submits all 8 up front** in dependency order (`STEPS=submit`: 8 txs, a few minutes), then
**waits** (`STEPS=wait`: one read-only poll per minute, 6 h limit, resumable). Levels then go live roughly one per
1–1.3 h:

| level | packages | live about |
|---:|---|---|
| 0 | pack, diff, policy | T + 1–1.3 h |
| 1 | merge3, chunk | T + 2–2.6 h |
| 2 | redline/v0 | T + 3–4 h |
| 3 | charterdao/v1, signgate | T + 4–5 h |

Waiting per level (submit level n only after level n−1 is live) would take as long or longer, and needs someone
to submit at each step. Submitting up front lets gpao pipeline the levels on its own. Its only cost: if a lower
level were rejected, its dependents would sit parked. That costs nothing, because no deposit is charged, and only
the creator can replace or reject them. Then `demo.sh` (about 10–15 min on 3.5 s blocks: 20-block timelock ≈ 70 s,
40-block vote ≈ 2.3 min, 27 txs).

Safety in `deploy.sh`: it refuses gnoland-1 without CONFIRM, refuses a key other than the namespace, refuses if
the external dep is not live, and refuses if the balance is below the estimate + 2 GNOT. Before each `addpkg` it
reads the status with `vm/qpkgmeta_json`: `live` is skipped, and `inert` (parked) is **never resubmitted**,
because only the creator may overwrite a parked path and an overwrite would restart the review. Only `absent` is
submitted. Each package gets one simulation and one broadcast, with the account sequence read before and after.
A failed or timed-out broadcast is not retried. The script reads the sequence, status and gpas line and stops. A
gpas verdict that reads like a rejection stops the wait at once for a package without imports. For a package with
imports, it stops the wait only after those imports have been live for 30 min, because gpao re-checks every
~10 min and an old verdict can linger.

## Budget (from the gnodev rehearsal, same prices: 1 ugnot / 1000 gas, 100 ugnot / byte)

The 50 GNOT is all there will be (no further grants), so the defaults are sparing: demo keys get 1.2 × their measured cost, the Adena account 1 GNOT. The rehearsal itself ran with 1.5 × and 3 GNOT (30.91 GNOT out).

| phase | GNOT |
|---|---:|
| deploy: 8 addpkg (fees 0.41, deposits 22.36 charged at enable) | 22.77 |
| fund demo keys (FUND_PCT=120: 1.2 × measured cost + 0.1 simulation hold each; rehearsal at 1.5 × was 5.13) | ~4.2 |
| fund the 4th member (Adena account) to 1 GNOT (AUTHOR_TARGET) | 1.00 |
| `redline`'s own fees for the 5 sends | 0.01 |
| **total out of the deployer** | **~28.0** |
| **reserve left on the deployer** | **~22.0** |
| (demo txs, paid by the demo keys out of their funding: fees 0.34 + deposits 2.80) | (3.14) |

`deploy.sh` needs at least 24.77 GNOT at submit time. **Do not move GNOT off the deployer until all 8 packages are
live**: the deposits (22.4 GNOT) are charged at enable. An enable that cannot be paid leaves the package parked
until the deployer is funded again. `demo.sh` refuses to start before all 8 are live.

## Risks

1. **Review rejection.** gpao type-checks with mainnet's v1.8.0 line, and we tested with v1.8.1. The stdlib files
   we use are byte-identical, and the same code (except `ProtectMain` in redline/v0 and the 4th member in
   charterdao/v1) is live on onyx-1 v1.8.1. All 8 pass `gno lint` and all 96 Gno tests. If one is rejected anyway,
   the wait stops. Fix it, then resubmit at the same path (the creator may) or reject it with `MsgRejectPackage`.
   No deposit is lost.
2. **Deposits charged at enable** (see Budget). The init of charterdao/v1 (repo creation and charter v1) runs in
   gpao's enable tx, under the 10.76 GNOT cap. The gnodev rehearsal measured 6.02 GNOT.
3. **Hold and queue times vary.** The status table in `.tools/mainnet-status.md` is rewritten every poll. After 6 h
   the wait stops. Re-run `STEPS=wait`, which only reads the chain.
4. **RPC timeout on a broadcast.** The script stops and prints the sequence before and after. If the sequence
   moved, the tx is on-chain. Re-running is safe: every step skips what is already on-chain.
5. **Partial demo re-run.** If `demo.sh` stops inside a step, its re-run tops up the signers of that step again,
   because it budgets whole steps. The coins stay on the demo keys (about 1 GNOT in the rehearsal).
6. **gnokey simulation hold.** The deployer's simulations hold 1 GNOT of fee, and the members' hold 0.1 GNOT. The
   balance checks include this.
7. **Mutable chain parameters.** Gas price, storage price and the inert policy could change before the run. The
   plan step prints the live balance and statuses. Compare the gas price with the findings before submitting.
8. **The web app (`docs/app`) is wired to onyx-1 only.** The mainnet deployment is reachable through gnoweb.
   Pointing the app at gnoland-1 is a separate change.

## Exact commands (Windows Git Bash)

Run from the repo root. Replace the `<…>` placeholders. `CONFIRM=gnoland-1` is always the last assignment, and
the read-only commands do not need it.

```sh
cd /c/Users/Administrator/Documents/hackathons/gnome-tavern/redline
. .tools/env.sh        # gno (for lint) and GNOROOT; gnokey/python/curl must be on PATH

# 0. read-only plan: status of the 8 paths, sizes, estimate, balance (sends nothing, no password)
KEY=redline STEPS=plan bash scripts/mainnet/deploy.sh

# 1. submit the 8 packages (8 addpkg txs, one each, in dependency order)
KEY=redline GNOHOME='<keybase dir of redline, default %APPDATA%\gno>' PWFILE=<path to redline-key-password.txt> \
  STEPS=submit CONFIRM=gnoland-1 bash scripts/mainnet/deploy.sh

# 2. wait until all 8 are live (read-only; polls every 60 s, up to 6 h; Ctrl-C and re-run any time)
KEY=redline STEPS=wait bash scripts/mainnet/deploy.sh

# 3. the demo: fund, handbook repo, DAO amendment, signgate (27 txs)
KEY=redline GNOHOME='<keybase dir of redline>' PWFILE=<path to redline-key-password.txt> \
  DEMOHOME=<path to the demo-keys keybase> DEMOPWFILE=<path to demo-keys-password.txt> \
  CONFIRM=gnoland-1 bash scripts/mainnet/demo.sh

# 4. re-run either script at any time: it reads the chain and sends only what is missing (0 txs when done)
```

Steps 1 and 2 can also run as one long command (`STEPS="submit wait"`, the default). Options: `POLL`,
`WAIT_TIMEOUT`, `DEPLOY_MARGIN` (deploy); `STEPS="fund repo dao gate"`, `TL`, `REPO_NAME`, `AUTHOR_TARGET`
(demo).
