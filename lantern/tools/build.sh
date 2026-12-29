#!/bin/bash
# 用法：GODOT=/路径/godot tools/build.sh   （需已装 4.4.1 导出模板、Android SDK build-tools 34、JDK 17+，并在编辑器设置里填好 SDK/JDK 路径）
set -e
cd "$(dirname "$0")/.."
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/signing/lantern.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=lantern GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${KEYPASS:?先设置 KEYPASS，见 signing/README.txt}"
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --export-release Android "$PWD/chendenghao.apk"
