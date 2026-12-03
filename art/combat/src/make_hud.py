"""Combat HUD placeholders (UI scale, shown 2x) and the J / K / L key hints in the existing hint style
(art/ui/hints, talk-box palette). Original pixel art."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pix import Canvas, hexc, zoom
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), '..', '..', '..')
HUD = os.path.join(ROOT, 'art', 'combat', 'hud')
HINTS = os.path.join(ROOT, 'art', 'ui', 'hints')
P = {k: hexc(v) for k, v in dict(
    # hint keycap palette (from art/ui/hints)
    K='0b0810', d='2a1c2a', m='5a4458', t='b8a284', p='efe3c8', W='fbf4e4',
    # Inky ramp for the drops
    s='0c0a14', b='1e1b2d', l='36314f', L='68627c', g='b6dcf6', w='f6f0e0', a='aaa39e',
    # cover icon
    T='1d3a42', U='2c5961', V='447a80', G='ffe9a6',
).items()}

KEYCAP = '''
.#########.
#WWWWWWWWW#
#ppppppppp#
#ppppppppp#
#ppppppppp#
#ppppppppp#
#ppppppppp#
#ppppppppp#
#ppppppppp#
#ttttttttt#
#ttttttttt#
.#########.'''
LETTERS = {
    'attack': ['..ddd', '....d', '....d', 'd...d', '.ddd.'],     # J
    'block': ['d..d.', 'd.d..', 'dd...', 'd.d..', 'd..d.'],      # K
    'counter': ['d....', 'd....', 'd....', 'd....', 'dddd.'],    # L
}
DROP_FULL = '''
...w...
..wgw..
..wlba.
.wlbbba
.wgbbsa
wlbbbsa
wlbbbsa
.aLssa.
..aaa..'''
DROP_EMPTY = '''
...a...
..a.a..
..a..a.
.a...La
.a....a
a.....a
a....La
.aLLLa.
..aaa..'''
COVER = '''
KKKKKKK
KGVVVGK
KVUUUVK
KVUVUVK
KVUUUVK
KTTTTTK
KGTTTGK
KKKKKKK'''


def rows(s):
    r = s.strip('\n').split('\n')
    w = max(len(x) for x in r)
    return [x.ljust(w, '.') for x in r]


def img(s, pal=P):
    r = rows(s)
    c = Canvas(len(r[0]), len(r))
    c.stamp([x.replace('#', 'K') for x in r], 0, 0, pal)
    return c


def main():
    os.makedirs(HUD, exist_ok=True)
    for name, letter in LETTERS.items():
        c = img(KEYCAP)
        c.stamp(letter, 3, 3, P)
        c.image().save(os.path.join(HINTS, 'hint_%s.png' % name))
    img(DROP_FULL).image().save(os.path.join(HUD, 'drop_full.png'))
    img(DROP_EMPTY).image().save(os.path.join(HUD, 'drop_empty.png'))
    img(COVER).image().save(os.path.join(HUD, 'cover_icon.png'))
    pv = Image.new('RGBA', (60, 14), (6, 4, 9, 255))
    x = 0
    for f in ['hint_attack', 'hint_block', 'hint_counter']:
        im = Image.open(os.path.join(HINTS, f + '.png'))
        pv.alpha_composite(im, (x, 0)); x += 13
    for f in ['drop_full', 'drop_empty', 'cover_icon']:
        im = Image.open(os.path.join(HUD, f + '.png'))
        pv.alpha_composite(im, (x, 0)); x += 8
    zoom(pv, 8).save('/tmp/hud_8x.png')


if __name__ == '__main__':
    main()
