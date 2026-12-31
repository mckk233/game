#!/bin/bash
# 在一台干净的 Ubuntu 上准备导出 APK 所需的环境（不需要 Android Studio）
#   Godot 4.6.3 与导出模板来自 GitHub，签名工具来自 apt
set -e
V=4.6.3-stable
apt-get install -y openjdk-21-jdk-headless apksigner zipalign aapt unzip curl >/dev/null
if ! command -v godot >/dev/null; then
  T=$(mktemp -d); curl -fsSL -o $T/g.zip https://github.com/godotengine/godot/releases/download/$V/Godot_v${V}_linux.x86_64.zip
  mkdir -p /opt/godot && unzip -qo $T/g.zip -d /opt/godot && ln -sf /opt/godot/Godot_v${V}_linux.x86_64 /usr/local/bin/godot; rm -rf $T
fi
D=~/.local/share/godot/export_templates/${V/-/.}
if [ ! -f $D/android_release.apk ]; then
  T=$(mktemp -d); curl -fL -o $T/t.tpz https://github.com/godotengine/godot/releases/download/$V/Godot_v${V}_export_templates.tpz
  mkdir -p $D && unzip -qjo $T/t.tpz templates/android_debug.apk templates/android_release.apk templates/version.txt -d $D; rm -rf $T
fi
S=/opt/android-sdk; mkdir -p $S/platform-tools $S/build-tools/35.0.0
printf '#!/bin/sh\nexit 0\n' > $S/platform-tools/adb; chmod +x $S/platform-tools/adb # 导出只检查它是否存在
ln -sf /usr/bin/apksigner /usr/bin/zipalign $S/build-tools/35.0.0/
C=~/.config/godot/editor_settings-4.6.tres
[ -f $C ] || timeout 60 godot --headless --editor --quit --path "$(dirname "$0")/../../synodia" >/dev/null 2>&1 || true
J=$(dirname $(dirname $(readlink -f $(which java))))
for kv in "export/android/android_sdk_path|$S" "export/android/java_sdk_path|$J"; do
  k=${kv%%|*}; v=${kv##*|}
  if grep -q "^$k" $C; then sed -i "s#^$k = .*#$k = \"$v\"#"  $C; else sed -i "0,/^\[resource\]/s#^\[resource\]#[resource]\n$k = \"$v\"#" $C; fi
done
echo 环境就绪
