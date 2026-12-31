#!/bin/bash
# 给每一关拍俯瞰与实景：tests/tour.sh 输出目录 [关卡前缀…]
cd "$(dirname "$0")/.."; out=$1; shift; [ $# -eq 0 ] && set -- 1 2 3 4 5 6 7 8
printf "%s\n" "$@" | xargs -P 2 -I{} bash -c 'timeout 200 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --audio-driver Dummy --resolution 640x360 -- --tour={} --shot='"$out"' --nocards 2>&1 | grep -E "SCRIPT|ERROR" | grep -vE "RID|leak" | head -5'
