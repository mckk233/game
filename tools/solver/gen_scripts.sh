#!/bin/sh
# 生成每关的最优解回放脚本 + 随机漫步脚本，供 Godot 端做一致性测试
cd "$(dirname "$0")"; O=../../synodia/tests/scripts; mkdir -p $O
ls ../../synodia/levels/${1:-}*.lvl | JOBS=1 xargs -P4 -I{} sh -c 'n=$(basename {} .lvl); ./target/release/solver script {} --cap 8000000 > '$O'/$n.sol; for s in 1 2 3; do ./target/release/solver walk {} --n 40 --seed $s; done > '$O'/$n.walk'
