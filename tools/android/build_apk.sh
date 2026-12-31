#!/bin/bash
# 导出 APK：tools/android/build_apk.sh [输出路径]
set -e
R=$(cd "$(dirname "$0")/../.." && pwd); O=${1:-$R/synodia.apk}
K=$R/tools/android/debug.keystore # 不入库。换了钥匙就不能覆盖安装旧版，请自己备份
[ -f "$K" ] || keytool -genkeypair -keystore "$K" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Synodia Debug,O=Synodia"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$K GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
godot --headless --path "$R/synodia" --export-release Android "$O" 2>&1 | grep -iE "error|warn|fail" || true
apksigner verify --print-certs "$O" | head -2
aapt dump badging "$O" | grep -E "^package|native-code|sdkVersion|targetSdk"
ls -lh "$O"
