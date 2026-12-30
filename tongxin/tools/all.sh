#!/bin/bash
# 并行自动通关全部关卡：tools/all.sh [附加参数，如 god diff=2]
cd "$(dirname "$0")/.."
for r in 1,5,9,13,17,21,25,29,33 2,6,10,14,18,22,26,30,34 3,7,11,15,19,23,27,31,35 4,8,12,16,20,24,28,32; do
  timeout 170 "${GODOT:-godot}" --headless --fixed-fps 60 --path . -s tests/play.gd -- ${r//,/ } "$@" 2>&1 | grep -E "通过|失败|第.*步骤|RESULT|SCRIPT ERROR|   at: .*gd" &
done
wait
