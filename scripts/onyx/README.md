# Deploying Redline to onyx-1 and running the demo there

Two bash scripts for Git Bash on Windows (any bash 4+ works), with `gnokey`, `python` and `curl` on PATH.
`demo.sh` also needs the Redline CLI at `.tools/redline.exe` (`go -C cmd/redline build -o ../../.tools/redline.exe .`).
Run both from the repo root or from anywhere: they `cd` to the repo themselves.

| Script | What it does | Log |
|---|---|---|
| `deploy.sh` | `gno lint` of every package (deps first), then for `p/redline/{pack,diff,merge3,chunk,policy}`, `r/redline/v0`, `r/charterdao` in that order: skip if live (`vm/qfile`), check the gpas review status, simulate the addpkg, broadcast it with gas sized from the simulation (+30%), the fee at 1 ugnot / 1000 gas and `-max-deposit` = max(bytes × 100 × 3, 2 × simulated deposit), then poll until it is live (10 min max). Stops at the first failure. | `docs/onyx-deploy-log.md` |
| `demo.sh` | Creates throwaway keys alice, bob, carol, dave in `DEMOHOME`, funds them from `KEY`, points charterdao at `alice/charter`, then runs the `scripts/demo-full.sh` story: v1 by `redline push`, signatures, DAO votes, an amendment as Patch, stale-signature rejections, branches, a clean MR and a conflicting MR, a 40-block timelock that **refuses** a fully approved merge, waiting by block height, Refresh, ResolveRegion, two merges, one open MR. | `docs/onyx-demo-log.md` |
| `charterdao-v1.sh` | Tops up the demo members if needed, lints, deploys `r/charterdao/v1` and `r/signgate` (waits until live), then runs one governance cycle: sign v1, amend, vote, early-Execute refusal, wait 40 blocks, Execute by a non-member, signgate before/after re-signing, and one backdoor probe (the deployer's `Patch` of `main`, simulated). The steps (`STEPS="fund deploy sign amend vote execute gate backdoor"`) can be run one at a time and skip work already on-chain. A failed tx is never retried. Signs with `KEY` and the demo keys in `DEMOHOME` (password file `DEMOPWFILE`). Refuses onyx-1 without `CONFIRM=onyx-1`. Rehearsed on gnodev ([docs/charterdao-v1-rehearsal.md](../../docs/charterdao-v1-rehearsal.md)), run on onyx-1 on 2026-12-12. | `docs/onyx-charterdao-v1-log.md` (UTC) |

Each tx is simulated first. Expected rejections fail in the simulation, so nothing is broadcast and nothing is
paid. They are logged as "expected reject" with the realm's error, and the script goes on (9 of them). Any other
failure stops the script. In `deploy.sh` and `demo.sh`, a non-realm failure, such as an RPC hiccup, is retried once. `charterdao-v1.sh` stops
instead, because a broadcast that timed out may still be committed.

## Commands (onyx-1)

```sh
# 1. deploy (the key named KEY must be g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt, the namespace in gnomod.toml)
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file \
  bash scripts/onyx/deploy.sh

# 2. demo (DEMOHOME: a new directory; DEMOPW: a throwaway password for the four demo keys)
KEY=redline GNOHOME='C:\path\to\keybase' PWFILE=/path/to/password-file \
  DEMOHOME=/path/to/new/demo-keybase DEMOPW='some-throwaway-password' \
  bash scripts/onyx/demo.sh
```

The default chain is onyx-1 (`CHAINID=onyx-1`, `REMOTE=https://rpc.onyx.testnets.gno.land:443`). gnokey reads the
password of `KEY` from stdin (`-insecure-password-stdin < "$PWFILE"`). The scripts never print, log or pass it as an
argument, and the same holds for `DEMOPW`. `GNOHOME` defaults to gnokey's own default (`%APPDATA%\gno`).

Options: `INCLUDE_TESTS=1` (deploy also uploads `*_test.gno`; the default uploads production files only),
`LIVE_TIMEOUT`, `GAS_MARGIN` (percent, default 130), `REPO_NAME` (default `charter`; it must not exist yet, so set
a new one to re-run the demo), `TL` (timelock blocks, default 40, about 2.5 minutes at onyx's 3.7 s blocks), `FUND`,
`FUND_alice`, `FUND_dave` (ugnot), `WAIT_TIMEOUT`, `LOG`.

Re-running `deploy.sh` is safe. Live packages are skipped, and a package that gpas lists as submitted is waited
for, not resubmitted (onyx drops byte-identical resubmissions). A package that gpas marks "does not compile" stops
the script: deployed packages are immutable, so such a package needs a new path.

## Cost (measured on gnodev, same prices as onyx)

| | GNOT |
|---|---:|
| deploy: 7 addpkg txs, 246.4M gas, 169,390 B | 17.26 (0.32 fees + 16.94 storage) |
| demo: 34 txs broadcast by the members (plus 4 sends and `SetCharter` by `KEY`, 0.01) | 5.67 (0.64 fees + 5.03 storage) |
| sent from `KEY` to alice / bob / carol / dave | 5 + 3 + 3 + 0.5 = 11.5 (about 5.8 stays on those keys) |
| **`KEY` needs** | **about 28.8** (about 22.9 actually spent) |

Both scripts print this estimate when they start.

## Dry run on a local gnodev

Both scripts were run end to end against a fresh `gnodev local -empty-blocks` started in an empty directory (so
the redline packages had to be deployed by `deploy.sh`), signing with gnodev's public `devtest` key and a
password file holding an empty line:

```sh
PW=$(mktemp); echo "" > "$PW"
export CHAINID=dev REMOTE=127.0.0.1:26657 KEY=devtest GNOHOME="$PWD/.tools/gnohome" PWFILE="$PW"
bash scripts/onyx/deploy.sh
DEMOHOME=$(mktemp -d) DEMOPW=throwaway bash scripts/onyx/demo.sh
```

Logs: [docs/onyx-deploy-log-gnodev.md](../../docs/onyx-deploy-log-gnodev.md),
[docs/onyx-demo-log-gnodev.md](../../docs/onyx-demo-log-gnodev.md). gnodev loads example packages lazily and
charges their storage to its default account, which is devtest. Query `p/nt/markdown/sanitize/v0` once before the
deploy so that this charge does not show up in the deploy's balance change.
