#!/bin/sh
# 导出安卓包：GODOT=godot 可执行文件路径，产物 ../release/foghaul.apk
# debug.keystore 是公开的调试签名，只为朋友间覆盖升级时签名一致；要上架请换自己的
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../release
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/debug.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
"${GODOT:-godot}" --headless --path . --export-release Android ../release/foghaul.apk
