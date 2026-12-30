#!/bin/bash
# tools/net.sh "1,2" [延迟ms=35] [抖动ms=20] [丢包%=2] [port=24700] [quit=步号:第三人掉线重进] [断网起点 时长]  三进程联机测试
cd "$(dirname "$0")/.."
L=$1; D=${2:-35}; J=${3:-20}; P=${4:-2}; PORT=${5:-24700}; Q=$6; LP=$((PORT+1))
G="timeout ${T:-110} godot --headless --max-fps 60 --audio-driver Dummy res://tests/net.tscn --"
python3 tests/lag.py $LP $PORT $D $J $P $7 $8 & R=$!
F='^Godot|^$|leaked|at: |WARNING|res://|Pages in use|resources still'
$G role=host id=0 port=$PORT levels=$L $V 2>&1 | grep -vE "$F" & H=$!
sleep 1
$G role=join id=1 ip=127.0.0.1:$LP $V 2>&1 | grep -vE "$F" &
( if [ -n "$Q" ]; then $G role=join id=2 ip=127.0.0.1:$LP quit=$Q 2>&1 | grep -vE "$F"; sleep 1; fi
  $G role=join id=2 ip=127.0.0.1:$LP 2>&1 | grep -vE "$F" ) &
wait $H; sleep 1; kill $R; wait 2>/dev/null
