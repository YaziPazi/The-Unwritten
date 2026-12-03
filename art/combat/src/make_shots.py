"""Projectiles (original pixel art, drawn from text maps): the page shot (Dog-Ear Spitter, the Overdue's
Page Spit; 7x5 inside a 9x7 cell, 2-frame flutter, faces/flies left) and the Shard Pulse floor wave
(16x10, 2 frames, travels left; the game mirrors both). Paper f6ebc9 d8c08a, fold 94806c, outline 0c0a14;
wave: paper crest over Inky-ramp ink 36314f 68627c."""
import os
from PIL import Image
P = {'k': (0x0c, 0x0a, 0x14, 255), 'e': (0xf6, 0xeb, 0xc9, 255), 'd': (0xd8, 0xc0, 0x8a, 255),
     'u': (0x94, 0x80, 0x6c, 255), 'l': (0x36, 0x31, 0x4f, 255), 'L': (0x68, 0x62, 0x7c, 255),
     'm': (0xe4, 0xeb, 0xff, 255), 'c': (0xa9, 0xb8, 0xf2, 255)}
OUT = os.path.join(os.path.dirname(__file__), '..', 'vfx')


def strip(frames, name):
    h = len(frames[0]); w = len(frames[0][0])
    im = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        for y, row in enumerate(f):
            assert len(row) == w, (name, i, y)
            for x, ch in enumerate(row):
                if ch in P:
                    im.putpixel((i * w + x, y), P[ch])
    im.save(os.path.join(OUT, name))

page = [[
    ".kkkkkk..",
    "keeeeedk.",
    "keeeeddk.",
    "kedeedduk",
    "keeeddduk",
    ".kkkkkkk.",
    ".........",
], [
    ".........",
    ".kkkkkkk.",
    "keeeeeduk",
    "kededdduk",
    "keeeeddk.",
    "keedddk..",
    ".kkkkk...",
]]
strip(page, 'page_shot.png')

wave = [[
    "....kkkk........",
    "..kkeeeekk......",
    ".keeeddeeLk.....",
    "keedLLLdeeLk....",
    "kedLllLLdeLLk...",
    "kdLlllllLdeLLk..",
    "kLlllllllLdLLLk.",
    "kllllllllllLLLLk",
    "kllllllllllllLLk",
    "kkkkkkkkkkkkkkkk",
], [
    "................",
    "...kkkkk........",
    ".kkeeeeekk......",
    "keeedLdeeLkk....",
    "kedLLlLLdeLLk...",
    "kdLlllllLdeLLk..",
    "kLllllllllLdLLk.",
    "klllllllllllLLLk",
    "kllllllllllllLLk",
    "kkkkkkkkkkkkkkkk",
]]
strip(wave, 'wave_shot.png')
