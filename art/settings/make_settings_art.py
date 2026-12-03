#!/usr/bin/env python3
"""Builds the Settings screen art (art/settings/*.png) at 1x for the 320x240 UI canvas.

Everything here is original pixel art for THE UNWRITTEN, made to sit with the locked pause menu:
- Plaques (tabs, Back, Reset, the big panel) follow the pause plaques' exact construction, read
  pixel by pixel from art/pause/sprites/plaque_*.png: 1 px ink outline with chamfered corners,
  lit top lip, two-tone face (upper/lower), gold corner brackets with rivets, and for "selected"
  three rings outside the outline (glow, 6f74c8, c0c8f4) with the same 4-step glow as the pause.
- Sliders, toggles, arrows, the crescent cursor, keycaps and ink drips are hand-placed pixel maps
  below (one character = one pixel). Light from the upper left.
- The heading ornaments and the four tab moons are copied unchanged from the pause art
  (heading_paused.png, phase_row.png), so the crack/phase style is the approved one.
No downloaded assets. Run:  python3 art/settings/make_settings_art.py
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PAUSE = os.path.join(HERE, "..", "pause", "sprites")

# Pause menu palette (art/pause/sprites/plaque_*.png).
P = {
    ".": None,
    "A": "0c0a14",  # ink outline
    "R": "0a0820",  # pressed bottom lip
    "G": "141238",  # deepest face / bottom lip
    "L": "1b1948",  # lower face
    "H": "24225a",  # upper face
    "I": "2e2c6e",  # cloud on upper face / pressed face
    "C": "3f3f86",  # lit top line / selected face
    "B": "4a4c9a",  # top lip
    "O": "5a5cae",  # selected cloud
    "N": "6f74c8",  # ring 2
    "M": "a9b8f2",  # pressed top lip
    "K": "c0c8f4",  # ring 1 / label
    "Q": "e4ebff",  # moonlight
    "W": "ffffff",
    "J": "8a5a22",  # gold shadow
    "F": "c08a2c",  # gold mid
    "E": "e9bc52",  # gold
    "D": "fff0a8",  # gold light
    # ink (art/pause/sprites/ink_sheet_*.png)
    "0": "020206",
    "1": "07060f",
    "2": "12264a",
    "3": "3a6aa8",
    "4": "b6dcf6",
}
GLOW = [None, "24225a", "2e2c6e", "3f3f86"]  # outermost ring per glow step (pause selected_0..3)


def rgba(hexc):
    if hexc is None:
        return (0, 0, 0, 0)
    return (int(hexc[0:2], 16), int(hexc[2:4], 16), int(hexc[4:6], 16), 255)


def from_map(rows, pal=P):
    h = len(rows)
    w = max(len(r) for r in rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != "." and ch != " ":
                im.putpixel((x, y), rgba(pal[ch]))
    return im


def save(im, name):
    im.save(os.path.join(HERE, name))


class Canvas:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), rgba(P[c] if len(c) == 1 else c))

    def hline(self, x0, x1, y, c):
        for x in range(x0, x1 + 1):
            self.px(x, y, c)

    def vline(self, x, y0, y1, c):
        for y in range(y0, y1 + 1):
            self.px(x, y, c)

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            self.hline(x0, x1, y, c)


# --- plaques ---------------------------------------------------------------------------------------

def plaque(w, h, state="normal", glow=0, clouds=(), split=None, face=None, bracket=4, stars=()):
    """A plaque whose outline box is w x h, inside a sprite with a 3 px margin (sprite w+6 x h+6),
    built like art/pause/sprites/plaque_*.png. state: normal | selected | pressed.
    clouds: (x, y, len, rows) blobs in plaque coordinates (0,0 = outline's top-left)."""
    c = Canvas(w + 6, h + 6)
    o = 3
    L, T, Rr, Bt = o, o, o + w - 1, o + h - 1  # outline box
    if split is None:
        split = round(h * 0.62)
    sel = state == "selected"
    pr = state == "pressed"
    lip = "K" if sel else ("M" if pr else "B")
    left = "B" if sel else ("O" if pr else "C")
    right = "H" if sel else ("L" if pr else "G")
    up = "C" if sel else ("I" if pr else "H")
    low = "I" if sel else ("H" if pr else "L")
    cloud = "O" if sel else ("C" if pr else "I")
    lowcloud = "C" if sel else ("I" if pr else "H")
    bottom = "G" if not pr else "R"
    if face:
        up, low = face
    # rings (selected: glow, N, K; pressed: N, K without the glow)
    if sel or pr:
        rings = [("K", 1), ("N", 2)] + ([(GLOW[glow], 3)] if sel and GLOW[glow] else [])
        for col, d in rings:
            c.hline(L + 1, Rr - 1, T - d, col)
            c.hline(L + 1, Rr - 1, Bt + d, col)
            c.vline(L - d, T + 1, Bt - 1, col)
            c.vline(Rr + d, T + 1, Bt - 1, col)
            for k in range(d):  # chamfered corners, a 45-degree step per ring
                c.px(L - d + 1 + k, T - k, col)
                c.px(Rr + d - 1 - k, T - k, col)
                c.px(L - d + 1 + k, Bt + k, col)
                c.px(Rr + d - 1 - k, Bt + k, col)
    # outline with chamfered corners
    c.hline(L + 1, Rr - 1, T, "A")
    c.hline(L + 1, Rr - 1, Bt, "A")
    c.vline(L, T + 1, Bt - 1, "A")
    c.vline(Rr, T + 1, Bt - 1, "A")
    c.px(L + 1, T + 1, "A"); c.px(Rr - 1, T + 1, "A")
    c.px(L + 1, Bt - 1, "A"); c.px(Rr - 1, Bt - 1, "A")
    # lip, edges, faces
    c.hline(L + 2, Rr - 2, T + 1, lip)
    c.hline(L + 2, Rr - 2, Bt - 1, bottom)
    c.vline(L + 1, T + 2, Bt - 2, left)
    c.vline(Rr - 1, T + 2, Bt - 2, right)
    c.hline(L + 2, Rr - 2, T + 2, left)  # lit top line of the face
    c.rect(L + 2, T + 3, Rr - 2, T + split - 1, up)
    c.rect(L + 2, T + split, Rr - 2, Bt - 2, low)
    for (cx, cy, ln, rows) in clouds:
        for r in range(rows):
            # soft ends: the top and bottom rows of a blob are 1 px shorter on each side
            inset = 1 if (r == 0 or r == rows - 1) and rows > 2 else 0
            yy = T + cy + r
            col = cloud if yy < T + split else lowcloud
            c.hline(L + cx + inset, L + cx + ln - 1 - inset, yy, col)
    for (sx, sy, col) in stars:
        c.px(L + sx, T + sy, col)
    # gold corner brackets (pause: top-left starts with a D highlight, right arm ends in F/J shade)
    b = bracket
    x0, x1 = L + 2, Rr - 2
    y0, y1 = T + 2, Bt - 2
    c.px(x0, y0, "D"); c.hline(x0 + 1, x0 + b, y0, "E"); c.vline(x0, y0 + 1, y0 + b, "E")
    c.hline(x1 - b, x1 - 1, y0, "E"); c.px(x1, y0, "F"); c.vline(x1, y0 + 1, y0 + b, "J")
    c.px(x0, y1, "F"); c.hline(x0 + 1, x0 + b, y1, "J"); c.vline(x0, y1 - b, y1 - 1, "E")
    c.px(x1, y1, "F"); c.hline(x1 - b, x1 - 1, y1, "J"); c.vline(x1, y1 - b, y1 - 1, "J")
    c.px(x0 + 2, y0 + 2, "F"); c.px(x1 - 2, y0 + 2, "F")
    c.px(x0 + 2, y1 - 2, "F"); c.px(x1 - 2, y1 - 2, "F")
    return c.im


def plaque_set(prefix, w, h, clouds=(), stars=()):
    save(plaque(w, h, "normal", clouds=clouds, stars=stars), prefix + "_normal.png")
    save(plaque(w, h, "pressed", clouds=clouds, stars=stars), prefix + "_pressed.png")
    for g in range(4):
        save(plaque(w, h, "selected", g, clouds=clouds, stars=stars), prefix + "_selected_%d.png" % g)


# --- the big panel -----------------------------------------------------------------------------

def panel(w, h):
    clouds = [(18, 4, 34, 4), (w - 70, 6, 42, 3), (40, h - 30, 50, 3), (w - 96, h - 22, 60, 4),
              (w // 2 - 20, 30, 28, 3)]
    stars = [(10, 16, "B"), (w - 14, 24, "B"), (w // 2 + 40, 12, "M"), (26, h - 14, "B"), (w - 30, h - 40, "B")]
    im = plaque(w, h, "normal", split=26, face=("H", "L"), bracket=7, clouds=clouds, stars=stars)
    c = Canvas(im.width, im.height)
    c.im = im
    o = 3
    # a deeper inner well for the rows: G keyline inset 6 px, so the rows read on a darker page
    x0, y0, x1, y1 = o + 6, o + 9, o + w - 7, o + h - 8
    c.hline(x0 + 1, x1 - 1, y0, "G")
    c.vline(x0, y0 + 1, y1 - 1, "G")
    c.hline(x0 + 1, x1 - 1, y1, "I")  # lit lower lip of the well
    c.vline(x1, y0 + 1, y1 - 1, "I")
    for yy in range(y0 + 1, y1):
        for xx in range(x0 + 1, x1):
            cur = c.im.getpixel((xx, yy))
            # the well is one tone darker than the face around it, clouds included
            darker = {"24225a": "1b1948", "1b1948": "141238", "2e2c6e": "24225a"}
            k = "%02x%02x%02x" % cur[:3]
            if k in darker:
                c.px(xx, yy, darker[k])
    c.hline(x0 + 1, x1 - 1, y0 + 1, "G")  # shadow under the top lip of the well
    return c.im


def stamp(dst, src, x, y):
    dst.alpha_composite(src, (x, y))


# --- small controls (hand-placed) ----------------------------------------------------------------

SLIDER_TRACK = [  # 64 x 7, groove with a lit lower lip; light from the upper left
    ".AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.",
    "AGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGA",
    "AGLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLHA",
    "AGLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLHA",
    "AGHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHA",
    "AIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIA",
    ".AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA.",
]
# Ink filling the groove: one 1-px column, repeated (sheen on top, deep ink below).
INK_COL = ["4", "3", "3", "2"]
INK_COL_SEL = ["4", "4", "3", "2"]
INK_HEAD = ["4", "4", "3", "1"]  # the leading edge catches the light

KNOB = [  # 9 x 9 full moon, craters from the title moon's palette, lit upper left
    "..AAAAA..",
    ".AQQQKKA.",
    "AQWQKKKNA",
    "AQQKNKKNA",
    "AKKKKKKBA",
    "AKNKKKNBA",
    "AKKKKNBBA",
    ".ANKNBBA.",
    "..AAAAA..",
]
KNOB_SEL = [  # 11 x 11: same moon, brighter, inside a gold ring
    "...EEEEE...",
    "..EAAAAAE..",
    ".EAQQWQKAE.",
    "EAQWWQKKKAF",
    "EAQQKNKKNAF",
    "EAKKKKKKBAF",
    "EAKNKKKNBAF",
    "EAKKKKNBBAJ",
    ".FANKNBBAJ.",
    "..FAAAAAJ..",
    "...JJJJJ...",
]

PILL = [  # 22 x 11 slot outline ("A") and interior ("x")
    "....AAAAAAAAAAAAAA....",
    "..AAxxxxxxxxxxxxxxAA..",
    ".Axxxxxxxxxxxxxxxxxxx.",
    ".Axxxxxxxxxxxxxxxxxxx.",
    "Axxxxxxxxxxxxxxxxxxxxx",
    "Axxxxxxxxxxxxxxxxxxxxx",
    "Axxxxxxxxxxxxxxxxxxxxx",
    ".Axxxxxxxxxxxxxxxxxxx.",
    ".Axxxxxxxxxxxxxxxxxxx.",
    "..AAxxxxxxxxxxxxxxAA..",
    "....AAAAAAAAAAAAAA....",
]
# groove colour per row, off (empty slot) and on (filled with ink, a sheen streak near the top)
GROOVE_OFF = "AGGLLLLLHIA"
GROOVE_ON = "A1233332211"
NEW_MOON = [  # 9 x 9 dark moon for "off", rim lit on the upper left
    "..AAAAA..",
    ".AIIHHHA.",
    "AICIHHHGA",
    "AIIHHHHGA",
    "AHHHHHHGA",
    "AHHHGHHGA",
    "AHHHHHGGA",
    ".AHHGGGA.",
    "..AAAAA..",
]


def toggle(on):
    rows = []
    for y, r in enumerate(PILL):
        out = ""
        for x, ch in enumerate(r):
            if ch == "x":
                # the right outline closes the pill (the map leaves the last column to the interior)
                edge = (x == len(r) - 1) or (x == len(r) - 2 and r[-1] == ".")
                out += "A" if edge else (GROOVE_ON if on else GROOVE_OFF)[y]
            else:
                out += ch
        rows.append(out)
    if on:  # the ink's sheen streak
        rows[3] = rows[3][:4] + "4444444" + rows[3][11:]
        rows[2] = rows[2][:5] + "44" + rows[2][7:]
    knob, kx = (KNOB, 12) if on else (NEW_MOON, 1)
    for y in range(9):
        r = list(rows[y + 1])
        for x, ch in enumerate(knob[y]):
            if ch != ".":
                r[kx + x] = ch
        rows[y + 1] = "".join(r)
    return rows


TOGGLE_OFF = toggle(False)
TOGGLE_ON = toggle(True)

ARROW_L = [  # 5 x 9 gold arrowhead, light on the upper slope, shade on the lower
    "....A",
    "...AA",
    "..ADA",
    ".ADEA",
    "ADEEA",
    ".AFEA",
    "..AFA",
    "...AA",
    "....A",
]

CRESCENT = [  # 4 x 7, the pause plaques' selection crescent
    "..EE",
    ".EE.",
    "ED..",
    "ED..",
    "EE..",
    ".EF.",
    "..FJ",
]

KEYCAP = {  # 3-slice sources, 7 x 11: 3 px left, 1 px stretch column, 3 px right; label rows 2-8
    "normal": [  # moon-silver cap, ink label (1b1948) drawn by the screen
        ".AAAAA.",
        "AWQQQKA",
        "AQKKKNA",
        "AQKKKNA",
        "AQKKKNA",
        "AQKKKNA",
        "AQKKKNA",
        "AKKKKNA",
        "ANNNNBA",
        "ABBBBBA",
        ".AAAAA.",
    ],
    "selected": [  # brighter, in a gold rim
        ".EEEEE.",
        "EWWWWQF",
        "EWQQQKF",
        "EWQQQKF",
        "EWQQQKF",
        "EWQQQKF",
        "EWQQQKF",
        "EQQQQKF",
        "EKKKKNJ",
        "FNNNNNJ",
        ".JJJJJ.",
    ],
    "listen": [  # an empty ink well waiting for the key
        ".EEEEE.",
        "EDDDDDF",
        "ED111EF",
        "E12221F",
        "E12221F",
        "E12221F",
        "E12221F",
        "E12221F",
        "E11111J",
        "F00000J",
        ".JJJJJ.",
    ],
    "pad": [  # gamepad buttons: rounder, darker, not selectable
        "..AAA..",
        ".AIIIA.",
        "AIHHHGA",
        "AIHHHGA",
        "AIHHHGA",
        "AIHHHGA",
        "AIHHHGA",
        "AHHHHGA",
        ".AGGGA.",
        ".ALLLA.",
        "..AAA..",
    ],
}


BAND = [  # 3-slice source for the selected row (3 px caps, 1 px stretch), like a selected plaque face
    ".AAAAA.",
    "ABKKKBA",
    "ABCCCHA",
    "ABCCCHA",
    "ABCCCHA",
    "ABCCCHA",
    "ABCCCHA",
    "ABIIIHA",
    "ABIIIHA",
    "ABIIIHA",
    "ABIIIHA",
    "AGGGGGA",
    ".AAAAA.",
]


def main():
    # Tabs (64 x 19 plaques) and buttons. Clouds placed by hand per plaque so no two repeat.
    tab_clouds = {
        "audio": [(36, 4, 18, 3), (6, 12, 12, 2)],
        "display": [(6, 4, 20, 3), (40, 11, 14, 2)],
        "text": [(30, 3, 22, 4), (8, 12, 10, 2)],
        "controls": [(10, 5, 16, 3), (42, 12, 14, 2)],
    }
    for name, cl in tab_clouds.items():
        plaque_set("tab_" + name, 64, 19, clouds=cl, stars=[(54, 6, "B")] if name in ("audio", "text") else [(9, 9, "B")])
    plaque_set("button_back", 72, 21, clouds=[(6, 4, 18, 4), (46, 12, 18, 3)], stars=[(60, 5, "B")])
    plaque_set("button_reset", 96, 21, clouds=[(8, 4, 22, 3), (58, 12, 26, 3)], stars=[(80, 6, "B")])

    pw, ph = 292, 152
    pan = panel(pw, ph)
    # The ink on the panel's top edge is not baked here: the screen draws the pause menu's own
    # animated ink sheet over it (scripts/settings_menu.gd), so it drips exactly like the pause.
    # 2 px of extra top margin are kept so the outline box stays at (3, 5).
    out = Image.new("RGBA", (pan.width, pan.height + 2), (0, 0, 0, 0))
    out.alpha_composite(pan, (0, 2))
    save(out, "panel.png")  # outline box at (3, 5) inside the sprite

    save(from_map(SLIDER_TRACK), "slider_track.png")
    fill = Image.new("RGBA", (1, 4))
    fills = Image.new("RGBA", (3, 4))
    for y in range(4):
        fills.putpixel((0, y), rgba(P[INK_COL[y]]))
        fills.putpixel((1, y), rgba(P[INK_COL_SEL[y]]))
        fills.putpixel((2, y), rgba(P[INK_HEAD[y]]))
    save(fills, "slider_ink.png")  # column 0 normal, 1 selected, 2 leading edge
    save(from_map(KNOB), "slider_knob.png")
    save(from_map(KNOB_SEL), "slider_knob_selected.png")

    save(from_map(TOGGLE_OFF), "toggle_off.png")
    save(from_map(TOGGLE_ON), "toggle_on.png")
    # selected toggles: a gold keyline hugging the slot
    for nm, src in (("off", TOGGLE_OFF), ("on", TOGGLE_ON)):
        im = from_map(src)
        sel = Image.new("RGBA", (im.width + 2, im.height + 2), (0, 0, 0, 0))
        sel.alpha_composite(im, (1, 1))
        a = sel.copy()
        for y in range(sel.height):
            for x in range(sel.width):
                if a.getpixel((x, y))[3] == 0:
                    n = [a.getpixel((x + dx, y + dy))[3] if 0 <= x + dx < sel.width and 0 <= y + dy < sel.height else 0
                         for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                    if any(n):
                        sel.putpixel((x, y), rgba(P["E"] if y < sel.height // 2 else P["F"]))
        save(sel, "toggle_%s_selected.png" % nm)

    arrow = from_map(ARROW_L)
    dim = {"D": "C", "E": "I", "F": "H", "A": "A"}
    bright = {"D": "W", "E": "D", "F": "E", "A": "A"}
    for nm, mp in (("normal", None), ("selected", bright), ("disabled", dim)):
        rows = ARROW_L if mp is None else ["".join(mp.get(ch, ch) for ch in r) for r in ARROW_L]
        im = from_map(rows)
        save(im, "arrow_left_%s.png" % nm)
        save(im.transpose(Image.FLIP_LEFT_RIGHT), "arrow_right_%s.png" % nm)

    save(from_map(CRESCENT), "cursor_crescent.png")
    save(from_map(CRESCENT).transpose(Image.FLIP_LEFT_RIGHT), "cursor_crescent_right.png")
    for nm, rows in KEYCAP.items():
        save(from_map(rows), "keycap_%s.png" % nm)
    save(from_map(BAND), "band.png")

    # Heading ornaments copied unchanged from the locked pause heading (dashes + crescent each side).
    head = Image.open(os.path.join(PAUSE, "heading_paused.png")).convert("RGBA")
    save(head.crop((98, 24, 98 + 30, 37)), "heading_left.png")
    save(head.crop((98 + 94, 24, 98 + 126, 37)), "heading_right.png")
    # Tab moons, copied unchanged from the pause phase row (only lit phases: a new moon reads as a hole).
    row = Image.open(os.path.join(PAUSE, "phase_row.png")).convert("RGBA")
    for i, x in enumerate((128, 141, 154, 180)):  # quarter, gibbous, full, last quarter
        m = row.crop((x, 195, x + 7, 214))
        bb = m.getbbox()
        save(m.crop((0, bb[1], 7, bb[3])), "moon_%d.png" % i)


if __name__ == "__main__":
    main()
