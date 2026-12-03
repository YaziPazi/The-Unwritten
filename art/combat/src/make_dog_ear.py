"""Dog-Ear (test enemy): a page folded into a little creature by a moon shard's warp.
Original pixel art, hand-drawn as text maps (this file is the source). The page's top-front corner is
folded down: that dog-eared corner is its ear, and the shard glints in the fold like an eye. Poses
reuse the same page block (no drift); ears that move are flat triangles drawn on the grid; leans are
whole-row shifts; tumble frames are exact 90/180 degree turns (no resampling).
Faces LEFT. Cell 24x24, feet line row 21 (anchor 12, 21). Writes ../dog_ear/dog_ear_sheet.png + .json.
Palette: warm page ramp H L M S D, cool underside b B C, faded ink i I, outlines O (lit) o (shadow),
moon shard w c g n (shard events only)."""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pix import Canvas, hexc, inside, sheet, zoom
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', 'dog_ear')
CW, CH = 24, 24
FEET_Y = 21

P = {k: hexc(v) for k, v in dict(
    O='5b4339', o='22161a',
    H='f6edd3', L='e3d4ad', M='c6af85', S='9b8264', D='6e5844',
    b='c9c3b2', B='a39d8c', C='77706a',
    i='8f7f78', I='6d5d5c',
    w='e4ebff', c='a9b8f2', g='6f74c8', n='4c4e9c',
).items()}

IDLE = '''
......OOOOOOo.
.....ObHHLLLHo
....ObBSLLLLLo
...ObBBSLLLiLo
..ObwcBSLiiiMo
.ObBcgCSLLLLMo
ObBBBCCSLLLLMo
OHSSSSSSLiiLMo
OHLLLLLLLLLLMo
OHLiiLiiiLLLMo
OHLLLLLLLLLMSo
OHLLiiiLiiLMSo
OHLLLLLLLLMMSo
.OMMMMMMMMMSDo
..oSMMMMMMSDo.
...oSDooSDoo..
...oDo..oDo...
...oo...oo....'''

# The page with its ear lifted off (the cut corner is empty; the shard shows on the page at the crease).
PAGE = '''
......OOOOOOo.
.....OHHHLLLHo
....OHLLLLLLLo
...OHLLLLLLiLo
..OHLLLLLiiiMo
.OHLwcLLLLLLMo
OHLLcgLLLLLLMo
OHLLLLLLLiiLMo
OHLLLLLLLLLLMo
OHLiiLiiiLLLMo
OHLLLLLLLLLMSo
OHLLiiiLiiLMSo
OHLLLLLLLLMMSo
.OMMMMMMMMMSDo
..oSMMMMMMSDo.
...oSDooSDoo..
...oDo..oDo...
...oo...oo....'''

# Asleep: the page folded in half into a little tent (12 px), the shard a dim slit at the ridge.
ASLEEP = '''
.....OOo....
....OHLMo...
...OHLLMSo..
...OHLLnSo..
..OHLiLMSDo.
..OHLLLMSDo.
.OHLiiLMSSDo
.OHLLLLMSSDo
OHMMMMMSSDDo
OoooooooooooO'''.replace('O\n', 'o\n')

ASLEEP2 = '''
............
.....OOo....
....OHLMo...
...OHLLnSo..
..OHLiLMSDo.
..OHLLLMSDo.
.OHLiiLMSSDo
.OHLLLLMSSDo
OHMMMMMSSDDo
Ooooooooooooo'''

# Folded shut: hard origami, crisp creases, the shard hidden behind a fold (a dim glimmer).
FOLDED = '''
.....OOo.....
....OHLMo....
...OHLLMSo...
..OHLLLMMSo..
.OHLLLLMMSSo.
OHHLLLLnMSSDo
OSSSSSSMDDDDo
.OMMMMSMSSDo.
..OMMMSMSDo..
...OMMSMDo...
...oSSoSDo...
...oDo.oDo...
...oo..oo....'''

FOLDED2 = FOLDED.replace('OHHLLLLnMSSDo', 'OHHLLLLgMSSDo')

# Lunge: the page flattened into a dart, the folded corner leading, legs trailing.
LUNGE = '''
......OOOOOOOOo......
....OObbBBHHLLLLOo...
..OObbBBBCSLLLiiLMOo.
OObwcBBCCSLLLLLLMMSDo
.OOcgCCCSLLiiiLLMSDoo
...ooSSSSMMMMMMSDoo..
.......oooooooooDo...
................oDo..
.................oo..'''

# Flat page (freed): two crumpled-flat images, two smooth ones.
FLAT1 = '''
...OOOO.....OOO.
.OOHLLMOOOOOHLMo
OHLLMMSSDDMLLMSo
oooSSDDooooSDDoo'''
FLAT2 = '''
....OOOOOOOOO...
.OOOHLLLLMMMOOo.
OHLLLiLLiiLMMMSo
ooooooooooooooo.'''
FLAT3 = '''
................
.OOOOOOOOOOOOOo.
OHLLiiLiiiLLMMSo
oooooooooooooooo'''
FLAT4 = '''
................
.OOOOOOOOOOOOOo.
OHHLLLLLLLLLMMSo
oooooooooooooooo'''


def rows(s):
    r = [x for x in s.strip('\n').split('\n')]
    w = max(len(x) for x in r)
    return [x.ljust(w, '.') for x in r]


def canvas_from(rws, dx=0, dy=0, shifts=None):
    """Place a map so its last row sits on the feet line, centred on x 12 (+dx, +dy).
    shifts: per-row x offsets (leans), indexed from the top row."""
    c = Canvas(CW, CH)
    h = len(rws)
    w = len(rws[0])
    ox = 12 - w // 2 + dx
    oy = FEET_Y - h + 1 + dy
    for j, r in enumerate(rws):
        s = shifts[j] if shifts else 0
        for i, ch in enumerate(r):
            if ch not in '. ':
                c.set(ox + i + s, oy + j, P[ch])
    return c, ox, oy


def lean(h, px, legs=3):
    """Row shifts: the top leans `px` px (negative = forward/left), the legs stay put."""
    body = h - legs
    return [round(px * (body - 1 - j) / max(1, body - 1)) if j < body else 0 for j in range(h)]


def ear(c, ox, oy, tip, shade_from=3.5):
    """A flat ear triangle on the crease (6,0)-(0,6) of the page at (ox, oy), tip in page coords."""
    poly = [(6.5 + ox, -0.3 + oy), (-0.3 + ox, 6.5 + oy), (tip[0] + ox, tip[1] + oy)]
    e = Canvas(CW, CH)
    (ax, ay), (bx, by) = poly[0], poly[1]
    for y in range(CH):
        for x in range(CW):
            if inside(poly, x, y):
                d = abs((x + .5 - ax) * (by - ay) - (y + .5 - ay) * (bx - ax)) / math.hypot(bx - ax, by - ay)
                e.set(x, y, P['b'] if d < 1.2 else (P['C'] if d > shade_from else P['B']))
    e.outline(P['O'], P['o'])
    for y in range(CH):
        for x in range(CW):
            if e.px[y][x] is not None:
                c.set(x, y, e.px[y][x])


def eye_on(c, x, y, dim=False):
    if dim:
        c.set(x, y, P['g']); c.set(x + 1, y, P['n'])
    else:
        c.set(x, y, P['w']); c.set(x + 1, y, P['c']); c.set(x, y + 1, P['c']); c.set(x + 1, y + 1, P['g'])


def squash(rws, drop_rows):
    return [r for j, r in enumerate(rws) if j not in drop_rows]


def f_idle(k):
    r = rows(IDLE)
    if k == 1:  # the shard shimmers; the top-back corner curls a little
        r[4] = r[4].replace('wc', 'cw')
        r[5] = r[5].replace('cg', 'gc')
        r[1] = '.....ObHHLLLLo'
        r[0] = '......OOOOOOO.'
    return canvas_from(r)[0].image()


def f_hop(k):
    r = rows(IDLE)
    if k == 0:   # crouch: one body row and the knees go
        return canvas_from(squash(r, {9, 16}))[0].image()
    if k == 1:   # push off: legs long, body up 2
        r2 = r[:16] + ['...oDo..oDo...'] + r[16:]
        return canvas_from(r2, dy=-2)[0].image()
    if k == 2:   # air: legs tucked, up 3
        return canvas_from(squash(r, {16}), dy=-3)[0].image()
    return canvas_from(squash(r, {9}))[0].image()  # land


def f_flap(k):
    r = rows(PAGE)
    h = len(r)
    if k == 0:  # wind-up: the ear lifts off the page, half up; leans back 1
        c, ox, oy = canvas_from(r, shifts=lean(h, 1))
        ear(c, ox + 1, oy, (0.5, -2.5))
        eye_on(c, ox + 5, oy + 5)
    elif k == 1:  # ear right up, leaning back 2: the ring is closing
        c, ox, oy = canvas_from(r, shifts=lean(h, 2))
        ear(c, ox + 2, oy, (2.5, -4.6))
        eye_on(c, ox + 6, oy + 5)
    elif k == 2:  # strike: the ear slaps forward and down past the front edge, body leans in
        c, ox, oy = canvas_from(r, shifts=lean(h, -2))
        ear(c, ox - 2, oy, (-6.5, 3.5), shade_from=4.0)
        eye_on(c, ox + 2, oy + 5)
    else:  # follow-through: ear hanging at the front
        c, ox, oy = canvas_from(r, shifts=lean(h, -1))
        ear(c, ox - 1, oy, (-4.5, 6.5))
        eye_on(c, ox + 3, oy + 5)
    return c.image()


def f_lunge_windup(k):
    r = rows(IDLE)
    r = squash(r, {9, 12} if k == 1 else {9})
    return canvas_from(r, dx=1, shifts=lean(len(r), 2 if k == 0 else 3))[0].image()


def f_lunge():
    return canvas_from(rows(LUNGE), dx=-1)[0].image()


def f_hurt():
    r = rows(IDLE)
    r[4] = r[4].replace('wc', 'gn'); r[5] = r[5].replace('cg', 'nC')  # eye squeezed dim
    return canvas_from(r, shifts=lean(len(r), 3))[0].image()


def f_stagger(k):
    r = rows(PAGE)
    h = len(r)
    c, ox, oy = canvas_from(r, shifts=lean(h, -2 if k == 0 else -1))
    ear(c, ox - (2 if k == 0 else 1), oy, (-4.0, 7.5) if k == 0 else (-3.5, 7.0))
    eye_on(c, ox + (3 if k == 0 else 4), oy + 6, dim=True)
    return c.image()


def turn(img, quarter):
    """Exact 90-degree turns of the idle page (no resampling), re-seated on the feet line."""
    im = img.rotate(-90 * quarter, expand=False)
    bb = im.getbbox()
    crop = im.crop(bb)
    out = Image.new('RGBA', (CW, CH), (0, 0, 0, 0))
    out.paste(crop, (12 - crop.width // 2, FEET_Y + 1 - crop.height), crop)
    return out


def f_tumble(k):
    base = f_idle(0)
    return turn(base, 1 if k == 0 else 2)


def f_simple(s, dy=0):
    return canvas_from(rows(s), dy=dy)[0].image()


def f_folded_flap(k):
    r = rows(FOLDED)
    h = len(r)
    sh = [lean(h, 1), lean(h, 2), lean(h, -2), lean(h, -1)][k]
    c, ox, oy = canvas_from(r, shifts=sh)
    if k == 2:  # the hard corner jabs forward
        for (x, y, ch) in [(-1, 5, 'O'), (-2, 6, 'O'), (-1, 6, 'H'), (-1, 7, 'o')]:
            c.set(ox + x + sh[y], oy + y, P[ch])
    return c.image()


ANIMS = [
    ('idle', [f_idle(0), f_idle(1)]),
    ('hop', [f_hop(k) for k in range(4)]),
    ('flap', [f_flap(k) for k in range(4)]),
    ('lunge_windup', [f_lunge_windup(0), f_lunge_windup(1)]),
    ('lunge', [f_lunge()]),
    ('hurt', [f_hurt()]),
    ('stagger', [f_stagger(0), f_stagger(1)]),
    ('tumble', [f_tumble(0), f_tumble(1)]),
    ('asleep', [f_simple(ASLEEP), f_simple(ASLEEP2)]),
    ('folded', [f_simple(FOLDED), f_simple(FOLDED2)]),
    ('folded_hop', [f_simple(FOLDED, 0), f_simple(FOLDED, -2), f_simple(FOLDED, -3), f_simple(FOLDED, 0)]),
    ('folded_flap', [f_folded_flap(k) for k in range(4)]),
    ('freed', [f_simple(FLAT1), f_simple(FLAT2), f_simple(FLAT3), f_simple(FLAT4)]),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    sh = sheet([a[1] for a in ANIMS], CW, CH)
    sh.save(os.path.join(OUT, 'dog_ear_sheet.png'))
    meta = {
        'cell': [CW, CH], 'anchor': [12, FEET_Y], 'faces': 'left (flip for right)',
        'source': 'original, art/combat/src/make_dog_ear.py (hand-drawn text maps)',
        'anims': {name: {'row': j, 'frames': len(fr)} for j, (name, fr) in enumerate(ANIMS)},
        'timing_note': 'stepped: idle 12 f/image, hop 6, flap per attack phase, stagger 8, tumble 6, '
                       'freed flat 4,4 smooth 4,4 then drift 1 px / 4 f',
    }
    with open(os.path.join(OUT, 'dog_ear_sheet.json'), 'w') as f:
        json.dump(meta, f, indent=1)
    # preview: every frame at 8x on the room colour
    bg = Image.new('RGBA', sh.size, (6, 4, 9, 255))
    bg.alpha_composite(sh)
    zoom(bg, 6).save('/tmp/dog_sheet_6x.png')


if __name__ == '__main__':
    main()
