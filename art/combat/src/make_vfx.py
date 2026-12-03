"""Combat VFX for prototype 1 (design v2, section 6), original pixel art. Native px (shown 3x).
Each effect is a horizontal strip of equal cells; vfx.json lists cell size, anchor (the hit point inside
the cell), frame count and default frame lengths in frames at 60 fps (the first image of an impact is
set by the game to that hit's hitstop). Hand-drawn maps where shape matters, geometric rules
(pixel circles, astroid stars) where it is pure geometry. No alpha fades: fades are dither-outs.
Colour language: Inky attacks = pale b6dcf6 / fcf9f0 + his ramp; defence = paper f6ebc9 d8c08a + gold
fffbe6 ffe9a6; danger = red d23a2a / 8c1c1c outlined 0c0a14; moon/shard = e4ebff a9b8f2 6f74c8 4c4e9c."""
import json, math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pix import Canvas, hexc, zoom
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', 'vfx')
P = {k: hexc(v) for k, v in dict(
    # Inky
    s='0c0a14', b='1e1b2d', l='36314f', L='68627c', p='b6dcf6', W='fcf9f0',
    # defence
    e='f6ebc9', d='d8c08a', G='fffbe6', Y='ffe9a6', u='b79c74',
    # danger
    R='d23a2a', r='8c1c1c', k='0c0a14',
    # moon
    m='e4ebff', c='a9b8f2', g='6f74c8', n='4c4e9c',
    # dull
    q='c4bdb4', a='8a8580',
).items()}

EFFECTS = {}


def rows(s):
    r = s.strip('\n').split('\n')
    w = max(len(x) for x in r)
    return [x.ljust(w, '.') for x in r]


def frame_from(s, cw, ch, ox=None, oy=None):
    r = rows(s)
    c = Canvas(cw, ch)
    x0 = (cw - len(r[0])) // 2 if ox is None else ox
    y0 = (ch - len(r)) // 2 if oy is None else oy
    c.stamp(r, x0, y0, P)
    return c


def add(name, frames, anchor, ms, note=''):
    """frames: list of Canvas (same size). ms: frames (60 fps) per image."""
    EFFECTS[name] = dict(frames=[f.image() for f in frames], anchor=anchor, timing=ms, note=note)


def dither(c, keep_even=True):
    """Checker-thin a frame (the stepped fade)."""
    out = Canvas(c.w, c.h)
    for y in range(c.h):
        for x in range(c.w):
            if c.px[y][x] is not None and ((x + y) % 2 == 0) == keep_even:
                out.px[y][x] = c.px[y][x]
    return out


# --- V23 telegraph rings ---------------------------------------------------------------------------

def circle_pts(r):
    """Midpoint circle, radius r (int), centred on a pixel: 1 px, no doubled pixels."""
    pts = set()
    x, y, err = r, 0, 1 - r
    while x >= y:
        for a, b in ((x, y), (y, x), (-y, x), (-x, y), (-x, -y), (-y, -x), (y, -x), (x, -y)):
            pts.add((a, b))
        y += 1
        if err < 0:
            err += 2 * y + 1
        else:
            x -= 1
            err += 2 * (y - x) + 1
    return pts


def ring_into(c, cx, cy, d):
    r = (d - 1) // 2
    pts = circle_pts(r)
    for (x, y) in pts:
        # light from the upper left: the lower-right arc in the darker red
        col = P['r'] if (x + y) > r * 0.5 else P['R']
        c.set(cx + x, cy + y, col)
    # 1 px dark outline both sides, only where it touches the ring orthogonally
    ring = {(cx + x, cy + y) for x, y in pts}
    for (x, y) in list(ring):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (x + dx, y + dy)
            if q not in ring and c.get(*q) is None:
                c.set(q[0], q[1], P['k'])


def make_rings():
    cell = 37
    single = []
    for d in range(23, 4, -2):  # 23 -> 5 : 10 images
        c = Canvas(cell, cell)
        ring_into(c, 18, 18, d)
        single.append(c)
    add('ring_single', single, [18, 18], [3] * 10, 'V23 Flap: shrinks 2 px every 3 f, closes on contact')
    double = []
    for i, d in enumerate(range(27, 4, -2)):  # 27 -> 5 : 12 images, outer 6 px larger
        c = Canvas(cell, cell)
        ring_into(c, 18, 18, d + 6)
        ring_into(c, 18, 18, d)
        double.append(c)
    add('ring_double', double, [18, 18], [3] * 12, 'V23 Lunge (guard-crush): double ring')


# --- V6 deflect --------------------------------------------------------------------------------------

def astroid(c, cx, cy, R, col, core=None, coreR=0):
    for y in range(-R, R + 1):
        for x in range(-R, R + 1):
            v = math.sqrt(abs(x)) + math.sqrt(abs(y))
            if v <= math.sqrt(R) + 0.05:
                c.set(cx + x, cy + y, col)
            if core and v <= math.sqrt(coreR) + 0.05:
                c.set(cx + x, cy + y, core)


def make_deflect():
    cell = 23
    f1 = Canvas(cell, cell)
    astroid(f1, 11, 11, 7, P['Y'], P['G'], 3)
    for (x, y) in ((11, 4), (11, 18), (4, 11), (18, 11)):
        f1.set(x, y, P['G'])  # bright point tips
    f2 = Canvas(cell, cell)
    for (x, y) in circle_pts(9):
        f2.set(11 + x, 11 + y, P['Y'] if (x + y) < 0 else P['d'])
    f2.set(11, 11, P['G'])
    f3 = Canvas(cell, cell)
    f4 = Canvas(cell, cell)
    for i in range(8):
        a = i * math.pi / 4 + math.pi / 8
        x = round(10 * math.cos(a)); y = round(10 * math.sin(a))
        f3.set(11 + x, 11 + y + 1, P['Y']); f3.set(11 + x, 11 + y, P['G'])
        if i % 2 == 0:
            f4.set(11 + round(11 * math.cos(a)), 11 + round(11 * math.sin(a)) + 3, P['d'])
        else:
            f4.set(11 + round(11 * math.cos(a)), 11 + round(11 * math.sin(a)) + 2, P['Y'])
    add('deflect', [f1, f2, f3, f4], [11, 11], [8, 3, 4, 4], 'V6 star (first = deflect hitstop), ring, falling dots')


# --- V5 block ----------------------------------------------------------------------------------------

def make_block():
    A = '''
.....e.....
....dee....
.....ed....
....dGe.d..
.....Gd....
..d..eG....
.....Ge....
....dGe....
.....eG.d..
....deG....
.....Ge....
.....ed....
....dee....
.....e.....'''
    B = '''
...........
.....e.....
.....d.....
.....e..e..
...........
.....d....d
.....e.....
...........
.....e...e.
.....d.....
.......d...
.....e.....
...........
...........'''
    C = '''
...........
...........
...........
.........d.
...........
...........
...........
..........e
...........
...........
...........
........d..
...........
...........'''
    fr = [frame_from(x, 15, 16) for x in (A, B, C)]
    add('block', fr, [7, 8], [2, 4, 4], 'V5 paper sparks at the guard point; chips kicked back (game mirrors)')


# --- V1 nib thrust -----------------------------------------------------------------------------------

def make_thrust():
    A = '''
lLLpppppppppppppppp.....
LppWWWWWWWWWWWWWWWWWWppW
lLLpppppppppppppppp.....'''
    B = '''
........................
..LL.ppp.pppppWWWWWppp..
........................'''
    C = '''
........................
........................
...................bL...
...........L.......lb...
...........b............'''
    fr = [frame_from(A, 26, 7, 1, 2), frame_from(B, 26, 7, 1, 2), frame_from(C, 26, 7, 1, 1)]
    add('thrust', fr, [1, 3], [3, 4, 4], 'V1 nib stroke tapering 3 -> 1 px, then 2 falling drops (anchor = hand end)')
    A2 = '''
.lLLLpppppppppppppppppppp.......
lLppppWWWWWWWWWWWWWWWWWWWWppp...
LpWWWWWWWWWWWWWWWWWWWWWWWWWWWWpW
lLppppWWWWWWWWWWWWWWWWWWWWppp...
.lLLLpppppppppppppppppppp.......'''
    B2 = '''
................................
...LL.pppp.ppppppppppppp........
.....pppp.pppWWWWWWWWWWWppppW...
...LL.pppp.ppppppppppppp........
................................'''
    C2 = '''
................................
................................
..........................bL....
.................L........lb....
.................b.......L......
.........................b......'''
    fr = [frame_from(A2, 34, 9, 1, 2), frame_from(B2, 34, 9, 1, 2), frame_from(C2, 34, 9, 1, 2)]
    add('thrust_riposte', fr, [1, 4], [10, 4, 4], 'V1 riposte stroke 32x5')


# --- V3 hit burst ------------------------------------------------------------------------------------

def make_hit():
    A = '''
...pp....
..pWWp...
.pWWWWpL.
.pWWWWp.b
..pWWp.L.
...pp....'''
    B = '''
...p.....
.p...p.L.
.........
p.......L
.........
.p...p..b
...L.....'''
    C = '''
.........
.........
........L
.........
..L......
.........
.......b.'''
    fr = [frame_from(x, 11, 11) for x in (A, B, C)]
    add('hit_light', fr, [5, 5], [3, 3, 4], 'V3 spatter burst (thrown to the right; game mirrors)')
    A = '''
....ppp......
...pWWWp.....
..pWWWWWpL...
.pWWWWWWWp.L.
.pWWWWWWWp..b
..pWWWWWp.L..
...pWWWp.....
....ppp......'''
    B = '''
....p..p.....
..p......L...
.....pp....L.
p...pWWp....b
.....pp......
..p.......L..
....p..p.....
...........b.'''
    C = '''
.............
.p.......L...
.............
p...........L
.............
...p.........
.........L...
............b'''
    D = '''
.............
.............
.............
.............
............L
.............
.............
.........b...'''
    fr = [frame_from(x, 15, 13) for x in (A, B, C, D)]
    add('hit_heavy', fr, [7, 6], [5, 3, 4, 4], 'V3 heavy burst 13x13')


# --- V8 riposte nib star -------------------------------------------------------------------------------

def make_riposte():
    A = '''
........L........
.......lGl.......
.......LGL.......
.......LGL.......
......lLGLl......
......LLGLL......
.......LGL.......
.lLLL..LGL..LLLl.
LGGGGGGGGGGGGGGGL
.lLLL..LGL..LLLl.
.......LGL.......
......LLGLL......
......lLGLl......
.......LGL.......
.......LGL.......
.......lGl.......
........L........'''
    B = '''
.................
........L........
.......lGl.......
.......LGL.......
.................
.......LGL.......
.................
..LLL...G...LLL..
.LGGG..GGG..GGGL.
..LLL...G...LLL..
.................
.......LGL.......
.................
.......LGL.......
.......lGl.......
........L........
.................'''
    C = '''
........L........
.................
.......b.........
....L........L...
.................
.................
..b...........b..
.................
L.......G.......L
.................
...b..........b..
.................
.................
....L........L...
.......b.........
.................
........L........'''
    c = frame_from(C, 19, 19)
    fr = [frame_from(A, 19, 19), frame_from(B, 19, 19), c, dither(c)]
    add('riposte', fr, [9, 9], [10, 4, 4, 4], 'V8 nib star: 4 split-nib points (the slit is the bright core)')


# --- V10 bash ------------------------------------------------------------------------------------------

def make_bash():
    A = '''
.e....
.de...
..de..
..ede.
...ed.
...ed.
...ed.
...ed.
...ed.
...ed.
...ed.
...ed.
...ed.
...ed.
..ede.
..de..
.de...
.e....'''
    def arcs(dx, thin):
        c = Canvas(24, 22)
        r = rows(A)
        for j, row in enumerate(r):
            for i, ch in enumerate(row):
                if ch != '.':
                    if thin and ch == 'd':
                        continue
                    c.set(2 + dx + i, 2 + j, P[ch])
                    if not thin:
                        c.set(6 + dx + i, 4 + j if j < 14 else 2 + j, P['d'] if ch == 'e' else P['u'])
        return c
    f1 = arcs(0, False)
    f2 = arcs(4, True)
    f3 = dither(arcs(8, True))
    add('bash', [f1, f2, f3], [2, 12], [5, 3, 4], 'V10 two paper shockwave arcs pushed 8 px (anchor = cover front)')
    P1 = '''
.u.
uuu
.u.'''
    P2 = '''
u.u
...
u.u'''
    P3 = '''
...
.u.
...'''
    add('dust', [frame_from(x, 5, 5) for x in (P1, P2, P3)], [2, 4], [4, 4, 4], 'V10 dust puff at the feet')


# --- small particles ---------------------------------------------------------------------------------

def make_small():
    add('fleck', [frame_from('ed.\n.dd', 3, 2, 0, 0), dither(frame_from('ed.\n.dd', 3, 2, 0, 0))], [1, 1], [12, 12],
        'V11 paper fleck (falls, dithers out)')
    add('drop', [frame_from('lL\nbl', 2, 2, 0, 0), frame_from('L.\n.b', 2, 2, 0, 0)], [1, 1], [6, 6], 'V12 ink drop')
    G1 = '''
.YGY.
Y...Y
G.G.G
Y...Y
.YGY.'''
    G2 = '''
.....
.YGY.
.G.G.
.YGY.
.....'''
    G3 = '''
.....
.....
..G..
.....
.....'''
    add('catch', [frame_from(x, 5, 5) for x in (G1, G2, G3)], [2, 2], [2, 3, 3], 'V13 square gold glint at the hand')
    add('ready_tick', [frame_from('Y', 1, 1, 0, 0)], [0, 0], [4], 'V13 1 px gold tick when the cover is ready')
    H1 = '''
.L.........
lbL...L....
.b...lbL...
.........b.
...L.......'''
    H2 = '''
L..........
b.......L..
.....L..b..
.....b.....
...........
.........L.
.........b.'''
    H3 = '''
...........
...........
L..........
b..........
.......L...
.......b...
...........'''
    add('hurt_drops', [frame_from(x, 13, 9) for x in (H1, H2, H3)], [10, 4], [6, 4, 5],
        'V20 4 ramp drops thrown backwards (to the left; game mirrors)')
    B1 = '''
......L........
..L...e...L....
...b.....b.....
.....lLLl......
.e..LbbbbL...d.
....LbbbbL.....
.....lLLl......
...b.....b.....
..L...d...L....
......L........'''
    B2 = '''
.....L....L....
L..............
....e.....d....
.b...........b.
...............
...L.......L...
.......b.......
.d...........e.
L.............L'''
    B3 = '''
L.............L
...............
...e.......d...
...............
...............
b.............b
...............
...............
.d...........e.'''
    c3 = frame_from(B3, 17, 15)
    add('guard_break', [frame_from(B1, 17, 15), frame_from(B2, 17, 15), c3, dither(c3)], [8, 7], [2, 3, 4, 4],
        'V22 burst of ramp drops and paper bits')
    S1 = '''
.L.
L.l
.lb'''
    S2 = '''
Ll.
.bL
..l'''
    add('squiggle', [frame_from(x, 3, 3, 0, 0) for x in (S1, S2)], [1, 1], [6, 6], 'V22 ink squiggle (3 circle his head)')
    T1 = '''
..q..
.a.a.
q.q.q
.a.a.
..q..'''
    T2 = '''
.a...
...q.
.....
.q...
...a.'''
    add('tick', [frame_from(x, 5, 5) for x in (T1, T2)], [2, 2], [2, 3], 'dull tick: J bounces off the folded Dog-Ear')
    Z1 = '''
qqq
..q
.q.
q..
qqq'''
    add('zzz', [frame_from(Z1, 5, 7, 1, 2), frame_from(Z1, 5, 7, 1, 0)], [2, 6], [30, 30], 'asleep "z" squiggle')


# --- V24 freed -----------------------------------------------------------------------------------------

def make_freed():
    G1 = '''
..m..
.cmc.
mmmmm
.cmg.
..g..'''
    G2 = '''
.....
.m...
...c.
.....
.g...'''
    G3 = '''
m....
.....
....c
.....
.....'''
    G4 = '''
.....
.....
.....
.....
g....'''
    add('shard_pop', [frame_from(x, 7, 7) for x in (G1, G2, G3, G4)], [3, 3], [6, 4, 4, 4],
        'V24 the shard glint pops out of the fold and cracks into 3 bits that blink off')
    S = '''
....lLL......
.lbbbbbbbll..
bbbbbbbbbbbbl
.bbbbbbbbbb..'''
    st = frame_from(S, 13, 5, 0, 1)
    add('stain', [st, dither(st)], [6, 4], [168, 12], 'V24 ink stain left on the floor (180 f)')


def main():
    os.makedirs(OUT, exist_ok=True)
    make_rings(); make_deflect(); make_block(); make_thrust(); make_hit(); make_riposte()
    make_bash(); make_small(); make_freed()
    meta = {'source': 'original, art/combat/src/make_vfx.py', 'faces': 'right (the game mirrors)',
            'units': 'native px; timing in frames at 60 fps per image', 'effects': {}}
    previews = []
    for name, e in EFFECTS.items():
        fr = e['frames']
        cw, ch = fr[0].size
        strip = Image.new('RGBA', (cw * len(fr), ch), (0, 0, 0, 0))
        for i, f in enumerate(fr):
            strip.paste(f, (i * cw, 0), f)
        strip.save(os.path.join(OUT, name + '.png'))
        meta['effects'][name] = {'file': name + '.png', 'cell': [cw, ch], 'frames': len(fr),
                                 'anchor': e['anchor'], 'timing_f': e['timing'], 'note': e['note']}
        previews.append(strip)
    with open(os.path.join(OUT, 'vfx.json'), 'w') as f:
        json.dump(meta, f, indent=1)
    W = max(p.width for p in previews) + 2
    H = sum(p.height + 2 for p in previews)
    pv = Image.new('RGBA', (W, H), (6, 4, 9, 255))
    y = 0
    for p in previews:
        pv.alpha_composite(p, (1, y))
        y += p.height + 2
    zoom(pv, 4).save('/tmp/vfx_4x.png')
    print(pv.size)


if __name__ == '__main__':
    main()
