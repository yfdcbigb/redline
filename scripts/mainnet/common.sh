# Shared by scripts/mainnet/deploy.sh and scripts/mainnet/demo.sh (source it
# after scripts/onyx/lib.sh; do not run it).
#
# What it adds to lib.sh:
#   - the CONFIRM=gnoland-1 gate, checked again inside signer_gnokey, so no
#     `gnokey maketx` (simulation or broadcast) can reach gnoland-1 without it;
#   - tx() WITHOUT lib.sh's automatic retry: a failure is recorded and the
#     caller stops (a broadcast that timed out may still be committed);
#   - read-only state helpers: pkg_state (vm/qpkgmeta_json), seq_of
#     (account sequence), storage_of (vm/qstorage), gpas_line.
# Passwords: KEY's from PWFILE, the demo keys' from DEMOPWFILE, both read only
# through `<` on gnokey's stdin, never printed or put on a command line.

MAINNET=gnoland-1
# the 8 packages, in dependency order, and their dependency level
# (level n imports only packages of levels < n; mainnet enables about one
# level per 1-1.3 h because of the 1 h hold after each pass)
MN_PKGS="p/redline/pack p/redline/diff p/redline/policy p/redline/merge3 p/redline/chunk r/redline/v0 r/charterdao/v1 r/signgate"
level_of() { case "$1" in p/redline/pack|p/redline/diff|p/redline/policy) echo 0 ;; p/redline/merge3|p/redline/chunk) echo 1 ;;
  r/redline/v0) echo 2 ;; r/charterdao/v1|r/signgate) echo 3 ;; *) echo "?" ;; esac; }
imports_of() { case "$1" in p/redline/merge3) echo p/redline/diff ;; p/redline/chunk) echo p/redline/pack ;;
  r/redline/v0) echo p/redline/pack p/redline/diff p/redline/policy p/redline/merge3 p/redline/chunk ;;
  r/charterdao/v1|r/signgate) echo r/redline/v0 ;; *) echo "" ;; esac; }
pkgpath() { echo "gno.land/${1%%/*}/$NS/${1#*/}"; }
EXTERNAL_DEPS="gno.land/p/nt/markdown/sanitize/v0"

is_mainnet() { [ "$CHAINID" = "$MAINNET" ]; }
confirmed() { ! is_mainnet || [ "${CONFIRM:-}" = "$MAINNET" ]; }
require_confirm() {
  confirmed || { echo "refusing to send transactions to $MAINNET without CONFIRM=$MAINNET (read-only: STEPS=plan)" >&2; exit 2; }
}

# signer_gnokey <signer> <gnokey args...>: KEY from GNOHOME + PWFILE, demo
# keys from DEMOHOME + DEMOPWFILE (a newline is appended: gnokey fails with
# EOF on a file without one). Any maketx is refused on gnoland-1 without CONFIRM.
signer_gnokey() {
  local who=$1; shift
  if [ "${1:-}" = maketx ] && ! confirmed; then
    echo "BUG: maketx on $MAINNET without CONFIRM=$MAINNET blocked" >&2; return 99
  fi
  if [ "$who" = "$KEY" ]; then
    gnokey "$@" -home "$GNOHOME_W" -insecure-password-stdin "$who" < "$PWFILE"
  else
    gnokey "$@" -home "$DEMOHOME_W" -insecure-password-stdin "$who" < <(cat "$DEMOPWFILE"; echo)
  fi
}

# tx: lib.sh's tx_once (simulate, then broadcast sized from the simulation),
# never retried. TX_SENT=1 when a broadcast was attempted (the simulation
# passed), so a failure with TX_SENT=1 may or may not be on-chain.
TX_FAILDIR=${TX_FAILDIR:-.tools/mainnet-fail}
tx() {
  tx_once "$@"
  TX_SENT=0; [ -n "$TX_OUT" ] && TX_SENT=1
  if [ "$TX_OK" != 1 ]; then
    TX_FAILS=$((TX_FAILS + 1)); mkdir -p "$TX_FAILDIR"
    { echo "$TX_ERR"; echo "--- simulation ---"; echo "$TX_SIM"; echo "--- broadcast ---"; echo "$TX_OUT"; } \
      > "$TX_FAILDIR/fail-$(date -u +%Y%m%d-%H%M%S)-$TX_FAILS.txt"
  fi
}

gpas_line() { [ -n "$GPAS" ] && $RPC gpas "$GPAS" "$1" 2>/dev/null | tr '\t' '|' | cut -c1-300; }
# pkg_state <pkgpath>: "<live|inert|absent>\t<creator>\t<height>\t<max deposit>\t<reason>"; dies if unreadable
pkg_state() { $RPC pkgmeta "$REMOTE" "$1" "$GPAS" 2>/dev/null || die "cannot read the status of $1 from $REMOTE"; }
seq_of() { $RPC sequence "$REMOTE" "$1" 2>/dev/null | cut -f1; }
storage_of() { $RPC storage "$REMOTE" "$1" 2>/dev/null; }   # "<bytes>\t<deposit>"
safe_height() { local h; h=$(height 2>/dev/null); [[ "$h" =~ ^[0-9]+$ ]] && echo "$h" || echo 0; }

# after_failure <what>: a broadcast failed or timed out. Report what the
# chain says now (never resend), then stop.
after_failure() { # after_failure <what> <signer address> <sequence before> [pkgpath]
  local what=$1 addr=$2 s0=$3 p=${4:-} s1 st=""
  s1=$(seq_of "$addr")
  [ -n "$p" ] && st="; $p: $(pkg_state "$p" | cut -f1)${GPAS:+, gpas: $(gpas_line "$p")}"
  die "$what: broadcast failed or timed out ($TX_ERR). Chain now: sequence of $addr $s0 -> ${s1:-?}$st. \
Nothing is resent. If the sequence moved, the tx was committed: check it and re-run (the step is skipped). \
Raw gnokey output (no password) in $TX_FAILDIR."
}
