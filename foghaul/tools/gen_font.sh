#!/bin/sh
# 从思源黑体(OFL 许可)生成常用汉字子集
cd "$(dirname "$0")/.."
python3 - > /tmp/chars.txt <<'P'
s=''.join(chr(i) for i in range(32,127))+'·—…“”‘’《》「」【】，。！？；：、（）％×÷→←↑↓↻⟳●○◆◇■□▲△▼▽★☆✓✕≥≤¥°'
for h in range(0xB0,0xF8):
    for l in range(0xA1,0xFF):
        try: s+=bytes([h,l]).decode('gb2312')
        except: pass
print(s)
P
pyftsubset /usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc --font-number=2 --text-file=/tmp/chars.txt --output-file=assets/font.otf --layout-features='' --no-hinting --desubroutinize
