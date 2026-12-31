#!/bin/bash
# 联机：三个独立进程经 ENet 连接，各控制一个身体，逐关通关。
#   tests/play_net.sh [关卡前缀]
#   LAG="60 20 3" SPEED=3 tests/play_net.sh      # 经中继加入 60±20ms 单程延迟与 3% 丢包
cd "$(dirname "$0")/.."
ids=$(ls levels | grep "^0*${1:-}" | sed -E 's/0?([0-9])0?([0-9])\.lvl/\1-\2/')
one() {
  local port=$1 lv=$2 jp=$1 px=
  F="迟滞|退回|过期|通关|失败  |界面给不出|ERROR|SCRIPT|at:"; N="object.cpp|RID alloc|_free_rids"
  if [ -n "$LAG" ]; then jp=$((port + 500)); python3 tests/lag_proxy.py $jp $port $LAG & px=$!; fi
  timeout ${LIMIT:-200} godot --headless --path . -- --host --bot --speed=${SPEED:-8} --port=$port --levels="$lv" 2>&1 | grep -E "$F" | grep -vE "$N" &
  local h=$!
  sleep 1
  for k in 1 2; do timeout ${LIMIT:-200} godot --headless --path . -- --join=127.0.0.1 --uid=c$k --bot --speed=${SPEED:-8} --port=$jp 2>&1 | grep -E "$F" | grep -vE "$N" | sed "s/^/  [客户端$k] /" & done
  wait $h
  [ -n "$px" ] && kill $px
  wait
}
export -f one
n=${JOBS:-6}
echo "$ids" | awk -v n=$n '{a[NR%n]=a[NR%n] (a[NR%n]?",":"") $1} END{for(i in a)print 27300+i, a[i]}' | xargs -P $n -L1 bash -c 'o=$(one $0 $1 2>&1); echo "$o"' # 每组整段输出，避免互相穿插
