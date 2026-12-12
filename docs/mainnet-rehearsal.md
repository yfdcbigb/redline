# Mainnet rehearsal on a local gnodev

Rehearsal of [`scripts/mainnet/deploy.sh`](../scripts/mainnet/deploy.sh) and
[`scripts/mainnet/demo.sh`](../scripts/mainnet/demo.sh), run on 2026-12-13 between 02:17 and 02:26 (北京时间)
on a **local gnodev only** (chain id `dev`). Nothing was sent to gnoland-1 or onyx-1. The raw log of every run is
[`docs/mainnet-log-gnodev.md`](mainnet-log-gnodev.md). `docs/mainnet-log.md`, the real mainnet log, does not exist yet.

## Setup

- gnodev v1.8.1 (the tools in `.tools/env.sh`, the same line mainnet runs: v1.8.0 with the v1.8.1 patches):
  `gnodev local -no-watch -no-web -empty-blocks -empty-blocks-interval 2 -home <empty dir> -add-account g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt=50000000ugnot`,
  started in an empty directory outside the repo, so none of the Redline packages were preloaded. All 8 went
  on-chain only through `deploy.sh`'s `addpkg` txs. `-home` pointed to a directory that does not exist, so no
  keybase was imported and no key got gnodev's default 10M GNOT premine.
- Premine as on mainnet: the deployer `redline` (`g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`) 50 GNOT; alice, bob,
  carol, dave and the 4th member (the project author's Adena account `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`)
  0. Only gnodev's own default account held funds besides the deployer. gnodev charges the lazy load of
  `p/nt/markdown/sanitize/v0` to that account.
- Prices as on mainnet: fee 1 ugnot per 1000 gas (gas wanted = simulated × 1.3 + 100,000), storage 100 ugnot per byte.
- Real keys: `redline` from gnokey's default keybase, with its password from `../secrets/redline-key-password.txt`.
  alice, bob, carol and dave from `../secrets/demo-keys`, with the password from `../secrets/demo-keys-password.txt`.
  gnokey read the passwords on stdin only (`<`). No password appears in a command line, output or log.
- Commands (Git Bash, from the repo root):

```sh
. .tools/env.sh
export CHAINID=dev REMOTE=127.0.0.1:26657 KEY=redline PWFILE=../secrets/redline-key-password.txt
POLL=5 bash scripts/mainnet/deploy.sh                       # STEPS="submit wait" (default)
DEMOHOME=../secrets/demo-keys DEMOPWFILE=../secrets/demo-keys-password.txt bash scripts/mainnet/demo.sh
# then both again, unchanged (idempotency)
```

gnodev does not emulate mainnet's inert submission flow. On gnodev an `addpkg` type-checks, runs `init`, charges the
deposit and makes the package live in the same tx, so the wait phase returned after its first poll. The inert flow
(parked → gpao review → 1 h hold → enabled, with dependents pending until their imports are live) is covered
offline by [`scripts/mainnet/test-wait.sh`](../scripts/mainnet/test-wait.sh). That test drives the real
`waitlib.sh` against a fake chain and clock: **13/13 scenarios pass** (4-level pipeline, failure text while an
import is parked, old failure text that lingers after the import went live, real rejection, timeout, never
submitted, resume).

One false start is in the log: the first `demo.sh` run stopped at its pre-check (`alice … is not a member`)
because `rpc.py qeval` prints a Go `bool` as `1`/`0`, not `true`/`false`. It sent nothing. The script now uses a
`qbool` helper.

## Deploy: 8 addpkg txs

Package order and levels: `pack`, `diff`, `policy` (L0); `merge3`, `chunk` (L1); `redline/v0` (L2);
`charterdao/v1`, `signgate` (L3). Source HEAD, production files only. The account sequence moved 0 → 8, one per tx.

| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |
|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-13 02:17:28 | `p/…/redline/pack` | 0 | 2 | 2978 | OK, live at once | `KiGy0PH8DfYeZDAggIy2G9/Gh3dMpnhNlILgizDY3Pw=` | 18 | 6595970 | 8674644 | 8675 | 893400 | 331000 | 0 (same tx) |
| 2026-12-13 02:17:32 | `p/…/redline/diff` | 0 | 3 | 8799 | OK, live at once | `RwcEAn1rqRNH5/g+SScFyEDDek1BPHKMzw4qibroOAs=` | 21 | 15258328 | 19935683 | 19936 | 2639700 | 1295100 | 0 (same tx) |
| 2026-12-13 02:17:36 | `p/…/redline/policy` | 0 | 2 | 12561 | OK, live at once | `JrLVtj+gFs+RPupAsayQY5w5EOkLO+EN8xOZGuA42z0=` | 24 | 20301484 | 26491786 | 26492 | 3768300 | 1526200 | 0 (same tx) |
| 2026-12-13 02:17:40 | `p/…/redline/merge3` | 1 | 2 | 4070 | OK, live at once | `L7t9uf/6TW4Xt4vI5EKt3Kb8cOqKjKskngbnz6rmWOI=` | 27 | 8672876 | 11374595 | 11375 | 1221000 | 645900 | 0 (same tx) |
| 2026-12-13 02:17:44 | `p/…/redline/chunk` | 1 | 2 | 10540 | OK, live at once | `J8WgGvYN1TzAPieFml5YX2my+7dTHc4Hzodzwv+xUWA=` | 30 | 17841145 | 23293345 | 23294 | 3162000 | 2081700 | 0 (same tx) |
| 2026-12-13 02:17:48 | `r/…/redline/v0` | 2 | 8 | 105562 | OK, live at once | `dQO+/quOCGfCH/lQTl1+7nT5IMrdfuU1Kbg5wXLegc0=` | 34 | 157856011 | 205312632 | 205313 | 31668600 | 10054800 | 0 (same tx) |
| 2026-12-13 02:17:52 | `r/…/charterdao/v1` | 3 | 5 | 35867 | OK, live at once | `CgD0lGXLTgRX5JIPnaQwuwyDn0IYayU5oCxaXRRtHac=` | 37 | 76965223 | 100154620 | 100155 | 10760100 | 6016500 | 0 (same tx) |
| 2026-12-13 02:17:56 | `r/…/signgate` | 3 | 2 | 2256 | OK, live at once | `tPSnPqnqinAvWNfnR0voyrk5KuiKfgN0ikEX+XdwsC0=` | 40 | 14438207 | 18869539 | 18870 | 676800 | 407500 | 0 (same tx) |

**Deploy total: 22.7728 GNOT** (fees 0.4141, deposits 22.3587); 317.9M gas. The deployer went from 50.0000 to 27.2272 GNOT.
The read-only plan against mainnet (`STEPS=plan`, see below) estimates 22.77 GNOT from these measurements.
On mainnet the deposit is charged when gpao enables each package, not at submit. The fees should come out lower:
an inert `addpkg` does not run the type check or `init` (onyx: 0.27 GNOT of fees for 7 packages).

## Demo: 27 txs and 6 expected refusals (simulated only, no fee)

Steps `fund repo dao gate`. Timelock `TL=20` blocks on the handbook repo and the DAO's 40-block vote. Blocks came
every 2 s on gnodev, against about 3.5 s on mainnet.

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-13 02:18:44 | a. fund | redline | `send 2.1850 GNOT to alice` | OK  | `Pc8XFElFpgtOilrGUCxW9GUkxHs1/ncTIdJXQ0Iw83s=` | 64 | 1237821 | 1709219 | 1710 | 0 | 0 |
| 2026-12-13 02:18:47 | a. fund | redline | `send 1.9150 GNOT to bob` | OK  | `c3uWLXJUZoFts86BiQNGiUOeCfOXufX4Wjuj9mX47ic=` | 67 | 1237821 | 1709219 | 1710 | 0 | 0 |
| 2026-12-13 02:18:50 | a. fund | redline | `send 0.3400 GNOT to carol` | OK  | `CpZfi+qQ28L/fsVbUq7LzprbIsG3efMNyPia+/CB+ho=` | 70 | 1237797 | 1709188 | 1710 | 0 | 0 |
| 2026-12-13 02:18:52 | a. fund | redline | `send 0.2650 GNOT to dave` | OK  | `6L4Yh5MlP537XGHdGUsxdQx5fZbWbJan8hvYYCV+D2g=` | 73 | 1237797 | 1709188 | 1710 | 0 | 0 |
| 2026-12-13 02:18:55 | a. fund | redline | `send 3.0000 GNOT to author` | OK  | `2m7kGMf+EAq+pB43ZgvnrANJmKrGHQNQGEq5a/Vd1eM=` | 76 | 1237821 | 1709219 | 1710 | 0 | 0 |
| 2026-12-13 02:18:58 | b. repo | alice | `v0.CreateRepo` | OK "g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42 | `W6Sn1V6dn1oUk8lXrulS7np9EyM8IIOfv5DjHrKSmF8=` | 79 | 11778561 | 15411973 | 15412 | 7203 | 720300 |
| 2026-12-13 02:19:01 | b. repo | alice | `v0.Commit` | OK "f833e91d9cfee06f38711057cf068080126eda2 | `KD7yHx/R/+p4MsIVHKzp+kYgpSmre4SMNe2CnQBTlHc=` | 82 | 15096920 | 19725853 | 19726 | 2422 | 242200 |
| 2026-12-13 02:19:04 | b. repo | alice | `v0.ProtectMain` | OK  | `ES8tPu2ev+TqhUNSICfCN8SWtDwn8OyMUbxd9mtE9Z0=` | 85 | 7933971 | 10414032 | 10415 | 0 | 0 |
| 2026-12-13 02:19:05 | b. repo | alice | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: main of g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook is protected: it changes only by Merge (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:19:08 | b. repo | bob | `v0.Branch` | OK  | `DfJf9rr2NKC5oUE1H24WMMnfU2Mv4VD/699dvgYSV5Q=` | 88 | 9661307 | 12659569 | 12660 | 221 | 22100 |
| 2026-12-13 02:19:11 | b. repo | bob | `v0.Patch` | OK "96a9f6e7ca63c06b20b1a716a5ac7cc9faa090d | `cNbzw/E+I7X548AadrbBh87ZmhZn1UiTZWGz22JIsd8=` | 91 | 16532556 | 21592179 | 21593 | 2101 | 210100 |
| 2026-12-13 02:19:14 | b. repo | bob | `v0.OpenMR` | OK 1 int | `jBKsy7DxP7HnoUemNqT4TBTMzdK3QyuUNp3zauTN6rc=` | 94 | 17149620 | 22394363 | 22395 | 3049 | 304900 |
| 2026-12-13 02:19:17 | b. repo | alice | `v0.Review` | OK  | `8458hCOzdOodXL86D/ckPLeJUhCkT3NornGhP0uYsGA=` | 97 | 9545940 | 12509592 | 12510 | 211 | 21100 |
| 2026-12-13 02:19:20 | b. repo | carol | `v0.Review` | OK  | `jvxL6IaXu0tW16OfLvu9VidxvpQ9uwjyRzXZI6RPGbU=` | 100 | 9554129 | 12520237 | 12521 | 176 | 17600 |
| 2026-12-13 02:19:22 | b. repo | alice | `v0.Merge` (simulated only, not broadcast, no fee) | refused as expected: `redline: cannot merge !1 yet: timelock: 13 more blocks (policy allof(timelock(20,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z))))` | | | | | | | |
| 2026-12-13 02:19:52 | b. repo | alice | `v0.Merge` | OK "4e6b789a46285b2f53f715b96a0084aefb5d050 | `WmQvWU9xuhkXrzWhQPYO4uVWfSDDhD/9fR4RTcFDOwY=` | 116 | 13350172 | 17465211 | 17466 | 492 | 49200 |
| 2026-12-13 02:19:55 | b. repo | alice | `v0.Sign` | OK "4e6b789a46285b2f53f715b96a0084aefb5d050 | `Nppq+CCfsYnAY3GojM5ho/Y2nq3j/s1stcVb1R7/Iao=` | 119 | 9568156 | 12538454 | 12539 | 208 | 20800 |
| 2026-12-13 02:19:56 | b. check | - | query | g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook main at 4e6b789a, version 2, !1 merged, protected yes | | | | | | | |
| 2026-12-13 02:20:00 | c. dao | alice | `v0.Sign` | OK "c9a5c05aa1df96c6c9addfd55b8497434926844 | `rQltSiIgUzdE8qQidWfTF9yCfaYTTg1IJMZdOHHFJXU=` | 123 | 9553946 | 12519981 | 12520 | 210 | 21000 |
| 2026-12-13 02:20:03 | c. dao | bob | `v0.Sign` | OK "c9a5c05aa1df96c6c9addfd55b8497434926844 | `wBHcOLs5p9tjOgMugoy1m7qn/gSNNMTe2htBxoL1FlQ=` | 126 | 9561680 | 12530054 | 12531 | 201 | 20100 |
| 2026-12-13 02:20:06 | c. dao | carol | `v0.Sign` | OK "c9a5c05aa1df96c6c9addfd55b8497434926844 | `F+fVkeuVw5p3PehZawHqtcNVlp1DphwKhfnWcS3zwhY=` | 129 | 9574221 | 12546357 | 12547 | 202 | 20200 |
| 2026-12-13 02:20:09 | c. dao | bob | `v0.Branch` | OK  | `eeMN6uER/gJ143MzXo1MgDJmMRuGZd0Tn0B7s9oE6Jg=` | 132 | 9673629 | 12675587 | 12676 | 224 | 22400 |
| 2026-12-13 02:20:12 | c. dao | bob | `v0.Patch` | OK "b7a12d382d3998baae1d9fdcb6958165f4fa917 | `Q1D/7R8Q7FgVS6RTJ/nPiOQv0Tz1ixp1ryhR5OtnlQY=` | 135 | 14883411 | 19448273 | 19449 | 1597 | 159700 |
| 2026-12-13 02:20:14 | c. dao | bob | `v1.ProposeAmend` | OK 1 int | `M4TEhfED6kVERFvL5DUijjWcywk7nQWjA5Nlr+66T6k=` | 138 | 22227374 | 28995430 | 28996 | 6133 | 613300 |
| 2026-12-13 02:20:19 | c. dao | alice | `v1.Vote` | OK  | `GjQ91sZmaXV1J4uywy4YMkOUm/1/KBKDRn5mxDv3wLY=` | 142 | 8478400 | 11121764 | 11122 | 902 | 90200 |
| 2026-12-13 02:20:23 | c. dao | bob | `v1.Vote` | OK  | `Jy2/QJzdAEjhGpVDmEKbK/UAkz0CsVRJvEaj3n/w2cg=` | 145 | 8700166 | 11410059 | 11411 | 577 | 57700 |
| 2026-12-13 02:20:27 | c. dao | carol | `v1.Vote` | OK  | `TXgYf6xafpiynR4T1d9RdaNJkIXDHAZryUe4XCY3SWY=` | 148 | 8840983 | 11593121 | 11594 | 577 | 57700 |
| 2026-12-13 02:20:28 | c. dao | dave | `v1.Execute` (simulated only, not broadcast, no fee) | refused as expected: `charterdao: voting on proposal #1 ends at block 178; execute from block 179 (30 more blocks)` | | | | | | | |
| 2026-12-13 02:21:35 | c. dao | dave | `v1.Execute` | OK "executed" string | `DMoPwVda2Rh+BGsAJ8Zx+eL9HTYwyzEaaVGz5jko0u0=` | 182 | 17471802 | 22715490 | 22716 | 751 | 75100 |
| 2026-12-13 02:21:37 | c. check | - | query | proposal #1 executed: passed: 3 yes, 0 no of 4 members; merged as 6aa9e09c; charter main v2 at 6aa9e09c | | | | | | | |
| 2026-12-13 02:21:38 | c. dao backdoor | redline | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to r/…/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:21:41 | d. gate | alice | `v0.Sign` | OK "6aa9e09cb3d2523d2198354b44f91c9132128d9 | `MNL+82jvNMYmpN7o+m2L2r5HKa+6aeCUw5GHBxELwIg=` | 186 | 9606519 | 12588344 | 12589 | 1 | 100 |
| 2026-12-13 02:21:44 | d. gate | alice | `signgate.Post` | OK 1 int | `XQiqzITSf0rP5toyqX5rtCD6tSvx0luwuRv2f6JtB2A=` | 189 | 7167176 | 9417198 | 9418 | 535 | 53500 |
| 2026-12-13 02:21:45 | d. gate | dave | `signgate.Post` (simulated only, not broadcast, no fee) | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of r/…/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |

**Demo total: 27 txs, 262.1M gas, fees 0.3434 + deposits 2.7993 = 3.1427 GNOT** paid by the signers, plus
7.7050 GNOT sent by `redline` (4.7050 to the demo keys, 3.0000 to the 4th member).

Spent per signer (fees + deposits): redline 0.0086 (5 sends), alice 1.3521, bob 1.5520, carol 0.1322, dave 0.0978.
Per step: repo 1.7655 (alice 1.1417, bob 0.5937, carol 0.0301), dao 1.2929 (alice 0.1348, bob 0.9583,
carol 0.1020, dave 0.0978), gate 0.0756 (alice). After this run the `COST_*` constants in `demo.sh` were set to these
measurements, rounded up. `fund` sends 1.5 × the cost of each signer's remaining steps plus the 0.1 GNOT
simulation hold, so a fresh run now sends alice 2.1415, bob 2.4400, carol 0.3010 and dave 0.2470 GNOT (5.1295 GNOT
in total), slightly more than the 4.7050 GNOT of this run.

Results checked by the script on-chain: the handbook repo main is at v2 (the merge of !1), main is protected and alice signed
the head. Proposal #1 is `executed` with "passed: 3 yes, 0 no of 4 members". charterdao/v1 now has 4 founding
members, so quorum is ceil(4 × 50%) = 2 counted votes and majority is more than 50% yes. alice, bob and carol pass an
amendment without the 4th member, and so would any two of them (the Gno tests check 2 of 4). Charter main moved to v2,
and the merge commit's author is the realm. signgate post #1 is by alice, signed v2.
The refusals quote the realms' own panics: ProtectMain (`main of … is protected: it changes only by Merge`), the
timelock (`timelock: 13 more blocks`), early Execute (`voting on proposal #1 ends at block 178`), the backdoor
(`g1a39… may not commit to …/charterdao/v1/charter branch main`) and signgate (`… has not signed the current head`).

## Idempotency

| run | txs sent | result |
|---|---:|---|
| `deploy.sh` again | **0** | every package `live, skipped`; deployer sequence 13 → 13, balance unchanged |
| `demo.sh` again | **0** | `repo=1 dao=1 gate=1` detected from chain state, fund sends 0; the backdoor and dave's signgate refusals were simulated again (free) |
| interruption: `STEPS="fund repo" REPO_NAME=handbook2 STOP_AFTER_TX=6` | 6 | stopped on purpose after 2 sends, CreateRepo, Commit, ProtectMain and Branch |
| resume: same command without `STOP_AFTER_TX` | 8 | skipped the 4 finished repo txs and did the remaining 6 (Patch, OpenMR, 2 reviews, Merge after the timelock, Sign). `fund` topped alice and bob up again by 1.0435 GNOT, because it budgets whole steps, not single txs. The coins stay on the demo keys |
| resume again | **0** | `repo: done`, fund sends 0 |

The resume test (handbook2) is extra. It is not part of the mainnet plan and is not counted in the totals below.

## Budget against the 50 GNOT on mainnet

| phase | GNOT | note |
|---|---:|---|
| deploy, 8 packages | 22.77 | rehearsal: fees 0.41 + deposits 22.36; mainnet fees likely lower |
| fund demo keys | 5.13 | alice 2.14, bob 2.44, carol 0.30, dave 0.25 (rehearsal sent 4.71 with the earlier constants) |
| fund the 4th member (Adena) | 3.00 | for live wallet demos; stays on that account |
| `redline`'s own send fees | 0.01 | 5 sends |
| **deployer outflow** | **30.91** | |
| **deployer reserve left** | **19.09** | of 50.00 |
| of which spent on-chain by the demo | 3.14 | paid by the demo keys from their funding; about 1.99 GNOT stays on them |

The deploy refuses to submit unless the balance is at least the estimate plus 2 GNOT (24.77 GNOT). The demo refuses
to fund unless `redline` keeps 1 GNOT of reserve, plus 1 GNOT for its simulation hold, after sending.

## Read-only checks against mainnet (no tx)

`STEPS=plan bash scripts/mainnet/deploy.sh` with `CHAINID` defaulting to gnoland-1, run without CONFIRM or a
password. It saw chain `gnoland-1` at height ~2,236,000, the deployer with 50.0000 GNOT and sequence 0, and
`p/nt/markdown/sanitize/v0` live. `gno lint` passed for all 8 packages. All 8 package paths are `absent`, and the
estimate is 22.77 GNOT against the 24.77 GNOT the gate requires. Without `CONFIRM=gnoland-1`, `STEPS=submit` and
`demo.sh` exit with code 2 before anything is sent. A stub test confirms that `signer_gnokey` refuses any
`maketx` on gnoland-1 without CONFIRM. `vm/qpkgmeta_json` answers on mainnet: a parked package from the gpas page
reads `inert` (with creator, height, `max_deposit`, "waiting for a package approver"), `sanitize/v0` reads `live`,
our paths read `absent`.

gnodev was stopped after the runs: no gnodev process was left and port 26657 was closed.
