# Redline deploy log

> Timezone: every raw timestamp in this file is UTC+8 (China Standard Time, labelled 北京时间); subtract 8 hours for UTC. Block heights and tx hashes are timezone-independent.

Written by `scripts/onyx/deploy.sh`. Times are 北京时间 (UTC+8).

## Run 2026-12-06 19:58:09 (北京时间) on onyx-1

- remote `https://rpc.onyx.testnets.gno.land:443`, deployer `redline` = `g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt`, start height 1665523, balance 266.8169 GNOT
- gas price 1 ugnot / 1000 gas, storage 100 ugnot / byte, gas wanted = simulated x 130%, tests uploaded: no
- estimate before the run (measured on gnodev): deploy 17.2600 GNOT; with the demo, redline needs about 28.7705 GNOT

Local `gno lint` passed for all 7 packages (/c/Users/Administrator/Documents/hackathons/gnome-tavern/redline/.tools/gno.exe).

| time | package | files | bytes | result | tx hash | height | gas used | gas wanted | fee (ugnot) | storage (B) | deposit (ugnot) | live after |
|---|---|---:|---:|---|---|---:|---:|---:|---:|---:|---:|---|
| 2026-12-06 19:59:21 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/pack` | 2 | 2978 | OK, gpas: unknown | `WgpoV9Lwth9263m5LPaPakpLwU6OzNLgplinNKu+q9c=` | 1665532 | 6231575 | 8200996 | 8201 | 0 | 0 | 41s |
| 2026-12-06 20:00:23 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/diff` | 3 | 8799 | OK, gpas: unknown | `m8Yi7lH7V85tHgcMGHACkVa1wTd0vXqnObb93jRdX9Q=` | 1665548 | 13665461 | 17865000 | 17865 | 0 | 0 | 41s |
| 2026-12-06 20:01:24 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/merge3` | 2 | 4070 | OK, gpas: unknown | `PpuRjyUfs71nnCl5EdVur/KbdWJeFu6xrFMNua+NX8Y=` | 1665563 | 7626258 | 10014036 | 10015 | 0 | 0 | 46s |
| 2026-12-06 20:02:15 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/chunk` | 2 | 10540 | OK, gpas: unknown | `P4l5NVqsJHPYltcxn0HIMYlKeJXR1ylv5suElGojy3Q=` | 1665579 | 15888367 | 20754778 | 20755 | 0 | 0 | 39s |
| 2026-12-06 20:02:58 | `gno.land/p/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/policy` | 2 | 12561 | OK, gpas: unknown | `K84dQigRF5MXmKJlVssA3t1PRvqChqVNUoQq6IGHU/0=` | 1665592 | 18469265 | 24109945 | 24110 | 0 | 0 | 31s |
| 2026-12-06 20:03:54 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0` | 8 | 103973 | OK, gpas: unknown | `KDuCaOgU4PYS/7FS8/v/rBR6lJg6INKrpZhg7LluhWM=` | 1665605 | 135205247 | 175866661 | 175867 | 0 | 0 | 39s |
| 2026-12-06 20:04:44 | `gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao` | 2 | 7557 | OK, gpas: unknown | `tBHEFOkKiFyAYD1blT4K4SkYjzJg8p7v+lDNiSrVL8s=` | 1665620 | 12079265 | 15802945 | 15803 | 0 | 0 | 39s |

Totals: 7 addpkg txs, 209165438 gas used, fees 272616 ugnot, storage 0 B, deposit 0 ugnot: **0.2726 GNOT**. Balance of redline: 266.8169 -> 249.6053 GNOT (change 17.2116 GNOT). Finished 2026-12-06 20:04:45 (北京时间), height 1665629.
