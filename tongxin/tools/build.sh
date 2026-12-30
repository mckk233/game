#!/bin/bash
# 用法：KEYPASS=签名密码 GODOT=/路径/godot tools/build.sh
# 需要：Godot 4.4.1 + 官方导出模板、JDK 17+、带 apksigner 的 build-tools（编辑器设置里填好 SDK / JDK 路径）
set -e
cd "$(dirname "$0")/.."
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${KEYSTORE:-$PWD/signing/tongxin.keystore}" GODOT_ANDROID_KEYSTORE_RELEASE_USER=tongxin GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${KEYPASS:?先设置 KEYPASS}"
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --export-release Android "$PWD/tongxin.apk"
