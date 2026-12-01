#!/bin/bash
# Runs inside the GUI session via the on-demand LaunchAgent com.padbook.connect.
# Triggered when ~/.padbook/action changes (launchd WatchPaths) or by `launchctl kickstart`.
# action file: line 1 = request id, line 2 = action.  result file: line 1 = id, line 2 = exit code, rest = output.
D="$HOME/.padbook"; . "$D/config" 2>/dev/null; . "$D/lib.sh"
handle(){
  case "$ACT" in
    disconnect|kvm)
      # Manual disconnect: keep it disconnected (even with the cable in) until the user connects again.
      touch "$D/hold"; rm -f "$D/armed" "$D/mode" "$D/manual"; out=""; rc=0
      if is_connected; then out=$("$CTL" disconnect ${DEVICE:+"$DEVICE"} 2>&1); rc=$?; fi
      [ "$ACT" = kvm ] && start_caffeinate || stop_caffeinate;;
    status)   out=$("$CTL" connected 2>/dev/null); rc=$?; out="$(echo "$out" | tr '\n' ' ')
$("$CTL" screens 2>&1)";;
    connect)  rm -f "$D/hold"; do_connect; rc=$RC; out=$OUT;;
    wireless) rm -f "$D/hold"; MANUAL=1 do_connect; rc=$RC; out=$OUT;;   # wireless only when no cable is plugged in
    *)        rc=1; out="unknown action: $ACT";;
  esac
  log "request-$ACT rc=$rc $out"
  printf '%s\n%s\n%s\n' "$ID" "$rc" "$out" > "$D/result.tmp" && mv "$D/result.tmp" "$D/result"; }
empty=0
while :; do
  ID=$(sed -n 1p "$D/action" 2>/dev/null); ACT=$(sed -n 2p "$D/action" 2>/dev/null)
  if [ -z "$ID" ] || [ -z "$ACT" ]; then empty=$((empty+1)); [ $empty -ge 5 ] && break; sleep 0.2; continue; fi
  [ "$ID" = "$(cat "$D/handled" 2>/dev/null)" ] && break
  handle; echo "$ID" > "$D/handled"
done
