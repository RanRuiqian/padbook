#!/bin/bash
# 后台常驻：iPad 插在 USB 上且随航未连接 → 连接；失败退避；睡眠唤醒后立即检查
# 有线备援（WIRED_FALLBACK=1，默认）：有线连接成功后进入“待命”（armed）。待命期间线被拔掉 → 自动改走无线，
#   线插回 → 自动切回有线。从没连过有线（没待命）时，绝不自动走无线。
. "$HOME/.padbook/config" 2>/dev/null; . "$HOME/.padbook/lib.sh"
INTERVAL=${INTERVAL:-5}; fails=0; next=0; last=""; blind=0; seen=0; prev=$(date +%s)
SETTLE=${SETTLE:-4}   # 刚插上线时 iPad 还没准备好，等几秒再连，否则第一次必失败并弹“无法发起随航”
FB_TIMEOUT=${FALLBACK_TIMEOUT:-120}   # 无线备援连续连不上这么久就放弃，清除待命
FB_DELAY=${FALLBACK_DELAY:-35}        # 拔线后等这么多秒再发起无线重连（给用户解锁 iPad 的时间）
fbdue=0
fb_giveup(){ rm -f "$D/armed" "$D/mode"; stop_caffeinate; fbstart=0; log "$1"; }
FB_TRIES=${FALLBACK_TRIES:-1}         # 一次拔线期间最多发起几次无线连接（每次失败系统都会弹窗，不能无限试）
FB_MAXAGE=${FALLBACK_MAX_AGE:-600}    # 备援只管“临时拔线”：拔线超过这么久（秒）后无线会话再断，就不再自动重连
fbunplug=0
MAX_FAILS=${MAX_FAILS:-6}             # 有线连续失败这么多次就停，等重新插线或唤醒
fbstart=0; fbtries=0; fbok=0; fbnext=0; swnext=0; swfails=0; fblast=""; fbquiet=0
# iPad 是否在系统的随航设备列表里：不在就不发起连接（发起必失败并弹窗）
ipad_listed(){ local l; l=$("$CTL" devices 2>/dev/null) || return 1
  if [ -n "$DEVICE" ]; then echo "$l" | grep -qixF "$DEVICE"; else [ -n "$l" ]; fi; }
FB(){ [ "${WIRED_ONLY:-1}" = 1 ] && [ "${WIRED_FALLBACK:-1}" = 1 ]; }
# 线插回后：把无线备援的会话换成有线（会闪断一两秒）；有线失败就立刻退回无线，不让屏幕黑着
switch_back(){
  log "线已插回：无线备援切回有线"
  "$CTL" disconnect ${DEVICE:+"$DEVICE"} >/dev/null 2>&1; rm -f "$D/mode"
  local i; for i in 1 2 3 4 5 6 7 8 9 10; do is_connected || break; sleep 0.5; done
  do_connect
  if [ $RC -eq 0 ]; then log "已切回有线"; swnext=0; swfails=0
  else
    swfails=$((swfails+1)); log "切回有线失败（第 $swfails 次）rc=$RC $OUT；退回无线"
    "$CTL" connect ${DEVICE:+"$DEVICE"} >/dev/null 2>&1 && echo wireless > "$D/mode"
    if [ $swfails -ge 3 ]; then swnext=$(( $(date +%s) + 86400 )); log "切回有线连续失败 3 次：保持无线，不再尝试（重新插线或点一键随航再切）"
    else swnext=$(( $(date +%s) + 30 )); fi; fi; }
rm -f "$D/hold"; is_connected || rm -f "$D/armed" "$D/mode" "$D/manual"; rmdir "$D/connect.lock" 2>/dev/null; log "watcher 启动"
while true; do
  now=$(date +%s)
  # prev 记在上一轮 sleep 之前，所以这里的间隔只包含 sleep 本身；明显变长说明中间睡眠过
  if [ $((now-prev)) -gt $((INTERVAL*4)) ]; then log "检测到唤醒（间隔 $((now-prev))s），立即重试"; fails=0; next=0; blind=0; fbnext=0; swfails=0; [ "$swnext" -gt "$now" ] && swnext=0; fi
  [ "$(stat -f%z "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ] && mv "$LOG" "$LOG.1"
  # 三键休眠刚按下（do-sleep.sh 留的标记，45 秒内有效）：这一轮什么都不做，免得重连随航把正要睡的 Mac 弄醒
  if [ -f "$D/sleeping" ]; then
    if [ $(( now - $(stat -f %m "$D/sleeping" 2>/dev/null || echo 0) )) -lt 45 ]; then prev=$(date +%s); sleep "$INTERVAL"; continue; fi
    rm -f "$D/sleeping"
  fi
  if ipad_on_usb; then
    [ $seen = 0 ] && seen=$now
    fbstart=0; fbtries=0; fbok=0; fbnext=0; fblast=""; fbquiet=0; fbunplug=0
    if is_connected; then
      fails=0; blind=0; start_caffeinate
      if [ ! -f "$D/hold" ]; then
        if { FB || [ -f "$D/manual" ]; } && [ "$(cat "$D/mode" 2>/dev/null)" = wireless ]; then
          # 无线备援中：线已插好、过了稳定期，就切回有线
          [ $((now-seen)) -ge "$SETTLE" ] && [ "$now" -ge "$swnext" ] && switch_back
        else
          # 线插着且随航连着：视为有线会话，进入待命
          [ -f "$D/mode" ] || log "有线会话建立，进入待命（拔线将自动转无线）"
          echo wired > "$D/mode"; rm -f "$D/manual"; FB && touch "$D/armed"
        fi
      fi
    elif [ -f "$D/hold" ]; then :  # 用户手动断开过：不自动重连
    elif [ $blind = 1 ]; then :   # 连接成功但查不到状态：不再重复连接，避免闪屏（拔插或唤醒后恢复）
    elif [ $((now-seen)) -lt "$SETTLE" ]; then :
    elif [ $fails -ge "$MAX_FAILS" ]; then :   # 有线连续失败太多次：停下，避免一直弹窗（重新插线、唤醒或点一键随航后恢复）
    elif [ "$now" -ge "$next" ]; then
      do_connect
      [ "$OUT" != "$last" ] && log "connect rc=$RC $OUT"; last="$OUT"
      if [ $RC -eq 0 ]; then
        fails=0; sleep 3
        is_connected || { blind=1; log "⚠️ 连接成功但 sidecarctl connected 查不到状态，暂停自动重连直到重新插线（请把 sidecarctl screens 的输出发给开发者）"; }
      else fails=$((fails+1)); b=$((INTERVAL*2**(fails<6?fails:6))); next=$(( $(date +%s) + b ))
        [ $fails -ge "$MAX_FAILS" ] && log "有线连续失败 $fails 次，停止自动重试（重新插线或点一键随航后恢复）"; fi
    fi
  else
    last=""; fails=0; next=0; blind=0; seen=0; swnext=0; swfails=0; rm -f "$D/hold"
    # 线拔了：只有随航确实已断开才停防睡眠（无线连接着的时候不能停）
    if [ -f "$D/manual" ]; then
      # 手动发起的无线：保持连着；会话结束就清除标记，不自动重连（要再点“一键随航”）
      if is_connected; then mgone=0; start_caffeinate
      elif [ ${mgone:-0} -lt 1 ]; then mgone=$(( ${mgone:-0} + 1 ))   # 刚连上时垫底屏在重排，状态可能有一轮读不到：连续两轮都没连着才算结束
      elif [ "$(cat "$D/manual" 2>/dev/null)" = pending ] && [ $(( $(date +%s) - $(stat -f %m "$D/manual" 2>/dev/null || echo 0) )) -lt 45 ]; then :   # 正在连接，给 45 秒
      else rm -f "$D/manual" "$D/mode"; stop_caffeinate; log "手动无线会话已结束，不自动重连（需要再点一键随航）"; fi
    elif [ "${WIRED_ONLY:-1}" = 1 ]; then
      if FB && [ -f "$D/armed" ]; then
        # 有线备援：不断开随航；若已断开就改走无线
        [ $fbunplug = 0 ] && fbunplug=$now
        if is_connected; then
          fbstart=0; start_caffeinate
          [ "$(cat "$D/mode" 2>/dev/null)" = wireless ] || { echo wireless > "$D/mode"; log "线已拔出，随航仍连着：按无线备援处理"; }
        else
          if [ $fbstart = 0 ]; then
            fbstart=$now
            if [ $fbtries -ge "$FB_TRIES" ]; then fb_giveup "无线备援会话已断开：本次拔线已自动重连过，不再重试（重新插线，或点无线随航）"
            else
              # 拔线后第 FB_DELAY 秒发起（留时间给用户解锁 iPad）；如果是无线用了一阵才断，就从断开时算
              if [ $((fbstart-fbunplug)) -le $((INTERVAL*2)) ]; then fbdue=$((fbunplug+FB_DELAY)); else fbdue=$((fbstart+FB_DELAY)); fi
              log "线已拔出，随航已断开：$((fbdue-now))s 后尝试一次无线重连"
            fi
          fi
          if [ -f "$D/armed" ] && [ "$now" -ge "$fbdue" ]; then
            fbtries=$((fbtries+1))
            if [ $((now-fbdue)) -gt 60 ]; then fb_giveup "错过了无线重连的时间点（Mac 睡眠过？），不再发起，取消待命"
            elif ! ipad_listed; then fb_giveup "iPad 不在随航设备列表里：不发起无线（不弹窗），取消待命"
            else
              o=$("$CTL" connect ${DEVICE:+"$DEVICE"} 2>&1); r=$?
              if [ $r -eq 0 ]; then echo wireless > "$D/mode"; fbstart=0; after_connect; log "无线备援已连上"
              else fb_giveup "无线备援没连上，不再重试，取消待命（重新插线后恢复）rc=$r $o"; fi
            fi
          fi
        fi
      else
        # 只用有线：线拔了随航就不该再连着（比如之前落到了无线），主动断开，把 iPad 还给你
        if is_connected; then "$CTL" disconnect ${DEVICE:+"$DEVICE"} >/dev/null 2>&1; log "线已拔出：断开随航（只用有线）"; fi
        stop_caffeinate; rm -f "$D/mode"
      fi
    else
      [ -f "$D/caffeinate.pid" ] && ! is_connected && stop_caffeinate
    fi
  fi
  prev=$(date +%s); sleep "$INTERVAL"
done
