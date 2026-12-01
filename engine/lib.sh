# 公共函数（被 watcher / run 引用）
D="$HOME/.padbook"; CTL="$D/sidecarctl"; LOG="$HOME/Library/Logs/padbook/padbook.log"
log(){ echo "$(date '+%F %T') $(echo "$*" | tr '\n' ' ')" >> "$LOG"; }
is_connected(){ "$CTL" connected >/dev/null 2>&1; }
ipad_on_usb(){ ioreg -p IOUSB -l -w0 2>/dev/null | grep -q 'iPad'; }
start_caffeinate(){ [ "${CAFFEINATE:-1}" = 1 ] || return 0
  # 三键休眠进行中（do-sleep.sh 留的标记，2 分钟内有效）：不要把防睡眠开回来
  [ -f "$D/sleeping" ] && [ $(( $(date +%s) - $(stat -f %m "$D/sleeping" 2>/dev/null || echo 0) )) -lt 45 ] && return 0
  [ -f "$D/caffeinate.pid" ] && kill -0 "$(cat "$D/caffeinate.pid")" 2>/dev/null && return 0
  ( caffeinate -dimsu >/dev/null 2>&1 & echo $! > "$D/caffeinate.pid" ); }   # 放在子 shell 里启动，结束时不会往错误日志里刷 Terminated
stop_caffeinate(){ [ -f "$D/caffeinate.pid" ] && kill "$(cat "$D/caffeinate.pid")" 2>/dev/null; rm -f "$D/caffeinate.pid"; }
after_connect(){ start_caffeinate
  # 可选：displayplacer 设置 iPad 分辨率/主屏（参数从 `displayplacer list` 最后一行复制到 config 的 DISPLAYPLACER_ARGS）
  if [ -n "$DISPLAYPLACER_ARGS" ]; then
    DP=$(command -v displayplacer || ls /usr/local/bin/displayplacer /opt/homebrew/bin/displayplacer 2>/dev/null | head -1)
    [ -n "$DP" ] && { sleep 2; eval "\"$DP\" $DISPLAYPLACER_ARGS" >> "$LOG" 2>&1; log "displayplacer 已应用"; }
  fi; }
# 连接：结果放在全局变量 RC（退出码）和 OUT（文字）里
# 加锁：后台监测和快捷指令同时发起连接会互相打断，系统会弹“无法发起随航”。后来的那个等前一个做完再看。
pad_ready(){ [ -x "$D/vdisplay" ] && [ -f "$HOME/Library/LaunchAgents/com.padbook.vdisplay.plist" ] || return 0   # 没装垫底屏服务：不检查
  "$D/vdisplay" --list 2>/dev/null | grep -Eq '垫底|真显示器'; }
pad_wait(){ local t=0 w=0; while ! pad_ready; do [ $w = 0 ] && { w=1; log "垫底虚拟屏还没就绪，等它起来再连"; }
    t=$((t+2)); [ $t -gt "${PAD_WAIT:-45}" ] && return 1; sleep 2; done; return 0; }
LOCK="$D/connect.lock"
do_connect(){ local i=0 age mine=0
  while :; do
    mkdir "$LOCK" 2>/dev/null && { mine=1; break; }
    age=$(( $(date +%s) - $(stat -f %m "$LOCK" 2>/dev/null || echo 0) ))
    if [ $age -gt 90 ]; then rmdir "$LOCK" 2>/dev/null; continue; fi   # 超过 90 秒的锁视为残留
    i=$((i+1)); [ $i -gt 60 ] && break; sleep 0.5                       # 最多等 30 秒，等不到也继续（不占锁）
  done
  _do_connect; [ $mine = 1 ] && rmdir "$LOCK" 2>/dev/null; return 0; }
_do_connect(){ RC=0; OUT="already connected"
  # 先唤醒显示器：没接显示器开机时，系统的显示输出可能处于休眠，随航连上了 iPad 也是黑的
  ( caffeinate -u -t 10 >/dev/null 2>&1 & )
  is_connected && { after_connect; return; }
  # 垫底虚拟屏（或真显示器）还没就绪就不能连：随航会成为唯一的显示器，系统 1 秒内把它断开，iPad 闪回锁屏。
  # Mac 刚开机的前一分多钟就是这种状态，所以先等，最多 PAD_WAIT 秒。
  pad_wait || { RC=7; OUT="the Mac is still starting up (placeholder display not ready); not connecting yet"; return; }
  local werr=""
  # 只用有线（WIRED_ONLY=1，默认）：没插线就不连，有线失败也不退回无线，保证不会在同一 Wi‑Fi 下悄悄占用 iPad
  if [ "${WIRED_ONLY:-1}" = 1 ]; then
    if ! ipad_on_usb; then
      # 有线连接成功过（armed）而线临时拔了：允许无线顶上，避免整套画面断掉；没连过有线则绝不自动走无线
      if [ "${WIRED_FALLBACK:-1}" = 1 ] && [ -f "$D/armed" ]; then
        OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} 2>&1); RC=$?
        [ $RC -eq 0 ] && { OUT="$OUT (wireless fallback)"; echo wireless > "$D/mode"; after_connect; }
        return
      fi
      # 用户手动点“一键随航”且没插线：主动发起一次无线。不会自动重连；插上数据线后由监测程序切回有线
      if [ "${MANUAL:-0}" = 1 ] && [ "${WIRELESS_MANUAL:-1}" = 1 ]; then
        # 先写“连接中”标记再连：连接要几秒，期间监测程序看到随航已连上，不能把它当“只用有线”断开
        rm -f "$D/armed"; echo pending > "$D/manual"
        OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} 2>&1); RC=$?
        if [ $RC -eq 0 ]; then OUT="$OUT (wireless, started manually; plugging in the cable switches back to wired)"; echo wireless > "$D/mode"; echo active > "$D/manual"; after_connect
        else rm -f "$D/manual"; fi
        return
      fi
      RC=6; OUT="the iPad is not plugged in (wired-only mode)"; return
    fi
    OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} --wired 2>&1); RC=$?
    if [ $RC -eq 4 ]; then sleep 3; ipad_on_usb && { OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} --wired 2>&1); RC=$?; }; fi
    [ $RC -eq 0 ] && { OUT="$OUT (wired)"; echo wired > "$D/mode"; rm -f "$D/manual"; [ "${WIRED_FALLBACK:-1}" = 1 ] && touch "$D/armed"; after_connect; }
    return
  fi
  # 有线只在 iPad 确实插在 USB 上时才尝试（没插线时强制有线必然失败，白等）
  if [ "${WIRED:-1}" = 1 ] && ipad_on_usb; then
    OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} --wired 2>&1); RC=$?
    [ $RC -eq 0 ] && { OUT="$OUT (wired)"; after_connect; return; }
    # 2=没设备 3=名称不对：换无线也一样，不用再试
    { [ $RC -eq 2 ] || [ $RC -eq 3 ]; } && return
    # 线插着却连不上，多半是 iPad 还没准备好：等 3 秒再试一次有线，仍不行才退回无线
    sleep 3; ipad_on_usb && { OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} --wired 2>&1); RC=$?
      [ $RC -eq 0 ] && { OUT="$OUT (wired, 2nd try)"; after_connect; return; }; }
    werr="$OUT"
  fi
  OUT=$("$CTL" connect ${DEVICE:+"$DEVICE"} 2>&1); RC=$?
  if [ $RC -eq 0 ]; then OUT="$OUT (wireless)"; after_connect
  elif [ -n "$werr" ]; then OUT="$OUT
wired failure: $werr"; fi; }
