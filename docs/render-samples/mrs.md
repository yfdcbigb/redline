[Redline](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0) / [g1jg8m…sqf5](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5) / [charter](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter) / merge requests

# charter merge requests

Merge policy `allof(timelock(40,2-of-3(g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5,g1s6cstanezq92k8r02h5a3hqkkvglqpnmegel09,g1k2j4wle0zy46dmfmqdl7nq82q02e2xfzfms7y2)))`. A merge request runs diff3 once when opened and caches the result; pages only read the cache.

| # | title | branches | state | lines | conflicts | reviews | mergeable now |
|---:|---|---|---|---|---:|---|---|
| [!3](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/mr/3) | Pantry deliveries twice a week | `carol/pantry` → `main` | open | +1 −1 | 0 | 0 approve, 0 changes | no: until block 183 \(39 more blocks\) |
| [!2](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/mr/2) | Quorum of one quarter | `bob/quorum` → `main` | merged | +1 −1 | 0 | 2 approve, 0 changes | — |
| [!1](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter/-/mr/1) | Lower the annual contribution to 10 tokens | `carol/fees` → `main` | merged | +1 −1 | 0 | 2 approve, 0 changes | — |

## Open a merge request

Anyone may open one from a branch with commits that the target lacks.

<gno-form exec="OpenMR">
<gno-input name="repo" value="g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" readonly="true" />
<gno-input name="src" placeholder="source branch, e.g. yourname/topic" />
<gno-input name="dst" value="main" />
<gno-input name="title" placeholder="what it changes" />
</gno-form>

The same with gnokey (gnoweb form: [form](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0$help&func=OpenMR)):

```
# gnodev: CHAINID=dev REMOTE=127.0.0.1:26657 · onyx: CHAINID=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443
gnokey maketx call -pkgpath gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 -func OpenMR -args "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/charter" -args "yourname/topic" -args "main" -args "what it changes" -gas-fee 100000ugnot -gas-wanted 100000000 -broadcast -chainid $CHAINID -remote $REMOTE YOURKEY

```
