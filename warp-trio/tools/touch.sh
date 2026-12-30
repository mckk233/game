#!/bin/sh
# 触屏流程测试
cd "$(dirname "$0")/.."
timeout 80 xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 res://tests/touch.tscn 2>&1 | grep -E "PASS|FAIL|====|^ERROR: [^0-9P]|SCRIPT|gd:"
