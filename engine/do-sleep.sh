#!/bin/bash
# 三键休眠执行的动作：停掉防睡眠 → pmset sleepnow → 之后把电源记录写进日志。
# 实测（2026-11-30）：sleepnow 会先进入“半睡”（DarkWake，屏幕关、随航断），约 15 秒后才真正睡下；
# 这段时间只要碰一下键盘或触控板就会被立刻唤醒。所以这里不做“没睡着就再试”的兜底（上一版的兜底还会弹出自动化授权窗口）。
D="$HOME/.padbook"; LOG="$HOME/Library/Logs/padbook/hotkeys.log"
say(){ echo "$(date '+%F %T') do-sleep: $*" >> "$LOG"; }
touch "$D/sleeping"        # 45 秒内后台监测不重连随航、不重开防睡眠（否则会把刚要睡的 Mac 弄醒）
say "停掉防睡眠进程: $(pgrep -x caffeinate | tr '\n' ' ')；电源: $(pmset -g batt | sed -n 1p | cut -c1-40)"
pkill -x caffeinate; rm -f "$D/caffeinate.pid"
sleep 0.5
t0=$(date +%s)
say "pmset sleepnow -> $(pmset sleepnow 2>&1 | tr '\n' ' ')"
( sleep 40; el=$(( $(date +%s) - t0 ))
  { echo "$(date '+%F %T') do-sleep: 距离按键 ${el}s（远大于 40 说明真睡过）。电源记录:"; pmset -g log | grep -E '[[:space:]](Sleep|Wake|DarkWake)[[:space:]]' | tail -4 | cut -c1-175; } >> "$LOG" 2>&1 ) >/dev/null 2>&1 &
exit 0
