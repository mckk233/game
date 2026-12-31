#!/usr/bin/env python3
"""烘焙可平铺的程序化贴图（石材遮罩 / 法线 / 水波 / 云）。
用法：python3 tools/bake_textures.py  →  synodia/assets/tex/*.png
全部由噪声计算得到，没有外部素材。"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter

N = 1024
OUT = os.path.join(os.path.dirname(__file__), '..', 'synodia', 'assets', 'tex')
rng = np.random.default_rng(20)


def spectral(beta, lo=1, hi=N, seed=0):
    """频谱法噪声，天然可平铺"""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N) * N
    k = np.hypot(*np.meshgrid(f, f))
    amp = np.where((k >= lo) & (k <= hi), 1 / np.maximum(k, 1) ** beta, 0)
    s = np.fft.ifft2(amp * np.exp(2j * np.pi * r.random((N, N)))).real
    return norm(s)


def norm(a, p=0.3):
    lo, hi = np.percentile(a, [p, 100 - p])
    return np.clip((a - lo) / (hi - lo), 0, 1)


def warp(a, dx, dy, amt):
    y, x = np.mgrid[0:N, 0:N].astype(float)
    return map_coordinates(a, [y + (dy - .5) * amt, x + (dx - .5) * amt], order=1, mode='wrap')


def ridged(seed, beta, lo, hi, sharp):
    n = spectral(beta, lo, hi, seed) * 2 - 1
    return np.clip(1 - np.abs(n) * sharp, 0, 1)


def worley(cells, seed):
    r = np.random.default_rng(seed)
    p = r.random((cells, cells, 2))
    y, x = np.mgrid[0:N, 0:N] / N * cells
    d1 = np.full((N, N), 9.)
    d2 = np.full((N, N), 9.)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cy, cx = np.floor(y).astype(int) + oy, np.floor(x).astype(int) + ox
            q = p[cy % cells, cx % cells]
            d = np.hypot(cx + q[..., 0] - x, cy + q[..., 1] - y)
            nd1 = np.minimum(d1, d)
            d2 = np.where(d < d1, d1, np.minimum(d2, d))
            d1 = nd1
    return d1, d2


def normal(h, s):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * .5 + .5)


def save(name, a):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)


wx, wy = spectral(1.6, 1, 60, 1), spectral(1.6, 1, 60, 2)
low = spectral(1.7, 1, 64, 3)
fine = spectral(0.8, 12, 512, 4)
veins = warp(ridged(5, 1.5, 2, 40, 9), wx, wy, 190) * norm(spectral(1.8, 1, 12, 6)) ** 1.4
veins = np.maximum(veins, .5 * warp(ridged(7, 1.4, 5, 90, 12), wy, wx, 90) * norm(spectral(1.8, 1, 20, 8)) ** 2)
d1, d2 = worley(46, 9)
patch = np.clip((spectral(1.4, 2, 24, 10) - .62) * 5, 0, 1)
pits = np.clip(1 - warp(d1, fine, wy, 26) * (3.4 + 5 * low), 0, 1) * patch
e1, e2 = worley(5, 11)
cracks = np.clip(1 - (warp(e2 - e1, spectral(1.1, 4, 200, 12), spectral(1.1, 4, 200, 13), 70)) * 42, 0, 1) * (low > .55)
wear = np.maximum(gaussian_filter(pits, 1.2, mode='wrap'), cracks)
save('stone_mask.png', np.dstack([low, fine, norm(gaussian_filter(veins, .8, mode='wrap'), .05), wear]))
hgt = low * 6 + gaussian_filter(fine, .8, mode='wrap') * 1.3 - gaussian_filter(wear, 1.0, mode='wrap') * 5
save('stone_n.png', normal(hgt, 1.1))
rip = spectral(1.25, 3, 90, 21) + .5 * spectral(1.0, 12, 200, 22)
save('ripple_n.png', normal(rip * 7, 1.0))
cl = warp(spectral(1.75, 2, 400, 31), spectral(1.5, 2, 40, 32), spectral(1.5, 2, 40, 33), 80)
save('cloud.png', cl)
print('ok')
