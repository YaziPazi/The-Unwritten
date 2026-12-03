"""Small pixel helpers for the combat art generators (original art, drawn by code + hand overrides)."""
from PIL import Image


def hexc(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def inside(poly, x, y):
    """Even-odd test of the pixel centre (x + .5, y + .5)."""
    px, py = x + 0.5, y + 0.5
    n = len(poly)
    c = False
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > py) != (yj > py):
            xc = (xj - xi) * (py - yi) / (yj - yi) + xi
            if px < xc:
                c = not c
        j = i
    return c


def raster(poly, w, h):
    return [[inside(poly, x, y) for x in range(w)] for y in range(h)]


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[None] * w for _ in range(h)]

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return None

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def opaque(self, x, y):
        return self.get(x, y) is not None

    def stamp(self, rows, ox, oy, pal):
        """rows: list of strings; '.' is skip, other chars map through pal."""
        for j, r in enumerate(rows):
            for i, ch in enumerate(r):
                if ch != '.' and ch != ' ':
                    self.set(ox + i, oy + j, pal[ch])

    def outline(self, lit, dark, diag=False):
        """1 px outline outside the opaque shape: `lit` on the top/left side, `dark` on the rest."""
        add = []
        for y in range(self.h):
            for x in range(self.w):
                if self.opaque(x, y):
                    continue
                r, l, d, u = self.opaque(x + 1, y), self.opaque(x - 1, y), self.opaque(x, y + 1), self.opaque(x, y - 1)
                if r or d or l or u:
                    add.append((x, y, lit if (r or d) and not (l or u) else dark))
        for x, y, c in add:
            self.set(x, y, c)

    def image(self):
        im = Image.new('RGBA', (self.w, self.h), (0, 0, 0, 0))
        for y in range(self.h):
            for x in range(self.w):
                c = self.px[y][x]
                if c is not None:
                    im.putpixel((x, y), c)
        return im


def sheet(frames_rows, cw, ch):
    """frames_rows: list of rows, each a list of Images (cw x ch). Returns the sheet image."""
    cols = max(len(r) for r in frames_rows)
    im = Image.new('RGBA', (cols * cw, len(frames_rows) * ch), (0, 0, 0, 0))
    for j, row in enumerate(frames_rows):
        for i, f in enumerate(row):
            im.paste(f, (i * cw, j * ch), f)
    return im


def zoom(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)
