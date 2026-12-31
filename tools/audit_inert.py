#!/usr/bin/env python3
"""找“摆设机关”：逐条去掉图例里的子句，若三人最短解法不变、两人依旧无解，说明它没有起作用。
用法：python3 tools/audit_inert.py [关卡前缀…]（先编译求解器）"""
import glob
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
S = f'{R}/tools/solver/target/release/solver'


def solve(txt, players=3):
    with tempfile.NamedTemporaryFile('w', suffix='.lvl', encoding='utf8') as f:
        f.write(txt)
        f.flush()
        try:
            o = subprocess.run([S, 'solve', f.name, '-q', '--players', str(players), '--cap', '1500000'], capture_output=True, text=True, timeout=40, env={**os.environ, 'JOBS': '1'}).stdout
        except subprocess.TimeoutExpired:
            return '?'
    m = re.search(r'SOLVED steps=(\d+)', o)
    return int(m[1]) if m else ('无解' if 'complete=true' in o else '?')


def variants(t):
    head, rest = t.split('\nend\n', 1)
    lines = rest.split('\n')
    mp = head.split('\nmap\n')[1]
    for i, l in enumerate(lines):
        m = re.match(r'(.) = (.+)', l)
        if not m or m[1] not in mp:
            continue
        cl = [c.strip() for c in m[2].split(',')]
        for k, c in enumerate(cl):
            kind = c.split()[0]
            if kind in ('veil', 'nodrop', 'gate', 'door', 'eye', 'water', 'grille', 'block', 'pad', 'vent'):
                rep = 'wall' if kind == 'eye' else None
                n = cl[:k] + ([rep] if rep else []) + cl[k + 1:]
                yield f'{m[1]}: {c}', head + '\nend\n' + '\n'.join(lines[:i] + [f"{m[1]} = {', '.join(n) or 'h 0'}"] + lines[i + 1:])
    for ch, nm in (('v', '紫幕 v'), ('=', '铁栅 ='), ('~', '水 ~')):
        if ch in mp and not re.search(rf'^{ch} = ', rest, re.M):
            yield nm, t.replace('\nmap\n' + mp, '\nmap\n' + mp.replace(ch, '.'))


def one(f):
    t = open(f, encoding='utf8').read()
    b = solve(t)
    out = []
    for nm, v in variants(t):
        # 三个人的最短解法不变，且两个人依旧无解，才算摆设
        if solve(v) == b and solve(v, 2) == solve(t, 2):
            out.append(nm)
    return f"{os.path.basename(f)[:4]} 最短 {b} 步" + (f"  ← 去掉后不变：{'； '.join(out)}" if out else '')


pre = sys.argv[1:] or ['']
fs = [f for p in pre for f in sorted(glob.glob(f'{R}/synodia/levels/{p}*.lvl'))]
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(one, fs):
        print(r, flush=True)
