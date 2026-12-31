#!/usr/bin/env python3
"""由关卡文件与求解器报告生成 synodia/docs/关卡设计.md
用法：tools/solver/check.sh > 报告.txt; python3 tools/gen_level_doc.py 报告.txt"""
import glob
import os
import re
import sys

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
W = ['', '门槛', '缄默', '光', '天平', '双子', '风与目光', '时停', '塔']
INTRO = ['', '学会三个人的重量。只有压板、门、石匣、紫幕与祭台，没有工具。',
         '引入干扰器：第一件“隔空”起作用的东西。考的是视线，以及工具如何收回。',
         '引入连接器与光：视线、颜色、相交与高度。',
         '引入托举与天平：把同伴当台阶，把重量当动力。',
         '引入双子座台：位置本身变成可以交换的东西。',
         '引入风井与石化之眼：落点由别人决定，危险由石头承受。',
         '引入日晷：让整间屋子的因果停在一刻。',
         '不再引入新规则（只多一枚火种），把前面的一切互相咬合。']
NAMES = {'plate': '压板', 'gate': '光幕门', 'door': '石门', 'jammer': '干扰器', 'connector': '连接器', 'box': '石匣', 'ember': '火种',
         'veil': '紫幕', 'altar': '祭台', 'grille': '铁栅', 'scale': '天平', 'pad': '双子座台', 'vent': '风井', 'eye': '石化之眼',
         'chronos': '日晷', 'fire': '火坛', 'emitter': '光源', 'receiver': '接收器'}
rep = {}
for f in sys.argv[1:]:
    for l in open(f, encoding='utf8'):
        m = re.match(r'(\d-\d)\s', l)
        if m:
            rep[m[1]] = l
out = ['# 关卡设计一览（含剧透）', '',
       '> 由 `tools/gen_level_doc.py` 生成。“最短步数”是求解器找到的最少关键操作数（走到某处、拿、放、交换、托举各算一步，中间走路不算）。',
       '> “两人”一栏是让求解器只用两个人去试的结果：**不可解**表示已搜遍全部状态，确实离不开第三个人。', '',
       '## 设计原则', '',
       '1. **一关一个领悟。** 每关只有一句“启示”，没有两关共用同一句。它要么是新机关的一条推论，要么是旧规则的一次反用。',
       '2. **先给规则，再给矛盾。** 每个世界的第一关让规则自己说话，最后一关让它和之前的规则冲突。',
       '3. **没有多余的东西。** 求解器逐件拿掉道具重试，拿掉任何一件都不再有解。',
       '4. **离不开三个人。** 不是“三个人更快”，而是少一个人就无解。',
       '5. **不考手速。** 没有计时、没有跳跃。所有状态都能停下来讨论；随时可以三人一起重置。', '']
for w in range(1, 9):
    out += [f'## 世界 {w} · {W[w]}', '', INTRO[w], '', '| 关 | 名称 | 用到的机关 | 领悟 | 最短步数 | 两人 |', '|---|---|---|---|---|---|']
    for f in sorted(glob.glob(f'{R}/synodia/levels/0{w}*.lvl')):
        t = open(f, encoding='utf8').read()
        g = lambda k: re.search(rf'^{k} (.+)$', t, re.M)[1]
        i = g('id')
        # 只统计地图里真正出现的字符
        mp = t.split('\nmap\n')[1].split('\nend')[0]
        lg = {m[1]: m[3] for m in (re.match(r'(.)( = )(.+)', l) for l in t.split('\n')) if m}
        kinds = []
        for ch, cl in lg.items():
            if ch in mp:
                for c in cl.split(','):
                    for x in c.split():
                        if x in NAMES and x not in kinds:
                            kinds.append(x)
        for ch, x in (('v', 'veil'), ('+', 'altar'), ('=', 'grille')):
            if ch in mp and ch not in lg and x not in kinds:
                kinds.append(x)
        r = rep.get(i, '')
        st = re.search(r'steps=(\d+)', r)
        two = re.search(r'两人:(\S+)', r)
        tw = {'不可解': '不可解', '未找到': '未找到解（未搜尽）'}.get(two[1], two[1]) if two else '—'
        order = list(NAMES)
        out.append(f"| {i} | {g('name')} | {'、'.join(NAMES[k] for k in sorted(kinds, key=order.index))} | {g('insight')} | {st[1] if st else '—'} | {tw} |")
    out.append('')
open(f'{R}/synodia/docs/关卡设计.md', 'w', encoding='utf8').write('\n'.join(out))
print(len(rep), '关有报告')
