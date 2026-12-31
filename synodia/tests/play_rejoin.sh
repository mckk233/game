#!/bin/bash
# 掉线重连：关卡进行中强杀一名客户端再重新加入，三人仍应通关
cd "$(dirname "$0")/.."
lv=${1:-4-4}; port=27950
F="通关|失败  |SCRIPT|界面给不出"
timeout 100 godot --headless --path . -- --host --bot --speed=3 --port=$port --levels=$lv 2>&1 | grep -E "$F" & h=$!
sleep 1
timeout 100 godot --headless --path . -- --join=127.0.0.1 --uid=a --bot --speed=3 --port=$port 2>&1 | grep -E "$F" &
sleep 0.5
godot --headless --path . -- --join=127.0.0.1 --uid=b --bot --speed=3 --port=$port >/dev/null 2>&1 & v=$!
for k in 1 2; do
  sleep 6; kill -9 $v 2>/dev/null && echo "第 $k 次强杀客户端"; sleep 1
  godot --headless --path . -- --join=127.0.0.1 --uid=b --bot --speed=3 --port=$port >/dev/null 2>&1 & v=$!
done
wait $h; kill $v 2>/dev/null
