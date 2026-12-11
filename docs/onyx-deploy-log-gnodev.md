# Redline deploy log

> Timezone: every raw timestamp in this file is UTC+8 (China Standard Time, labelled 北京时间); subtract 8 hours for UTC. Block heights and tx hashes are timezone-independent.

Written by `scripts/onyx/deploy.sh`. Times are 北京时间 (UTC+8).

## Run 2026-12-06 19:50:28 (北京时间) on dev

- remote `127.0.0.1:26657`, deployer `devtest` = `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5`, start height 12, balance 9999995.6053 GNOT
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130%, tests uploaded: no
- estimate before the run (measured on gnodev): deploy 17.2600 GNOT; with the demo, devtest needs about 28.7679 GNOT

Local `gno lint` passed for all 7 packages (/c/Users/Administrator/Documents/hackathons/gnome-tavern/redline/.tools/gno.exe).

| time | package | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) | live after |
|---|---|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-06 19:50:48 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 2 | 2978 | OK | `PzlL3ZA278h/E3n98ANot3tGGQkvm6oTnXHVSW4LcLw=` | 30 | 6596063 | 8674764 | 8675 | 3310 | 331000 | 0s |
| 2026-12-06 19:50:51 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff` | 3 | 8799 | OK | `SstuvuD+0Tg2WR9owcuOcfAWphyUvrR/PiWR3k/ZNPY=` | 34 | 15258421 | 19935804 | 19936 | 12951 | 1295100 | 0s |
| 2026-12-06 19:50:54 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3` | 2 | 4070 | OK | `lVIdm8dHQvrXse+5y3p9dZbxcRi/TtXxdE6HW2awFws=` | 38 | 8672969 | 11374716 | 11375 | 6459 | 645900 | 1s |
| 2026-12-06 19:50:57 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk` | 2 | 10540 | OK | `1DIVmMkybaphDyVVKJekp03G5cuS5ykzBHj31OTTr40=` | 42 | 17841238 | 23293466 | 23294 | 20817 | 2081700 | 0s |
| 2026-12-06 19:50:59 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy` | 2 | 12561 | OK | `qLZ5IGiDB+DaDJZ1uL8Ds4OVnExG/Rz1jLwTi68IsUM=` | 46 | 20301577 | 26491907 | 26492 | 15262 | 1526200 | 0s |
| 2026-12-06 19:51:03 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0` | 8 | 103973 | OK | `Um/kawPnRd1fhxUo700dfxnOyx/FlfXbqU+jKvimWYU=` | 51 | 155703770 | 202514719 | 202515 | 98974 | 9897400 | 0s |
| 2026-12-06 19:51:06 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao` | 2 | 7557 | OK | `XVxl1f/1TOZsjhfRZXrML0+e+aqj1e/EPgFIQLRVWpM=` | 55 | 22047562 | 28761687 | 28762 | 11617 | 1161700 | 0s |

Totals: 7 addpkg txs, 246421600 gas used, fees 321049 ugnot, storage 169390 B, deposit 16939000 ugnot: **17.2600 GNOT**. Balance of devtest: 9999995.6053 -> 9999978.3453 GNOT (change 17.2600 GNOT). Finished 2026-12-06 19:51:07 (北京时间), height 57.
