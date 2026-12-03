"""PLACEHOLDER sheet for the Overdue (design/miniboss.md section 8), original, drawn by code: a hunched heap
of rain-swollen books (cover browns, wet paper edges, root moss) with one big open book for a head and a
stacked arm. Replace with the boss artist's sheet: same JSON format (cell, anchor = feet centre, anims
{row, frames}), faces LEFT. overdue_overlay_p2.png has the same layout and is drawn on top in phase 2
(the mission book in its chest with the moon splinter glowing in its spine)."""
import json, os, random
from PIL import Image
CW, CH, AX, AY = 96, 80, 48, 78
OUT = os.path.join(os.path.dirname(__file__), '..', 'overdue')
H = lambda h: (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
K = H('0c0a14'); COV = [H('562716'), H('472417'), H('361914'), H('3a2a3a'), H('2c3a30')]
COVL = [H('7a3c22'), H('66331f'), H('4f2620'), H('54405a'), H('3f5444')]
PAP = [H('f6ebc9'), H('d8c08a'), H('b79c74'), H('94806c')]
MOSS = [H('3f6b4a'), H('2a4a3a'), H('7fae6a')]
MOON = [H('e4ebff'), H('a9b8f2'), H('6f74c8'), H('4c4e9c')]


class Cv:
    def __init__(s):
        s.im = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))

    def px(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < CW and 0 <= y < CH:
            s.im.putpixel((x, y), c)

    def rect(s, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)):
                s.px(x + i, y + j, c)

    def book(s, x, y, w, h, ci, spine_left=True):
        """A closed book lying flat: outline, cover, lit top edge, wet page block on the open side."""
        x, y, w, h = int(x), int(y), int(w), int(h)
        s.rect(x, y, w, h, K)
        s.rect(x + 1, y + 1, w - 2, h - 2, COV[ci])
        s.rect(x + 1, y + 1, w - 2, 1, COVL[ci])
        if h >= 5:
            px0 = x + w - 4 if spine_left else x + 1
            s.rect(px0, y + 2, 3, h - 4, PAP[2])
            s.rect(px0, y + 2, 3, 1, PAP[1])
            for j in range(y + 3, y + h - 2, 2):
                s.rect(px0, j, 3, 1, PAP[3])
        bx = x + 3 if spine_left else x + w - 5
        if w > 12:
            s.rect(bx, y + 1, 1, h - 2, COVL[ci])

    def outline(s):
        src = s.im.copy()
        for y in range(CH):
            for x in range(CW):
                if src.getpixel((x, y))[3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        if 0 <= x + dx < CW and 0 <= y + dy < CH and src.getpixel((x + dx, y + dy))[3]:
                            s.im.putpixel((x, y), K)
                            break


def head(c, hx, hy, open_px):
    """The open head-book seen from the side, facing left: two cover boards hinged at the right, pages
    between as teeth. open_px: jaw gap."""
    # upper board
    for i in range(22):
        y = hy - open_px - (i // 6)
        c.rect(hx + i, y, 1, 4, COV[0]); c.px(hx + i, y, COVL[0]); c.px(hx + i, y + 3, PAP[1])
    # lower board
    for i in range(20):
        y = hy + 4 + open_px // 2 + (i // 7)
        c.rect(hx + 2 + i, y, 1, 4, COV[1]); c.px(hx + 2 + i, y, PAP[0]); c.px(hx + 2 + i, y + 3, COV[2])
    # ragged page teeth along the gap
    if open_px > 1:
        for i in range(0, 18, 3):
            c.rect(hx + 1 + i, hy - open_px + 4 - (i // 6), 1, 2, PAP[0])
            c.rect(hx + 3 + i, hy + 2 + open_px // 2 + (i // 7), 1, 2, PAP[1])
        c.rect(hx + 6, hy - open_px + 6, 14, max(1, open_px + open_px // 2 - 3), K)
    # eye: a dark knot hole with a pale glint in the upper board
    c.rect(hx + 12, hy - open_px - 1, 3, 2, K); c.px(hx + 12, hy - open_px - 1, PAP[0])
    # hinge
    c.rect(hx + 21, hy - open_px - 3, 3, 10 + open_px + open_px // 2, COV[2])


def body(c, lean=0, squash=0, spread=0, gaps=False):
    random.seed(7)
    rows = [  # (x, y-from-floor top, w, h, colour) bottom to top, hunched toward the left
        (22, 8, 30, 8, 0), (50, 8, 28, 8, 2), (26, 16, 26, 8, 3), (50, 15, 24, 7, 1),
        (30, 23, 24, 7, 1), (52, 22, 22, 7, 4), (34, 30, 22, 7, 2), (54, 29, 18, 7, 0),
        (38, 37, 22, 7, 0), (56, 36, 14, 7, 3), (42, 44, 20, 7, 4), (46, 50, 14, 6, 1)]
    for i, (x, t, w, h, ci) in enumerate(rows):
        yy = AY - t + (squash * (t // 14))
        xx = x + lean * (t // 12) + (spread * (1 if x > 44 else -1) * (t // 20))
        if gaps and i in (5, 8, 9):
            continue
        c.book(xx, yy, w, h, ci, spine_left=(i % 2 == 0))
    # roots / moss binding it
    for (x0, t0, n) in ((40, 10, 30), (58, 12, 26), (48, 20, 22)):
        x = x0
        for k in range(n):
            y = AY - t0 - k + squash * (k // 14)
            x += random.choice((-1, 0, 0, 1))
            c.px(x + lean * (k // 12), y, MOSS[k % 2])
            if k % 7 == 3:
                c.px(x + 1 + lean * (k // 12), y, MOSS[2])
    # ragged torn pages hanging off the back (right)
    for k in range(6):
        c.rect(74 + (k % 2) * 2, AY - 14 - k * 5 + squash, 3, 2, PAP[k % 3 + 1])


def arm(c, ax, ay, reach=0, low=False):
    """A stack of small books for a forelimb, planted in front (left)."""
    for i in range(3):
        c.book(ax - reach * (i + 1) // 3 + i * 2, ay - i * 6 + (10 if low else 0) * (i == 0), 12 - i, 6, (i + 1) % 5, True)
    # claw: torn page fan
    cx = ax - reach - 2
    cy = ay - 12 + (12 if low else 0)
    for i in range(4):
        c.rect(cx - i, cy + i, 3, 1, PAP[0 if i < 2 else 1])


def frame(hx=18, hy=34, mouth=2, lean=0, squash=0, spread=0, ax=18, ay=72, reach=0, low=False, gaps=False, heap=0.0):
    c = Cv()
    if heap >= 1.0:  # dormant: a flat pile
        random.seed(3)
        for i, (x, w, ci) in enumerate(((20, 30, 0), (46, 30, 2), (28, 26, 3), (50, 24, 1), (36, 26, 4), (44, 16, 1))):
            c.book(x, AY - 8 - (i // 2) * 7, w, 8 if i < 2 else 7, ci, i % 2 == 0)
        for k in range(5):
            c.rect(24 + k * 11, AY - 2, 4, 1, PAP[k % 3])
        head(c, 30, AY - 30, 0)
        c.outline()
        return c.im
    body(c, lean, squash, spread, gaps)
    arm(c, ax, ay, reach, low)
    head(c, hx, hy, mouth)
    c.outline()
    return c.im


def overlay(im):
    """Phase 2: the mission book in the chest, a moon splinter glowing in its spine."""
    o = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    bx, by = 50, AY - 30
    def r(x, y, w, h, col):
        for j in range(h):
            for i in range(w):
                o.putpixel((x + i, y + j), col)
    r(bx - 2, by - 2, 16, 13, K)
    r(bx, by, 12, 9, H('6f74c8'))
    r(bx + 1, by + 1, 10, 1, MOON[1])
    r(bx + 9, by + 2, 2, 6, PAP[0])
    r(bx + 1, by + 2, 1, 6, MOON[0])  # the splinter in the spine
    o.putpixel((bx, by + 4), MOON[0]); o.putpixel((bx - 1, by + 4), MOON[1]); o.putpixel((bx + 2, by + 4), MOON[1])
    o.putpixel((bx + 1, by - 1), MOON[2]); o.putpixel((bx + 1, by + 9), MOON[2])
    return o


ANIMS = [
    ('heap', [dict(heap=1.0)]),
    ('assemble', [dict(hx=26, hy=52, mouth=0, squash=3, ay=74), dict(hx=22, hy=44, mouth=1, squash=2), dict(hx=18, hy=32, mouth=5)]),
    ('idle', [dict(), dict(hy=35, mouth=3)]),
    ('walk', [dict(ax=16, lean=-1), dict(ax=20, ay=70, hy=35)]),
    ('swipe', [dict(ax=30, ay=58, hx=20, hy=32, mouth=4), dict(ax=14, ay=68, reach=12, hx=14, hy=36, mouth=3, lean=-1), dict(ax=14, ay=72, reach=6, hy=36)]),
    ('slam', [dict(hx=24, hy=20, mouth=6, lean=1), dict(hx=6, hy=62, mouth=1, lean=-2, squash=1), dict(hx=6, hy=63, mouth=0, lean=-2, squash=1), dict(hx=10, hy=54, mouth=2, lean=-1)]),
    ('spit', [dict(hx=20, hy=32, mouth=7), dict(hx=16, hy=34, mouth=9)]),
    ('pulse', [dict(hy=38, squash=2, mouth=1, spread=1), dict(hy=30, mouth=6, spread=2)]),
    ('stagger', [dict(hx=24, hy=42, mouth=5, lean=1, squash=1, ax=22)]),
    ('tumble', [dict(hx=28, hy=50, mouth=6, lean=2, squash=2, ax=24, low=True)]),
    ('phase', [dict(hx=22, hy=24, mouth=8, lean=1), dict(hx=20, hy=28, mouth=6, gaps=True, spread=2)]),
    ('defeat', [dict(hx=22, hy=44, mouth=3, squash=2, gaps=True), dict(hx=26, hy=54, mouth=1, squash=4, gaps=True, spread=3), dict(heap=1.0)]),
]
cols = max(len(f) for _, f in ANIMS)
sheet = Image.new('RGBA', (CW * cols, CH * len(ANIMS)), (0, 0, 0, 0))
over = Image.new('RGBA', sheet.size, (0, 0, 0, 0))
meta = {"cell": [CW, CH], "anchor": [AX, AY], "faces": "left (flip for right)",
        "source": "PLACEHOLDER, original, art/combat/src/make_overdue_placeholder.py", "anims": {}}
for r, (name, frames) in enumerate(ANIMS):
    meta["anims"][name] = {"row": r, "frames": len(frames)}
    for i, kw in enumerate(frames):
        kw = dict(kw)
        if name in ('phase', 'defeat'):
            pass
        im = frame(**kw)
        sheet.paste(im, (i * CW, r * CH))
        if kw.get('heap', 0) < 1.0:
            over.paste(overlay(im), (i * CW + kw.get('lean', 0), r * CH + kw.get('squash', 0)))
sheet.save(os.path.join(OUT, 'overdue_sheet.png'))
over.save(os.path.join(OUT, 'overdue_overlay_p2.png'))
json.dump(meta, open(os.path.join(OUT, 'overdue_sheet.json'), 'w'), indent=1)
sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save('/tmp/overdue_3x.png')
