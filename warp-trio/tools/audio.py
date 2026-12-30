#!/usr/bin/env python3
"""合成全部音效与两首环境音乐(无外部素材)。"""
import os, wave
import numpy as np
R = 22050
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(7)

def t(d): return np.arange(int(R * d)) / R
def env(x, a=0.005, r=0.08):
    n = len(x); e = np.ones(n); na = max(1, int(R * a)); nr = max(1, int(R * r))
    e[:na] = np.linspace(0, 1, na); nr = min(nr, n); e[-nr:] *= np.linspace(1, 0, nr) ** 1.5
    return x * e
def sweep(f0, f1, d, shape=1.0):
    x = t(d); k = (x / d) ** shape; f = f0 * (f1 / f0) ** k
    return np.sin(2 * np.pi * np.cumsum(f) / R)
def tri(f, d): return 2 / np.pi * np.arcsin(np.sin(2 * np.pi * f * t(d)))
def noise(d): return rng.uniform(-1, 1, int(R * d))
def lp(x, fc):
    a = 1 - np.exp(-2 * np.pi * np.asarray(fc, float) / R); y = np.empty_like(x); s = 0.0
    a = np.broadcast_to(a, x.shape)
    for i in range(len(x)): s += a[i] * (x[i] - s); y[i] = s
    return y
def hp(x, fc): return x - lp(x, fc)
def dec(d, k): return np.exp(-k * t(d))
def mix(*a):
    n = max(len(x) for x in a); o = np.zeros(n)
    for x in a: o[:len(x)] += x
    return o
def at(x, s): return np.concatenate([np.zeros(int(R * s)), x])
def save(k, x, g=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * g
    w = wave.open(os.path.join(out, k + ".wav"), "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()

save("shoot", env(sweep(980, 240, .22, .6) * dec(.22, 9) + .35 * sweep(1960, 300, .22, .5) * dec(.22, 14) + .2 * hp(noise(.22), 3000) * dec(.22, 30)))
save("shoot_bad", env(sweep(420, 130, .16) * dec(.16, 14) + .4 * lp(noise(.16), 900) * dec(.16, 25)), .6)
save("portal_open", env(mix(sweep(180, 720, .34, .7) * dec(.34, 5), .5 * sweep(361, 1450, .34, .7) * dec(.34, 7), .25 * lp(noise(.34), np.linspace(500, 5000, int(R * .34))) * dec(.34, 6)), .01, .12), .7)
save("portal_close", env(mix(sweep(700, 140, .28) * dec(.28, 7), .3 * sweep(1400, 300, .28) * dec(.28, 9)), .005, .1), .55)
save("pass", env(lp(noise(.32), np.concatenate([np.linspace(400, 3500, int(R * .12)), np.linspace(3500, 300, int(R * .32) - int(R * .12))])) + .5 * sweep(150, 420, .32) * dec(.32, 6), .03, .15), .6)
save("jump", env(sweep(230, 380, .12) * dec(.12, 12) + .3 * lp(noise(.12), 1200) * dec(.12, 30)), .5)
save("land", env(sweep(130, 55, .16) * dec(.16, 16) + .5 * lp(noise(.16), 700) * dec(.16, 28)), .7)
save("step", env(sweep(170, 80, .07) * dec(.07, 40) + .6 * lp(noise(.07), 1500) * dec(.07, 60)), .5)
save("boing", env(np.sin(2 * np.pi * (np.cumsum(220 + 240 * t(.4) / .4 + 60 * np.sin(2 * np.pi * 17 * t(.4)) * dec(.4, 5)) / R)) * dec(.4, 6) + .3 * sweep(440, 900, .4) * dec(.4, 9), .004, .1), .7)
save("plate", env(mix(sweep(90, 60, .1) * dec(.1, 20) * 1.2, at(sweep(260, 1100, .3, .6) * dec(.3, 7), .03), .4 * hp(noise(.2), 1500) * dec(.2, 20))), .8)
save("splat", env(lp(noise(.13), np.linspace(2600, 350, int(R * .13))) * dec(.13, 20) + .5 * sweep(320, 110, .13) * dec(.13, 22)), .6)
save("press", env(mix(sweep(300, 170, .08) * dec(.08, 30), at(sweep(520, 480, .09) * dec(.09, 25), .05), .4 * lp(noise(.06), 2500) * dec(.06, 60))), .7)
save("tick", env(tri(1500, .035) * dec(.035, 90)), .45)
def bell(f, d, k): return sum(a * np.sin(2 * np.pi * f * m * t(d)) * dec(d, k * (1 + .5 * i)) for i, (m, a) in enumerate([(1, 1), (2.0, .4), (3.01, .2), (4.2, .1)]))
save("sig_on", env(mix(bell(659, .3, 9), at(bell(988, .4, 8), .09))), .6)
save("sig_off", env(mix(bell(587, .25, 11), at(bell(392, .32, 10), .09))), .5)
save("door", env(lp(noise(.42), 900) * np.clip(np.sin(np.pi * t(.42) / .42), 0, 1) * .8 + .5 * sweep(95, 150, .42) * np.sin(np.pi * t(.42) / .42) + at(sweep(120, 50, .08) * dec(.08, 30), .34)[:int(R * .42)], .01, .05), .7)
save("grab", env(mix(sweep(420, 640, .1) * dec(.1, 18), .3 * sweep(840, 1280, .1) * dec(.1, 25))), .5)
save("fizz", env(hp(noise(.6), 2500) * dec(.6, 6) + .5 * sweep(1800, 200, .6) * dec(.6, 7), .01, .2), .5)
save("spawn", env(sum(at(bell(f, .35, 9) * .7, i * .06) if False else np.pad(bell(f, .35, 9), (int(R * i * .06), int(R * (3 - i) * .06)))[:int(R * .53)] for i, f in enumerate([392, 523, 659, 784]))), .5)
save("die", env(mix(sweep(520, 60, .55, .7) * dec(.55, 4), .5 * lp(noise(.55), np.linspace(4000, 200, int(R * .55))) * dec(.55, 6)), .005, .2), .7)
save("checkpoint", env(sum(np.pad(bell(f, .5, 6), (int(R * i * .1), int(R * (2 - i) * .1)))[:int(R * .7)] for i, f in enumerate([523, 659, 988]))), .55)
save("turret_see", env(mix(tri(880, .09), at(tri(1174, .12), .11)), .005, .04), .45)
save("turret_off", env(mix(tri(988, .1), at(tri(660, .12), .11), at(tri(392, .22) * dec(.22, 8), .24)), .005, .08), .45)
save("shot", env(hp(noise(.09), 800) * dec(.09, 45) + .6 * sweep(400, 90, .09) * dec(.09, 40)), .6)
save("orb", env(sweep(300, 900, .3, .5) * dec(.3, 6) + .4 * np.sin(2 * np.pi * 57 * t(.3)) * tri(700, .3) * dec(.3, 5), .01, .12), .5)
save("bounce", env(bell(1175, .22, 16) + .4 * hp(noise(.22), 3000) * dec(.22, 50)), .5)
save("slam", env(mix(sweep(95, 32, .4) * dec(.4, 9) * 1.3, .7 * lp(noise(.4), 1100) * dec(.4, 16), .3 * bell(310, .4, 14))), .9)
save("ping", env(mix(bell(1046, .3, 10), at(bell(1568, .35, 10), .08))), .5)
save("click", env(sweep(900, 640, .05) * dec(.05, 60)), .45)
save("hurt", env(lp(noise(.18), 700) * dec(.18, 16) + sweep(200, 90, .18) * dec(.18, 15)), .7)
save("count", env(bell(784, .3, 9)), .6)
save("go", env(mix(bell(784, .6, 6), bell(988, .6, 6), bell(1175, .6, 6))), .7)
save("win", env(sum(np.pad(bell(f, 1.3, 3.2), (int(R * i * .13), int(R * (5 - i) * .13)))[:int(R * 1.95)] for i, f in enumerate([523, 659, 784, 1046, 1318, 1568]))), .6)

# ---------------- 环境音乐：缓慢和弦垫 + 稀疏铃音，首尾无缝 ----------------
def music(name, chords, bar, seed, bright):
    r = np.random.default_rng(seed); n = int(R * bar) * len(chords); o = np.zeros(n)
    nb = int(R * bar)
    for i, ch in enumerate(chords):
        L = int(nb * 1.5); x = np.arange(L) / R
        e = np.minimum(1, x / (bar * .4)) * np.clip((L / R - x) / (bar * .5), 0, 1)
        for f in ch:
            for dt in (-.6, .5):
                ph = r.uniform(0, 6.28)
                v = np.sin(2 * np.pi * (f + dt * .25) * x + ph) + .35 * np.sin(2 * np.pi * 2 * (f + dt * .4) * x + ph) + .12 * bright * np.sin(2 * np.pi * 3 * f * x)
                v *= e * (.8 + .2 * np.sin(2 * np.pi * .21 * x + ph)) * .12 * (220 / f) ** .3
                idx = (np.arange(L) + i * nb) % n; np.add.at(o, idx, v)
        b = np.sin(2 * np.pi * ch[0] / 2 * x) * e * .22; np.add.at(o, (np.arange(L) + i * nb) % n, b)
        for k in range(4):
            if r.uniform() < .72:
                f = ch[r.integers(1, len(ch))] * r.choice([2, 4]); d = 2.2
                y = bell(f, d, 2.4) * .055 * r.uniform(.5, 1)
                s = i * nb + int(nb * (k + r.choice([0, .5])) / 4)
                for echo, g in ((0, 1), (.37, .45), (.74, .2)): np.add.at(o, (np.arange(len(y)) + s + int(R * echo)) % n, y * g)
    save(name, np.tanh(o * 1.1), .55)
A = lambda *m: [440 * 2 ** ((k - 69) / 12) for k in m]
music("music_menu", [A(45, 57, 64, 67, 71), A(41, 57, 60, 64, 69), A(48, 55, 60, 64, 71), A(43, 55, 59, 62, 69)], 6.0, 3, 1.0)
music("music_game", [A(38, 57, 62, 65, 69), A(46, 58, 62, 65, 69), A(41, 57, 60, 64, 67), A(36, 55, 60, 62, 67), A(43, 58, 62, 65, 70), A(45, 57, 61, 64, 67)], 6.5, 11, .4)
