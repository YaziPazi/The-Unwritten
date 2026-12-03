"""Measures Inky's front-hand point in every HKM frame (torso front edge, or the drawn arm nub in the
jump frames) and writes it to inky_hkm.json as "hand_anchor". The head and body pixels are untouched.
jump_apex is then set by hand to [16, 21] (its arm row). Run from the repo root."""
import json
from PIL import Image
im = Image.open('art/characters/inky/hkm/inky_hkm_sheet.png').convert('RGBA')
p = 'art/characters/inky/hkm/inky_hkm.json'
d = json.load(open(p))
out = {}
for r, n in enumerate(d['sheet']['rows']):
    out[n] = []
    for f in range(d['frames'][n]):
        c = im.crop((96 + f * 24, r * 32, 120 + f * 24, r * 32 + 32))
        sp = {}
        for y in range(32):
            xs = [x for x in range(24) if c.getpixel((x, y))[3]]
            if xs:
                sp[y] = (min(xs), max(xs))
        top = min(sp)
        if n in ('jump_rise', 'jump_fall', 'jump_apex'):
            cand = [y for y in range(top + 13, top + 20) if y in sp]
            y = max(cand, key=lambda y: sp[y][1])
            out[n].append([sp[y][1] - 1, y])
        else:
            y = top + (15 if n == 'crouch_hold' else 18)
            out[n].append([sp[y][1], y])
out['jump_apex'] = [[16, 21]]
d['hand_anchor'] = out
json.dump(d, open(p, 'w'), indent=1)
