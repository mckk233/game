#!/usr/bin/env python3
"""把 Noto Sans SC 裁成：GB2312 一级汉字 + 项目里出现过的所有字符。用法: tools/font.py 源字体.otf"""
import glob, os, subprocess, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
chars = set(chr(c) for c in range(0x20, 0x7f))
for hi in range(0xB0, 0xD8):
    for lo in range(0xA1, 0xFF):
        try: chars.add(bytes([hi, lo]).decode("gb2312"))
        except UnicodeDecodeError: pass
for f in glob.glob(root + "/**/*.gd", recursive=True):
    chars |= set(open(f, encoding="utf-8").read())
chars |= set("，。、；：？！“”‘’（）《》【】—…·×÷±℃°←→↑↓↺↻◎●○■□▲△▼▽◆◇★☆✓✕①②③④⑤⑥⑦⑧⑨")
chars = {c for c in chars if ord(c) >= 0x20}
txt = "/tmp/warp_chars.txt"
open(txt, "w", encoding="utf-8").write("".join(sorted(chars)))
subprocess.check_call(["pyftsubset", sys.argv[1], "--text-file=" + txt, "--output-file=" + root + "/assets/font/ui.otf",
    "--layout-features=kern,palt,liga", "--no-hinting", "--desubroutinize", "--name-IDs=1,2,3,4,5,6,13,14"])
os.remove(txt)
print(len(chars), os.path.getsize(root + "/assets/font/ui.otf"))
