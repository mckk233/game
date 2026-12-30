#!/usr/bin/env python3
"""绘制应用图标：两扇对开的椭圆门 + 三个小点(三名玩家)。"""
import os
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
S = 864
yy, xx = np.mgrid[0:S, 0:S].astype(float); x = (xx - S / 2) / (S / 2); y = (yy - S / 2) / (S / 2)
def smooth(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def over(dst, rgb, a):
    a = a[..., None]; al = dst[..., 3:4]; o = a + al * (1 - a)
    dst[..., :3] = np.where(o > 1e-6, (np.array(rgb) * a + dst[..., :3] * al * (1 - a)) / np.maximum(o, 1e-6), 0); dst[..., 3:4] = o
def bg():
    im = np.zeros((S, S, 4)); r = np.hypot(x, y * 1.05)
    c0 = np.array([.13, .17, .23]); c1 = np.array([.045, .06, .085]); k = np.clip(r / 1.3, 0, 1)[..., None]
    im[..., :3] = c0 * (1 - k) + c1 * k
    g = np.maximum(smooth(.965, 1, np.abs(np.mod(x * 4 + .5, 1) * 2 - 1)), smooth(.965, 1, np.abs(np.mod(y * 4 + .5, 1) * 2 - 1)))
    im[..., :3] += (g * .035)[..., None]; im[..., 3] = 1; return im
def fg(k):
    im = np.zeros((S, S, 4))
    for cx, col, side in ((-.27, (.12, .62, 1.0), -1), (.27, (1.0, .50, .08), 1)):
        X = (x / k - cx); Y = (y / k + .05); X2 = X * np.cos(.16 * side) + Y * np.sin(.16 * side); Y2 = -X * np.sin(.16 * side) + Y * np.cos(.16 * side)
        r = np.hypot(X2 / .235, Y2 / .44)
        ang = np.arctan2(Y2 / .44, X2 / .235)
        over(im, col, np.exp(-np.maximum(r - 1, 0) * 7) * .55 * (r > .9))
        sw = .5 + .5 * np.sin(ang * 3 * side + r * 9)
        over(im, tuple(v * .38 for v in col), smooth(1.0, .97, r))
        over(im, tuple(min(1, v * .8 + .1) for v in col), smooth(1.0, .97, r) * sw * smooth(.15, .95, r) * .75)
        over(im, col, smooth(.10, .07, np.abs(r - 1)))
        over(im, (1, 1, 1), smooth(.045, .015, np.abs(r - 1.0)) * .9)
    for i, col in enumerate(((.20, .62, 1.0), (.72, .40, 1.0), (.25, .88, .50))):
        d = np.hypot(x / k - (i - 1) * .2, y / k - .57)
        over(im, (1, 1, 1), smooth(.075, .066, d)); over(im, col, smooth(.058, .05, d))
    return im
def save(im, name, s): Image.fromarray((np.clip(im, 0, 1) * 255).astype("uint8"), "RGBA").resize((s, s), Image.LANCZOS).save(os.path.join(D, name))
b = bg(); f = fg(.98); full = b.copy()
a = f[..., 3:4]; full[..., :3] = f[..., :3] * a + b[..., :3] * (1 - a)
r = np.maximum(np.abs(x), np.abs(y)); q = np.hypot(np.maximum(np.abs(x) - .72, 0), np.maximum(np.abs(y) - .72, 0)); full[..., 3] = smooth(.28, .265, q)
save(full, "icon.png", 256); save(full, "icon_192.png", 192); save(fg(.62), "icon_fg.png", 432); save(bg(), "icon_bg.png", 432)
