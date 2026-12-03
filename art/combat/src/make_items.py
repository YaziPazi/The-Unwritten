"""Inky's held items for combat prototype 1 (original pixel art, hand-drawn text maps):
the Nib (pen-rapier) at four hand-drawn angles, the Hardcover (shield) in hand views and its
4 spin frames, and the 2x2 hand nub (with its outline) that sits over the grip.
All face RIGHT; the game mirrors them with Inky. Grip points are listed in items.json.
Inky's ramp: s 0c0a14, b 1e1b2d, l 36314f, L 68627c; outline cream w f6f0e0, grey a aaa39e, eye-white W fcf9f0
(W is NOT used here: the eyes-only flicker keys on it)."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pix import Canvas, hexc, zoom
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', 'items')
P = {k: hexc(v) for k, v in dict(
    s='0c0a14', b='1e1b2d', l='36314f', L='68627c', w='f6f0e0', a='aaa39e', p='dcd6cc', q='c4bdb4',
    # Hardcover: deep teal board, gold corner caps, paper edge
    K='13232b', T='1d3a42', U='2c5961', V='447a80', X='6fa1a0', G='ffe9a6', g='d8c08a', e='f6ebc9', f='b9a37e',
).items()}

# --- the Nib: holder (Inky's ramp) + ferrule (grey) + pale steel nib with its split -------------------
NIB_H = '''
.LLlllllla.wwp........
lbbbbbbbbbapppppqqq...
.sssssssssaqqqqqqqqqpw
..........a...........'''
# Thrust: the same pen, the nib a touch longer (the tip catches the light).
NIB_THRUST = '''
.LLlllllla.wwpp.........
lbbbbbbbbbappppppqqqq...
.sssssssssaqqqqqqqqqqqpw
..........a.............'''
# Carry: low and back, tip down behind him (hand at the right end).  Slope 1:2.
NIB_CARRY = '''
..............Lb
............Llbs
...........abs..
.........aqa....
........pq......
......pq........
....qq..........
..qq............
qw..............'''
# Guard: raised in front, tip up and forward.  Slope 2:1.
NIB_GUARD = '''
.....w
.....q
....qp
....q.
...qp.
...q..
..aa..
..a...
.lb...
.lb...
Lbs...
Lbs...
.s....'''

# --- the Hardcover -------------------------------------------------------------------------------------
COVER_FACE = '''
KKKKKKKKKKKK
KgGVVVVVVGgK
KGXXVVVVVVGK
KTVUUUUUUVTK
KTVUXXXXUVTK
KTVUXUUXUVTK
KTVUXXXXUVTK
KTVUUUUUUVTK
KTVUUUUUUVTK
KgUTTTTTTUgK
KGgTTTTTTgGK
KKKKKKKKKKKK'''
COVER_34 = '''
KKKKKKKK
KGgVVVKe
KXXVVVKe
KVUUUUKe
KVXXXUKe
KVXUXUKe
KVXXXUKe
KVUUUUKf
KVUUUUKf
KUTTTTKf
KgTTTgKf
KKKKKKKK'''
COVER_EDGE = '''
KK
Ve
Ve
Ve
Ve
Ve
Uf
Uf
Uf
Tf
Tf
KK'''
COVER_BACK = '''
KKKKKKKKKKKK
KgTTTTTTTTgK
KTUUUUUUUUTK
KTUTTTTTTUTK
KTUTTTTTTUTK
KTUTTTTTTUTK
KTUTTTTTTUTK
KTUTTTTTTUTK
KTUUUUUUUUTK
KTTTTTTTTTTK
KgTTTTTTTTgK
KKKKKKKKKKKK'''
# Held side-on in front of him (carry / guard / bash): the board seen nearly edge-on, 4 px.
COVER_SIDE = '''
KKKK
XVKe
VUKe
VUKe
VUKe
VUKe
VUKe
UTKf
UTKf
UTKf
gTKf
KKKK'''

NUB = '''
.aa.
alba
absL
.LL.'''


def rows(s):
    r = s.strip('\n').split('\n')
    w = max(len(x) for x in r)
    return [x.ljust(w, '.') for x in r]


def img(s):
    r = rows(s)
    c = Canvas(len(r[0]), len(r))
    c.stamp(r, 0, 0, P)
    return c.image()


ITEMS = {
    'nib_h': (NIB_H, [1, 1]),            # grip = the hand nub's centre, in sprite px
    'nib_thrust': (NIB_THRUST, [1, 1]),
    'nib_carry': (NIB_CARRY, [14, 1]),
    'nib_guard': (NIB_GUARD, [1, 10]),
    'cover_face': (COVER_FACE, [6, 6]),
    'cover_34': (COVER_34, [4, 6]),
    'cover_edge': (COVER_EDGE, [1, 6]),
    'cover_back': (COVER_BACK, [6, 6]),
    'cover_side': (COVER_SIDE, [1, 6]),
    'nub': (NUB, [1, 1]),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {'source': 'original, art/combat/src/make_items.py', 'faces': 'right', 'items': {}}
    prev = []
    for name, (s, grip) in ITEMS.items():
        im = img(s)
        im.save(os.path.join(OUT, name + '.png'))
        meta['items'][name] = {'size': list(im.size), 'grip': grip}
        prev.append(im)
    with open(os.path.join(OUT, 'items.json'), 'w') as f:
        json.dump(meta, f, indent=1)
    W = sum(p.width + 3 for p in prev)
    H = max(p.height for p in prev)
    pv = Image.new('RGBA', (W, H), (6, 4, 9, 255))
    x = 0
    for p in prev:
        pv.alpha_composite(p, (x, 0))
        x += p.width + 3
    zoom(pv, 8).save('/tmp/items_8x.png')


if __name__ == '__main__':
    main()
