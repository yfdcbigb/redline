# Redline demo log

> Timezone: every raw timestamp in this file is UTC+8 (China Standard Time, labelled 北京时间); subtract 8 hours for UTC. Block heights and tx hashes are timezone-independent.

Written by `scripts/onyx/demo.sh`. Times are 北京时间 (UTC+8).

## Run 2026-12-06 19:51:10 (北京时间) on dev

- remote `127.0.0.1:26657`, funder `devtest` = `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5`, start height 61
- timelock 40 blocks; gas wanted = simulated x 130%; gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte
- estimate before the run: 5.6113 GNOT of demo txs, 11.5000 GNOT transferred to the members
- expected rejections fail in simulation: no tx is broadcast, no hash, no fee

| # | time | who | func | args | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---:|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| | | | | | **0. throwaway member keys, funding, charterdao points at the repo** | | | | | | | |
| | 2026-12-06 19:51:12 | | | | _created throwaway key alice = g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz_ | | | | | | | |
| | 2026-12-06 19:51:13 | | | | _created throwaway key bob = g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy_ | | | | | | | |
| | 2026-12-06 19:51:14 | | | | _created throwaway key carol = g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q_ | | | | | | | |
| | 2026-12-06 19:51:15 | | | | _created throwaway key dave = g104ed8pvttqpj4plf4mrrlfydfcdquhz7t6wppf_ | | | | | | | |
| 1 | 2026-12-06 19:51:17 | devtest | send | 5000000ugnot → alice | OK | `dwmhFueOvgNoYyOGp838dLBKpiGfKvm1Wkr1PX0Lfrg=` | 67 | 1237914 | 1709327 | 1710 | 0 | 0 |
| 2 | 2026-12-06 19:51:19 | devtest | send | 3000000ugnot → bob | OK | `b1dA4NUzBEWRu56NAdEu2sEEl+CuTr0Gx2VApmkvxlA=` | 70 | 1237914 | 1709327 | 1710 | 0 | 0 |
| 3 | 2026-12-06 19:51:21 | devtest | send | 3000000ugnot → carol | OK | `uTmxdaa0m1hzeUVaiWcEGMUXfwZ7mKa0zssZlW6gBQE=` | 73 | 1237914 | 1709327 | 1710 | 0 | 0 |
| 4 | 2026-12-06 19:51:23 | devtest | send | 500000ugnot → dave | OK | `dF9tUAH28yRNmaFd26Iek6svJIVXe8v/BQLpVR3eouY=` | 76 | 1237890 | 1709296 | 1710 | 0 | 0 |
| 5 | 2026-12-06 19:51:25 | devtest | charterdao.SetCharter | g1z5k543nxtfsgmy60hqcpnp4…(48 B) | OK | `ftGBdztGtgBc2MeESjDjc8lcgozBFh86Ic8pbdz0KWg=` | 79 | 1935127 | 2615548 | 2616 | 10 | 1000 |
| | | | | | **1. create, first version, signatures, a DAO vote** | | | | | | | |
| 6 | 2026-12-06 19:51:27 | alice | CreateRepo | charter, allof:timelock:40:nofm:2:…(147 B) | OK → "g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz/charter" string | `ZH4AkitBTqJUl5NpyTjLWTaYRGZlij6+8bAljQdVj4U=` | 83 | 11645144 | 15238531 | 15239 | 7493 | 749300 |
| 7 | 2026-12-06 19:51:30 | alice | Commit (push) | main: v1: charter of the Lanter…(38 B) | OK → "fceb366ab5be2bcfe091ca5e0680a07653bc0877233a9ffae52ed2c9aeefd128" string | `sr/uZ5uPxXXS1xICo5gSINaKKOmttRysBUj+Eo2Uaqw=` | 87 | 31051594 | 40466916 | 40467 | 11642 | 1164200 |
| 8 | 2026-12-06 19:51:33 | alice | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "fceb366ab5be2bcfe091ca5e0680a07653bc0877233a9ffae52ed2c9aeefd128" string | `JvgneBI2aew9MFPDkArDm175hAi+8VJw/gJCCGWhzMI=` | 91 | 9591157 | 12568374 | 12569 | 207 | 20700 |
| 9 | 2026-12-06 19:51:35 | bob | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "fceb366ab5be2bcfe091ca5e0680a07653bc0877233a9ffae52ed2c9aeefd128" string | `n1bPlBoWgIN6CmaDF5iqi9bKs4pGfEmSv2G7pOcDe3U=` | 95 | 9597777 | 12576980 | 12577 | 201 | 20100 |
| 10 | 2026-12-06 19:51:38 | carol | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "fceb366ab5be2bcfe091ca5e0680a07653bc0877233a9ffae52ed2c9aeefd128" string | `yKwSOxpL+8hrqBxaxA5IpcdLqcx97OKh7wNH57bzRnU=` | 99 | 9605332 | 12586801 | 12587 | 201 | 20100 |
| 11 | 2026-12-06 19:51:40 | alice | charterdao.Propose | Buy a cider press for the…(40 B) | OK → 1 int | `OVOSg5XUWIkwtxawZg6rMQJyaU+Z5TRcfaD5/htFdO0=` | 103 | 7517356 | 9872432 | 9873 | 2022 | 202200 |
| 12 | 2026-12-06 19:51:42 | bob | charterdao.Vote | 1, true | OK | `/8DycqzEsTEDcTD4nDyr6EKTWAET2I49li8k1ngy1QU=` | 107 | 7829037 | 10277592 | 10278 | 656 | 65600 |
| 13 | 2026-12-06 19:51:45 | carol | charterdao.Vote | 1, true | OK | `eFpwlZA3tJ80NhV4r53+oRuSX4GvPiuOQfQzyJEdEPY=` | 111 | 7930868 | 10409985 | 10410 | 325 | 32500 |
| 14 | 2026-12-06 19:51:46 | dave | charterdao.Vote | 1, true | expected reject: charterdao: g104ed8pvttqpj4plf4mrrlfydfcdquhz7t6wppf has not signed the charter (head fceb366a) |  |  |  |  |  |  |  |
| | | | | | **2. owner amendment: 11 new lines in Article 9 (push picks Patch)** | | | | | | | |
| 15 | 2026-12-06 19:51:49 | alice | Patch (push) | main: v2: add the repair café …(43 B) | OK → "9568bdadf4030b2de6bf35d68f531880cc535942273b83058089d9d8aa9aa077" string | `p7YNS8yQPFJ6GdA4aNu5l5U+RmOxUekcNy/mstPcf+Q=` | 116 | 17604513 | 23039680 | 23040 | 2389 | 238900 |
| 16 | 2026-12-06 19:51:50 | alice | charterdao.Propose | Open the repair café in …(30 B) | expected reject: charterdao: g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz signed v1 (fceb366a) but the charter head is now v2 (9568bdad); review the redline and sign again |  |  |  |  |  |  |  |
| 17 | 2026-12-06 19:51:53 | alice | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "9568bdadf4030b2de6bf35d68f531880cc535942273b83058089d9d8aa9aa077" string | `ATCyDPubuoo7IzBm1o0db/L+qHaagmaXZD54dyzia7Y=` | 121 | 9300224 | 12190161 | 12191 | 0 | 0 |
| 18 | 2026-12-06 19:51:55 | alice | charterdao.Propose | Open the repair café in …(30 B) | OK → 2 int | `+HfWobNrDID2c3SAKBQtRJEgMZiBeS2fkZgMbZ1zgYc=` | 125 | 7714200 | 10128317 | 10129 | 1694 | 169400 |
| 19 | 2026-12-06 19:51:56 | bob | charterdao.Vote | 2, true | expected reject: charterdao: g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy signed v1 (fceb366a) but the charter head is now v2 (9568bdad); review the redline and sign again |  |  |  |  |  |  |  |
| 20 | 2026-12-06 19:51:59 | bob | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "9568bdadf4030b2de6bf35d68f531880cc535942273b83058089d9d8aa9aa077" string | `JxfhxtDbrMpywCkaQQ0Al+vgz3u79UbO4int+pQ7fFA=` | 130 | 9640217 | 12632152 | 12633 | 1 | 100 |
| 21 | 2026-12-06 19:52:01 | bob | charterdao.Vote | 2, true | OK | `MVjiSJyJW/gQFfGpqDJFiTHj9K34LjoooIqXwJJV/7s=` | 134 | 7847107 | 10301083 | 10302 | 656 | 65600 |
| | | | | | **3. two branches and a conflicting change on main** | | | | | | | |
| 22 | 2026-12-06 19:52:04 | carol | Branch | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main, carol/fees | OK | `nmmvoVdUGwkAG2Jp2+ZlAtlS0MoMeyyjFNoZJRoSRFM=` | 138 | 9672511 | 12674134 | 12675 | 214 | 21400 |
| 23 | 2026-12-06 19:52:06 | carol | Patch (push) | carol/fees: carol: lower the contribu…(42 B) | OK → "98e6d713a77575c14d821e8bc10fe6b33dae288747f6a6d189ef48cc592e5c58" string | `VVALQ1eyHxI6uAt1rrfnKhTWycuIScUnqu6jCX9q1MU=` | 142 | 15560419 | 20328401 | 20329 | 1731 | 173100 |
| 24 | 2026-12-06 19:52:09 | bob | Branch | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main, bob/quorum | OK | `25KD05mxCVH76T4FB13oQD2pFLaOlB6dqSQpNRZazzM=` | 146 | 9683938 | 12688989 | 12689 | 214 | 21400 |
| 25 | 2026-12-06 19:52:12 | bob | Patch (push) | bob/quorum: bob: quorum one quarter | OK → "1cc8e9c25682c2f1dd3193194a813d94200b051db7dd450aeb86bda4d6dd3fe7" string | `2192/eB7nQMM6vK4KpotvXmjySNoHdDoshtWefG71Go=` | 150 | 17620096 | 22944770 | 22945 | 2377 | 237700 |
| 26 | 2026-12-06 19:52:15 | alice | Patch (push) | main: v3: quorum two fifths | OK → "216968c49423acda7518dae1cdc1f210fa84e6e8b8f1e5a757c900a1483501e5" string | `mG5wfy0+oI7b1U1ItUxP4T4vqp8UbsI5tXUhY5SafYs=` | 154 | 17760114 | 23169872 | 23170 | 2088 | 208800 |
| | | | | | **4. merge requests under allof(timelock 40 blocks, 2 of 3 reviewers)** | | | | | | | |
| 27 | 2026-12-06 19:52:17 | carol | OpenMR | g1z5k543nxtfsgmy60hqcpnp4…(48 B), carol/fees, main, Lower the annual contribu…(42 B) | OK → 1 int | `8x6T8mNmBZOrmNuWamiH026M1rhGpOr93Grvc1IhAXo=` | 158 | 32778583 | 42712014 | 42713 | 3138 | 313800 |
| 28 | 2026-12-06 19:52:20 | bob | OpenMR | g1z5k543nxtfsgmy60hqcpnp4…(48 B), bob/quorum, main, Quorum of one quarter | OK → 2 int | `EAllr3Tgr4AyFZRooK4YZuHkJVvL5gYjBcbnrTpTSP0=` | 162 | 22842814 | 29795515 | 29796 | 2934 | 293400 |
| 29 | 2026-12-06 19:52:21 | carol | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1, true, fine by me | expected reject: redline: authors cannot review their own merge request |  |  |  |  |  |  |  |
| 30 | 2026-12-06 19:52:22 | dave | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1, true, drive-by | expected reject: redline: g104ed8pvttqpj4plf4mrrlfydfcdquhz7t6wppf is not a reviewer under policy allof(timelock(40,2-of-3(g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz,g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy,g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q))) |  |  |  |  |  |  |  |
| 31 | 2026-12-06 19:52:25 | bob | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1, true, affordable for students | OK | `QxLdaZlt4bxSEHRqJJTWiLbC6YaTAZwEogqLutDblUk=` | 168 | 8076346 | 10599119 | 10600 | 206 | 20600 |
| 32 | 2026-12-06 19:52:27 | alice | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1, true, approved by the stewards | OK | `2yNzV74TCN392MIacFPCSqmz7rAPGdtmFlGWut/Zz5Q=` | 172 | 8082834 | 10607554 | 10608 | 194 | 19400 |
| | 2026-12-06 19:52:28 | | | | _!1 has 2 of 2 approvals at height 173; its timelock opens at block 198_ | | | | | | | |
| 33 | 2026-12-06 19:52:29 | alice | Merge | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1 | expected reject: redline: cannot merge !1 yet: timelock: 24 more blocks (policy allof(timelock(40,2-of-3(g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz,g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy,g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q)))) |  |  |  |  |  |  |  |
| | 2026-12-06 19:52:30 | | | | _!1: waiting for block 198 (height now 175), polling /status_ | | | | | | | |
| | 2026-12-06 19:52:56 | | | | _!1: height 200 reached after 27s, the timelock is open_ | | | | | | | |
| 34 | 2026-12-06 19:52:59 | alice | Merge | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 1 | OK → "d3b10feb714b0bdadd84d68ed0231ecf52f61fb68408068f5731af32d2ffffbd" string | `rJiaozSnwQxk2BwVO86kedO7fukIX+4ZBgQ9ZDUiD/A=` | 202 | 21069511 | 27552365 | 27553 | 1272 | 127200 |
| 35 | 2026-12-06 19:53:00 | carol | charterdao.Vote | 2, false | expected reject: charterdao: g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q signed v1 (fceb366a) but the charter head is now v4 (d3b10feb); review the redline and sign again |  |  |  |  |  |  |  |
| 36 | 2026-12-06 19:53:03 | carol | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "d3b10feb714b0bdadd84d68ed0231ecf52f61fb68408068f5731af32d2ffffbd" string | `U78M11RRdGa4MEzXEXlwMn4vNs2SUx6QbnHzpmjZ//c=` | 207 | 9636160 | 12626878 | 12627 | 2 | 200 |
| 37 | 2026-12-06 19:53:05 | carol | charterdao.Vote | 2, false | OK | `SbpH00GdV8hwp/eXXnD1D1Op4ZPEVPPnI8FHsfTmsh4=` | 211 | 7962875 | 10451594 | 10452 | 324 | 32400 |
| | | | | | **5. the conflict: refresh after main moved, resolve the region, review, merge** | | | | | | | |
| 38 | 2026-12-06 19:53:06 | bob | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2, true, x | expected reject: redline: merge request !2 is stale (target main moved to d3b10feb); call Refresh |  |  |  |  |  |  |  |
| 39 | 2026-12-06 19:53:09 | bob | Refresh | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2 | OK → true bool | `RiIHClsRiAXCXfFDgWjABuXXV07bAQ4eX8yh3uojX9g=` | 216 | 34282378 | 44666961 | 44667 | 18 | 1800 |
| 40 | 2026-12-06 19:53:12 | bob | ResolveRegion | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2, CHARTER.md, 2.3 A member who has not …(2769 B) | OK | `0ZE55miO1PPnHt48O0X6GcmVePj3ObW/j4gVe30m1zY=` | 220 | 33420872 | 43547003 | 43548 | -131 | 0 |
| 41 | 2026-12-06 19:53:14 | alice | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2, true, three tenths is the compr…(30 B) | OK | `CQj0JPgPKDe1ZnplswSuKRPEru/y5qty6br7N0ROncM=` | 224 | 9545052 | 12508437 | 12509 | 207 | 20700 |
| 42 | 2026-12-06 19:53:17 | carol | Review | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2, true, agreed | OK | `EYnl60Hp4UurjjXCeNQcf2OE8npyJ0uqN7obk30/lHc=` | 228 | 9553983 | 12520047 | 12521 | 176 | 17600 |
| 43 | 2026-12-06 19:53:18 | alice | Merge | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2 | expected reject: redline: cannot merge !2 yet: timelock: 30 more blocks (policy allof(timelock(40,2-of-3(g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz,g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy,g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q)))) |  |  |  |  |  |  |  |
| | 2026-12-06 19:53:18 | | | | _!2: waiting for block 260 (height now 231), polling /status_ | | | | | | | |
| | 2026-12-06 19:53:52 | | | | _!2: height 261 reached after 34s, the timelock is open_ | | | | | | | |
| 44 | 2026-12-06 19:53:55 | alice | Merge | g1z5k543nxtfsgmy60hqcpnp4…(48 B), 2 | OK → "f28b87f1612b68bc89fdf63e7b152508a280aadf826ad0af4a5755f66b6edf3c" string | `IWdP+xBptKGkqC9RcuBtIABlF87WY+id4ng0ohK/GMA=` | 264 | 17869028 | 23305536 | 23306 | 2187 | 218700 |
| 45 | 2026-12-06 19:53:57 | alice | Sign | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main | OK → "f28b87f1612b68bc89fdf63e7b152508a280aadf826ad0af4a5755f66b6edf3c" string | `8hvqIVh7YiIluo0SdlbnhA+KTlRO7qdmM3jWK1AZ9O0=` | 268 | 9664385 | 12663570 | 12664 | 1 | 100 |
| | | | | | **6. leave one open MR for the list page** | | | | | | | |
| 46 | 2026-12-06 19:53:59 | carol | Branch | g1z5k543nxtfsgmy60hqcpnp4…(48 B), main, carol/pantry | OK | `TLgM+roIv7ySMczE3WiV+cBVDcaqsFm/hmMSEWiA0Do=` | 272 | 9717405 | 12732496 | 12733 | 216 | 21600 |
| 47 | 2026-12-06 19:54:02 | carol | Patch (push) | carol/pantry: carol: pantry twice a week | OK → "ddaac05ad59101f08206fc1d5edd76b48a4be907b3ab92db887e6a08e3d2dbc6" string | `s62hGAnyA1CXQjbd9wSAaBKiMd475049rQx45BXc/Bg=` | 276 | 17149189 | 22491989 | 22492 | 2611 | 261100 |
| 48 | 2026-12-06 19:54:05 | carol | OpenMR | g1z5k543nxtfsgmy60hqcpnp4…(48 B), carol/pantry, main, Pantry deliveries twice a…(30 B) | OK → 3 int | `5/3eHerjCVlmKQZhrIGwF40BcPvVVU0M8QKLty2rmfQ=` | 280 | 19179754 | 25033537 | 25034 | 2718 | 271800 |

**Summary** (finished 2026-12-06 19:54:05 北京时间, height 281): 48 steps, 39 OK, 9 expected rejections, 0 surprises. Broadcast txs used 494889532 gas, paid 647382 ugnot in fees and 5032500 ugnot in storage deposits (50194 B), total 5.6799 GNOT.

| account | address | paid (fees + deposits, GNOT) | balance now (GNOT) |
|---|---|---:|---:|
| devtest (funder) | `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5` | 0.0105 | 9999966.8348 |
| alice | `g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz` | 3.3729 | 1.6271 |
| bob | `g1qqet7ssufurd5un7pf3llz46pmmymugywgnsuy` | 0.9363 | 2.0768 |
| carol | `g1q9h6xlw66vnw4u4xj8fcz6knfwwlf753xnpp6q` | 1.3602 | 1.6398 |
| dave | `g104ed8pvttqpj4plf4mrrlfydfcdquhz7t6wppf` | 0.0000 | 0.5000 |

Repo `g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz/charter`; pages: `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz/charter`, `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1z5k543nxtfsgmy60hqcpnp4qsmp7nu2k6qqmtz/charter/-/mrs`, charterdao `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao:`.
