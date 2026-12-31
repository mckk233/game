#!/bin/bash
# 截图（软件渲染也能用）。用法：tests/shot.sh "名称 参数…" ["名称 参数…"] …
#   例：tests/shot.sh "a --solo --level=3-4 --view=2" "b --solo --level=6-3 --run=5"
#   GL=0 时使用手机上实际采用的 Vulkan Mobile 渲染器（没有显卡时每张约两分钟）
cd "$(dirname "$0")/.."
out="${SHOTS:-/tmp/claude-0/s/251450700615/scratchpad/shots}"; mkdir -p "$out"
if [ "${GL:-1}" = 1 ]; then R="--rendering-driver opengl3 --rendering-method gl_compatibility"; else R="--rendering-driver vulkan --rendering-method mobile"; fi
for s in "$@"; do
  set -- $s; n=$1; shift
  timeout "${LIMIT:-100}" xvfb-run -a -s "-screen 0 1280x720x24" godot --path . $R --fixed-fps 30 --audio-driver Dummy --resolution ${RES:-800x450} -- --shot="$out" --name="$n" --nocards --off=${OFF:-msaa,ssao,hires} "$@" 2>&1 | grep -E "ERROR|error|at:" | grep -vE "leak|RID|object.cpp|ALSA|environment|cpu-note" | head -8 &
  while [ $(jobs -r | wc -l) -ge 2 ]; do sleep 0.3; done
done
wait
