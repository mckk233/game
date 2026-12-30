#!/bin/sh
# 并行验证关卡: tools/lv.sh "1 2 3" [v]
cd "$(dirname "$0")/.."
for m in $1; do sleep 0.2; timeout ${T:-50} godot --headless --fixed-fps 60 res://tests/run.tscn -- levels=$m $2 2>&1 | grep -vE "^Godot|^$|leaked|at: |WARNING: Obj|ERROR: [0-9]+ res|Pages in use|结束" | awk "!seen[\$0]++" | head -${N:-12} & done; wait
