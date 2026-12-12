# charterdao/v1 and signgate on onyx-1: deploy and one live amendment cycle

Run on 2026-12-12, 03:51–04:07 UTC, on chain `onyx-1`. Times are UTC: block time for transactions, wall-clock
time for queries and simulations. The script is [`scripts/onyx/charterdao-v1.sh`](../scripts/onyx/charterdao-v1.sh).
It was rehearsed first on a local gnodev ([charterdao-v1-rehearsal.md](charterdao-v1-rehearsal.md)), and the onyx
run used the same script version. Passwords reached gnokey only on stdin from files. None appears in this log.

Live pages:
- [charterdao/v1](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1)
- [proposal #1](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1:p/1)
- [the charter repo on redline/v0](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter)
- [signgate](https://onyx.testnets.gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate)

Render samples: [render-samples/charterdao-v1-*.md](render-samples/).

## Outcome

- **Deploy.** `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1` was submitted at block 1797402, passed onyx's package review (gpas
  verdict 03:52:02Z) and was live 34 s after the tx. `init` created the repo `…/charterdao/v1/charter` and
  committed charter v1 (`7aff1737`).
  - The repo owner is the realm address `g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu`, not the deployer.
  - The policy is `timelock(40,owner(g1cplg6cw…))`.
  - `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate` was submitted at block 1797432, passed review at 03:53:53Z and was live 41 s
    later.
- **Cycle.** alice, bob and carol signed v1. bob branched `bob/clarify-version` and patched line 3, where
  "Version 1." becomes "Version 1 was adopted at deployment; the version in force is the head of `main`, numbered
  by redline." He then proposed it (proposal #1, MR !1; voting window blocks 1797532–1797572).
  - All three members voted yes.
  - An `Execute` before the end was refused in simulation: `voting on proposal #1 ends at block 1797572`.
  - After the window, dave, who is not a member, executed it at block 1797645. It returned `executed`, and
    main moved from v1 `7aff1737` to v2 `02be0436`.
- **signgate.** Before re-signing, alice was refused (simulation). She re-signed v2 and posted message #1. dave,
  who never signed, was refused (simulation).
- **Backdoor proof.** The deployer `redline` tried to `Patch` main of the DAO-owned repo. The attempt was simulated
  only, not broadcast. It was refused with `redline: g1a39g87… may not commit to …/charterdao/v1/charter branch
  main (create a branch and open a merge request)`.
- **Problem.** At 04:04:30 the first `Execute` attempt stopped in its **simulation**: the RPC's `abci_query` timed
  out (`context deadline exceeded`). Nothing was signed or broadcast; gnokey stops before the broadcast when the
  simulation fails. The script does not retry, so it stopped. A check of the chain confirmed nothing had happened:
  dave's account sequence was still 0 and his balance 0.5 GNOT, proposal #1 was still `open` with 3/3 yes, and
  main was still at version 1. The run was then resumed with `STEPS="execute gate backdoor"`. Apart from that, the
  onyx RPC was slow or timed out for a few minutes before the run (03:41–03:43 UTC).

## Transactions

15 transactions were broadcast and all succeeded. 4 expected refusals were simulated only, and 1 simulation hit an
RPC timeout (no tx).

On onyx an `addpkg` tx submits the package for review, and the package goes live after the review passes. Its tx
result shows storage 0 and deposit 0. The **storage deposit is still debited from the deployer**: it had been taken
by the time the package was live. It is computed below from the balance change. The addpkg tx's gas was also lower than on gnodev (47.9M
vs 76.5M for charterdao/v1); the cause was not investigated.

| package | addpkg fee (ugnot) | deposit debited at review (ugnot) | = bytes at 100 ugnot/B | how computed |
|---|---:|---:|---:|---|
| charterdao/v1 | 62,345 | 5,929,100 | 59,291 | 238,094,828 − 274,310 sent − 1,316 − 62,345 − 231,827,757 |
| signgate | 7,003 | 407,500 | 4,075 | 231,827,757 − 7,003 − 231,413,254 |

### Totals (all runs)

| | ugnot | GNOT |
|---|---:|---:|
| gas used (15 txs) | 190,105,101 gas | |
| fees | 248,643 | 0.2486 |
| storage deposits: realm calls | 1,208,200 | 1.2082 |
| storage deposits: the two packages, at review | 6,336,600 | 6.3366 |
| **fees + deposits** | **7,793,443** | **7.7934** |
| transferred from `redline` to bob (top-up) | 274,310 | 0.2743 |
| **total spend against the 25 GNOT budget** | **8,067,753** | **8.0678** |

The top-up to bob was spent inside the cycle: bob's own fees and deposits came to 0.9477 GNOT.

### Balances (ugnot)

| account | before | after | spent (fees + deposits) | check |
|---|---:|---:|---:|---|
| redline (deployer) `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt` | 238,094,828 | 231,413,254 | 6,407,264 (+ 274,310 sent) | exact |
| alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j` | 1,626,042 | 1,416,159 | 209,883 | exact |
| bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s` | 1,225,690 (+ 274,310) | 552,339 | 947,661 | exact |
| carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z` | 1,145,895 | 1,043,677 | 102,218 | exact |
| dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv` | 500,000 | 373,583 | 126,417 | exact |

Each "after" equals "before" minus the fees and deposits in the tables below, so no tx is unaccounted for.

## Raw run log (as written by the script)

The script appends one section per invocation. The deploy rows show deposit 0 for the reason given above. The
third run stopped at the RPC timeout before writing its totals; its 9 txs are counted in the totals above.

### Run 2026-12-12 03:51:25 UTC on onyx-1, steps: fund deploy

- remote `https://rpc.onyx.testnets.gno.land:443`, start height 1797391; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- balances before (GNOT): redline 238.0948, alice 1.6260, bob 1.2257, carol 1.1459, dave 0.5000

| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-12 03:51:39 | fund | redline | `send 0.2743 GNOT to bob` | OK  | `CS0c4SEFk5bSiae/Z/on6FcKz8/u1uO4BNO0rTZ/BhQ=` | 1797397 | 934580 | 1315006 | 1316 | 0 | 0 |
| 2026-12-12 03:51:57 | a. deploy | redline | `addpkg charterdao/v1 (35591 B of source)` | OK  | `vIMhs4sLlbjYCyNgjESe7zxRZjCDeVGpRwcfbhKrbPI=` | 1797402 | 47880198 | 62344123 | 62345 | 0 | 0 |
| 2026-12-12 03:52:43 | a. check | - | query | CharterRepo() = `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`, Version = 1, repo owner `g1cplg6cw42qg5k9sgh2vawrykl63cfynw6wmzeu` (realm address, not redline) | | | | | | | |

Totals for this run: 2 txs broadcast, 48814778 gas used, fees 63661 ugnot, storage deposits 0 ugnot: **0.0637 GNOT**; sent from redline to members: 0.2743 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0637; alice 0.0000; bob 0.0000; carol 0.0000; dave 0.0000;

Balances after (GNOT): redline 231.8278, alice 1.6260, bob 1.5000, carol 1.1459, dave 0.5000. Finished 2026-12-12 03:52:51 UTC, height 1797414.

### Run 2026-12-12 03:53:30 UTC on onyx-1, steps: deploy

- remote `https://rpc.onyx.testnets.gno.land:443`, start height 1797426; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- balances before (GNOT): redline 231.8278, alice 1.6260, bob 1.5000, carol 1.1459, dave 0.5000

| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-12 03:53:48 | a. deploy | redline | `addpkg signgate (2256 B of source)` | OK  | `ODklrFbg9Ul2nb2weHdwHO/vV4xbz3lpQKiBPLQU4oU=` | 1797432 | 5309689 | 7002545 | 7003 | 0 | 0 |

Totals for this run: 1 txs broadcast, 5309689 gas used, fees 7003 ugnot, storage deposits 0 ugnot: **0.0070 GNOT**; sent from redline to members: 0.0000 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0070; alice 0.0000; bob 0.0000; carol 0.0000; dave 0.0000;

Balances after (GNOT): redline 231.4133, alice 1.6260, bob 1.5000, carol 1.1459, dave 0.5000. Finished 2026-12-12 03:54:43 UTC, height 1797447.

### Run 2026-12-12 03:56:18 UTC on onyx-1, steps: sign amend vote execute gate backdoor

- remote `https://rpc.onyx.testnets.gno.land:443`, start height 1797474; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- balances before (GNOT): redline 231.4133, alice 1.6260, bob 1.5000, carol 1.1459, dave 0.5000

| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-12 03:58:42 | b. sign v1 | alice | `redline Sign main` | OK "7aff173786646ef2f5beb3cbb505b63a28f3aa5581b630fe9524d73843b | `4pfloFTbYRemNCb+qLnssFV+ZVIexYgSqtm0ObQzXPo=` | 1797516 | 9600261 | 12580196 | 12581 | 210 | 21000 |
| 2026-12-12 03:58:52 | b. sign v1 | bob | `redline Sign main` | OK "7aff173786646ef2f5beb3cbb505b63a28f3aa5581b630fe9524d73843b | `rZx9p0gJ/Yu5C7kX3VIAhofZ5CADr6Zj2MxF5aLfffM=` | 1797519 | 9608029 | 12590294 | 12591 | 203 | 20300 |
| 2026-12-12 03:59:02 | b. sign v1 | carol | `redline Sign main` | OK "7aff173786646ef2f5beb3cbb505b63a28f3aa5581b630fe9524d73843b | `G7JyhLFhyxmnFx5qir+JRiczNOXafQFCdREHEDIV72w=` | 1797522 | 9615658 | 12600212 | 12601 | 203 | 20300 |
| 2026-12-12 03:59:16 | c. amend | bob | `redline Branch bob/clarify-version` | OK  | `Hww+1nLl1fwVfHQshMNYStSRAm7tp/G/mbkHKeObfoc=` | 1797526 | 9714920 | 12729253 | 12730 | 224 | 22400 |
| 2026-12-12 03:59:28 | c. amend | bob | `redline Patch bob/clarify-version lines 3..3` | OK "7895088e66358e666ac5ae9e5f536bc29451d0080ed9bfdbfcababedc59 | `eQMztT8akpZu97ztoSFX4L7mbKnklAmEBNSQgOvyp6E=` | 1797529 | 14855870 | 19412475 | 19413 | 1597 | 159700 |
| 2026-12-12 03:59:40 | c. amend | bob | `ProposeAmend` | OK 1 int | `OLKIDRGJqaswJ1w2CcZTi1DVoEId3I/hgZzmlmQsxLo=` | 1797532 | 22370889 | 29181986 | 29182 | 6022 | 602200 |
| 2026-12-12 03:59:50 | d. vote | alice | `Vote 1 yes` | OK  | `rcWUujW0+vO2UDuxcWXbVoohuIBklzI2sB2tXyaOqNk=` | 1797535 | 8505026 | 11156364 | 11157 | 902 | 90200 |
| 2026-12-12 04:00:01 | d. vote | bob | `Vote 1 yes` | OK  | `XO+pB/s5nt2YMI37zRVN1Gwyt0Q1tzVYyVxEq+nzBr4=` | 1797537 | 8726778 | 11444642 | 11445 | 577 | 57700 |
| 2026-12-12 04:00:07 | d. vote | carol | `Vote 1 yes` | OK  | `Wom06Qgx4iyWZF9UnFrZO3hNtSVP+19bcm0h/1URKBA=` | 1797539 | 8859308 | 11616913 | 11617 | 577 | 57700 |
| 2026-12-12 04:00:26 | d. early execute | dave | `Execute` (simulated only, not broadcast) | refused as expected: `charterdao: voting on proposal #1 ends at block 1797572; execute from block 1797573 (32 more blocks)` | | | | | | | |
| 2026-12-12 04:04:30 | d. execute | dave | `Execute 1` | **FAILED**: unknown error |  |  | | | | | |

**Stopped at 2026-12-12 04:04:30 UTC: d. execute Execute 1 (dave) failed: unknown error**

### Run 2026-12-12 04:06:11 UTC on onyx-1, steps: execute gate backdoor

- remote `https://rpc.onyx.testnets.gno.land:443`, start height 1797639; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- balances before (GNOT): redline 231.4133, alice 1.4911, bob 0.5523, carol 1.0437, dave 0.5000

| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-12 04:06:28 | d. execute | dave | `Execute 1` | OK "executed" string | `XhA9/5PQ9995UJfw4OyGUSZ4vBGwujAWNTBGaK5VlM0=` | 1797645 | 17628485 | 23016861 | 23017 | 1034 | 103400 |
| 2026-12-12 04:06:37 | d. check | - | query | main 7aff1737 -> 02be0436, Version = 2 | | | | | | | |
| 2026-12-12 04:06:43 | f. signgate | alice | `Post` (simulated only, not broadcast) | refused as expected: `signgate: g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |
| 2026-12-12 04:06:44 | f. signgate | alice | `redline Sign main (v2)` | OK "02be04366fe42a58c8fe2263895ba70053574abd7f8145ad5cf28fc8376 | `n9gsZ9kfe274or6k4sIfTdgWva6DAgYE0F2/IcjNbgQ=` | 1797650 | 9288887 | 12175410 | 12176 | 0 | 0 |
| 2026-12-12 04:06:54 | f. signgate | alice | `signgate Post` | OK 1 int | `yi5UXMGcceRAbwVcO+M2UawAtw54FkoMplPQB9YbyoE=` | 1797653 | 7206523 | 9468336 | 9469 | 533 | 53300 |
| 2026-12-12 04:07:04 | f. signgate | dave | `Post` (simulated only, not broadcast) | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |
| 2026-12-12 04:07:08 | e. backdoor | redline | `Patch` (simulated only, not broadcast) | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | | |

Totals for this run: 3 txs broadcast, 34123895 gas used, fees 44662 ugnot, storage deposits 156700 ugnot: **0.2014 GNOT**; sent from redline to members: 0.0000 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0000; alice 0.0749; bob 0.0000; carol 0.0000; dave 0.1264;

Balances after (GNOT): redline 231.4133, alice 1.4162, bob 0.5523, carol 1.0437, dave 0.3736. Finished 2026-12-12 04:07:18 UTC, height 1797658.

## Run 2026-12-12 16:04:10 UTC on onyx-1, steps: fund propose vote execute

- remote `https://rpc.onyx.testnets.gno.land:443`, start height 1809745; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- new member proposed: `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7` (Jun's own Adena account; never signed by this script)
- balances before (GNOT): redline 231.4133, alice 1.4162, bob 0.5523, carol 1.0437, dave 0.3736, new member g1nv4pwas6… 0.0000

| time (UTC) | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-12 16:04:24 | fund | redline | `send 3.0000 GNOT to new member` | OK  | `D/QhogNIsVFz4Ay5I5vcN8p6ceSkyzjgvEQiRAkyyf8=` | 1809749 | 1238052 | 1709519 | 1710 | 0 | 0 |
| 2026-12-12 16:04:34 | fund | redline | `send 1.4477 GNOT to bob` | OK  | `w7IFo+sASAJHAwnYWAIOKogIM2b5seQZJWzd0Gqgqm4=` | 1809752 | 934573 | 1314996 | 1315 | 0 | 0 |
| 2026-12-12 16:04:47 | propose | alice | `ProposeAddMember new member` | OK 2 int | `Cyc7WbVi1/R1rMxChlGHlonbW34+sKbC8mq4MMLL8fI=` | 1809756 | 3697249 | 4906280 | 4907 | 2502 | 250200 |
| 2026-12-12 16:05:00 | vote | alice | `Vote 2 yes` | OK  | `1yJ0PFefWIgMaGjlu+C6+Yhe+fCENGUX9OY+h83IZj8=` | 1809760 | 3575381 | 4747821 | 4748 | 902 | 90200 |
| 2026-12-12 16:05:11 | vote | bob | `Vote 2 yes` | OK  | `hUTxVBGZNjnopvGw/7C9Y/AAGCt2UdLTtUirwy4cYlc=` | 1809763 | 3797164 | 5036157 | 5037 | 577 | 57700 |
| 2026-12-12 16:05:18 | vote | carol | `Vote 2 yes` | OK  | `R0tHHAItEdg8fjInYnMUR9LPqNeBOENGJAWp/JlqFbM=` | 1809765 | 3929649 | 5208387 | 5209 | 577 | 57700 |
| 2026-12-12 16:07:27 | execute | dave | `Execute 2` | OK "executed" string | `BZqbA2GTXjwC/nruoz/Fhgwy1g9NrFwjYW+6t+QLfdo=` | 1809801 | 3950118 | 5235010 | 5236 | 220 | 22000 |
| 2026-12-12 16:07:37 | check | - | query | IsMember(`g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`) = true, MemberCount = 4 | | | | | | | |

Totals for this run: 7 txs broadcast, 21122186 gas used, fees 28162 ugnot, storage deposits 477800 ugnot: **0.5060 GNOT**; sent from redline: 4.4477 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0030; alice 0.3501; bob 0.0627; carol 0.0629; dave 0.0272;

Balances after (GNOT): redline 226.9626, alice 1.0661, bob 1.9373, carol 0.9808, dave 0.3463, new member g1nv4pwas6… 3.0000. Finished 2026-12-12 16:07:44 UTC, height 1809804.
