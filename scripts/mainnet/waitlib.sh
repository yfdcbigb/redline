# The wait/poll phase of scripts/mainnet/deploy.sh (source it; do not run it).
# Kept apart so scripts/mainnet/test-wait.sh can drive it with a fake chain.
#
# wait_all polls every package of MN_PKGS every POLL seconds until all are
# live, for at most WAIT_TIMEOUT seconds. It sends nothing. Each round it
# rewrites STATUS_FILE (a small markdown table: package, level, state, gpas,
# submit height) and prints the table when something changed, so a run can be
# stopped and resumed at any time: every state is read from the chain again.
#   - live: done; the first time a package is seen live, a log row records the
#     deposit charged at enable (vm/qstorage) and the time since submission
#     (except packages listed in WAIT_LIVE_BEFORE: live before this run, and
#     logged by the run that saw them go live).
#   - inert (parked): still waiting. A gpas status that reads like a rejection
#     stops the wait at once for a package without imports; for one with
#     imports, only after all of them have been live for REJECT_GRACE seconds
#     (default 1800): a package waiting on a parked import is re-checked by gpao
#     about every 10 min, and its old verdict may linger until then.
#   - absent: never submitted, stop (run STEPS=submit).
# Hooks (defined by deploy.sh, or stubbed by the test): pkg_state, gpas_line,
# storage_of, submit_epoch <height>, epoch, poll_sleep, say, die, now, LOG.
POLL=${POLL:-60}
WAIT_TIMEOUT=${WAIT_TIMEOUT:-21600}
STATUS_FILE=${STATUS_FILE:-.tools/mainnet-status$LOGSUFFIX.md}
REJECT_RE='compile|fail|reject|error|invalid'
REJECT_GRACE=${REJECT_GRACE:-1800}

wait_all() {
  local t0 round=0 all changed d P m st g h tbl prev_tbl="" el imp ok
  declare -A STATE=() LIVE_LOGGED=() IMPORTS_LIVE_SINCE=()
  for d in ${WAIT_LIVE_BEFORE:-}; do LIVE_LOGGED[$d]=1; done
  t0=$(epoch)
  while :; do
    round=$((round + 1)); all=1; changed=0
    tbl=$'| package | level | state | gpas | submit height |\n|---|---:|---|---|---:|\n'
    for d in $MN_PKGS; do
      P=$(pkgpath "$d"); m=$(pkg_state "$P"); st=${m%%$'\t'*}; h=$(cut -f3 <<< "$m"); g=$(gpas_line "$P")
      case "$st" in
        live)
          if [ -z "${LIVE_LOGGED[$d]:-}" ]; then
            LIVE_LOGGED[$d]=1
            local dep after="" se=""; dep=$(storage_of "$P" | cut -f2)
            [[ "$h" =~ ^[0-9]+$ ]] && se=$(submit_epoch "$h")
            [ -n "$se" ] && after="$(( ($(epoch) - se) / 60 )) min after submit (block $h)"
            printf '| %s | `%s` | %s | | | live%s | | | | | | | %s | %s |\n' "$(now)" "$P" "$(level_of "$d")" \
              "${g:+ (gpas: ${g%%|*})}" "${dep:-?}" "${after:-?}" >> "$LOG"
            say "  LIVE: $P (deposit ${dep:-?} ugnot${after:+, $after})"
          fi ;;
        inert)
          all=0
          ok=1; for imp in $(imports_of "$d"); do [ "${STATE[$imp]:-}" = live ] || ok=0; done
          if [ $ok = 1 ]; then : "${IMPORTS_LIVE_SINCE[$d]:=$(epoch)}"; else unset "IMPORTS_LIVE_SINCE[$d]"; fi
          if [[ "${g%%|*}" =~ $REJECT_RE ]] && [ $ok = 1 ]; then
            if [ -z "$(imports_of "$d")" ] || [ $(( $(epoch) - IMPORTS_LIVE_SINCE[$d] )) -ge "$REJECT_GRACE" ]; then
              printf '| %s | `%s` | %s | | | **REJECTED by review** (gpas: %s) | | | | | | | | |\n' "$(now)" "$P" "$(level_of "$d")" "$g" >> "$LOG"
              STATE[$d]=$st; die "$P failed review while all its imports are live: $g. Nothing was resent. Fix the package, then either resubmit it at the same path (only its creator may) or reject it (MsgRejectPackage)."
            fi
          fi ;;
        absent) die "$P is not on chain (not live, not parked): run STEPS=submit first" ;;
        *) die "unexpected status of $P: $m" ;;
      esac
      [ "${STATE[$d]:-}" != "$st" ] && changed=1
      STATE[$d]=$st
      tbl+="| \`$d\` | $(level_of "$d") | $st | ${g:-} | ${h:-} |"$'\n'
    done
    { printf '# Redline deploy status on %s, %s (北京时间), poll %s\n\n' "$CHAINID" "$(now)" "$round"; printf '%s' "$tbl"; } > "$STATUS_FILE"
    if [ "$tbl" != "$prev_tbl" ]; then say "status after $(( ($(epoch) - t0) / 60 )) min (poll $round):"; printf '%s' "$tbl"; fi
    prev_tbl=$tbl
    if [ $changed = 1 ] && [ $round -gt 1 ]; then
      printf '| %s | (status) | | | | %s | | | | | | | | |\n' "$(now)" \
        "$(for d in $MN_PKGS; do printf '%s=%s ' "${d##*/}" "${STATE[$d]}"; done)" >> "$LOG"
    fi
    [ $all = 1 ] && { WAIT_ROUNDS=$round; return 0; }
    el=$(( $(epoch) - t0 ))
    if [ "$el" -ge "$WAIT_TIMEOUT" ]; then
      printf '| %s | (wait) | | | | **not all live after %s s**; see %s; re-run STEPS=wait to keep waiting | | | | | | | | |\n' "$(now)" "$el" "$STATUS_FILE" >> "$LOG"
      die "not all packages live after ${el}s (status table: $STATUS_FILE). Nothing was resent; re-run STEPS=wait to keep waiting."
    fi
    poll_sleep
  done
}
