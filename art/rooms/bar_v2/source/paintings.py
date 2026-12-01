"""Original miniature paintings for the bar's gallery wall.

Each painting is drawn fresh at its final pixel size (no downscaled photos or other artists' work).
Three are inspired by the subjects of references the user liked: a copper kettle still life, a
golden willow by a lake, and a wine bottle with grapes. Light comes from the upper left in every
painting, matching the room.
"""
from PIL import Image
import math, random


def hx(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


class Canvas:
    def __init__(self, w, h, bg):
        self.w, self.h = w, h
        self.im = Image.new('RGB', (w, h), bg)

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((int(x), int(y)), c)

    def bands(self, cols, y0=0, y1=None):
        """Vertical gradient in hard bands (no smooth blending), with a 1-row dither between bands."""
        y1 = self.h if y1 is None else y1
        n = len(cols)
        for y in range(y0, y1):
            t = (y - y0) / max(1, y1 - y0)
            i = min(n - 1, int(t * n))
            frac = t * n - i
            for x in range(self.w):
                c = cols[i]
                if frac > 0.82 and i + 1 < n and (x + y) % 2 == 0:
                    c = cols[i + 1]
                self.px(x, y, c)

    def ball(self, cx, cy, r, ramp, ry=None):
        """Shaded ellipse lit from the upper left; ramp = dark..light."""
        ry = r if ry is None else ry
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - r - 1), int(cx + r + 2)):
                dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1:
                    lit = -dx * 0.6 - dy * 0.7 + 0.35 * math.sqrt(max(0, 1 - d))
                    k = max(0, min(len(ramp) - 1, int((lit + 0.6) / 1.5 * len(ramp))))
                    self.px(x, y, ramp[k])

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.px(x, y, c)


# ------------------------------------------------------------------ the paintings
def kettle(w, h):
    c = Canvas(w, h, hx('#2a2018'))
    c.bands([hx('#3a2e22'), hx('#2e241c'), hx('#22191a')], 0, int(h * 0.72))
    c.rect(0, int(h * 0.72), w - 1, h - 1, hx('#2a2a4a'))                       # blue cloth
    for x in range(0, w, 3):
        c.px(x, int(h * 0.8), hx('#5a6a9a'))
    copper = [hx('#3a1a10'), hx('#6a3018'), hx('#a8562a'), hx('#e09a5a'), hx('#ffe0b0')]
    kx, ky = w * 0.55, h * 0.55
    c.ball(kx, ky, w * 0.24, copper, h * 0.2)
    for i in range(int(w * 0.16)):                                               # spout
        c.px(kx + w * 0.22 + i, ky - i * 0.5, copper[2])
    for a in range(0, 180, 12):                                                  # handle arc
        t = math.radians(a)
        c.px(kx - w * 0.16 * math.cos(t), ky - h * 0.2 - h * 0.14 * math.sin(t), copper[1])
    c.ball(w * 0.2, h * 0.72, w * 0.1, [hx('#8a8a90'), hx('#d0ccc4'), hx('#fbf4e4')], h * 0.06)  # teacup
    return c.im


def willow(w, h):
    c = Canvas(w, h, hx('#fff0c0'))
    c.bands([hx('#fff4d0'), hx('#ffd27a'), hx('#e8a84a')], 0, int(h * 0.6))
    c.rect(0, int(h * 0.6), w - 1, int(h * 0.72), hx('#f4c070'))                 # lake
    for x in range(2, w - 2, 2):
        c.px(x, int(h * 0.64), hx('#fff4d0'))
    c.rect(0, int(h * 0.72), w - 1, h - 1, hx('#4a4a14'))                         # meadow
    r = random.Random(3)
    for _ in range(w):
        c.px(r.randrange(w), r.randrange(int(h * 0.75), h), r.choice([hx('#c860a0'), hx('#e04040'), hx('#e8a020')]))
    c.rect(int(w * 0.75), 0, int(w * 0.83), h - 1, hx('#3a2010'))                # trunk
    for x in range(w):                                                           # hanging willow fronds
        if x < w * 0.45 or x > w * 0.7:
            for y in range(0, int(h * (0.35 + 0.25 * ((x * 7) % 5) / 5))):
                if (x + y * 3) % 4:
                    c.px(x, y, hx('#c89020') if (x + y) % 3 else hx('#6a6a18'))
    return c.im


def wine_grapes(w, h):
    c = Canvas(w, h, hx('#1a1612'))
    c.bands([hx('#2a2a1e'), hx('#3a3424'), hx('#22201a')], 0, int(h * 0.75))
    c.rect(0, int(h * 0.75), w - 1, h - 1, hx('#3a2418'))                         # table
    c.rect(0, int(h * 0.75), w - 1, int(h * 0.75), hx('#6a4a30'))
    bx = int(w * 0.6)                                                             # dark bottle with a glint
    c.rect(bx, int(h * 0.3), bx + 3, int(h * 0.75), hx('#141a16'))
    c.rect(bx + 1, int(h * 0.15), bx + 2, int(h * 0.3), hx('#141a16'))
    c.px(bx + 1, int(h * 0.36), hx('#c8d0c8')); c.px(bx + 1, int(h * 0.42), hx('#6a7a70'))
    grape = [hx('#3a0c1e'), hx('#7a1a30'), hx('#c03040'), hx('#ff8a8a')]
    for gx, gy in [(0.25, 0.62), (0.32, 0.7), (0.2, 0.72), (0.28, 0.78), (0.38, 0.66)]:
        c.ball(w * gx, h * gy, 1.6, grape)
    blue = [hx('#141a3a'), hx('#2a3a7a'), hx('#5a7ac0'), hx('#b0c8ff')]
    for gx, gy in [(0.8, 0.68), (0.86, 0.74), (0.76, 0.76)]:
        c.ball(w * gx, h * gy, 1.6, blue)
    c.ball(w * 0.48, h * 0.76, 2.2, [hx('#6a1a1a'), hx('#c04030'), hx('#ff8060')])   # apple
    return c.im


def harbour_night(w, h):
    c = Canvas(w, h, hx('#0e1430'))
    c.bands([hx('#0e1430'), hx('#1a2450'), hx('#2a3a6a')], 0, int(h * 0.55))
    c.rect(0, int(h * 0.55), w - 1, h - 1, hx('#0a1024'))
    for x in range(0, w, 2):
        c.px(x, int(h * 0.55) + (x % 4 == 0), hx('#2a3a6a'))
    for y in range(int(h * 0.3), int(h * 0.55)):                                      # lighthouse
        c.px(int(w * 0.25), y, hx('#d0d0d8')); c.px(int(w * 0.25) + 1, y, hx('#7a7a90'))
    c.rect(int(w * 0.25) - 1, int(h * 0.26), int(w * 0.25) + 2, int(h * 0.3), hx('#ffd27a'))
    for i in range(1, int(h * 0.25)):                                                 # reflected light
        if i % 2:
            c.px(int(w * 0.25), int(h * 0.55) + i, hx('#c8903a'))
    return c.im


def lady_shawl(w, h):
    c = Canvas(w, h, hx('#1a2a22'))
    c.bands([hx('#2a3a30'), hx('#1a2a22'), hx('#121a16')])
    skin = [hx('#6a3a2a'), hx('#b0745a'), hx('#e8b08a')]
    cx = w / 2
    c.ball(cx, h * 0.36, w * 0.2, [hx('#1a0e0e'), hx('#2e1a14'), hx('#4a2a1a')], h * 0.24)  # hair
    c.ball(cx + 0.5, h * 0.38, w * 0.14, skin, h * 0.16)                                   # face
    c.px(cx - 1, h * 0.37, hx('#2a1a1a')); c.px(cx + 2, h * 0.37, hx('#2a1a1a'))
    for y in range(int(h * 0.58), h):                                                     # red shawl
        half = w * 0.18 + (y - h * 0.58) * 0.9
        for x in range(int(cx - half), int(cx + half) + 1):
            c.px(x, y, hx('#c03040') if x < cx else hx('#7a1a2a'))
    return c.im


def old_man(w, h):
    c = Canvas(w, h, hx('#2a1e14'))
    c.bands([hx('#3a2a1a'), hx('#2a1e14'), hx('#1a120c')])
    cx = w / 2
    c.ball(cx, h * 0.4, w * 0.18, [hx('#6a3a2a'), hx('#a8745a'), hx('#e0b090')], h * 0.18)
    c.ball(cx, h * 0.56, w * 0.16, [hx('#8a8a8a'), hx('#c8c8c4'), hx('#f4f4ee')], h * 0.14)  # white beard
    c.rect(int(cx - w * 0.2), int(h * 0.2), int(cx + w * 0.2), int(h * 0.26), hx('#1a1a2a'))   # cap
    for y in range(int(h * 0.68), h):
        for x in range(int(cx - w * 0.38), int(cx + w * 0.38)):
            c.px(x, y, hx('#2a3a5a') if x < cx else hx('#1a2440'))
    return c.im


def mountains(w, h):
    c = Canvas(w, h, hx('#f0c8c8'))
    c.bands([hx('#6a7ab0'), hx('#a890c0'), hx('#f0b8b0'), hx('#ffe0c0')], 0, int(h * 0.7))
    peaks = [(0.2, 0.3), (0.5, 0.18), (0.8, 0.34)]
    for x in range(w):
        top = min(h * py + abs(x - w * px_) * 1.1 for px_, py in peaks)
        for y in range(int(top), int(h * 0.78)):
            lit = any(x < w * px_ and abs(top - (h * py + abs(x - w * px_) * 1.1)) < 0.5 for px_, py in peaks)
            c.px(x, y, hx('#5a6a9a') if lit else hx('#3a4a7a'))
        if top < h * 0.78:
            c.px(x, int(top), hx('#ffffff'))
    c.rect(0, int(h * 0.78), w - 1, h - 1, hx('#2a3a4a'))
    return c.im


def black_cat(w, h):
    c = Canvas(w, h, hx('#5a1a2a'))
    c.bands([hx('#7a2a3a'), hx('#5a1a2a'), hx('#3a1020')])
    cx = w / 2
    c.ball(cx, h * 0.62, w * 0.3, [hx('#0a0a10'), hx('#16141e'), hx('#2a2634')], h * 0.3)
    c.ball(cx, h * 0.36, w * 0.22, [hx('#0a0a10'), hx('#16141e'), hx('#2a2634')], h * 0.18)
    for ex in (-1, 1):                                                                    # ears
        for i in range(3):
            c.px(cx + ex * (w * 0.14) - i * ex * 0, h * 0.18 + i, hx('#16141e'))
    c.px(cx - 2, h * 0.35, hx('#e8d040')); c.px(cx + 2, h * 0.35, hx('#e8d040'))
    return c.im


def ship_storm(w, h):
    c = Canvas(w, h, hx('#3a4a4a'))
    c.bands([hx('#2a3434'), hx('#4a5a56'), hx('#6a7a6a')], 0, int(h * 0.6))
    for y in range(int(h * 0.6), h):
        for x in range(w):
            c.px(x, y, hx('#1a3a3a') if (x + y // 2) % 5 else hx('#a8c8c0'))
    sx = int(w * 0.4)
    c.rect(sx - 4, int(h * 0.58), sx + 5, int(h * 0.64), hx('#3a2010'))                 # hull
    c.rect(sx, int(h * 0.2), sx, int(h * 0.58), hx('#2a1a10'))                           # mast
    for y in range(int(h * 0.24), int(h * 0.52)):                                        # sail
        for x in range(sx + 1, sx + 1 + int((y - h * 0.22) * 0.35)):
            c.px(x, y, hx('#e8e0c8') if x < sx + 3 else hx('#b8b098'))
    return c.im


def lemons(w, h):
    c = Canvas(w, h, hx('#1a2a3a'))
    c.bands([hx('#24364a'), hx('#1a2a3a')], 0, int(h * 0.7))
    c.rect(0, int(h * 0.7), w - 1, h - 1, hx('#4a3020'))
    c.ball(w * 0.5, h * 0.72, w * 0.3, [hx('#6a6a7a'), hx('#b0b0c0'), hx('#e8e8f0')], h * 0.08)   # bowl
    yel = [hx('#8a6a10'), hx('#d0a820'), hx('#f4e050'), hx('#fff8b0')]
    for lx, ly in [(0.38, 0.6), (0.55, 0.58), (0.68, 0.64), (0.46, 0.66)]:
        c.ball(w * lx, h * ly, 2.4, yel, 1.9)
    return c.im


def art_deco(w, h):
    c = Canvas(w, h, hx('#141018'))
    gold = [hx('#5a3a1c'), hx('#a87440'), hx('#e0b468')]
    cx = w / 2
    for i in range(0, 7):
        for a in range(-60, 61, 4):
            t = math.radians(a - 90)
            r = h * 0.12 + i * h * 0.1
            c.px(cx + r * math.cos(t), h * 0.85 + r * math.sin(t), gold[i % 3])
    c.rect(0, int(h * 0.85), w - 1, int(h * 0.85), gold[2])
    return c.im


def sea_chart(w, h):
    c = Canvas(w, h, hx('#d8c8a0'))
    c.bands([hx('#e8d8b0'), hx('#d8c8a0'), hx('#c0ac80')])
    r = random.Random(9)
    pts = [(int(w * 0.2), int(h * 0.3)), (int(w * 0.5), int(h * 0.2)), (int(w * 0.7), int(h * 0.5)), (int(w * 0.4), int(h * 0.75))]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        for k in range(20):
            t = k / 20
            c.px(x0 + (x1 - x0) * t + r.choice([-1, 0, 0, 1]), y0 + (y1 - y0) * t, hx('#6a5a3a'))
    for k in range(0, w, 4):
        c.px(k, int(h * 0.9), hx('#8a3a2a'))
    c.px(int(w * 0.5), int(h * 0.48), hx('#a8302a')); c.px(int(w * 0.5) + 1, int(h * 0.48), hx('#a8302a'))
    return c.im


def candle(w, h):
    c = Canvas(w, h, hx('#120c0c'))
    c.ball(w * 0.5, h * 0.4, w * 0.45, [hx('#120c0c'), hx('#2a160e'), hx('#4a2410')], h * 0.4)   # glow halo
    c.rect(int(w * 0.44), int(h * 0.45), int(w * 0.56), int(h * 0.8), hx('#e8dcc0'))
    c.rect(int(w * 0.52), int(h * 0.45), int(w * 0.56), int(h * 0.8), hx('#b0a080'))
    c.px(int(w * 0.5), int(h * 0.38), hx('#ffd27a')); c.px(int(w * 0.5), int(h * 0.34), hx('#fff0c0'))
    c.px(int(w * 0.5), int(h * 0.42), hx('#e08a2a'))
    c.rect(int(w * 0.3), int(h * 0.8), int(w * 0.7), int(h * 0.84), hx('#a87440'))
    return c.im


def stag_forest(w, h):
    c = Canvas(w, h, hx('#1a2a1a'))
    c.bands([hx('#3a5a3a'), hx('#24402a'), hx('#14241a')])
    for tx in (0.1, 0.3, 0.85):
        c.rect(int(w * tx), 0, int(w * tx) + 1, h - 1, hx('#0e1a10'))
    sx, sy = w * 0.55, h * 0.6
    c.ball(sx, sy, w * 0.16, [hx('#3a2010'), hx('#6a3a1a'), hx('#a8642a')], h * 0.08)
    for lx in (-0.1, -0.03, 0.06, 0.12):
        c.rect(int(sx + w * lx), int(sy + h * 0.05), int(sx + w * lx), int(sy + h * 0.2), hx('#3a2010'))
    c.ball(sx - w * 0.17, sy - h * 0.12, 2, [hx('#3a2010'), hx('#6a3a1a'), hx('#a8642a')])
    for i in range(4):                                                                    # antlers
        c.px(sx - w * 0.2 - i * 0.5, sy - h * 0.2 - i, hx('#d8c8a0'))
        c.px(sx - w * 0.14 + i * 0.5, sy - h * 0.2 - i, hx('#d8c8a0'))
    return c.im


def pears(w, h):
    c = Canvas(w, h, hx('#1a1a2a'))
    c.bands([hx('#2a2a3e'), hx('#1e1e30')], 0, int(h * 0.72))
    c.rect(0, int(h * 0.72), w - 1, h - 1, hx('#5a3a24'))
    c.rect(0, int(h * 0.72), w - 1, int(h * 0.72), hx('#8a5a34'))
    pear = [hx('#4a5a14'), hx('#8aa020'), hx('#c8d850'), hx('#f4f8b0')]
    for px_, sc in ((0.38, 1.0), (0.64, 0.85)):
        cx = w * px_
        c.ball(cx, h * 0.58, w * 0.16 * sc, pear, h * 0.14 * sc)
        c.ball(cx + 0.5, h * 0.38, w * 0.09 * sc, pear, h * 0.1 * sc)
        c.px(cx + 1, h * 0.25, hx('#3a2010')); c.px(cx + 2, h * 0.22, hx('#3a2010'))
    return c.im


def lighthouse(w, h):
    c = Canvas(w, h, hx('#f0a860'))
    c.bands([hx('#3a3a6a'), hx('#a8607a'), hx('#f0a860')], 0, int(h * 0.65))
    c.rect(0, int(h * 0.65), w - 1, h - 1, hx('#24304a'))
    for x in range(0, w, 3):
        c.px(x, int(h * 0.7), hx('#f0a860'))
    tx = int(w * 0.62)
    for y in range(int(h * 0.25), int(h * 0.68)):
        for x in range(tx - 1, tx + 2):
            c.px(x, y, hx('#f4f0e8') if (y // 2) % 2 == 0 else hx('#c83a3a'))
    c.rect(tx - 1, int(h * 0.15), tx + 1, int(h * 0.24), hx('#ffe080'))
    return c.im


PAINTINGS = {'pear': pears, 'lighthouse': lighthouse, 'kettle': kettle, 'willow': willow, 'wine_grapes': wine_grapes, 'harbour': harbour_night,
             'lady': lady_shawl, 'old_man': old_man, 'mountains': mountains, 'cat': black_cat,
             'ship': ship_storm, 'lemons': lemons, 'deco': art_deco, 'chart': sea_chart,
             'candle': candle, 'stag': stag_forest}
