#!/bin/sh
# 机制测试: tools/mech.sh ["名字 名字"] [v]；不带参数跑全部
cd "$(dirname "$0")/.."
if [ -z "$1" ]; then timeout 110 godot --headless --fixed-fps 60 res://tests/run.tscn -- mech 2>&1 | grep -E "PASS|FAIL|===="; exit; fi
for m in $1; do timeout 40 godot --headless --fixed-fps 60 res://tests/run.tscn -- mech=$m $2 2>&1 | grep -v "^Godot\|^$" & done; wait
