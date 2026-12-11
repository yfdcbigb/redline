# Redline demo log

> Timezone: every raw timestamp in this file is UTC+8 (China Standard Time, labelled 北京时间); subtract 8 hours for UTC. Block heights and tx hashes are timezone-independent.

Written by `scripts/onyx/demo.sh`. Times are 北京时间 (UTC+8).

## Run 2026-12-06 20:07:09 (北京时间) on onyx-1

- remote `https://rpc.onyx.testnets.gno.land:443`, funder `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, start height 1665670
- timelock 40 blocks; gas wanted = simulated x 130%; gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte
- estimate before the run: 5.6694 GNOT of demo txs, 11.5000 GNOT transferred to the members
- expected rejections fail in simulation: no tx is broadcast, no hash, no fee

| # | time | who | func | args | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---:|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| | | | | | **0. throwaway member keys, funding, charterdao points at the repo** | | | | | | | |
| | 2026-12-06 20:07:11 | | | | _created throwaway key alice = g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j_ | | | | | | | |
| | 2026-12-06 20:07:12 | | | | _created throwaway key bob = g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s_ | | | | | | | |
| | 2026-12-06 20:07:13 | | | | _created throwaway key carol = g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z_ | | | | | | | |
| | 2026-12-06 20:07:14 | | | | _created throwaway key dave = g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv_ | | | | | | | |
| 1 | 2026-12-06 20:07:21 | redline | send | 5000000ugnot → alice | OK | `+ELEUzo13gNq7bYIyd1CJsWRTLwtMmbIyFMVTy4Q9Rk=` | 1665674 | 1238052 | 1709506 | 1710 | 0 | 0 |
| 2 | 2026-12-06 20:07:27 | redline | send | 3000000ugnot → bob | OK | `tu09BlMAy5FRXJIOYgqIh4nhQv8RPhWJgpOtUJO1TQQ=` | 1665676 | 1238052 | 1709506 | 1710 | 0 | 0 |
| 3 | 2026-12-06 20:07:34 | redline | send | 3000000ugnot → carol | OK | `okyVa/OssjkvTmzbpGbtP8jZFhH94YpqusA0ypxq/sY=` | 1665678 | 1238052 | 1709506 | 1710 | 0 | 0 |
| 4 | 2026-12-06 20:07:41 | redline | send | 500000ugnot → dave | OK | `Cs+ZOf2oa6CLLgJqA2akzdL7bkhvgqx3nndRTxe/Ups=` | 1665680 | 1238028 | 1709475 | 1710 | 0 | 0 |
| 5 | 2026-12-06 20:07:49 | redline | charterdao.SetCharter | g1u59fdzszzlkf5put245euvd…(48 B) | OK | `RA6cD3I8FO9Yp+mb47k2gfA4XqECMVgN3q5IGUbOtR0=` | 1665681 | 1935251 | 2615709 | 2616 | 10 | 1000 |
| | | | | | **1. create, first version, signatures, a DAO vote** | | | | | | | |
| 6 | 2026-12-06 20:07:55 | alice | CreateRepo | charter, allof:timelock:40:nofm:2:…(147 B) | OK → "g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter" string | `RYqJIlli78pXAG1tVvzmkiJN6nifd1I882CtH6J/OCg=` | 1665683 | 11655365 | 15251818 | 15252 | 7495 | 749500 |
| 7 | 2026-12-06 20:08:02 | alice | Commit (push) | main: v1: charter of the Lanter…(38 B) | OK → "0c6066b1bc1be94acdfe6abe7f295e3162b0bc06f03c0bd248141c124c3a69e2" string | `DrT7YeQ0AaOvoDCLZRgBxnBubDvoo3/X3RgDMI+4hCY=` | 1665685 | 31114157 | 40548248 | 40549 | 11644 | 1164400 |
| 8 | 2026-12-06 20:08:10 | alice | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "0c6066b1bc1be94acdfe6abe7f295e3162b0bc06f03c0bd248141c124c3a69e2" string | `2eXrtdle8Pw63q+t1endbLvY/4WQzPtnGjUBvpRsUGY=` | 1665686 | 9634730 | 12625019 | 12626 | 209 | 20900 |
| 9 | 2026-12-06 20:08:16 | bob | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "0c6066b1bc1be94acdfe6abe7f295e3162b0bc06f03c0bd248141c124c3a69e2" string | `Ig4YtSxDqMh5/JC3XvyP+kcELqIpoHRzCOHAMRuP+no=` | 1665688 | 9641424 | 12633721 | 12634 | 203 | 20300 |
| 10 | 2026-12-06 20:08:23 | carol | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "0c6066b1bc1be94acdfe6abe7f295e3162b0bc06f03c0bd248141c124c3a69e2" string | `G67G9bgKlaVWJxZXQ1vFacoQWcKMTVABVdO3xv2tDqQ=` | 1665690 | 9649053 | 12643638 | 12644 | 203 | 20300 |
| 11 | 2026-12-06 20:08:30 | alice | charterdao.Propose | Buy a cider press for the…(40 B) | OK → 1 int | `BD5qqxisUkVYHrJoUgTpmknRgeC0tA76F51RSObmFLE=` | 1665692 | 7567610 | 9937763 | 9938 | 2022 | 202200 |
| 12 | 2026-12-06 20:08:37 | bob | charterdao.Vote | 1, true | OK | `GeU/hyE1pWIiczlo4m54at7CBsyP9bKDKqiCbJ8pMSU=` | 1665694 | 7879291 | 10342922 | 10343 | 656 | 65600 |
| 13 | 2026-12-06 20:08:44 | carol | charterdao.Vote | 1, true | OK | `MR2llZF69TpD+/c+CrnKJO8C+224hjIL5Kwgtho1qfo=` | 1665696 | 7981122 | 10475315 | 10476 | 325 | 32500 |
| 14 | 2026-12-06 20:08:46 | dave | charterdao.Vote | 1, true | expected reject: charterdao: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv has not signed the charter (head 0c6066b1) |  |  |  |  |  |  |  |
| | | | | | **2. owner amendment: 11 new lines in Article 9 (push picks Patch)** | | | | | | | |
| 15 | 2026-12-06 20:08:55 | alice | Patch (push) | main: v2: add the repair café …(43 B) | OK → "1dbd7251181b6b56c5cd8e5c3d7b2c792a9be7a13044f1452e0f549d39b2d191" string | `uxgqbXt5b1SiE8wXEONcaeRNBBQMfWtR8GTI2zFeQ2A=` | 1665698 | 17633442 | 23023331 | 23024 | 2674 | 267400 |
| 16 | 2026-12-06 20:08:57 | alice | charterdao.Propose | Open the repair café in …(30 B) | expected reject: charterdao: g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j signed v1 (0c6066b1) but the charter head is now v2 (1dbd7251); review the redline and sign again |  |  |  |  |  |  |  |
| 17 | 2026-12-06 20:09:06 | alice | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "1dbd7251181b6b56c5cd8e5c3d7b2c792a9be7a13044f1452e0f549d39b2d191" string | `p0iUlcU42K5LaiN4/b6EbvpQiUPKPv7pi6f0cL9NAd8=` | 1665701 | 9302009 | 12192481 | 12193 | 0 | 0 |
| 18 | 2026-12-06 20:09:13 | alice | charterdao.Propose | Open the repair café in …(30 B) | OK → 2 int | `LxrO3wOriXCr9dBQnaYSKAxXn3qC/UEgslaoean0YJM=` | 1665703 | 7764454 | 10193647 | 10194 | 1694 | 169400 |
| 19 | 2026-12-06 20:09:14 | bob | charterdao.Vote | 2, true | expected reject: charterdao: g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s signed v1 (0c6066b1) but the charter head is now v2 (1dbd7251); review the redline and sign again |  |  |  |  |  |  |  |
| 20 | 2026-12-06 20:09:20 | bob | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "1dbd7251181b6b56c5cd8e5c3d7b2c792a9be7a13044f1452e0f549d39b2d191" string | `h/Vurcby8jpP1RzRX6S9HLMqtnnfITqjZEcmdEX6rdA=` | 1665704 | 9302009 | 12192481 | 12193 | 0 | 0 |
| 21 | 2026-12-06 20:09:27 | bob | charterdao.Vote | 2, true | OK | `I3XnubPfsg3/etUb/SjaL4OcOCtPU0JSL/tS6RXb+F8=` | 1665706 | 7889023 | 10355573 | 10356 | 656 | 65600 |
| | | | | | **3. two branches and a conflicting change on main** | | | | | | | |
| 22 | 2026-12-06 20:09:34 | carol | Branch | g1u59fdzszzlkf5put245euvd…(48 B), main, carol/fees | OK | `CyLrWeE8eCpIUjUY+VanII+XmtCx93ENinFWIp53bb0=` | 1665708 | 9669155 | 12669771 | 12670 | 215 | 21500 |
| 23 | 2026-12-06 20:09:41 | carol | Patch (push) | carol/fees: carol: lower the contribu…(42 B) | OK → "16efe15fade00e51eb4dd0b04d83c4a6a423a9115c5311339024531527e5f19e" string | `Hv5pUDkhll7q1aPcWLNPircquS5axKINHhENB2ooQkY=` | 1665710 | 15476087 | 20333391 | 20334 | 2015 | 201500 |
| 24 | 2026-12-06 20:09:47 | bob | Branch | g1u59fdzszzlkf5put245euvd…(48 B), main, bob/quorum | OK | `vxwN8XZz94/koAl5UCXbTvcWPtdmpYr7nNCdRZaAbZI=` | 1665712 | 9682801 | 12687511 | 12688 | 215 | 21500 |
| 25 | 2026-12-06 20:09:54 | bob | Patch (push) | bob/quorum: bob: quorum one quarter | OK → "5f067859018c35d8b85b4c156bd93c9c617bed0d78176b363fa59551801aebc3" string | `8xnOBAGnIqO/slqCHw+WqZrsfCfqhWSV72KIMCDeoHA=` | 1665714 | 17775874 | 23196901 | 23197 | 2095 | 209500 |
| 26 | 2026-12-06 20:10:01 | alice | Patch (push) | main: v3: quorum two fifths | OK → "bd1269a2488e328b9820f9428aab9c552cf787f889cde07a69dcef19df1f5327" string | `AIePd70TveWPxSyLtqnVV46gCBLXfR8O4CMRXlsgcMk=` | 1665716 | 17728102 | 23092327 | 23093 | 2084 | 208400 |
| | | | | | **4. merge requests under allof(timelock 40 blocks, 2 of 3 reviewers)** | | | | | | | |
| 27 | 2026-12-06 20:10:08 | carol | OpenMR | g1u59fdzszzlkf5put245euvd…(48 B), carol/fees, main, Lower the annual contribu…(42 B) | OK → 1 int | `eUOqJH8FMOJAfUrXelhFu40kOVtMX1CLyaBvHWG9l7I=` | 1665718 | 32863755 | 42822738 | 42823 | 3138 | 313800 |
| 28 | 2026-12-06 20:10:19 | bob | OpenMR | g1u59fdzszzlkf5put245euvd…(48 B), bob/quorum, main, Quorum of one quarter | OK → 2 int | `MHLL7JwYgSAYl/aicYeRUs3Iuhebp0g9b3hX8wpn8/E=` | 1665720 | 22924966 | 29902312 | 29903 | 2934 | 293400 |
| 29 | 2026-12-06 20:10:21 | carol | Review | g1u59fdzszzlkf5put245euvd…(48 B), 1, true, fine by me | expected reject: redline: authors cannot review their own merge request |  |  |  |  |  |  |  |
| 30 | 2026-12-06 20:10:23 | dave | Review | g1u59fdzszzlkf5put245euvd…(48 B), 1, true, drive-by | expected reject: redline: g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv is not a reviewer under policy allof(timelock(40,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z))) |  |  |  |  |  |  |  |
| 31 | 2026-12-06 20:10:28 | bob | Review | g1u59fdzszzlkf5put245euvd…(48 B), 1, true, affordable for students | OK | `xzbg2eJMu/LaaFEYrQi5k1lB4+DboDkIxSVmfRFmc7g=` | 1665722 | 8106583 | 10638427 | 10639 | 207 | 20700 |
| 32 | 2026-12-06 20:10:34 | alice | Review | g1u59fdzszzlkf5put245euvd…(48 B), 1, true, approved by the stewards | OK | `M7sHty4N++1sI1LtaOENkl1nI0TAA0mF11Ia7lZ4XZw=` | 1665724 | 8113109 | 10646911 | 10647 | 195 | 19500 |
| | 2026-12-06 20:10:36 | | | | _!1 has 2 of 2 approvals at height 1665724; its timelock opens at block 1665758_ | | | | | | | |
| 33 | 2026-12-06 20:10:38 | alice | Merge | g1u59fdzszzlkf5put245euvd…(48 B), 1 | expected reject: redline: cannot merge !1 yet: timelock: 33 more blocks (policy allof(timelock(40,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z)))) |  |  |  |  |  |  |  |
| | 2026-12-06 20:10:39 | | | | _!1: waiting for block 1665758 (height now 1665725), polling /status_ | | | | | | | |
| | 2026-12-06 20:12:33 | | | | _!1: height 1665758 reached after 114s, the timelock is open_ | | | | | | | |
| 34 | 2026-12-06 20:12:40 | alice | Merge | g1u59fdzszzlkf5put245euvd…(48 B), 1 | OK → "3d8a23b365a501c3e70a5ff77656a346bff11f076dd6bd1baa721e98abf56a07" string | `/2b4KtQBXaDRcGB9ShG1A0QgAbCh8GdLkFBoMQArlBs=` | 1665760 | 21205299 | 27634458 | 27635 | 986 | 98600 |
| 35 | 2026-12-06 20:12:42 | carol | charterdao.Vote | 2, false | expected reject: charterdao: g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z signed v1 (0c6066b1) but the charter head is now v4 (3d8a23b3); review the redline and sign again |  |  |  |  |  |  |  |
| 36 | 2026-12-06 20:12:50 | carol | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "3d8a23b365a501c3e70a5ff77656a346bff11f076dd6bd1baa721e98abf56a07" string | `3LFPrYX7G529/lPDGR3d/cHh+MwlTJikj1UKef3tMTI=` | 1665763 | 9700601 | 12710651 | 12711 | 1 | 100 |
| 37 | 2026-12-06 20:12:58 | carol | charterdao.Vote | 2, false | OK | `oaB8Aj+ffY4Ura8SK7UY3XxMM/+tHQwATxUUEBH07Ns=` | 1665765 | 8004811 | 10506111 | 10507 | 324 | 32400 |
| | | | | | **5. the conflict: refresh after main moved, resolve the region, review, merge** | | | | | | | |
| 38 | 2026-12-06 20:13:00 | bob | Review | g1u59fdzszzlkf5put245euvd…(48 B), 2, true, x | expected reject: redline: merge request !2 is stale (target main moved to 3d8a23b3); call Refresh |  |  |  |  |  |  |  |
| 39 | 2026-12-06 20:13:14 | bob | Refresh | g1u59fdzszzlkf5put245euvd…(48 B), 2 | OK → true bool | `N4u+CcEZ79zDuDiYN4aEj+uWu5B3RsojTiSSUNpfeOw=` | 1665767 | 34344391 | 44747578 | 44748 | 18 | 1800 |
| 40 | 2026-12-06 20:13:22 | bob | ResolveRegion | g1u59fdzszzlkf5put245euvd…(48 B), 2, CHARTER.md, 2.3 A member who has not …(2769 B) | OK | `G5jBCxCGzimBCzaI1yraTH4/v5hb8t6E9LW1zrYHhB8=` | 1665768 | 33471028 | 43612206 | 43613 | -131 | 0 |
| 41 | 2026-12-06 20:13:32 | alice | Review | g1u59fdzszzlkf5put245euvd…(48 B), 2, true, three tenths is the compr…(30 B) | OK | `YJ6B25A8q0OiqovGkaqyr6yaJDAZozMkaoo7q0kwnGo=` | 1665771 | 9575289 | 12547745 | 12548 | 208 | 20800 |
| 42 | 2026-12-06 20:13:42 | carol | Review | g1u59fdzszzlkf5put245euvd…(48 B), 2, true, agreed | OK | `vR1vKcOMrE+tCFyGUi1CgVYe8/N5M85zX0rmygFofUQ=` | 1665774 | 9584257 | 12559404 | 12560 | 177 | 17700 |
| 43 | 2026-12-06 20:13:45 | alice | Merge | g1u59fdzszzlkf5put245euvd…(48 B), 2 | expected reject: redline: cannot merge !2 yet: timelock: 34 more blocks (policy allof(timelock(40,2-of-3(g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j,g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s,g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z)))) |  |  |  |  |  |  |  |
| | 2026-12-06 20:13:46 | | | | _!2: waiting for block 1665808 (height now 1665775), polling /status_ | | | | | | | |
| | 2026-12-06 20:15:43 | | | | _!2: height 1665808 reached after 117s, the timelock is open_ | | | | | | | |
| 44 | 2026-12-06 20:15:51 | alice | Merge | g1u59fdzszzlkf5put245euvd…(48 B), 2 | OK → "a88ee8897d4d04a76f5a37c6da4b752b4900a86b41b0c5ef97061a0d9439204d" string | `MLcRcoFnL4YdCJmfB5ao7pJX/BP9k1alFpL4utmcMlA=` | 1665811 | 18085613 | 23594264 | 23595 | 2193 | 219300 |
| 45 | 2026-12-06 20:15:57 | alice | Sign | g1u59fdzszzlkf5put245euvd…(48 B), main | OK → "a88ee8897d4d04a76f5a37c6da4b752b4900a86b41b0c5ef97061a0d9439204d" string | `h/QKlnf16eY6syKGMQy2FUGl92HPKUUcWzXnzrmnzhQ=` | 1665813 | 9356573 | 12263414 | 12264 | 0 | 0 |
| | | | | | **6. leave one open MR for the list page** | | | | | | | |
| 46 | 2026-12-06 20:16:04 | carol | Branch | g1u59fdzszzlkf5put245euvd…(48 B), main, carol/pantry | OK | `ODEXWL0ZPXsd9yCXnJQqkJTTvuu5w/V2VcAztpvA8go=` | 1665815 | 9744570 | 12767811 | 12768 | 217 | 21700 |
| 47 | 2026-12-06 20:16:11 | carol | Patch (push) | carol/pantry: carol: pantry twice a week | OK → "b8c1ceb5e1c47d3b0a24303da254848e4f0d9a040bb6f30b1d080b98fd499ffa" string | `4Kgw3fEA9cgXrNf0DpF2jRokEIcpcJCeKuuJHbdsAQE=` | 1665817 | 17039201 | 22290520 | 22291 | 2323 | 232300 |
| 48 | 2026-12-06 20:16:22 | carol | OpenMR | g1u59fdzszzlkf5put245euvd…(48 B), carol/pantry, main, Pantry deliveries twice a…(30 B) | OK → 3 int | `wyjLHW/kE64dQXIarL91luMM3nZ1pt263Gf62GY7buw=` | 1665819 | 19066306 | 24886054 | 24887 | 2718 | 271800 |

**Summary** (finished 2026-12-06 20:16:22 北京时间, height 1665819): 48 steps, 39 OK, 9 expected rejections, 0 surprises. Broadcast txs used 495419495 gas, paid 647999 ugnot in fees and 5005400 ugnot in storage deposits (49923 B), total 5.6534 GNOT.

| account | address | paid (fees + deposits, GNOT) | balance now (GNOT) |
|---|---|---:|---:|
| redline (funder) | `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt` | 0.0105 | 238.0948 |
| alice | `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j` | 3.3740 | 1.6260 |
| bob | `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s` | 0.9087 | 2.1044 |
| carol | `g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z` | 1.3603 | 1.6397 |
| dave | `g160fxg4wfhxfxesw3jzhcq8qspg62ynu3n6kduv` | 0.0000 | 0.5000 |

Repo `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter`; pages: `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter`, `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j/charter/-/mrs`, charterdao `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao:`.

## Try-it verification

Run 2026-12-06 21:43:34–21:44:37 (北京时间) on onyx-1, `https://rpc.onyx.testnets.gno.land:443`, heights 1667233–1667248.
The README section "Try it on onyx-1" was executed as written, in order: its code block was extracted from the README and
run by bash, with the `gnokey add` line skipped, `ME`/`FRIEND` set to the existing throwaway demo keys bob
(`g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s`) and carol (`g1hfhfm0znqpjaj2cqxx3ksmnkwn3vtr7hx8726z`), and a gnokey wrapper
that maps the key names `me`/`friend` to them and supplies the demo keybase password on stdin (never printed or logged).
Every call goes through the README's `rl` helper: simulated first, then broadcast with gas wanted = simulated gas × 1.3 +
100,000 and the fee at 1 ugnot per 1000 gas. New repo: `g10v3zrlm8fr6zlfccue5fkydk3gv6t9nfz3l39s/tryit-20025` (the demo repo
`…/charter` was not touched). Policy `nofm:1:<bob>,<carol>`, no timelock, so the Merge went through at once.

| # | time (北京时间) | signer | func | args | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) |
|---:|---|---|---|---|---|---|---:|---:|---:|---:|---:|---:|
| 1 | 2026-12-06 21:43:39 | bob (ME) | CreateRepo | tryit-20025, nofm:1:g10v3zrlm8fr6zlfcc… | OK → "g10v3zrlm8fr6zlfccu… | `4QLebWzG9aJAYMBu/D71X/CGhS3IlRK0KYgphdlUQmY=` | 1667233 | 10138140 | 13279608 | 13280 | 5703 | 570300 |
| 2 | 2026-12-06 21:43:46 | bob (ME) | Commit | g10v3zrlm8fr6zlfccue5fkyd…, main, notes.md, # Notes⏎line two⏎line three, , first version | OK → "25855b0fa2770a3a4ac… | `itT25hqx3dIFmxIINPNk0+McMJgChJdxqEUTIQ1ZwuY=` | 1667235 | 12577149 | 16450319 | 16451 | 1208 | 120800 |
| 3 | 2026-12-06 21:43:53 | carol (FRIEND) | Branch | g10v3zrlm8fr6zlfccue5fkyd…, main, friend/fix | OK | `pdF5zvWSOh7WZ052cjEKA758Rh7SHdpOQaRDWb22Zes=` | 1667237 | 9607082 | 12589232 | 12590 | 215 | 21500 |
| 4 | 2026-12-06 21:44:01 | carol (FRIEND) | Patch | g10v3zrlm8fr6zlfccue5fkyd…, friend/fix, notes.md, 3, 3, line three, fixed, 25855b0fa2770a3a4aca4de72…, fix line three | OK → "7aec86a2eb9d4d930cf… | `47+WzzbTwoVdHbbzwQ0BDkJ9MRNMv8U8QV5fq5pq9HY=` | 1667238 | 14021788 | 18328350 | 18329 | 887 | 88700 |
| 5 | 2026-12-06 21:44:07 | carol (FRIEND) | OpenMR | g10v3zrlm8fr6zlfccue5fkyd…, friend/fix, main, Fix line three | OK → 1 int | `yiERJp/l/IWhHf5e02L3h33Rare1fdq7mFjJ09ofYq4=` | 1667240 | 14043639 | 18356756 | 18357 | 3015 | 301500 |
| 6 | 2026-12-06 21:44:14 | bob (ME) | Review | g10v3zrlm8fr6zlfccue5fkyd…, 1, true, looks good | OK | `Q8DmKSSfNaFbj0nlgL1Dl3sg6w/TFBHH5c6oGW6rm+k=` | 1667242 | 9355446 | 12262105 | 12263 | 206 | 20600 |
| 7 | 2026-12-06 21:44:21 | bob (ME) | Merge | g10v3zrlm8fr6zlfccue5fkyd…, 1 | OK → "1d56fa1e631734447c7… | `zfs9J7e9iDWp01/uY9J+gOPQpCeYwIX2aNXLtfPi4Rs=` | 1667244 | 12887658 | 16853981 | 16854 | 746 | 74600 |
| 8 | 2026-12-06 21:44:28 | bob (ME) | Sign | g10v3zrlm8fr6zlfccue5fkyd…, main | OK → "1d56fa1e631734447c7… | `BJrcYVpXxASa4+QcwbvXdAcCodUzQkpxHtePRqfFiSs=` | 1667246 | 9575098 | 12547653 | 12548 | 210 | 21000 |
| 9 | 2026-12-06 21:44:35 | carol (FRIEND) | Sign | g10v3zrlm8fr6zlfccue5fkyd…, main | OK → "1d56fa1e631734447c7… | `1ZR0LN2hX1BJjVmFxExsNQNc4PGy9/yjKHSoqNpqrUQ=` | 1667248 | 9582866 | 12557751 | 12558 | 203 | 20300 |

Totals: 9 txs, all OK, 101,788,866 gas used, fees 133,230 ugnot, storage 12,393 B, deposits 1,239,300 ugnot: **1.3725 GNOT**
(bob 0.8787: 2.1044 → 1.2257 GNOT; carol 0.4938: 1.6397 → 1.1459 GNOT). The main wallet `redline` paid nothing (238.0948 GNOT
before and after).

Read-only checks after step 6 (vm/qeval, vm/qrender; no tx): `HasSignedHead(repo, "main", carol)` → `(true bool)`;
`Read(repo, "main", "notes.md")` → `("# Notes\nline two\nline three, fixed\n" string)`; `Render(repo/-/mr/1)` → "!1 Fix line
three … **merged** … merged as 1d56fa1e", approved by bob (owner), carol listed as "author, cannot review".

CLI checks (read-only / dry run, no tx), 2026-12-06 21:48 北京时间, as written in the README "CLI" section:

| Command | Result |
|---|---|
| `redline pkgdiff -remote $REMOTE -stat gno.land/p/g1magld5ptgzaktqcexxq0pgq5lmdf0kz6re8hlv/addrset/v0 …/addrset/v1` | exit 0, `6 files: 0 added, 2 removed, 3 changed, 1 unchanged; +60 -222 lines` (same as [pkgdiff-onyx.txt](pkgdiff-onyx.txt)) |
| `redline push -remote $REMOTE -chainid $CHAINID -repo …/tryit-20025 -path notes.md -key me -msg "edit line two" notes.md` | exit 0, plan `mode Patch: single contiguous region: old lines 2..2 -> 1 new line` and the gnokey `Patch` command; not broadcast |
