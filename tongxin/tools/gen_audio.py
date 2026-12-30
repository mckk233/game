#!/usr/bin/env python3
"""合成全部音效和音乐（只用 numpy + ffmpeg）。用法：tools/gen_audio.py [sfx] [music 名字...]"""
import numpy as np, sys, os, subprocess, wave
from multiprocessing import Pool
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
SR = 32000
def t_(d, sr=SR): return np.arange(int(d * sr)) / sr
def env(n, a, d, sr=SR):
    t = np.arange(n) / sr
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / d)
def filt(x, lo=None, hi=None, sr=SR, soft=0.25):
    f = np.fft.rfftfreq(len(x), 1 / sr); g = np.ones_like(f)
    if hi: g *= 1 / (1 + (f / hi) ** 4)
    if lo: g *= 1 - 1 / (1 + (f / lo) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def noise(n, rg): return rg.uniform(-1, 1, n)
def sweep(d, f0, f1, k=1.0):
    t = t_(d); f = f1 + (f0 - f1) * np.exp(-t * k / d * 5)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def modal(d, f, parts):
    t = t_(d); o = np.zeros_like(t)
    for r, a, dc in parts: o += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / dc)
    return o
BELL = [(0.5, .5, 1.4), (1, 1, 1.1), (1.19, .5, .8), (1.5, .4, .6), (2, .6, .55), (2.51, .3, .35), (3.01, .22, .25), (4.2, .16, .16), (5.4, .1, .1)]
def ks(f, d, rg, bright=.5, damp=.996, pick=.18):
    """拨弦：Karplus-Strong，按块向量化"""
    n = int(d * SR); p = SR / f; N = int(p); frac = p - N
    buf = noise(N + 2, rg); buf = filt(np.tile(buf, 3), hi=1500 + 9000 * bright)[N:2 * N + 2]
    pk = max(1, int(N * pick)); buf = buf - np.roll(buf, pk)
    out = np.zeros(n + N + 4); out[:N + 2] = buf; b = .5 + .5 * (1 - bright) * .25
    i = N + 2
    while i < n:
        m = min(N - 1, n - i)
        a = out[i - N - 2:i - N - 2 + m + 2]
        s0 = a[2:] * (1 - frac) + a[1:-1] * frac
        s1 = a[1:-1] * (1 - frac) + a[:-2] * frac
        out[i:i + m] = damp * (s0 * (1 - .5 * (1 - bright * .75)) + s1 * .5 * (1 - bright * .75)); i += m
    out = out[:n]; e = np.ones(n); k = int(.03 * SR); e[-k:] = np.linspace(1, 0, k)
    return out * e / (np.max(np.abs(out[:N * 4])) + 1e-6)
def norm(x, p=.85): return x * p / (np.max(np.abs(x)) + 1e-9)
def save(name, x, peak=.85):
    x = norm(x, peak); k = min(len(x), int(.01 * SR)); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f'{ROOT}/sfx/{name}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def verb(x, d=.8, wet=.25, seed=3):
    rg = np.random.default_rng(seed); n = int(d * SR); ir = noise(n, rg) * np.exp(-np.arange(n) / SR / (d / 5)); ir = filt(ir, 200, 5000)
    m = len(x) + n; y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m); y = y / (np.max(np.abs(y)) + 1e-9) * np.max(np.abs(x))
    o = np.zeros(m); o[:len(x)] = x; return o * (1 - wet) + y * wet
def mix(*ls):
    n = max(int(o * SR) + len(x) for o, x in ls); r = np.zeros(n)
    for o, x in ls: i = int(o * SR); r[i:i + len(x)] += x
    return r
def sfx():
    rg = np.random.default_rng(7); N = lambda d: noise(int(d * SR), rg); E = lambda d, a, k: env(int(d * SR), a, k)
    def thud(f, d=.4, k=.1): return sweep(d, f * 2.2, f, 2) * E(d, .002, k)
    def grit(d, lo, hi, k): return filt(N(d), lo, hi) * E(d, .002, k)
    def pl(f, d=.6, b=.6): return ks(f, d, rg, b, .992)
    S = {}
    S['tap'] = mix((0, modal(.12, 900, [(1, 1, .02), (2.7, .4, .01)])))
    S['jump'] = mix((0, filt(N(.16), 500, 2600) * E(.16, .02, .05) * .5), (0, sweep(.16, 240, 430, 1) * E(.16, .01, .06) * .5))
    S['land'] = mix((0, thud(75, .22, .05)), (0, grit(.16, 200, 1800, .035) * .5))
    S['swim'] = filt(N(.35), 300, 1500) * E(.35, .08, .09)
    S['switch'] = verb(mix((0, pl(587, .5)), (.05, pl(880, .5)), (0, filt(N(.3), 1500, 7000) * E(.3, .08, .06) * .25)), .5)
    S['conj'] = verb(mix((0, filt(N(.45), 800, 5000) * E(.45, .15, .08) * .5), (.02, pl(784, .5)), (.09, pl(1175, .5)), (.16, pl(1568, .5) * .7)), .7, .35)
    S['lift'] = verb(sum(np.sin(2 * np.pi * f * t_(.5)) * a for f, a in [(523, .5), (784, .4), (1047, .3)]) * E(.5, .12, .15), .6, .4)
    S['bow'] = mix((0, pl(196, .35, .9) * .8), (0, filt(N(.18), 1500, 8000) * E(.18, .004, .04) * .6))
    S['hook'] = mix((0, filt(N(.12), 2500, 9000) * E(.12, .002, .02)), (.04, modal(.4, 1900, [(1, 1, .09), (1.52, .6, .06), (2.7, .4, .04)]) * .7))
    S['no'] = mix((0, thud(130, .14, .05)), (.1, thud(105, .18, .06)))
    S['swing'] = filt(N(.22), 700, 4200) * E(.22, .06, .045)
    S['hit'] = mix((0, thud(120, .2, .045)), (0, grit(.12, 900, 6000, .025) * .7))
    S['hurt'] = mix((0, thud(95, .3, .08)), (0, sweep(.25, 520, 210, 1) * E(.25, .004, .08) * .35), (0, grit(.12, 500, 3000, .03) * .4))
    S['rush'] = mix((0, filt(N(.5), 200, 1500) * E(.5, .08, .14)), (0, sweep(.4, 90, 220, .5) * E(.4, .05, .12) * .5))
    S['clang'] = modal(.6, 720, [(1, .8, .12), (1.58, .7, .16), (2.24, .6, .12), (3.17, .5, .08), (4.43, .4, .05)]) + np.pad(grit(.05, 3000, 12000, .01), (0, int(.6 * SR) - int(.05 * SR)))
    S['die'] = verb(mix((0, sweep(.55, 420, 60, .6) * E(.55, .01, .18) * .6), (0, filt(N(.6), 250, 1800) * E(.6, .03, .16) * .8)), .8, .35)
    S['bossdie'] = verb(mix((0, thud(42, 1.6, .5)), (0, filt(N(2.0), 60, 900) * E(2.0, .02, .5)), (.35, sweep(1.6, 300, 35, .6) * E(1.6, .1, .5) * .7), (.9, modal(2.2, 392, BELL) * .4)), 1.6, .4)
    S['poof'] = filt(N(.35), 250, 2200) * E(.35, .015, .08)
    S['down'] = verb(mix((0, pl(440, .8)), (.16, pl(349, .8)), (.34, pl(262, 1.2))), 1.0, .4)
    S['revive'] = verb(mix((0, pl(523, .8)), (.1, pl(659, .8)), (.2, pl(784, .8)), (.32, pl(1047, 1.2))), 1.0, .4)
    S['rescue'] = verb(mix((0, sweep(.4, 250, 900, .6) * E(.4, .08, .12) * .5), (.08, pl(880, .6) * .6)), .7, .4)
    S['coin'] = mix((0, modal(.3, 1568, [(1, 1, .07), (2.01, .4, .04), (3.2, .2, .02)])), (.06, modal(.4, 2093, [(1, 1, .1), (2.01, .4, .05)])))
    S['heal'] = verb(mix(*[(i * .07, modal(.5, f, [(1, 1, .16), (2, .25, .1)])) for i, f in enumerate([523, 659, 784, 1047])]), .8, .4)
    S['secret'] = verb(mix(*[(i * .1, pl(f, 1.2)) for i, f in enumerate([587, 659, 880, 988, 1175, 1760])]), 1.4, .45)
    S['key'] = verb(mix(*[(i * .08, modal(.6, f, [(1, 1, .14), (2.76, .4, .06)])) for i, f in enumerate([1319, 1568, 2093])]), .8, .35)
    S['check'] = verb(mix((0, filt(N(.7), 200, 1500) * E(.7, .05, .15) * .5), (.05, pl(392, 1.2)), (.17, pl(587, 1.2)), (.29, pl(784, 1.4)), (.29, modal(1.4, 784, BELL) * .25)), 1.3, .4)
    S['win'] = verb(mix(*[(i * .13, pl(f, 1.6)) for i, f in enumerate([392, 440, 587, 659, 784, 880, 1175])], (.95, modal(2.4, 587, BELL) * .5), (.95, thud(65, .6, .18) * .8)), 1.8, .4)
    S['crumble'] = sum(np.roll(grit(.6, 150 + 80 * i, 1800, .05), int(i * .07 * SR)) for i in range(5))
    S['chip'] = mix((0, grit(.12, 500, 5000, .025)), (.03, grit(.1, 800, 6000, .02) * .6))
    S['break'] = mix((0, thud(60, .5, .14)), *[(i * .045, grit(.35, 200, 3500, .05) * (1 - i * .1)) for i in range(7)])
    S['plate'] = mix((0, thud(90, .2, .05)), (.05, modal(.25, 620, [(1, 1, .05), (2.3, .5, .03)]) * .5))
    S['lever'] = mix((0, modal(.15, 480, [(1, 1, .03), (2.8, .6, .02)])), (.09, modal(.2, 330, [(1, 1, .05), (2.8, .6, .03)])))
    S['gear'] = mix(*[(i * .05, modal(.1, 520 + 60 * (i % 2), [(1, 1, .018), (2.9, .5, .01)])) for i in range(5)])
    S['door'] = mix((0, filt(N(.9), 60, 500) * E(.9, .1, .3)), (0, thud(55, .5, .15)), *[(i * .1, modal(.1, 300, [(1, .3, .02), (3.1, .2, .01)])) for i in range(7)])
    S['bell'] = modal(1.9, 660, BELL)
    S['chime'] = verb(mix(*[(i * .09, modal(1.2, f, [(1, 1, .4), (2.76, .3, .15), (5.4, .1, .05)])) for i, f in enumerate([784, 988, 1175, 1568])]), 1.2, .4)
    S['fire'] = filt(N(.7), 180, 2600) * E(.7, .06, .2) * (1 + .5 * np.repeat(noise(70, rg), int(.01 * SR))[:int(.7 * SR)])
    S['burn'] = filt(N(1.3), 300, 5000) * E(1.3, .1, .4) * np.clip(np.repeat(noise(260, rg), int(.005 * SR))[:int(1.3 * SR)] + .5, .1, 1.5)
    S['jet'] = filt(N(.8), 120, 1800) * E(.8, .04, .3)
    S['slam'] = mix((0, thud(48, .7, .2)), (0, grit(.4, 80, 1600, .1) * .8))
    S['boom'] = verb(mix((0, thud(40, 1.1, .3)), (0, filt(N(1.1), 50, 1400) * E(1.1, .003, .25)), (0, grit(.08, 1500, 9000, .02))), 1.0, .3)
    S['drum'] = mix((0, sweep(.7, 210, 72, 2) * E(.7, .002, .2)), (0, grit(.06, 400, 3000, .015) * .6))
    S['snap'] = mix((0, grit(.05, 2000, 12000, .008)), (.02, pl(160, .4, .9)), (.02, grit(.2, 500, 3000, .04) * .4))
    S['splash'] = mix((0, filt(N(.8), 350, 4500) * E(.8, .02, .18)), (.05, sweep(.3, 700, 250, 1) * E(.3, .02, .08) * .25))
    v = t_(1.6); S['roar'] = verb(filt(np.sign(np.sin(2 * np.pi * np.cumsum(70 + 26 * np.sin(v * 3) + 9 * np.sin(v * 47)) / SR)) * .6 + N(1.6)[:len(v)] * .6, 50, 700) * np.minimum(1, v / .25) * np.exp(-np.maximum(0, v - .8) / .3), 1.2, .35)
    for k, x in S.items(): save(k, x, .85 if k not in ('coin', 'tap', 'land', 'jump', 'swim', 'swing') else .5)
    print('sfx', len(S))

# ---------- 音乐 ----------
PENT = {'gong': [0, 2, 4, 7, 9], 'yu': [0, 3, 5, 7, 10], 'shang': [0, 2, 5, 7, 10], 'zhi': [0, 2, 5, 7, 9], 'jue': [0, 3, 5, 8, 10]}
def hz(m): return 440 * 2 ** ((m - 69) / 12)
class Song:
    def __init__(s, bpm, bars, seed):
        s.b = 60 / bpm; s.L = int(bars * 4 * s.b * SR); s.bars = bars; s.buf = {}; s.rg = np.random.default_rng(seed); s.cache = {}
    def add(s, bus, beat, x, g=1.0, pan=0.0):
        if bus not in s.buf: s.buf[bus] = np.zeros((2, s.L))
        i = int(beat * s.b * SR) % s.L; m = len(x); a = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * g
        k = 0
        while k < m:   # 尾巴绕回开头，循环无缝
            c = min(m - k, s.L - i)
            for ch in (0, 1): s.buf[bus][ch, i:i + c] += x[k:k + c] * a[ch]
            k += c; i = 0
    def zheng(s, beat, m, v=1.0, d=2.6, br=.55, pan=0.0, bus='zh'):
        key = (m, br, d)
        if key not in s.cache: s.cache[key] = ks(hz(m), d, s.rg, br, .9965 if m < 62 else .9945)
        s.add(bus, beat + s.rg.normal(0, .008), s.cache[key], v * s.rg.uniform(.88, 1.0), pan)
    def xiao(s, beat, m, dur, v=1.0, prev=None):
        d = dur * s.b + .25; t = t_(d); f = hz(m); vib = 1 + .0065 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - .25) / .4, 0, 1)
        g = f * vib if prev is None else (f + (hz(prev) - f) * np.exp(-t / .035)) * vib
        ph = 2 * np.pi * np.cumsum(g) / SR
        x = np.sin(ph) + .32 * np.sin(2 * ph) + .12 * np.sin(3 * ph) + .05 * np.sin(4 * ph)
        x += filt(noise(len(t), s.rg), f * .8, f * 3) * .22
        e = np.minimum(1, t / .07) * np.clip((d - t) / .22, 0, 1) * (.8 + .2 * np.sin(np.pi * np.clip(t / d, 0, 1)))
        s.add('xi', beat, x * e, v * .5, .15)
    def pad(s, beat, ms, dur, v=1.0, dark=900):
        d = dur * s.b + 1.2; t = t_(d); x = np.zeros_like(t)
        for m in ms:
            for dt in (-.06, .05): 
                ph = hz(m + dt) * t; x += 2 * (ph % 1) - 1
        x = filt(x, 60, dark); e = np.minimum(1, t / 1.0) * np.clip((d - t) / 1.2, 0, 1)
        s.add('pad', beat, x * e, v / len(ms) * .5)
    def bass(s, beat, m, v=1.0, d=1.6): s.zheng(beat, m, v, d, .3, 0, 'bass')
    def drum(s, beat, v=1.0, f=62):
        d = .7; s.add('dr', beat, sweep(d, f * 2.6, f, 2.2) * env(int(d * SR), .002, .2) + np.pad(filt(noise(int(.05 * SR), s.rg), 300, 2500) * .4, (0, int(d * SR) - int(.05 * SR))), v)
    def wood(s, beat, v=1.0, f=900, pan=.4): s.add('pc', beat, modal(.14, f, [(1, 1, .025), (2.6, .5, .012)]), v * .5, pan)
    def cym(s, beat, v=1.0): s.add('pc', beat, filt(noise(int(1.2 * SR), s.rg), 3500, 12000) * env(int(1.2 * SR), .004, .3), v * .35, -.35)
    def shak(s, beat, v=1.0): s.add('pc', beat, filt(noise(int(.07 * SR), s.rg), 5000, 12000) * env(int(.07 * SR), .01, .015), v * .25, .5)
    def render(s, name, vol, wet=.3, room=2.4):
        o = np.zeros((2, s.L)); dry = {'zh': .85, 'xi': .8, 'pad': .8, 'bass': .95, 'dr': .95, 'pc': .5}
        rg = np.random.default_rng(5); n = int(room * SR); sendsum = np.zeros((2, s.L))
        for k, x in s.buf.items():
            g = vol.get(k, 0) / (np.sqrt(np.mean(x ** 2)) + 1e-9) if k in vol else 0
            o += x * g; sendsum += x * g * (.3 if k in ('dr', 'bass') else 1)
        for ch in (0, 1):
            ir = noise(n, rg) * np.exp(-np.arange(n) / SR / (room / 5.5)); ir = filt(ir, 250, 4200); ir /= np.sqrt(np.sum(ir ** 2)); r = np.zeros(s.L); r[:min(n, s.L)] = ir[:s.L]
            o[ch] += np.fft.irfft(np.fft.rfft(sendsum[ch]) * np.fft.rfft(r), s.L) * wet   # 循环卷积
        o *= .15 / (np.sqrt(np.mean(o ** 2)) + 1e-9); a = np.abs(o)   # 固定响度，只压尖峰，保留起伏
        o = np.where(a < .45, o, np.sign(o) * (.45 + .3 * np.tanh((a - .45) / .3)))
        p = f'/tmp/mus_{name}.wav'
        with wave.open(p, 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((o.T * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libvorbis', '-q:a', '2.5', f'{ROOT}/music/{name}.ogg'], check=True); os.remove(p)
        print(name, round(s.L / SR, 1), 's', os.path.getsize(f'{ROOT}/music/{name}.ogg') // 1024, 'KB', flush=True)
def deg(root, sc, i): return root + 12 * (i // 5) + PENT[sc][i % 5]
RH = [[1, 1, 2], [1.5, .5, 1, 1], [1, .5, .5, 2], [2, 1, 1], [.5, .5, 1, 2], [1.5, .5, 2], [3, 1], [1, 1, 1, 1]]
def melody(rg, n, lo, hi, start):
    """动机发展：A A' B A''，每句落在主音或五音附近"""
    def phrase(seed, end):
        r = np.random.default_rng(seed); out = []; p = start; 
        for b in range(4):
            rh = RH[r.integers(len(RH))] if b < 3 else [[2, 2], [4], [1, 3]][r.integers(3)]; t = b * 4
            for j, d in enumerate(rh):
                p = int(np.clip(p + r.choice([-2, -1, -1, 0, 1, 1, 2, 3 if p < start else -3]), lo, hi))
                if b == 3 and j == len(rh) - 1: p = end
                out.append((t, p, d)); t += d
        return out
    s1, s2 = rg.integers(1 << 30), rg.integers(1 << 30)
    A = phrase(s1, 5); A2 = A[:-3] + phrase(s1 + 1, 3)[-3:] if len(A) > 3 else A; B = phrase(s2, 7); C = A[:-2] + phrase(s1 + 2, 5)[-2:]
    o = []
    for i, ph in enumerate([A, A2, B, C]): o += [(t + i * 16, p, d) for t, p, d in ph if t < 16]
    return o
CFG = { # bpm, 根音, 调式, 种子, 气质
    'menu': (66, 50, 'gong', 11, 'calm'), 't0': (92, 50, 'zhi', 21, 'lively'), 't1': (76, 52, 'yu', 32, 'mist'), 't2': (70, 45, 'yu', 43, 'dark'),
    't3': (72, 48, 'shang', 54, 'water'), 't4': (80, 50, 'jue', 65, 'cold'), 't5': (100, 45, 'yu', 76, 'fire'), 't6': (84, 47, 'shang', 87, 'tower'),
    'boss': (138, 45, 'yu', 98, 'boss'), 'final': (146, 43, 'jue', 109, 'boss')}
def music(name):
    bpm, root, sc, seed, mood = CFG[name]; s = Song(bpm, 32, seed); rg = s.rg; mel = melody(rg, 4, 2, 11, 5)
    prog = [[0, 0, 3, 0], [0, 2, 3, 3], [3, 4, 2, 3], [0, 3, 0, 0]]
    for half in (0, 1):
        for sec in range(4):
            for bar in range(4):
                b0 = (half * 16 + sec * 4 + bar) * 4; r = prog[sec][bar]; low = deg(root - 12, sc, r)
                if mood != 'boss':
                    if bar % 2 == 0: s.pad(b0, [low + 12, deg(root, sc, r + 3), deg(root, sc, r + 5 if sec == 2 else r + 2) + 12], 8, 1.0, {'dark': 500, 'cold': 1500, 'fire': 650}.get(mood, 900))
                    s.bass(b0, low + (0 if low > 33 else 12), 1.0, 2.4)
                    if mood in ('lively', 'fire', 'tower'): s.bass(b0 + 2, deg(root - 12, sc, r + 3) if rg.random() < .6 else low + 12, .7)
                    # 分解和弦
                    pat = {'calm': [0, 1, 2, 3], 'lively': [0, .5, 1, 1.5, 2, 2.5, 3, 3.5], 'mist': [0, .75, 1.5, 2.5, 3.25], 'dark': [0, 1.5, 3], 'water': [i * .5 for i in range(8)], 'cold': [0, 1, 1.5, 2.5, 3], 'fire': [0, .5, 1.5, 2, 2.5, 3.5], 'tower': [0, .5, 1, 2, 2.5, 3]}[mood]
                    up = [0, 2, 3, 5, 7, 5, 3, 2]
                    for i, q in enumerate(pat): s.zheng(b0 + q, deg(root, sc, r + up[(i + (bar % 2) * 2) % 8]) + 12, .55 if i else .8, 2.4, .5, -.35 + .1 * (i % 5))
                    if mood in ('lively', 'fire', 'tower') and (half or sec > 0):
                        s.drum(b0, .9); s.drum(b0 + 2.5 if mood != 'fire' else b0 + 1.5, .55, 74)
                        for q in (1, 3): s.wood(b0 + q, .8, 880 if q == 1 else 700)
                        for q in range(8): s.shak(b0 + q / 2, .7 if q % 2 else .35)
                        if mood == 'fire': s.drum(b0 + 3, .7, 58)
                    elif mood in ('dark', 'cold') and bar % 2 == 0: s.drum(b0, .7, 48); s.wood(b0 + 2.5, .5, 520)
                    elif mood in ('mist', 'water') and bar % 4 == 3: s.wood(b0 + 2, .6, 1100); s.wood(b0 + 2.75, .4, 1300)
                    if bar == 0 and sec in (0, 2): s.cym(b0, .6)
                else:
                    for q, v, f in [(0, 1, 52), (.75, .6, 70), (1.5, .8, 60), (2, 1, 52), (2.75, .6, 70), (3, .7, 66), (3.5, .7, 78)]: s.drum(b0 + q, v, f)
                    for q in range(8):
                        s.bass(b0 + q / 2, low + (12 if q in (3, 6) else 0) + (0 if low > 33 else 12), .9 if q % 2 == 0 else .6, .5); s.shak(b0 + q / 2, .8 if q % 2 else .4)
                    for q in range(16): s.zheng(b0 + q / 4, deg(root, sc, r + [0, 3, 5, 3][q % 4] + (2 if sec == 2 else 0)) + 12, .5 if q % 4 else .8, .7, .75, -.3)
                    if bar % 2 == 0: s.pad(b0, [low + 12, low + 19, low + 24], 8, 1.0, 700)
                    if bar == 0: s.cym(b0, 1.0)
                    if bar == 3: 
                        for q in range(8): s.drum(b0 + 2 + q / 4, .35 + q * .07, 85)
        prev = None
        for t, p, d in mel:
            b0 = half * 64 + t; m = deg(root + 12, sc, p); 
            if mood == 'boss':
                if half == 0 or int(t) % 32 < 16: s.zheng(b0, m, 1.0, 1.4, .85, .25); 
                for j in range(int(d * 4)): s.zheng(b0 + j / 4, m, .55, .5, .85, .25)
                if half: s.xiao(b0, m, d, .8, prev)
            elif half == 0 and mood in ('calm', 'dark', 'cold', 'water'):
                if int(t) % 32 >= 16 or mood == 'calm': s.xiao(b0, m, d, 1.0, prev)
                else: s.zheng(b0, m, 1.0, 3.0, .6, .25)
            elif half == 0: s.zheng(b0, m, 1.0, 2.6, .7, .25); s.zheng(b0 + .02, m + 12, .3, 1.6, .7, .3)
            else:
                s.xiao(b0, m, d, 1.0, prev)
                if rg.random() < .35: s.zheng(b0, m, .6, 2.6, .6, .3)
            prev = m
    V = {'zh': .11, 'xi': .085, 'pad': .055, 'bass': .09, 'dr': .1, 'pc': .02}
    if mood == 'boss': V.update(dr=.15, bass=.1, zh=.1, pad=.05, xi=.07, pc=.035)
    if mood in ('dark', 'cold'): V.update(pad=.075, zh=.09)
    s.render(name, V, {'dark': .55, 'cold': .5, 'water': .5, 'mist': .45, 'boss': .18}.get(mood, .32))
if __name__ == '__main__':
    a = sys.argv[1:]
    if not a or 'sfx' in a: sfx()
    ms = [m for m in CFG if not a or m in a]
    if ms:
        with Pool(3) as p: p.map(music, ms, 1)
