#!/bin/sh
# tools/shot.sh out.png args...   截图
cd "$(dirname "$0")/.."
O="$1"; shift
timeout 55 xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 res://tests/shot.tscn -- out="${O%.png}" "$@" 2>&1 | grep -vE "^Godot|^$|OpenGL|leaked|at: |WARNING: Obj|ERROR: [0-9]+ res|Pages in use"
