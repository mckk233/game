#!/bin/bash
# 单机：机器人用真实走位与界面操作通关全部关卡。用法 tests/play_solo.sh [关卡前缀]
cd "$(dirname "$0")/.."
ids=$(ls levels | grep "^0*${1:-}" | sed -E 's/0?([0-9])0?([0-9])\.lvl/\1-\2/')
run() { timeout 170 godot --headless --path . -- --solo --bot --speed=12 --levels="$1" 2>&1 | grep -E "通关|失败  |界面给不出|ERROR|SCRIPT|at:" | grep -v object.cpp; }
export -f run
# 关卡按长短交错分成 12 份并行
echo "$ids" | awk '{a[NR%12]=a[NR%12] (a[NR%12]?",":"") $1} END{for(i in a)print a[i]}' | xargs -P 8 -I{} bash -c 'run {}' | sort
