#!/bin/sh
# 并行检查所有（或指定）关卡：./check.sh 03 04 ...
cd "$(dirname "$0")"; L=../../synodia/levels; [ $# -eq 0 ] && set -- ""
for p in "$@"; do ls $L/$p*.lvl; done | JOBS=1 xargs -P4 -I{} ./target/release/solver check {} --cap 600000 --cap2 250000 | sort -V
