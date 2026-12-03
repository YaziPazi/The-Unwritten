"""Boss health bar frame (original pixel art, drawn by rules + hand-placed details), UI scale: 1 px here =
1 px of the 320x240 UI space (shown 2x, nearest). 212x15. Style: a long bone / cover-board rail with book-corner
caps, in the talk-box and pause-menu colours (ink 0c0a14 / 2a1c2a, paper f6ebc9 d8c08a b79c74 94806c, cover
562716 7a3c22, gilt ffe9a6). The trough (x 6..205, y 5..9 = 200x5) is left dark: the game draws the fill, the
damage ghost and the 50 % marker's notch inside it. Light from the upper left."""
import os
from PIL import Image
H = lambda h: (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
K, K2 = H('0c0a14'), H('2a1c2a')
P0, P1, P2, P3 = H('f6ebc9'), H('d8c08a'), H('b79c74'), H('94806c')
C0, C1, C2 = H('7a3c22'), H('562716'), H('361914')
G = H('ffe9a6')
TR = H('16090a')
W, HT = 212, 15
im = Image.new('RGBA', (W, HT), (0, 0, 0, 0))
px = im.putpixel


def rect(x, y, w, h, c):
    for j in range(h):
        for i in range(w):
            px((x + i, y + j), c)

# rail: outline, bone frame (lit top, shaded bottom), dark trough
rect(4, 2, 204, 11, K)
rect(5, 3, 202, 9, P2)
rect(5, 3, 202, 1, P0)       # lit top edge
rect(5, 4, 202, 1, P1)
rect(5, 10, 202, 1, P3)      # shaded bottom
rect(5, 11, 202, 1, K2)
rect(5, 4, 1, 7, P1)         # lit left inner
rect(206, 4, 1, 7, P3)
rect(6, 5, 200, 5, TR)       # trough
rect(6, 5, 200, 1, K)        # trough inner shadow under the top lip
# worn nicks along the rail (clusters, not single pixels)
for x in (31, 32, 77, 131, 132, 176):
    px((x, 3), P1)
for x in (54, 55, 149, 150, 190):
    px((x, 10), P2)
# book-corner caps: a cover board corner with a gilt stud at each end
for side in (0, 1):
    x0 = 0 if side == 0 else W - 8
    rect(x0, 0, 8, 15, K)
    rect(x0 + 1, 1, 6, 13, C1)
    rect(x0 + 1, 1, 6, 1, C0)
    rect(x0 + 1, 1, 1, 13, C0 if side == 0 else C1)
    rect(x0 + 6, 2, 1, 12, C2 if side == 0 else C1)
    rect(x0 + 1, 13, 6, 1, C2)
    # page block showing at the inner edge of the cap
    ix = x0 + 6 if side == 0 else x0 + 1
    rect(ix, 4, 1, 7, P1)
    px((ix, 6), P3); px((ix, 8), P3)
    # gilt stud (2x2 with a lit pixel)
    sx = x0 + 3
    rect(sx, 6, 2, 3, G)
    px((sx + 1, 8), P2)
    px((sx, 6), P0)
# the 50 % marker: a small bone tick that stands proud of the rail, above and below
mx = 105
for y in (0, 1, 13, 14):
    rect(mx - 1, y, 4, 1, K)
rect(mx, 1, 2, 2, P0)
rect(mx, 12, 2, 2, P1)
px((mx + 1, 13), P3)
rect(mx - 1, 2, 1, 1, K); rect(mx + 2, 2, 1, 1, K)
rect(mx - 1, 12, 1, 1, K); rect(mx + 2, 12, 1, 1, K)
out = os.path.join(os.path.dirname(__file__), '..', 'hud', 'boss_bar_frame.png')
im.save(out)
im.resize((W * 6, HT * 6), Image.NEAREST).save('/tmp/boss_bar_6x.png')
# HUD plate for Inky's drops and ink meter: 62x22, ink-dark with a thin bone edge, corner cut
pw, ph = 72, 23
pl = Image.new('RGBA', (pw, ph), (0, 0, 0, 0))
for y in range(ph):
    for x in range(pw):
        corner = (x + y < 2) or (pw - 1 - x + y < 2) or (x + ph - 1 - y < 2) or (pw - 1 - x + ph - 1 - y < 2)
        if corner:
            continue
        edge = x == 0 or y == 0 or x == pw - 1 or y == ph - 1 or (x + y == 2) or (pw - 1 - x + y == 2) or (x + ph - 1 - y == 2) or (pw - 1 - x + ph - 1 - y == 2)
        pl.putpixel((x, y), K if edge else (0x14, 0x10, 0x1e, 255))
for x in range(3, pw - 3):
    pl.putpixel((x, 1), K2)
pl.save(os.path.join(os.path.dirname(__file__), '..', 'hud', 'hud_plate.png'))
