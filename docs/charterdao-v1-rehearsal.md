# charterdao/v1: gnodev rehearsal log

Local rehearsal of deploying [`r/charterdao/v1`](../r/charterdao/v1) and [`r/signgate`](../r/signgate) and running one
full governance cycle. Run on 2026-12-12 (北京时间) on a **local gnodev only**. Nothing was sent to onyx-1. The script is
[`scripts/onyx/charterdao-v1.sh`](../scripts/onyx/charterdao-v1.sh). The same script is meant for the onyx run, where it
refuses to start without `CONFIRM=onyx-1`.

## Setup

- gnodev v1.8.1 (the release onyx-1 runs): `gnodev local -no-watch -empty-blocks -empty-blocks-interval 2`, gas and
  storage prices as on onyx (fee 1 ugnot per 1000 gas, deposit 100 ugnot per byte).
- `p/redline/*` and `r/redline/v0` were loaded from the **bytes deployed on onyx-1** (`.tools/onyx-stage`, identical
  to commit `0efbe4c`), not from source HEAD. HEAD's redline/v0 has the source-only protected-`main` change, which
  charterdao/v1 does not use. Check: the node's `redline.gno` matches the deployed file and has no `ProtectMain`.
- The gnodev workspace was a directory outside the repo that held only those packages. charterdao/v1 and signgate were
  **not** loadable by gnodev, so both went on-chain only through an explicit `gnokey maketx addpkg` from the real
  deployer key `redline` (`g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`).
- Premined balances close to today's onyx balances: alice 1.6, bob 1.2, carol 1.1, dave 0.5 GNOT, and the deployer
  100 GNOT. alice, bob and carol are the founding members (`members.gno`). dave is not a member.
- Passwords reached gnokey only on stdin from the password files. None appears in any command line, output or log.

## Transactions (final run, fresh chain)

Every broadcast tx was simulated first. It was sent with gas wanted = simulated gas × 1.3 + 100,000 and fee = gas
wanted / 1000 ugnot. Expected refusals were **only simulated**, so nothing was broadcast or paid for them. The
`refused as expected` rows quote the realm's panic.

| step | signer | call | result | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---:|---:|---:|---:|---:|---:|
| fund | redline | `send 0.3000 GNOT to bob` | OK  | 6 | 931342 | 1310796 | 1311 | 0 | 0 |
| a. deploy | redline | `addpkg charterdao/v1 (35591 B of source)` | OK  | 13 | 76542291 | 99604822 | 99605 | 59905 | 5990500 |
| a. deploy | redline | `addpkg signgate (2256 B of source)` | OK  | 16 | 14395486 | 18814001 | 18815 | 4075 | 407500 |
| a. check | - | query | CharterRepo() = `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`, Version = 1, repo owner `g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu` (realm address, not redline) | | | | | | |
| b. sign v1 | alice | `redline Sign main` | OK "6d7c1b54cd6453cb5a9acd1b7e4778b8faafdff35f5b7add61e80e025e0 | 19 | 9521184 | 12477396 | 12478 | 207 | 20700 |
| b. sign v1 | bob | `redline Sign main` | OK "6d7c1b54cd6453cb5a9acd1b7e4778b8faafdff35f5b7add61e80e025e0 | 21 | 9528796 | 12487291 | 12488 | 201 | 20100 |
| b. sign v1 | carol | `redline Sign main` | OK "6d7c1b54cd6453cb5a9acd1b7e4778b8faafdff35f5b7add61e80e025e0 | 24 | 9536413 | 12497175 | 12498 | 201 | 20100 |
| c. amend | bob | `redline Branch bob/clarify-version` | OK  | 26 | 9636801 | 12627698 | 12628 | 222 | 22200 |
| c. amend | bob | `redline Patch lines 3..3` | OK "b166b43845cf685424ceda9c49c5a67f391a5c0e99c1f9ec51b56d436a5 | 28 | 14821334 | 19367578 | 19368 | 1312 | 131200 |
| c. amend | bob | `ProposeAmend` | OK 1 int | 30 | 22059996 | 28777825 | 28778 | 6022 | 602200 |
| d. vote | alice | `Vote 1 yes` | OK  | 33 | 8456243 | 11092946 | 11093 | 902 | 90200 |
| d. vote | bob | `Vote 1 yes` | OK  | 35 | 8677933 | 11381143 | 11382 | 577 | 57700 |
| d. vote | carol | `Vote 1 yes` | OK  | 38 | 8810511 | 11553495 | 11554 | 577 | 57700 |
| d. early execute | dave | `Execute` | refused as expected: `charterdao: voting on proposal #1 ends at block 70; execute from block 71 (32 more blocks)` | | | | | | |
| d. execute | dave | `Execute 1` | OK "executed" string | 74 | 17302393 | 22749428 | 22750 | 1029 | 102900 |
| d. check | - | query | main 6d7c1b54 -> 14d13be8, Version = 2 | | | | | | |
| e. backdoor | redline | `Commit` | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | |
| e. backdoor | redline | `Patch` | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | |
| e. backdoor | redline | `SetPolicy` | refused as expected: `redline: only the owner g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu can change the policy of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter` | | | | | | |
| e. backdoor | alice | `Commit` | refused as expected: `redline: g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | |
| e. backdoor | alice | `Patch` | refused as expected: `redline: g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | |
| e. backdoor | alice | `SetPolicy` | refused as expected: `redline: only the owner g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu can change the policy of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter` | | | | | | |
| f. signgate | alice | `Post` | refused as expected: `signgate: g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | |
| f. signgate | alice | `redline Sign main (v2)` | OK "14d13be89708324eee714baa53713ad6aa16f710139e8a541b2e361d1de | 80 | 9217358 | 12082422 | 12083 | 0 | 0 |
| f. signgate | alice | `signgate Post` | OK 1 int | 83 | 7140886 | 9383008 | 9384 | 525 | 52500 |
| f. signgate | dave | `Post` | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | |

Totals: 15 txs broadcast, 226.6M gas, fees 0.2962 GNOT, storage deposits 7.5755 GNOT: **7.8717 GNOT**.

| signer | balance before | spent (fees + deposits) | balance after |
|---|---:|---:|---:|
| redline (deployer) | 100.0000 | 6.5177 + 0.3000 sent to bob | 93.1823 |
| alice | 1.6000 | 0.2084 | 1.3916 |
| bob | 1.2000 (+0.3 top-up) | 0.9180 | 0.5820 |
| carol | 1.1000 | 0.1019 | 0.9981 |
| dave | 0.5000 | 0.1257 | 0.3744 |

## Result per step

| step | result |
|---|---|
| a. deploy | PASS. `addpkg charterdao/v1`: 76.5M gas, 59,905 B, 6.0901 GNOT. `init` creates the repo and commits v1 inside the addpkg tx (the cross-realm call works). `addpkg signgate`: 14.4M gas, 4,075 B, 0.4263 GNOT. `CharterRepo()` = `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`, `Version` = 1. The redline repo page shows owner `g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu` (realm `…/charterdao/v1`), policy `timelock(40,owner(g1cplg6cw…))`. |
| b. sign v1 | PASS. alice, bob and carol signed (9.5M gas, about 200 B each). |
| c. amend | PASS. bob branched `bob/clarify-version` and patched line 3. "Version 1." becomes "Version 1 was adopted at deployment; the version in force is the head of `main`, numbered by redline." Then `ProposeAmend` (22.1M gas, 6,022 B, 0.63 GNOT: the DAO opens the MR and caches the diff3). |
| d. vote / execute | PASS. Three yes votes. `Execute` before the end was refused: `charterdao: voting on proposal #1 ends at block 70; execute from block 71 (32 more blocks)`. After block 70, dave (not a member) executed: returned `executed`, 17.3M gas. main moved v1 → v2 (`Version` = 2), and the merge commit is authored by the realm. |
| e. backdoors | PASS, all refused. Deployer `redline` and alice `Commit`/`Patch` on main: `redline: <addr> may not commit to gno.land/r/…/charterdao/v1/charter branch main (create a branch and open a merge request)`. `SetPolicy`: `redline: only the owner g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu can change the policy of gno.land/r/…/charterdao/v1/charter`. |
| f. signgate | PASS. alice (signed v1 only) was refused: `signgate: g1u59f… has not signed the current head of gno.land/r/…/charterdao/v1/charter (read it, Sign it on redline/v0, then post)`. After she re-signed v2 (0 B: the signature is replaced), `Post` returned 1. dave (never signed) was refused with the same message. |

The final Render of charterdao/v1 shows "Current version **v2**", all three members, alice ✅ on v2 (bob and carol
stale), and proposal #1 executed. signgate's Render shows message #1 from alice, signed `14d13be8` (v2).

## Run-to-run variance

The cycle ran to the end twice on fresh chains (once with an earlier version of the script). A first attempt stopped
at bob's vote when the simulation fee hold left him short (problem 2 below). Gas was the same to within 1%. Storage varied for the two txs that write new charter chunks: `Patch` took 1,029 / 1,312 / 1,595 B and
`Execute` 741 / 1,029 B. The budget below uses the largest values.

## Problems found and fixed in the script

1. gnodev's workspace scan follows the repo's `gnowork.toml`. With a workspace inside `.tools/`, gnodev also saw
   `.tools/gasprobe` and the staged charterdao/v1 copy, and lazily deployed that copy itself when it was queried. The
   rehearsal workspace is therefore outside the repo. On onyx this cannot happen.
2. lib.sh simulates with 3,000M gas wanted. gnokey holds that fee (3 GNOT) against the signer during the simulation,
   which is more than a member holds. Even 300M (0.3 GNOT) left bob too little for a vote's deposit. The script now
   simulates with 1,000M for the deployer and 80M (0.08 GNOT) for members. The largest member call uses 22M.
3. The demo keys' password file has no final newline, so gnokey's line read hit `EOF`. The script appends one on
   stdin (`< <(cat file; echo)`). The password never appears in a command line.
4. `scripts/onyx/rpc.py qeval` printed raw JSON for integer results. It now decodes them (`Version`, `NumProposals`).

## Budget for the onyx run

- Deploy: 6.52 GNOT (fees 0.12, deposits 6.40). `-max-deposit` is only a cap: the chain locks the actual storage
  (`processStorageDeposit` in gno.land/pkg/sdk/vm/keeper.go).
- Members (largest observed spend, plus the 0.08 GNOT simulation hold): alice 0.29, bob 1.03, carol 0.18,
  dave 0.21 GNOT. The script tops members up to alice 0.5, bob 1.5, carol 0.4 and dave 0.3. With today's balances
  (1.6 / 1.2 / 1.1 / 0.5) only bob gets about 0.3 GNOT.
- Deployer outflow: about 6.82 GNOT (6.52 deploy + 0.30 to bob). It should hold at least 8 GNOT before starting
  (the addpkg simulation holds a 1 GNOT fee on top of the 6 GNOT deposit).
- The whole cycle burns or locks about 7.9 GNOT on-chain.
