#!/bin/bash
# 联机：三个独立进程经 ENet 连接，各控制一个身体，逐关通关。用法 tests/play_net.sh [关卡前缀]
cd "$(dirname "$0")/.."
ids=$(ls levels | grep "^0*${1:-}" | sed -E 's/0?([0-9])0?([0-9])\.lvl/\1-\2/')
one() {
  local port=$1 lv=$2
  timeout 200 godot --headless --path . -- --host --bot --speed=${SPEED:-8} --port=$port --levels="$lv" 2>&1 | grep -E "通关|失败  |界面给不出|ERROR|SCRIPT|at:" | grep -v object.cpp &
  local h=$!
  sleep 1
  for k in 1 2; do timeout 200 godot --headless --path . -- --join=127.0.0.1 --bot --speed=${SPEED:-8} --port=$port 2>&1 | grep -E "失败  |界面给不出|ERROR|SCRIPT|at:" | grep -v object.cpp | sed "s/^/  [客户端$k] /" & done
  wait
}
export -f one
echo "$ids" | awk '{a[NR%6]=a[NR%6] (a[NR%6]?",":"") $1} END{for(i in a)print 27300+i, a[i]}' | xargs -P 6 -L1 bash -c 'one $0 $1'
