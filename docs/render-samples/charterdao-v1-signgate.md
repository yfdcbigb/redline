# Sign-gated board

Rule: `Post(msg)` succeeds only if the caller signed the current head of [`gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter`](/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0:gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/charterdao/v1/charter) (`redline.HasSignedHead`). Amending the charter makes every signature stale until re-signed.

## Messages

- #1 `g1u59fdzszzlkf5put245euvdnn4dml5v8ljs42j` (signed 02be0436): alice read the redline and signed charter v2
