#!/bin/sh
# tools/ui.sh out.png page=home ...   界面截图
cd "$(dirname "$0")/.."
O="$1"; shift
timeout 55 xvfb-run -a -s "-screen 0 ${RES:-1280x720}x24" godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 --resolution ${RES:-1280x720} res://tests/ui.tscn -- out="${O%.png}" "$@" 2>&1 | grep -vE "^Godot|^$|OpenGL|leaked|at: |WARNING: Obj|ERROR: [0-9]+ res|Pages in use"
