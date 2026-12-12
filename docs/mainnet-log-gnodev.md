# Redline mainnet log

Written by `scripts/mainnet/deploy.sh` and `scripts/mainnet/demo.sh`. Times are 北京时间 (UTC+8).

## deploy.sh run 2026-12-13 02:17:24 (北京时间) on dev, steps: submit wait

- remote `127.0.0.1:26657`, deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, height 2, balance 50.0000 GNOT, sequence 0
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130% + 100000, max-deposit = bytes x 100 x 3
- plan: `redline/pack` (L0, 2978 B, absent) `redline/diff` (L0, 8799 B, absent) `redline/policy` (L0, 12561 B, absent) `redline/merge3` (L1, 4070 B, absent) `redline/chunk` (L1, 10540 B, absent) `redline/v0` (L2, 105562 B, absent) `charterdao/v1` (L3, 35867 B, absent) `signgate` (L3, 2256 B, absent) 
- estimate for what is not live: fees 0.4149 + deposits 22.4110 = 22.8259 GNOT; margin 2.0000 GNOT

| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |
|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-13 02:17:28 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 0 | 2 | 2978 | OK, live at once | `KiGy0PH8DfYeZDAggIy2G9/Gh3dMpnhNlILgizDY3Pw=` | 18 | 6595970 | 8674644 | 8675 | 893400 | 331000 | 0 (same tx) |
| 2026-12-13 02:17:32 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff` | 0 | 3 | 8799 | OK, live at once | `RwcEAn1rqRNH5/g+SScFyEDDek1BPHKMzw4qibroOAs=` | 21 | 15258328 | 19935683 | 19936 | 2639700 | 1295100 | 0 (same tx) |
| 2026-12-13 02:17:36 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy` | 0 | 2 | 12561 | OK, live at once | `JrLVtj+gFs+RPupAsayQY5w5EOkLO+EN8xOZGuA42z0=` | 24 | 20301484 | 26491786 | 26492 | 3768300 | 1526200 | 0 (same tx) |
| 2026-12-13 02:17:40 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3` | 1 | 2 | 4070 | OK, live at once | `L7t9uf/6TW4Xt4vI5EKt3Kb8cOqKjKskngbnz6rmWOI=` | 27 | 8672876 | 11374595 | 11375 | 1221000 | 645900 | 0 (same tx) |
| 2026-12-13 02:17:44 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk` | 1 | 2 | 10540 | OK, live at once | `J8WgGvYN1TzAPieFml5YX2my+7dTHc4Hzodzwv+xUWA=` | 30 | 17841145 | 23293345 | 23294 | 3162000 | 2081700 | 0 (same tx) |
| 2026-12-13 02:17:48 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0` | 2 | 8 | 105562 | OK, live at once | `dQO+/quOCGfCH/lQTl1+7nT5IMrdfuU1Kbg5wXLegc0=` | 34 | 157856011 | 205312632 | 205313 | 31668600 | 10054800 | 0 (same tx) |
| 2026-12-13 02:17:52 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1` | 3 | 5 | 35867 | OK, live at once | `CgD0lGXLTgRX5JIPnaQwuwyDn0IYayU5oCxaXRRtHac=` | 37 | 76965223 | 100154620 | 100155 | 10760100 | 6016500 | 0 (same tx) |
| 2026-12-13 02:17:56 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate` | 3 | 2 | 2256 | OK, live at once | `tPSnPqnqinAvWNfnR0voyrk5KuiKfgN0ikEX+XdwsC0=` | 40 | 14438207 | 18869539 | 18870 | 676800 | 407500 | 0 (same tx) |

This run: 8 addpkg txs, 317929244 gas, fees 414110 ugnot. Deposits now held by the 8 packages (vm/qstorage): 22358700 ugnot. Balance of redline: 50.0000 -> 27.2272 GNOT (change 22.7728 GNOT), sequence 0 -> 8. Finished 2026-12-13 02:18:03 (北京时间), height 44.

**Stopped at 2026-12-13 02:18:12 (北京时间): alice (g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j) is not a member of charterdao/v1**

## demo.sh run 2026-12-13 02:18:38 (北京时间) on dev, steps: fund repo dao gate

- remote `127.0.0.1:26657`, height 61; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 0, dao 0, gate 0; balances (GNOT): redline 27.2272, alice 0.0000, bob 0.0000, carol 0.0000, dave 0.0000, author 0.0000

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
| 2026-12-13 02:21:38 | c. dao backdoor | redline | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:21:41 | d. gate | alice | `v0.Sign` | OK "6aa9e09cb3d2523d2198354b44f91c9132128d9 | `MNL+82jvNMYmpN7o+m2L2r5HKa+6aeCUw5GHBxELwIg=` | 186 | 9606519 | 12588344 | 12589 | 1 | 100 |
| 2026-12-13 02:21:44 | d. gate | alice | `signgate.Post` | OK 1 int | `XQiqzITSf0rP5toyqX5rtCD6tSvx0luwuRv2f6JtB2A=` | 189 | 7167176 | 9417198 | 9418 | 535 | 53500 |
| 2026-12-13 02:21:45 | d. gate | dave | `signgate.Post` (simulated only, not broadcast, no fee) | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |

This run: 27 txs broadcast, 262099696 gas, fees 343356 ugnot, deposits 2799300 ugnot: **3.1427 GNOT**; sent from redline: 7.7050 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0086; alice 1.3521; bob 1.5520; carol 0.1322; dave 0.0978;
Balances after (GNOT): redline 19.5136, alice 0.8329, bob 0.3630, carol 0.2078, dave 0.1672, author 3.0000. Finished 2026-12-13 02:21:47 (北京时间), height 192.

## deploy.sh run 2026-12-13 02:22:27 (北京时间) on dev, steps: submit wait

- remote `127.0.0.1:26657`, deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, height 197, balance 19.5136 GNOT, sequence 13
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130% + 100000, max-deposit = bytes x 100 x 3
- plan: `redline/pack` (L0, 2978 B, live) `redline/diff` (L0, 8799 B, live) `redline/policy` (L0, 12561 B, live) `redline/merge3` (L1, 4070 B, live) `redline/chunk` (L1, 10540 B, live) `redline/v0` (L2, 105562 B, live) `charterdao/v1` (L3, 35867 B, live) `signgate` (L3, 2256 B, live) 
- estimate for what is not live: fees 0.0000 + deposits 0.0000 = 0.0000 GNOT; margin 2.0000 GNOT

| time | package | level | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | max-deposit (ugnot) | deposit (ugnot) | live after |
|---|---|---:|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-13 02:22:28 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 0 | 2 | 2978 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:28 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff` | 0 | 3 | 8799 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:28 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy` | 0 | 2 | 12561 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:29 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3` | 1 | 2 | 4070 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:29 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk` | 1 | 2 | 10540 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:30 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0` | 2 | 8 | 105562 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:30 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1` | 3 | 5 | 35867 | already live, skipped |  |  |  |  |  |  |  |  |
| 2026-12-13 02:22:31 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/signgate` | 3 | 2 | 2256 | already live, skipped |  |  |  |  |  |  |  |  |

This run: 0 addpkg txs, 0 gas, fees 0 ugnot. Deposits now held by the 8 packages (vm/qstorage): 25158000 ugnot. Balance of redline: 19.5136 -> 19.5136 GNOT (change 0.0000 GNOT), sequence 13 -> 13. Finished 2026-12-13 02:22:37 (北京时间), height 215.

## demo.sh run 2026-12-13 02:22:48 (北京时间) on dev, steps: fund repo dao gate

- remote `127.0.0.1:26657`, height 220; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 1, dao 1, gate 1; balances (GNOT): redline 19.5136, alice 0.8329, bob 0.3630, carol 0.2078, dave 0.1672, author 3.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-13 02:22:53 | c. dao backdoor | redline | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt may not commit to gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter branch main (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:22:54 | d. gate | dave | `signgate.Post` (simulated only, not broadcast, no fee) | refused as expected: `signgate: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the current head of gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter (read it, Sign it on redline/v0, then post)` | | | | | | | |

This run: 0 txs broadcast, 0 gas, fees 0 ugnot, deposits 0 ugnot: **0.0000 GNOT**; sent from redline: 0.0000 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0000; alice 0.0000; bob 0.0000; carol 0.0000; dave 0.0000;
Balances after (GNOT): redline 19.5136, alice 0.8329, bob 0.3630, carol 0.2078, dave 0.1672, author 3.0000. Finished 2026-12-13 02:22:57 (北京时间), height 225.

## demo.sh run 2026-12-13 02:23:45 (北京时间) on dev, steps: fund repo

- remote `127.0.0.1:26657`, height 248; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 0, dao 1, gate 1; balances (GNOT): redline 19.5136, alice 0.8329, bob 0.3630, carol 0.2078, dave 0.1672, author 3.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-13 02:23:52 | a. fund | redline | `send 0.9921 GNOT to alice` | OK  | `SoX1v7MiTMBLwLjCksC+OPktRGUydsRRJzMoao5uxgM=` | 251 | 934346 | 1314701 | 1315 | 0 | 0 |
| 2026-12-13 02:23:55 | a. fund | redline | `send 0.6370 GNOT to bob` | OK  | `3URzMB//uy2nS53acglvlNf2uXDqpY2Efyof/csk96w=` | 254 | 934346 | 1314701 | 1315 | 0 | 0 |
| 2026-12-13 02:23:57 | b. repo | alice | `v0.CreateRepo` | OK "g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42 | `HWtVu3br+XmyONfAY2cKwKXmLUNe67gSFcCje6oeC3w=` | 257 | 11810394 | 15453356 | 15454 | 7207 | 720700 |
| 2026-12-13 02:24:00 | b. repo | alice | `v0.Commit` | OK "5a170491bdeb06457a503555afb47271defa00d | `rtT6k++rH/P9WRHG6grIp6GxhGGVX4+jNEfAtvR2w2w=` | 260 | 15146125 | 19789819 | 19790 | 2422 | 242200 |
| 2026-12-13 02:24:03 | b. repo | alice | `v0.ProtectMain` | OK  | `xJ56pUcsVAQXQucFxeLpa7QxMHnaRA1ViUEuv9+cTf4=` | 263 | 7947776 | 10431978 | 10432 | 0 | 0 |
| 2026-12-13 02:24:05 | b. repo | alice | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: main of g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook2 is protected: it changes only by Merge (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:24:08 | b. repo | bob | `v0.Branch` | OK  | `VxcFwHkzhLxsSfBPOgl7dahsoSHCP1S7mhR6vwj1YrI=` | 266 | 9697894 | 12707132 | 12708 | 222 | 22200 |

**Stopped at 2026-12-13 02:24:08 (北京时间): STOP_AFTER_TX=6 reached (rehearsal of an interruption)**

## demo.sh run 2026-12-13 02:24:17 (北京时间) on dev, steps: fund repo

- remote `127.0.0.1:26657`, height 272; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 0, dao 1, gate 1; balances (GNOT): redline 17.8819, alice 0.8164, bob 0.9651, carol 0.2078, dave 0.1672, author 3.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 2026-12-13 02:24:24 | a. fund | redline | `send 1.0086 GNOT to alice` | OK  | `ZT0ZIRw29aJKCtp5SacVhQg+MXJr1WetcUnIeg90Fq0=` | 275 | 934356 | 1314714 | 1315 | 0 | 0 |
| 2026-12-13 02:24:27 | a. fund | redline | `send 0.0349 GNOT to bob` | OK  | `vFHURn9L/YzBDDFaz98RjhATz8rUZwpJLv2KIm+3cdo=` | 278 | 934336 | 1314688 | 1315 | 0 | 0 |
| 2026-12-13 02:24:29 | b. repo | alice | `v0.Patch` (simulated only, not broadcast, no fee) | refused as expected: `redline: main of g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook2 is protected: it changes only by Merge (create a branch and open a merge request)` | | | | | | | |
| 2026-12-13 02:24:32 | b. repo | bob | `v0.Patch` | OK "16bd203232bafc721bf188797d1a0641bd5a9d7 | `62rSqJDos3v9ZHQhtJeN33RvV+6xLUuu9uaF8RzxlJc=` | 282 | 16585659 | 21661213 | 21662 | 2384 | 238400 |
| 2026-12-13 02:24:35 | b. repo | bob | `v0.OpenMR` | OK 1 int | `v2acCqg0d6/ikfyD1IbwKxNLQPdEgnYOjlaLv8rHBsc=` | 285 | 17286401 | 22572178 | 22573 | 3049 | 304900 |
| 2026-12-13 02:24:38 | b. repo | alice | `v0.Review` | OK  | `NN5+TKlhEedQqo/c1JN72ttjz1yi+z2mz/ndOql/lZk=` | 288 | 9581470 | 12555781 | 12556 | 212 | 21200 |
| 2026-12-13 02:24:41 | b. repo | carol | `v0.Review` | OK  | `uv7c7C8Hny2rQwoXd7mFvZWv6SVVWtNNrHxXOxODIQY=` | 291 | 9590749 | 12567825 | 12568 | 177 | 17700 |
| 2026-12-13 02:24:43 | b. repo | alice | `v0.Merge` (simulated only, not broadcast, no fee) | refused as expected: `redline: cannot merge !1 yet: timelock: 13 more blocks (policy allof(timelock(20,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z))))` | | | | | | | |
| 2026-12-13 02:25:13 | b. repo | alice | `v0.Merge` | OK "812baaaaed6c2a1eb9741dc4c63f3f7aa27f8c6 | `LED0IUEo31q9KbA1po+rb+d6gdF1TAzMXvXLwdcFDHQ=` | 307 | 13356929 | 17463864 | 17464 | 775 | 77500 |
| 2026-12-13 02:25:16 | b. repo | alice | `v0.Sign` | OK "812baaaaed6c2a1eb9741dc4c63f3f7aa27f8c6 | `yh2LKgjidiKHJpHQIaKC8UhhKtkm323lpZW7gZAi474=` | 310 | 9603494 | 12584412 | 12585 | 209 | 20900 |
| 2026-12-13 02:25:17 | b. check | - | query | g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/handbook2 main at 812baaaa, version 2, !1 merged, protected yes | | | | | | | |

This run: 8 txs broadcast, 77873394 gas, fees 102038 ugnot, deposits 680600 ugnot: **0.7826 GNOT**; sent from redline: 1.0435 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0026; alice 0.1622; bob 0.5875; carol 0.0303; dave 0.0000;
Balances after (GNOT): redline 16.8358, alice 1.6628, bob 0.4125, carol 0.1776, dave 0.1672, author 3.0000. Finished 2026-12-13 02:25:19 (北京时间), height 312.

## demo.sh run 2026-12-13 02:25:31 (北京时间) on dev, steps: fund repo

- remote `127.0.0.1:26657`, height 318; deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`
- members alice `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j`, bob `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`, carol `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`, author (Adena) `g1nv4pwas6xd76u9sdxvkrw2mlhjdce77zs6cpg7`; non-member dave `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv`
- already done before this run: repo 1, dao 1, gate 1; balances (GNOT): redline 16.8358, alice 1.6628, bob 0.4125, carol 0.1776, dave 0.1672, author 3.0000

| time | step | signer | call | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|

This run: 0 txs broadcast, 0 gas, fees 0 ugnot, deposits 0 ugnot: **0.0000 GNOT**; sent from redline: 0.0000 GNOT.
Spent per signer (fees + deposits, GNOT): redline 0.0000; alice 0.0000; bob 0.0000; carol 0.0000; dave 0.0000;
Balances after (GNOT): redline 16.8358, alice 1.6628, bob 0.4125, carol 0.1776, dave 0.1672, author 3.0000. Finished 2026-12-13 02:25:37 (北京时间), height 321.
