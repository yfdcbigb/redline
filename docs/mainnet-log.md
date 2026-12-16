## Summary

All times in this summary are UTC; the raw log below records 北京时间 (UTC+8).

- **Packages (8):** `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/{pack,diff,policy,merge3,chunk}`,
  `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/{redline/v0,charterdao/v1,signgate}`, deployer
  `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, built from source HEAD (including `ProtectMain`).
- **Submitted** 2026-12-12 18:44–18:46 UTC, heights 2236735–2236764 (8 addpkg txs). **Enabled** by the package
  approvals oracle (`pack` 62 min after submit, the rest on 2026-12-14/15 UTC); all 8 are live.
- **Demo** 2026-12-16 05:35–05:49 UTC, 32 txs broadcast (27 in the first run, 5 in the second): demo repo
  `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook` with `ProtectMain` and policy
  `allof(timelock 20 blocks, 2-of-3)`, MR !1 merged after the timelock; `charterdao/v1` proposal #1 executed
  (3 yes of 4 members), charter now v2 at `982aa03b`; one `signgate` post; plus funding sends and the setup for
  the video (signatures on charter v2 and a prepared branch).
- **GNOT spent by the deployer:** balance 50.0000 → 21.6180 GNOT (fees, package deposits, and 5.6836 GNOT sent to
  the four demo accounts and the 4th member's wallet).
- **Refusals** marked "simulated only, not broadcast, no fee" were run with `gnokey -simulate only` and were
  **not broadcast**; they cost nothing and left no tx on chain.
- **"Stopped …", "WRONG ERROR" and the wait timeout below are raw script output from interrupted runs**: a
  missing password file (`PWFILE`, before anything was sent), a 10 h wait for the oracle that timed out
  (`not all live after 36045s`), and a simulation of dave's `Post` that failed for lack of funds instead of the
  expected refusal (re-run correctly in the next run). Each re-run skipped what was already done; nothing was
  sent twice.

---

**Stopped at 2026-12-13 02:43:28 (北京时间): set PWFILE to the path of a file holding the password of redline**

## deploy.sh run 2026-12-13 02:44:39 (北京时间) on gnoland-1, steps: submit

- remote `https://rpc.gno.land:443`, deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, height 2236715, balance 50.0000 GNOT, sequence 0
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130% + 100000, max-deposit = bytes x 100 x 3
- plan: `redline/pack` (L0, 2978 B, absent) `redline/diff` (L0, 8799 B, absent) `redline/policy` (L0, 12561 B, absent) `redline/merge3` (L1, 4070 B, absent) `redline/chunk` (L1, 10540 B, absent) `redline/v0` (L2, 105562 B, absent) `charterdao/v1` (L3, 35867 B, absent) `signgate` (L3, 2256 B, absent) 
- estimate for what is not live: fees 0.4141 + deposits 22.3587 = 22.7728 GNOT; margin 2.0000 GNOT

| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |
|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-13 02:44:56 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 0 | 2 | 2978 | OK, parked (inert); gpas: unknown | `pI/+ysfIkxePu4ly2g6/iWPe/MCv2wry1Stkc6X3JK0=` | 2236735 | 6230614 | 8199747 | 8200 | 893400 | at enable |  |
| 2026-12-13 02:45:12 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff` | 0 | 3 | 8799 | OK, parked (inert); gpas: unknown | `oXMfBArPs6gA2aU+M46IkL2yO3vkSVv8IXwFcW6+XO8=` | 2236739 | 13665554 | 17865121 | 17866 | 2639700 | at enable |  |
| 2026-12-13 02:45:25 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy` | 0 | 2 | 12561 | OK, parked (inert); gpas: unknown | `NUr3AfdnuoAcADwx53gCgo/4hogM60pWn1e2khn9cuE=` | 2236743 | 18469358 | 24110066 | 24111 | 3768300 | at enable |  |
| 2026-12-13 02:45:39 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3` | 1 | 2 | 4070 | OK, parked (inert); gpas: unknown | `9qg6eij4Ot0OyOx0nhm1MBd2oT0b+kNRyOi2dlrllEo=` | 2236747 | 7626351 | 10014157 | 10015 | 1221000 | at enable |  |
| 2026-12-13 02:45:53 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk` | 1 | 2 | 10540 | OK, parked (inert); gpas: unknown | `ldSBIMOC8IFBQumJVCioxr/vJeTVgOyyZ7F/krl556M=` | 2236751 | 15888460 | 20754899 | 20755 | 3162000 | at enable |  |
| 2026-12-13 02:46:10 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0` | 2 | 8 | 105562 | OK, parked (inert); gpas: unknown | `DvTXS904Bu6yZZh51cMBrpHvUnYEg6OeMALueDZtSDU=` | 2236756 | 137234493 | 178504681 | 178505 | 31668600 | at enable |  |
| 2026-12-13 02:46:25 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1` | 3 | 5 | 35867 | OK, parked (inert); gpas: unknown | `DtmijWQrp+JI+oVMU3+EVNZMFMplox1li5r+MFz1Ydk=` | 2236760 | 48232743 | 62802432 | 62803 | 10760100 | at enable |  |
| 2026-12-13 02:46:38 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate` | 3 | 2 | 2256 | OK, parked (inert); gpas: unknown | `wKX+CcOklRuNtSTYIHZTtGv9jWckm2kvXL7a6LKZSzI=` | 2236764 | 5309782 | 7002665 | 7003 | 676800 | at enable |  |

This run: 8 addpkg txs, 252657355 gas, fees 329258 ugnot. Deposits now held by the 8 packages (vm/qstorage): 0 ugnot. Balance of redline: 50.0000 -> 49.6707 GNOT (change 0.3293 GNOT), sequence 0 -> 8. Finished 2026-12-13 02:46:50 (北京时间), height 2236768.

## deploy.sh run 2026-12-13 02:48:12 (北京时间) on gnoland-1, steps: wait

- remote `https://rpc.gno.land:443`, deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, height 2236777, balance 49.6707 GNOT, sequence 8
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130% + 100000, max-deposit = bytes x 100 x 3
- plan: `redline/pack` (L0, 2978 B, inert) `redline/diff` (L0, 8799 B, inert) `redline/policy` (L0, 12561 B, inert) `redline/merge3` (L1, 4070 B, inert) `redline/chunk` (L1, 10540 B, inert) `redline/v0` (L2, 105562 B, inert) `charterdao/v1` (L3, 35867 B, inert) `signgate` (L3, 2256 B, inert) 
- estimate for what is not live: fees 0.0000 + deposits 22.3587 = 22.3587 GNOT; margin 2.0000 GNOT

| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |
|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-13 03:46:52 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 0 | | | live (gpas: passed) | | | | | | | 331000 | 62 min after submit (block 2236735) |
| 2026-12-13 03:47:10 | (status) | | | | pack=live diff=inert policy=inert merge3=inert chunk=inert v0=inert v1=inert signgate=inert  | | | | | | | | |
| 2026-12-13 12:48:58 | (wait) | | | | **not all live after 36045 s**; see .tools/mainnet-status.md; re-run STEPS=wait to keep waiting | | | | | | | | |

**Stopped at 2026-12-13 12:48:58 (北京时间): not all packages live after 36045s (status table: .tools/mainnet-status.md). Nothing was resent; re-run STEPS=wait to keep waiting.**

## demo.sh run 2026-12-16 13:34:47 (北京时间) on gnoland-1, steps: fund repo dao gate

- remote `https://rpc.gno.land:443`, height 2319399; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 0, dao 0, gate 0; balances (GNOT): redline 27.3114, alice 0.0000, bob 0.0000, carol 0.0000, dave 0.0000, author 0.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-16 13:35:15 | a. fund | redline | `send 1.7332 GNOT to alice` | OK  | `YZSN/oOX5/9v6aS86bkWwy4ghkG4IrMZ/53u56xgswg=` | 2319406 | 1238235 | 1709757 | 1710 | 0 | 0 |
| 2026-12-16 13:35:25 | a. fund | redline | `send 1.9720 GNOT to bob` | OK  | `3AF4i+Td49ES+yBdHYzBBwc6FKb1j1UVCUB44pMFNK0=` | 2319409 | 1238235 | 1709757 | 1710 | 0 | 0 |
| 2026-12-16 13:35:37 | a. fund | redline | `send 0.2608 GNOT to carol` | OK  | `PRwYYAmw82JiOPwmE4HXBV5Zp3dbZKbmOUb/S0PdqTo=` | 2319411 | 1238211 | 1709726 | 1710 | 0 | 0 |
| 2026-12-16 13:35:47 | a. fund | redline | `send 0.2176 GNOT to dave` | OK  | `/rt9uMQEbG0LNgtRhQpzSQgyqLQLETuMC/yB6v1Rnw4=` | 2319414 | 1238211 | 1709726 | 1710 | 0 | 0 |
| 2026-12-16 13:35:56 | a. fund | redline | `send 1.0000 GNOT to author` | OK  | `l92bdxKIZxIetsPkrt7nzafd9JczbiW4M4tmYdJid8o=` | 2319416 | 1238235 | 1709757 | 1710 | 0 | 0 |
| 2026-12-16 13:36:06 | b. repo | alice | `v0.CreateRepo` | OK "g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42 | `qKKlxNKz+TYwT/2vJ82S1CED9jB3AuFrWZ+SvR8qMTs=` | 2319419 | 11794419 | 15432588 | 15433 | 7206 | 720600 |
| 2026-12-16 13:36:16 | b. repo | alice | `v0.Commit` | OK "30f0a5ed78f081c1d80bbce89c4884558462915 | `045m/UzSmhUVarwZVPtJcLHuqdsdfeZ0dnUKYzh6KcA=` | 2319422 | 15176806 | 19790002 | 19791 | 2425 | 242500 |
| 2026-12-16 13:36:27 | b. repo | alice | `v0.ProtectMain` | OK  | `J0UQwKeeN4FRXM88PTIGGEqCvcuV6TZy3mVrGRDVxXA=` | 2319424 | 7934667 | 10414937 | 10415 | 0 | 0 |
| 2026-12-16 13:36:32 | b. repo | alice | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: main of g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook is protected: it changes only by Merge (create a branch and open a merge request)` | | | | | | | |
| 2026-12-16 13:36:45 | b. repo | bob | `v0.Branch` | OK  | `AWJWBVrlvCifD17NZppcPQWpVBA/1sT5sCHtKKF1MDY=` | 2319429 | 9727258 | 12745305 | 12746 | 224 | 22400 |
| 2026-12-16 13:36:55 | b. repo | bob | `v0.Patch` | OK "68d35d20ca43518ca1bfd2e87d59e245ebe5ce3 | `OpMGKWSKwlD6XccVBmImwQXaXoH0iEmtSKM/O5FMcnM=` | 2319432 | 16602610 | 21722952 | 21723 | 2098 | 209800 |
| 2026-12-16 13:37:10 | b. repo | bob | `v0.OpenMR` | OK 1 int | `B2uEB9bJe7mx5IPItk1EBpIXcvJE3FH0UCoxWyvTIBk=` | 2319435 | 17323613 | 22620553 | 22621 | 3049 | 304900 |
| 2026-12-16 13:37:24 | b. repo | alice | `v0.Review` | OK  | `Eav7Rzoya/b57xTOy3d0jfeTD57MBqat3UNQCDsopps=` | 2319439 | 9611809 | 12595221 | 12596 | 214 | 21400 |
| 2026-12-16 13:37:38 | b. repo | carol | `v0.Review` | OK  | `zjWxrtTtXI7tGTtAhtDWTn6QCI/BmV48bf3B+WC4ntE=` | 2319442 | 9620139 | 12606050 | 12607 | 179 | 17900 |
| 2026-12-16 13:37:43 | b. repo | alice | `v0.Merge` (simulated only, not broadcast, no fee) | refused as expected: `redline: cannot merge !1 yet: timelock: 12 more blocks (policy allof(timelock(20,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z))))` | | | | | | | |
| 2026-12-16 13:38:46 | b. repo | alice | `v0.Merge` | OK "5ef47981b2f6821d95c5c87d3cf073998e5ded0 | `kgTaVhbS26CSbnnE5ediS0Fmgwk+f2ndIyXO30KBlrY=` | 2319460 | 13563024 | 17663280 | 17664 | 495 | 49500 |
| 2026-12-16 13:39:00 | b. repo | alice | `v0.Sign` | OK "5ef47981b2f6821d95c5c87d3cf073998e5ded0 | `LFYlKcocT4zDnLDLAAV0VTCgppkaT1xBhF9c0kzbbW0=` | 2319464 | 9634085 | 12624180 | 12625 | 211 | 21100 |
| 2026-12-16 13:39:03 | b. check | - | query | g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook main at 5ef47981, version 2, !1 merged, protected yes | | | | | | | |
| 2026-12-16 13:39:18 | c. dao | alice | `v0.Sign` | OK "67a736cf692d97eb5cd42f7beea463b0530f7ae | `JpP5GlrO1MIuVor72kU++tZRPCuGAPCc4TclD/Ky3PY=` | 2319468 | 9619815 | 12605629 | 12606 | 213 | 21300 |
| 2026-12-16 13:39:32 | c. dao | bob | `v0.Sign` | OK "67a736cf692d97eb5cd42f7beea463b0530f7ae | `r8Hzw3iGHpcsVhTuaNL7C/JwUd1OQe4Krb+u2ZHyalg=` | 2319472 | 9627691 | 12615868 | 12616 | 204 | 20400 |
| 2026-12-16 13:39:43 | c. dao | carol | `v0.Sign` | OK "67a736cf692d97eb5cd42f7beea463b0530f7ae | `rHeirW6WOO2KsAM4Qs03w0W37mSIiSYsaOY3JEhScK4=` | 2319474 | 9635326 | 12625793 | 12626 | 204 | 20400 |
| 2026-12-16 13:39:55 | c. dao | bob | `v0.Branch` | OK  | `eJd1Y8BJUVRsP3EGq+N7w4P71s4GL++Z1SRHQ9FWerE=` | 2319477 | 9734562 | 12754800 | 12755 | 226 | 22600 |
| 2026-12-16 13:40:05 | c. dao | bob | `v0.Patch` | OK "2441b83dd4a43cd499f7cd4c3e331e47e0ee6d8 | `lcFc8Vsc37F7WIKEe+ZK5PLlN/miRObi3orKpE9zN+Q=` | 2319480 | 14953098 | 19544094 | 19545 | 1599 | 159900 |
| 2026-12-16 13:40:16 | c. dao | bob | `v1.ProposeAmend` | OK 1 int | `jJ5HmvuKvkABhZnXWV7+7RxrlkaICwigtAqTSxdn7Tc=` | 2319483 | 22585110 | 29460487 | 29461 | 6133 | 613300 |
| 2026-12-16 13:40:37 | c. dao | alice | `v1.Vote` | OK  | `mYMMtw0AUWrBt78n2EC5vBaho1rEIQkVD0gemKAeijU=` | 2319488 | 8529372 | 11188027 | 11189 | 902 | 90200 |
| 2026-12-16 13:40:51 | c. dao | bob | `v1.Vote` | OK  | `F/ySaeBYhCT0xDerVZ5Y89fWUJtvYm/l+t1G8+KPOaM=` | 2319492 | 8751155 | 11476345 | 11477 | 577 | 57700 |
| 2026-12-16 13:41:05 | c. dao | carol | `v1.Vote` | OK  | `T3b9HgpO5AmZ4mu4c+GiZNqvYWHzJCqYzmf+VoNy8QU=` | 2319496 | 8883654 | 11648576 | 11649 | 577 | 57700 |
| 2026-12-16 13:41:08 | c. dao | dave | `v1.Execute` (simulated only, not broadcast, no fee) | refused as expected: `charterdao: voting on proposal #1 ends at block 2319523; execute from block 2319524 (28 more blocks)` | | | | | | | |
| 2026-12-16 13:43:06 | c. dao | dave | `v1.Execute` | OK "executed" string | `+XgwL3bmq/blxyd7iLhznfGeoOm9ZxKjlTC1B9LPn0U=` | 2319527 | 17765705 | 23351764 | 23352 | 1035 | 103500 |
| 2026-12-16 13:43:11 | c. check | - | query | proposal #1 executed: passed: 3 yes, 0 no of 4 members; merged as 982aa03b; charter main v2 at 982aa03b | | | | | | | |
| 2026-12-16 13:43:15 | c. dao backdoor | redline | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | | |
| 2026-12-16 13:43:28 | d. gate | alice | `v0.Sign` | OK "982aa03b3f348fb3d7762929d131c28a73a0398 | `6tfd0EJHwBvDJWIgr5SowuLqkb/+Uu2zb/cWJG/QNZE=` | 2319532 | 9317449 | 12212553 | 12213 | 0 | 0 |
| 2026-12-16 13:43:43 | d. gate | alice | `signgate.Post` | OK 1 int | `UPc5Atd746o7rcm73w5etzwQoJ6lER92n3FpfWVL6AM=` | 2319535 | 7234779 | 9505082 | 9506 | 535 | 53500 |
| 2026-12-16 13:43:48 | d. gate | dave | `signgate.Post` (simulated only) | **WRONG ERROR**: Data: insufficient funds error Data: std.InsufficientFundsError{abciError:std.abciError{}}  | | | | | | | |

**Stopped at 2026-12-16 13:43:48 (北京时间): d. gate Post (dave): expected 'has not signed the current head', got: Data: insufficient funds error Data: std.InsufficientFundsError{abciError:std.abciError{}} **

## demo.sh run 2026-12-16 13:47:13 (北京时间) on gnoland-1, steps: fund gate video

- remote `https://rpc.gno.land:443`, height 2319589; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 1, dao 1, gate 1; balances (GNOT): redline 22.1193, alice 0.3791, bob 0.4181, carol 0.1279, dave 0.0907, author 1.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-16 13:47:46 | a. fund | redline | `send 0.5000 GNOT to author` | OK  | `EZPLSb9qsETItR7pMyXpgbjKDQ6pYT/T5TMBhiWr3Uk=` | 2319597 | 932813 | 1312708 | 1313 | 0 | 0 |
| 2026-12-16 13:47:51 | d. gate | dave | `signgate.Post` (simulated only, not broadcast, no fee) | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |
| 2026-12-16 13:48:05 | e. video | bob | `v0.Sign` | OK "982aa03b3f348fb3d7762929d131c28a73a0398 | `l0yKow/XNvLo1YSzzkiGXz1p6CGzN5SDgaN3/fECD4I=` | 2319602 | 9317449 | 12212540 | 12213 | 0 | 0 |
| 2026-12-16 13:48:19 | e. video | carol | `v0.Sign` | OK "982aa03b3f348fb3d7762929d131c28a73a0398 | `ioyy5p9TRgBzgQdvDJbb9A7r0+loGC7UMxNo/1XQ4uI=` | 2319606 | 9317449 | 12212522 | 12213 | 0 | 0 |
| 2026-12-16 13:48:29 | e. video | bob | `v0.Branch` | OK  | `n0xV6g6OswW6ekBa4EwId7OzWKpPT17QhNZQ2oPb6hw=` | 2319609 | 9767009 | 12796968 | 12797 | 227 | 22700 |
| 2026-12-16 13:48:44 | e. video | bob | `v0.Patch` | OK "f706e94bcae11057cda43ddb9b2397bb23d9da2 | `xXavtSV/UOF3AePh/5rL4/vtlyWxA5rP+vicvjOYjuc=` | 2319612 | 18821145 | 24567332 | 24568 | 2198 | 219800 |

This run: 5 txs broadcast, 48155865 gas, fees 63104 ugnot, deposits 242500 ugnot: **0.3056 GNOT**; sent from redline: 0.5000 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0013; alice 0.0000; bob 0.2921; carol 0.0122; dave 0.0000;
Balances after (GNOT): redline 21.6180, alice 0.3791, bob 0.1260, carol 0.1157, dave 0.0907, author 1.5000. Finished 2026-12-16 13:48:52 (北京时间), height 2319615.

## demo.sh run 2026-12-16 14:52:05 (北京时间) on gnoland-1, steps: topup video

- remote `https://rpc.gno.land:443`, height 2320583; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 1, dao 1, gate 1; balances (GNOT): redline 21.6180, alice 0.3791, bob 0.1260, carol 0.1157, dave 0.0907, author 1.5000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-16 14:52:24 | a2. topup | redline | `send 0.3500 GNOT to bob` | OK  | `Y7BohDKUFtBXY4WfbwlETu/CQ0UnnrH6IW5sEI7Pxr4=` | 2320588 | 934704 | 1315167 | 1316 | 0 | 0 |
| 2026-12-16 14:52:42 | e. video | bob | `v0.Branch` | OK  | `Nga6HyfX3yzg3GmZQ98CizywPFqIaqhaphTcfhh+ElE=` | 2320592 | 9754441 | 12780630 | 12781 | 224 | 22400 |
| 2026-12-16 14:52:55 | e. video | bob | `v0.Patch` | OK "c56b2998815ce9c046443156b811ea1bec2a878 | `2HsId6N2V3TeHWXdBpqXHYKuvSPKzYRKQA6KQjHxi1I=` | 2320595 | 18239974 | 23811810 | 23812 | 765 | 76500 |

This run: 3 txs broadcast, 28929119 gas, fees 37909 ugnot, deposits 98900 ugnot: **0.1368 GNOT**; sent from redline: 0.3500 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0013; alice 0.0000; bob 0.1355; carol 0.0000; dave 0.0000;
Balances after (GNOT): redline 21.2667, alice 0.3791, bob 0.3405, carol 0.1157, dave 0.0907, author 1.5000. Finished 2026-12-16 14:53:02 (北京时间), height 2320597.
