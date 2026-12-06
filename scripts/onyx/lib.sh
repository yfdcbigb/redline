# Shared by scripts/onyx/deploy.sh and scripts/onyx/demo.sh (source it, do not run it).
#
# Config (environment):
#   CHAINID   chain id                      default onyx-1
#   REMOTE    node RPC                      default https://rpc.onyx.testnets.gno.land:443
#   KEY       signing key (deployer)        default redline
#   GNOHOME   keybase dir holding KEY       default gnokey's own default (%APPDATA%\gno)
#   PWFILE    file whose first line is KEY's password (required; read only through `<`)
#   GAS_PRICE ugnot per 1000 gas            default 1 (onyx: 1 ugnot / 1000 gas)
#   STORAGE_PRICE ugnot per byte            default 100 (onyx)
#   GAS_MARGIN percent of simulated gas to request   default 130
#   GPAS      package status page base URL  default https://gpas.latest.testnets.gno.land on onyx-1,
#             empty (skip) elsewhere
# The password is never printed, logged or put on a command line: gnokey reads
# it from stdin with -insecure-password-stdin, fed by `< "$PWFILE"` (KEY) or a
# here-string of $DEMOPW (throwaway demo keys, see demo.sh).

NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
RL=gno.land/r/$NS/redline/v0
DAO=gno.land/r/$NS/charterdao
CHAINID=${CHAINID:-onyx-1}
REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}
KEY=${KEY:-redline}
GAS_PRICE=${GAS_PRICE:-1}
STORAGE_PRICE=${STORAGE_PRICE:-100}
GAS_MARGIN=${GAS_MARGIN:-130}
if [ "$CHAINID" = onyx-1 ]; then GPAS=${GPAS-https://gpas.latest.testnets.gno.land}; else GPAS=${GPAS-}; fi
case "$CHAINID" in onyx-1) LOGSUFFIX="" ;; dev) LOGSUFFIX="-gnodev" ;; *) LOGSUFFIX="-$CHAINID" ;; esac
RPC="python scripts/onyx/rpc.py"

winpath() { cygpath -w "$1" 2>/dev/null || printf '%s' "$1"; }
if [ -z "${GNOHOME:-}" ]; then
  if [ -n "${APPDATA:-}" ]; then GNOHOME="$APPDATA\\gno"; else GNOHOME="$HOME/.config/gno"; fi
fi
GNOHOME_W=$(winpath "$GNOHOME")

now() { TZ=UTC-8 date '+%Y-%m-%d %H:%M:%S'; }   # 北京时间 (UTC+8)
say() { printf '%s %s\n' "$(TZ=UTC-8 date '+%H:%M:%S')" "$*"; }
die() { say "FATAL: $*" >&2; [ -n "${LOG:-}" ] && printf '\n**Stopped at %s (北京时间): %s**\n' "$(now)" "$*" >> "$LOG"; exit 1; }
gnot() { python -c "import sys; print('%.4f' % (int(sys.argv[1]) / 1e6))" "$1"; }   # ugnot -> GNOT
ceil_div() { echo $(( ($1 + $2 - 1) / $2 )); }
fee_for() { echo $(( $(ceil_div "$1" 1000) * GAS_PRICE )); }   # gas -> ugnot fee
height() { $RPC height "$REMOTE"; }
balance() { $RPC balance "$REMOTE" "$1"; }
live() { $RPC qfile "$REMOTE" "$1" >/dev/null 2>&1; }

need_tools() {
  local t; for t in gnokey python curl; do command -v "$t" >/dev/null || die "$t is not on PATH"; done
}
check_chain() {
  local net; net=$($RPC network "$REMOTE" 2>/dev/null) || die "cannot reach $REMOTE"
  [ "$net" = "$CHAINID" ] || die "$REMOTE is chain '$net', but CHAINID=$CHAINID"
}
check_pwfile() {
  [ -n "${PWFILE:-}" ] || die "set PWFILE to the path of a file holding the password of $KEY"
  [ -r "$PWFILE" ] || die "PWFILE ($PWFILE) is not a readable file"
}
key_addr() { # key_addr <home> <name>
  gnokey list -home "$1" 2>/dev/null | grep -oE "^[0-9]+\. $2 \((local|ledger)\) - addr: g1[0-9a-z]+" | sed 's/.* //'
}

# signer homes: KEY lives in GNOHOME (password file); demo keys in DEMOHOME ($DEMOPW)
signer_gnokey() { # signer_gnokey <signer> <gnokey args...>: run gnokey as <signer>, password on stdin
  local who=$1; shift
  if [ "$who" = "$KEY" ]; then
    gnokey "$@" -home "$GNOHOME_W" -insecure-password-stdin "$who" < "$PWFILE"
  else
    gnokey "$@" -home "$DEMOHOME_W" -insecure-password-stdin "$who" <<< "$DEMOPW"
  fi
}

field() { # field <NAME> <<< gnokey output: value after "NAME:"
  sed -n "s/^$1: *//p" | head -1 | tr -d '\r' | sed 's/ bytes$//; s/ugnot$//'
}
reject_reason() { # first realm panic or error line of a failed gnokey run
  local m; m=$(grep -oE '(redline|charterdao|policy): [^"]*' | head -1)
  if [ -z "$m" ]; then m=$(grep -vE '^\s*$|Enter password|^\s+[0-9]+ ' | grep -iE 'error|fail|insufficient|invalid|unauthorized' | head -2 | tr '\n' ' '); fi
  printf '%s' "${m:-unknown error}" | tr -d '\r|' | cut -c1-400
}

# tx <signer> <maketx subcommand> <min max-deposit: auto|N ugnot> <gnokey flags...>
# Simulates first (-simulate only) to size gas, then broadcasts with
# gas-wanted = used x GAS_MARGIN%, fee from GAS_PRICE, and a storage cap
# (2 x the simulated storage deposit + 0.01 GNOT, or N if larger). Sets TX_OK (1/0),
# TX_ERR, TX_HASH, TX_HEIGHT, TX_GAS, TX_WANTED, TX_FEE, TX_STORAGE,
# TX_DEPOSIT, TX_RET (returned value), TX_OUT. Never exits.
SIM_GAS=${SIM_GAS:-3000000000}   # gas wanted for the simulation (onyx block max)
tx() {
  local who=$1 sub=$2 dep=$3; shift 3
  TX_OK=0 TX_ERR="" TX_HASH="" TX_HEIGHT="" TX_GAS="" TX_WANTED="" TX_FEE="" TX_STORAGE="" TX_DEPOSIT="" TX_RET=""
  local sim used st md
  sim=$(signer_gnokey "$who" maketx "$sub" "$@" -gas-wanted "$SIM_GAS" -gas-fee "$(fee_for "$SIM_GAS")ugnot" \
    -simulate only -broadcast -chainid "$CHAINID" -remote "$REMOTE" 2>&1)
  used=$(field "GAS USED" <<< "$sim")
  if [ -z "$used" ] || ! grep -q "^OK!" <<< "$sim"; then
    TX_ERR=$(reject_reason <<< "$sim"); TX_OUT=$sim; return 0
  fi
  st=$(field "STORAGE DELTA" <<< "$sim"); st=${st:-0}
  TX_WANTED=$(( used * GAS_MARGIN / 100 + 100000 ))
  TX_FEE=$(fee_for "$TX_WANTED")
  md=$(( (st > 0 ? st : 0) * STORAGE_PRICE * 2 + 10000 ))
  [ "$dep" != auto ] && [ "$dep" -gt "$md" ] && md=$dep
  TX_MAXDEP=$md
  TX_OUT=$(signer_gnokey "$who" maketx "$sub" "$@" -gas-wanted "$TX_WANTED" -gas-fee "${TX_FEE}ugnot" -max-deposit "${md}ugnot" \
    -broadcast -chainid "$CHAINID" -remote "$REMOTE" 2>&1)
  TX_HASH=$(field "TX HASH" <<< "$TX_OUT")
  TX_HEIGHT=$(field "HEIGHT" <<< "$TX_OUT")
  TX_GAS=$(field "GAS USED" <<< "$TX_OUT")
  TX_STORAGE=$(field "STORAGE DELTA" <<< "$TX_OUT"); TX_STORAGE=${TX_STORAGE:-0}
  TX_DEPOSIT=$(field "STORAGE FEE" <<< "$TX_OUT"); TX_DEPOSIT=${TX_DEPOSIT:-0}
  TX_RET=$(sed -n 's/^(\(.*\))$/\1/p' <<< "$TX_OUT" | head -1 | cut -c1-120)
  if grep -q "^OK!" <<< "$TX_OUT" && [ -n "$TX_HASH" ] && [ -n "$TX_GAS" ]; then
    TX_OK=1
  else
    TX_ERR=$(reject_reason <<< "$TX_OUT")
  fi
}
