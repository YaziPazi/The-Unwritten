"""Small props, original, from text maps: the mission book lying open-closed on the floor with the moon
splinter in its spine (12x8, 2-frame pulse; "Bea"), and a PLACEHOLDER reading lamp (9x26: dark / lit)
for rooms whose painted art has none yet. Moon colours only on the splinter (a shard event)."""
import os
from PIL import Image
H = lambda h: (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)
P = {'k': H('0c0a14'), 'b': H('4c4e9c'), 'B': H('6f74c8'), 'c': H('a9b8f2'), 'm': H('e4ebff'),
     'e': H('f6ebc9'), 'd': H('d8c08a'), 'u': H('94806c'),
     'n': H('472417'), 'N': H('7a3c22'), 'g': H('b79c74'), 'y': H('ffbf4d'), 'Y': H('ffe9a6'), 'o': H('e08a2a'),
     's': H('2c2a3a'), 'S': H('4a4860')}
OUT = os.path.join(os.path.dirname(__file__), '..', 'props')
os.makedirs(OUT, exist_ok=True)


def strip(frames, name):
    h = len(frames[0]); w = len(frames[0][0])
    im = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        for y, row in enumerate(f):
            assert len(row) == w, (name, i, y, len(row))
            for x, ch in enumerate(row):
                if ch in P:
                    im.putpixel((i * w + x, y), P[ch])
    im.save(os.path.join(OUT, name))

book = [[
    "............",
    ".kkkkkkkkkk.",
    "kcBBBBBBBBBk",
    "kmBbBBBBbBek",
    "kcBBbbbbBBdk",
    "kmBBBBBBBBek",
    "kcbbbbbbbbdk",
    ".kkkkkkkkkk.",
], [
    ".m..........",
    ".kkkkkkkkkk.",
    "kmBBBBBBBBBk",
    "mmcbBBBBbBek",
    "kmBBbbbbBBdk",
    "mmcBBBBBBBek",
    "kmbbbbbbbbdk",
    ".kkkkkkkkkk.",
]]
strip(book, 'bea_book.png')

lamp_dark = [
    "..kkkkk..",
    ".kSSSSSk.",
    "kSsssssSk",
    "kssssssSk",
    "kkkkkkkkk",
    "...kSk...",
] + ["...kSk..."] * 15 + [
    "...kSk...",
    "..kkSkk..",
    ".kSSSSSk.",
    "kSsssssSk",
    "kkkkkkkkk",
]
lamp_lit = [r.replace('S', 'Y').replace('s', 'y') if i < 4 else r.replace('S', 'g').replace('s', 'n') for i, r in enumerate(lamp_dark)]
lamp_dark = [r.replace('S', 'S').replace('s', 's') for r in lamp_dark]
strip([lamp_dark, lamp_lit], 'lamp_placeholder.png')
