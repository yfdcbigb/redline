# Shared by scripts/onyx/deploy.sh and scripts/onyx/demo.sh (source it, do not run it).
#
# Config (environment):
#   CHAINID   chain id                      default onyx-1
#   REMOTE    node RPC                      default https://rpc.onyx.testnets.gno.land:443
#             (https://rpc.gno.land:443 when CHAINID=gnoland-1)
#   KEY       signing key (deployer)        default redline
#   GNOHOME   keybase dir holding KEY       default gnokey's own default (%APPDATA%\gno)
#   PWFILE    file whose first line is KEY's password (required; read only through `<`)
#   GAS_PRICE ugnot per 1000 gas            default 1 (onyx: 1 ugnot / 1000 gas)
#   STORAGE_PRICE ugnot per byte            default 100 (onyx)
#   GAS_MARGIN percent of simulated gas to request   default 130
#   GPAS      package status page base URL  default https://gpas.latest.testnets.gno.land on onyx-1,
#             https://gpas.gno.land on gnoland-1, empty (skip) elsewhere
# The password is never printed, logged or put on a command line: gnokey reads
# it from stdin with -insecure-password-stdin, fed by `< "$PWFILE"` (KEY) or a
# here-string of $DEMOPW (throwaway demo keys, see demo.sh).

NS=g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt
RL=gno.land/r/$NS/redline/v0
DAO=gno.land/r/$NS/charterdao
CHAINID=${CHAINID:-onyx-1}
# mainnet only through scripts/mainnet/* (they set MAINNET_SCRIPT and gate every
# tx on CONFIRM=gnoland-1); the onyx scripts have no such gate
if [ "$CHAINID" = gnoland-1 ] && [ -z "${MAINNET_SCRIPT:-}" ]; then
  echo "scripts/onyx/* do not run on gnoland-1: use scripts/mainnet/deploy.sh and scripts/mainnet/demo.sh" >&2; exit 2
fi
if [ "$CHAINID" = gnoland-1 ]; then REMOTE=${REMOTE:-https://rpc.gno.land:443}
else REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}; fi
KEY=${KEY:-redline}
GAS_PRICE=${GAS_PRICE:-1}
STORAGE_PRICE=${STORAGE_PRICE:-100}
GAS_MARGIN=${GAS_MARGIN:-130}
if [ "$CHAINID" = onyx-1 ]; then GPAS=${GPAS-https://gpas.latest.testnets.gno.land}
elif [ "$CHAINID" = gnoland-1 ]; then GPAS=${GPAS-https://gpas.gno.land}
else GPAS=${GPAS-}; fi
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
  local in m; in=$(cat)
  m=$(grep -oE '(redline|charterdao|policy): [^"]*' <<< "$in" | head -1)
  if [ -z "$m" ]; then m=$(grep -vE '^\s*$|Enter password|^\s+[0-9]+ |^--= ' <<< "$in" | grep -iE 'error|fail|insufficient|invalid|unauthorized|refused|timeout|EOF' | head -2 | tr '\n' ' '); fi
  printf '%s' "${m:-unknown error}" | tr -d '\r|' | cut -c1-400
}
realm_error() { [[ "$1" == redline:* || "$1" == charterdao:* || "$1" == policy:* ]]; }

# tx <signer> <maketx subcommand> <min max-deposit: auto|N ugnot> <gnokey flags...>
# Simulates first (-simulate only) to size gas, then broadcasts with
# gas-wanted = used x GAS_MARGIN%, fee from GAS_PRICE, and a storage cap
# (2 x the simulated storage deposit + 0.01 GNOT, or N if larger). Sets TX_OK (1/0),
# TX_ERR, TX_HASH, TX_HEIGHT, TX_GAS, TX_WANTED, TX_FEE, TX_STORAGE,
# TX_DEPOSIT, TX_RET (returned value), TX_OUT, TX_SIM. Never exits. A
# failure that is not a realm panic (RPC hiccup, node busy) is retried once
# after 5 s, starting again from the simulation, and the raw gnokey output
# of the first try goes to $TX_FAILDIR (if set).
SIM_GAS=${SIM_GAS:-3000000000}   # gas wanted for the simulation (onyx block max)
TX_FAILS=0
tx() {
  tx_once "$@"
  if [ "$TX_OK" != 1 ] && ! realm_error "$TX_ERR"; then
    TX_FAILS=$((TX_FAILS + 1))
    [ -n "${TX_FAILDIR:-}" ] && { mkdir -p "$TX_FAILDIR"
      { echo "$TX_ERR"; echo "--- simulation ---"; echo "$TX_SIM"; echo "--- broadcast ---"; echo "$TX_OUT"; } > "$TX_FAILDIR/fail-$TX_FAILS.txt"; }
    say "  transient failure ($TX_ERR), retrying once in 5 s"
    sleep 5
    tx_once "$@"
  fi
}
tx_once() {
  local who=$1 sub=$2 dep=$3; shift 3
  TX_OK=0 TX_ERR="" TX_HASH="" TX_HEIGHT="" TX_GAS="" TX_WANTED="" TX_FEE="" TX_STORAGE="" TX_DEPOSIT="" TX_RET="" TX_OUT="" TX_SIM=""
  local sim used st md
  sim=$(signer_gnokey "$who" maketx "$sub" "$@" -gas-wanted "$SIM_GAS" -gas-fee "$(fee_for "$SIM_GAS")ugnot" \
    -simulate only -broadcast -chainid "$CHAINID" -remote "$REMOTE" 2>&1)
  used=$(field "GAS USED" <<< "$sim")
  if [ -z "$used" ] || ! grep -q "^OK!" <<< "$sim"; then
    TX_ERR=$(reject_reason <<< "$sim"); TX_SIM=$sim; return 0
  fi
  TX_SIM=$sim
  st=$(field "STORAGE DELTA" <<< "$sim"); st=${st:-0}
  TX_WANTED=$(( used * GAS_MARGIN / 100 + 100000 ))
  TX_FEE=$(fee_for "$TX_WANTED")
  md=$(( (st > 0 ? st : 0) * STORAGE_PRICE * 2 + 10000 ))
  [ "$dep" != auto ] && [ "$dep" -gt "$md" ] && md=$dep
  TX_MAXDEP=$md
  local depflag=(-max-deposit "${md}ugnot"); [ "$sub" = send ] && depflag=()   # send has no -max-deposit
  TX_OUT=$(signer_gnokey "$who" maketx "$sub" "$@" -gas-wanted "$TX_WANTED" -gas-fee "${TX_FEE}ugnot" "${depflag[@]}" \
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

# ---- GNOT estimate, measured on a fresh gnodev with these two scripts
# (docs/onyx-deploy-log-gnodev.md, docs/onyx-demo-log-gnodev.md).
# deploy.sh, production files, gas used and storage bytes in package order:
DEPLOY_GAS="6596063 15258421 8672969 17841238 20301577 155703770 22047562"
DEPLOY_STORAGE="3310 12951 6459 20817 15262 98974 11617"
# demo.sh: fees and storage deposits of all member txs, and KEY's own fees
# (4 sends + SetCharter, incl. its 10 B deposit), in ugnot:
DEMO_MEMBER_FEES=637926
DEMO_MEMBER_DEPOSITS=5031500
DEMO_FUNDER_FEES=10456
DEMO_KEYS="alice bob carol dave"
FUND=${FUND:-3000000}             # ugnot sent to each member ...
FUND_alice=${FUND_alice:-5000000} # ... the owner pays most of the storage (3.37 GNOT measured)
FUND_dave=${FUND_dave:-500000}    # ... dave only collects rejections
fund_of() { local v="FUND_$1"; echo "${!v:-$FUND}"; }
print_estimate() { # GNOT needed by KEY for deploy + demo, from the numbers above
  local g s dfee=0 ddep=0 fund=0 k
  for g in $DEPLOY_GAS; do dfee=$(( dfee + $(fee_for $(( g * GAS_MARGIN / 100 + 100000 ))) )); done
  for s in $DEPLOY_STORAGE; do ddep=$(( ddep + s * STORAGE_PRICE )); done
  for k in $DEMO_KEYS; do fund=$(( fund + $(fund_of "$k") )); done
  EST_DEPLOY=$(( dfee + ddep )); EST_DEMO=$(( DEMO_MEMBER_FEES + DEMO_MEMBER_DEPOSITS )); EST_FUND=$fund
  EST_KEY=$(( EST_DEPLOY + fund + DEMO_FUNDER_FEES ))
  say "GNOT estimate (measured on gnodev): deploy $(gnot "$EST_DEPLOY") (fees $(gnot "$dfee") + storage $(gnot "$ddep"));"
  say "  demo txs $(gnot "$EST_DEMO") (fees $(gnot "$DEMO_MEMBER_FEES") + storage $(gnot "$DEMO_MEMBER_DEPOSITS")), paid by the members out of"
  say "  $(gnot "$fund") GNOT that $KEY sends them (the rest stays on the throwaway keys);"
  say "  $KEY needs about $(gnot "$EST_KEY") GNOT for deploy + funding + its own fees, of which $(gnot $(( EST_DEPLOY + EST_DEMO + DEMO_FUNDER_FEES ))) is actually spent"
}
