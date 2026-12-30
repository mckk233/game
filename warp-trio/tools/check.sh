#!/bin/sh
# 语法检查：重建类缓存并加载全部脚本
cd "$(dirname "$0")/.."
timeout 60 godot --headless --import >/tmp/wt_import.log 2>&1
timeout 40 godot --headless res://tests/check.tscn 2>&1 | grep -E "Parse Error|Compile Error|BAD|at: GDScript|SCRIPT ERROR" | head -${1:-40}
