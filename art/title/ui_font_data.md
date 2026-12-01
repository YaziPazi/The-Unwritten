# ui_font.png - "Marginalia" v2 (THE UNWRITTEN UI font) and UI sheet coordinates

Original 1-bit bitmap font, drawn pixel by pixel in `ui_fontdef.py` (ASCII maps) and packed by `ui.py`.
v1 files are kept beside these as `*_v1.*`.

## Metrics

- Sheet: `ui_font.png` (192x120), 16 columns x 10 rows of **12x12 cells**, 146 glyphs. White on transparent: tint it.
- Each glyph sits at cell origin + (1,1) and is **10 px tall**. The 1 px gutter keeps neighbours from bleeding when the sheet is filtered or scaled.
- Glyph rows 0-1 = accent zone above capitals. Rows 2-8 = capitals and ascenders (cap height 7). Rows 4-8 = x-height (5). Baseline under row 8. Row 9 = descender.
- **Text origin = top of the capitals.** Blit each glyph at (x, y - 2). All coordinates in this file use that origin.
- Variable width: draw `w` columns, advance `w + 1`. Space is 3 px (advance 4). All ten digits are 5 px wide, so counters do not jitter.
- Line advance 11 px (used everywhere). At 11 px an accented capital clears the descender above it by 1 px.
- No kerning pairs. Unknown characters fall back to `?`.
- Quotes: the sheet holds curly forms only. Map a straight `'` or `"` to the opening form after start-of-line, space, `(`, `[`, `-` or an em dash, otherwise to the closing form (`ui.py: smart_quotes`). An apostrophe is the closing single quote.
- Serif rule: capitals carry a slab on every free stem end; ascenders b d h k l carry one entry flag; x-height letters carry none; i j l 1 I keep feet so they cannot be confused.
- Not covered: ring and stroke letters (a-ring, o-slash), ogonek/caron letters, non-Latin scripts. The dotless i glyph exists only as the base for accents.

## Scaling

- Do **not** assume whole-number scaling. All art is authored at 1x for a 320x240 canvas; the engine may scale the canvas fractionally on phones.
- Whatever the scale, sample with nearest-neighbour (`ResampleMode = Pixelated` in Roblox). At fractional scales pixel columns will be uneven; the font was kept at 1 px strokes with open counters so it survives that, but it has not been tested on a device.
- Safest route if the engine allows it: compose the UI at 1x into the 320x240 canvas and scale the whole canvas once, so text and frames share the same rounding.

## Touch

- Dialogue box: a tap **anywhere on the box** advances. The ink drop is only a cue, never the target.
- Choice panel: each option's hit area is the **full row, panel width x 20 px**. On a phone where the canvas is ~1.5-1.8 pt per pixel that is 30-36 pt, still under the usual 44 pt; pad the hit area by a few px or raise `CH_PITCH` to 28 if testing shows misses.
- Command buttons: cell 72x38 (fates) / 96x38 (verbs), body 28 px tall, laid out with 6 px gaps. Use a 30 px tall hit box (body plus 1 px each side).
- Icons and interact bubbles used as buttons: give each a **28x28 hit box** centred on the 16x16 (18x17 for bubbles) art.
- Keep the HUD clear of Roblox's top-left core buttons: start at x >= 60 or dock it top-right (the mockups dock the ink meter at x = 196, y = 4).

## Glyph table

| char | index | x | y | w | advance |
|---|---|---|---|---|---|
| `A` | 0 | 1 | 1 | 7 | 8 |
| `B` | 1 | 13 | 1 | 5 | 6 |
| `C` | 2 | 25 | 1 | 5 | 6 |
| `D` | 3 | 37 | 1 | 5 | 6 |
| `E` | 4 | 49 | 1 | 5 | 6 |
| `F` | 5 | 61 | 1 | 5 | 6 |
| `G` | 6 | 73 | 1 | 5 | 6 |
| `H` | 7 | 85 | 1 | 7 | 8 |
| `I` | 8 | 97 | 1 | 3 | 4 |
| `J` | 9 | 109 | 1 | 4 | 5 |
| `K` | 10 | 121 | 1 | 6 | 7 |
| `L` | 11 | 133 | 1 | 5 | 6 |
| `M` | 12 | 145 | 1 | 7 | 8 |
| `N` | 13 | 157 | 1 | 7 | 8 |
| `O` | 14 | 169 | 1 | 5 | 6 |
| `P` | 15 | 181 | 1 | 5 | 6 |
| `Q` | 16 | 1 | 13 | 5 | 6 |
| `R` | 17 | 13 | 13 | 6 | 7 |
| `S` | 18 | 25 | 13 | 5 | 6 |
| `T` | 19 | 37 | 13 | 5 | 6 |
| `U` | 20 | 49 | 13 | 7 | 8 |
| `V` | 21 | 61 | 13 | 7 | 8 |
| `W` | 22 | 73 | 13 | 7 | 8 |
| `X` | 23 | 85 | 13 | 7 | 8 |
| `Y` | 24 | 97 | 13 | 7 | 8 |
| `Z` | 25 | 109 | 13 | 5 | 6 |
| `a` | 26 | 121 | 13 | 5 | 6 |
| `b` | 27 | 133 | 13 | 6 | 7 |
| `c` | 28 | 145 | 13 | 5 | 6 |
| `d` | 29 | 157 | 13 | 5 | 6 |
| `e` | 30 | 169 | 13 | 5 | 6 |
| `f` | 31 | 181 | 13 | 4 | 5 |
| `g` | 32 | 1 | 25 | 5 | 6 |
| `h` | 33 | 13 | 25 | 6 | 7 |
| `i` | 34 | 25 | 25 | 3 | 4 |
| `j` | 35 | 37 | 25 | 3 | 4 |
| `k` | 36 | 49 | 25 | 5 | 6 |
| `l` | 37 | 61 | 25 | 3 | 4 |
| `m` | 38 | 73 | 25 | 7 | 8 |
| `n` | 39 | 85 | 25 | 5 | 6 |
| `o` | 40 | 97 | 25 | 5 | 6 |
| `p` | 41 | 109 | 25 | 5 | 6 |
| `q` | 42 | 121 | 25 | 5 | 6 |
| `r` | 43 | 133 | 25 | 4 | 5 |
| `s` | 44 | 145 | 25 | 5 | 6 |
| `t` | 45 | 157 | 25 | 4 | 5 |
| `u` | 46 | 169 | 25 | 5 | 6 |
| `v` | 47 | 181 | 25 | 5 | 6 |
| `w` | 48 | 1 | 37 | 5 | 6 |
| `x` | 49 | 13 | 37 | 5 | 6 |
| `y` | 50 | 25 | 37 | 5 | 6 |
| `z` | 51 | 37 | 37 | 4 | 5 |
| `0` | 52 | 49 | 37 | 5 | 6 |
| `1` | 53 | 61 | 37 | 5 | 6 |
| `2` | 54 | 73 | 37 | 5 | 6 |
| `3` | 55 | 85 | 37 | 5 | 6 |
| `4` | 56 | 97 | 37 | 5 | 6 |
| `5` | 57 | 109 | 37 | 5 | 6 |
| `6` | 58 | 121 | 37 | 5 | 6 |
| `7` | 59 | 133 | 37 | 5 | 6 |
| `8` | 60 | 145 | 37 | 5 | 6 |
| `9` | 61 | 157 | 37 | 5 | 6 |
| `.` | 62 | 169 | 37 | 1 | 2 |
| `,` | 63 | 181 | 37 | 2 | 3 |
| `!` | 64 | 1 | 49 | 1 | 2 |
| `?` | 65 | 13 | 49 | 4 | 5 |
| `’` | 66 | 25 | 49 | 2 | 3 |
| `‘` | 67 | 37 | 49 | 2 | 3 |
| `”` | 68 | 49 | 49 | 5 | 6 |
| `“` | 69 | 61 | 49 | 5 | 6 |
| `:` | 70 | 73 | 49 | 1 | 2 |
| `;` | 71 | 85 | 49 | 2 | 3 |
| `-` | 72 | 97 | 49 | 3 | 4 |
| `…` | 73 | 109 | 49 | 5 | 6 |
| `(` | 74 | 121 | 49 | 2 | 3 |
| `)` | 75 | 133 | 49 | 2 | 3 |
| `[` | 76 | 145 | 49 | 2 | 3 |
| `]` | 77 | 157 | 49 | 2 | 3 |
| `/` | 78 | 169 | 49 | 4 | 5 |
| `&` | 79 | 181 | 49 | 6 | 7 |
| `*` | 80 | 1 | 61 | 5 | 6 |
| `—` | 81 | 13 | 61 | 6 | 7 |
| `+` | 82 | 25 | 61 | 3 | 4 |
| `%` | 83 | 37 | 61 | 5 | 6 |
| `#` | 84 | 49 | 61 | 5 | 6 |
| `=` | 85 | 61 | 61 | 4 | 5 |
| `<` | 86 | 73 | 61 | 3 | 4 |
| `>` | 87 | 85 | 61 | 3 | 4 |
| `_` | 88 | 97 | 61 | 5 | 6 |
| `@` | 89 | 109 | 61 | 7 | 8 |
| `×` | 90 | 121 | 61 | 3 | 4 |
| `¡` | 91 | 133 | 61 | 1 | 2 |
| `¿` | 92 | 145 | 61 | 4 | 5 |
| `«` | 93 | 157 | 61 | 4 | 5 |
| `»` | 94 | 169 | 61 | 4 | 5 |
| `space` | 95 | 181 | 61 | 3 | 4 |
| `á` | 96 | 1 | 73 | 5 | 6 |
| `à` | 97 | 13 | 73 | 5 | 6 |
| `â` | 98 | 25 | 73 | 5 | 6 |
| `ä` | 99 | 37 | 73 | 5 | 6 |
| `ã` | 100 | 49 | 73 | 5 | 6 |
| `é` | 101 | 61 | 73 | 5 | 6 |
| `è` | 102 | 73 | 73 | 5 | 6 |
| `ê` | 103 | 85 | 73 | 5 | 6 |
| `ë` | 104 | 97 | 73 | 5 | 6 |
| `í` | 105 | 109 | 73 | 3 | 4 |
| `ì` | 106 | 121 | 73 | 3 | 4 |
| `î` | 107 | 133 | 73 | 3 | 4 |
| `ï` | 108 | 145 | 73 | 3 | 4 |
| `ó` | 109 | 157 | 73 | 5 | 6 |
| `ò` | 110 | 169 | 73 | 5 | 6 |
| `ô` | 111 | 181 | 73 | 5 | 6 |
| `ö` | 112 | 1 | 85 | 5 | 6 |
| `õ` | 113 | 13 | 85 | 5 | 6 |
| `ú` | 114 | 25 | 85 | 5 | 6 |
| `ù` | 115 | 37 | 85 | 5 | 6 |
| `û` | 116 | 49 | 85 | 5 | 6 |
| `ü` | 117 | 61 | 85 | 5 | 6 |
| `ñ` | 118 | 73 | 85 | 5 | 6 |
| `ç` | 119 | 85 | 85 | 5 | 6 |
| `ß` | 120 | 97 | 85 | 5 | 6 |
| `ı` | 121 | 109 | 85 | 3 | 4 |
| `Á` | 122 | 121 | 85 | 7 | 8 |
| `À` | 123 | 133 | 85 | 7 | 8 |
| `Â` | 124 | 145 | 85 | 7 | 8 |
| `Ä` | 125 | 157 | 85 | 7 | 8 |
| `Ã` | 126 | 169 | 85 | 7 | 8 |
| `É` | 127 | 181 | 85 | 5 | 6 |
| `È` | 128 | 1 | 97 | 5 | 6 |
| `Ê` | 129 | 13 | 97 | 5 | 6 |
| `Ë` | 130 | 25 | 97 | 5 | 6 |
| `Í` | 131 | 37 | 97 | 3 | 4 |
| `Ì` | 132 | 49 | 97 | 3 | 4 |
| `Î` | 133 | 61 | 97 | 3 | 4 |
| `Ï` | 134 | 73 | 97 | 3 | 4 |
| `Ó` | 135 | 85 | 97 | 5 | 6 |
| `Ò` | 136 | 97 | 97 | 5 | 6 |
| `Ô` | 137 | 109 | 97 | 5 | 6 |
| `Ö` | 138 | 121 | 97 | 5 | 6 |
| `Õ` | 139 | 133 | 97 | 5 | 6 |
| `Ú` | 140 | 145 | 97 | 7 | 8 |
| `Ù` | 141 | 157 | 97 | 7 | 8 |
| `Û` | 142 | 169 | 97 | 7 | 8 |
| `Ü` | 143 | 181 | 97 | 7 | 8 |
| `Ñ` | 144 | 1 | 109 | 7 | 8 |
| `Ç` | 145 | 13 | 109 | 5 | 6 |

## JSON

```json
{"image": "ui_font.png", "cell": 12, "pad": 1, "columns": 16, "glyphHeight": 10, "originRow": 2, "capHeight": 7, "xHeight": 5, "baselineRow": 8, "spacing": 1, "lineAdvance": 11, "fallback": "?", "glyphs": {"A": [1, 1, 7], "B": [13, 1, 5], "C": [25, 1, 5], "D": [37, 1, 5], "E": [49, 1, 5], "F": [61, 1, 5], "G": [73, 1, 5], "H": [85, 1, 7], "I": [97, 1, 3], "J": [109, 1, 4], "K": [121, 1, 6], "L": [133, 1, 5], "M": [145, 1, 7], "N": [157, 1, 7], "O": [169, 1, 5], "P": [181, 1, 5], "Q": [1, 13, 5], "R": [13, 13, 6], "S": [25, 13, 5], "T": [37, 13, 5], "U": [49, 13, 7], "V": [61, 13, 7], "W": [73, 13, 7], "X": [85, 13, 7], "Y": [97, 13, 7], "Z": [109, 13, 5], "a": [121, 13, 5], "b": [133, 13, 6], "c": [145, 13, 5], "d": [157, 13, 5], "e": [169, 13, 5], "f": [181, 13, 4], "g": [1, 25, 5], "h": [13, 25, 6], "i": [25, 25, 3], "j": [37, 25, 3], "k": [49, 25, 5], "l": [61, 25, 3], "m": [73, 25, 7], "n": [85, 25, 5], "o": [97, 25, 5], "p": [109, 25, 5], "q": [121, 25, 5], "r": [133, 25, 4], "s": [145, 25, 5], "t": [157, 25, 4], "u": [169, 25, 5], "v": [181, 25, 5], "w": [1, 37, 5], "x": [13, 37, 5], "y": [25, 37, 5], "z": [37, 37, 4], "0": [49, 37, 5], "1": [61, 37, 5], "2": [73, 37, 5], "3": [85, 37, 5], "4": [97, 37, 5], "5": [109, 37, 5], "6": [121, 37, 5], "7": [133, 37, 5], "8": [145, 37, 5], "9": [157, 37, 5], ".": [169, 37, 1], ",": [181, 37, 2], "!": [1, 49, 1], "?": [13, 49, 4], "’": [25, 49, 2], "‘": [37, 49, 2], "”": [49, 49, 5], "“": [61, 49, 5], ":": [73, 49, 1], ";": [85, 49, 2], "-": [97, 49, 3], "…": [109, 49, 5], "(": [121, 49, 2], ")": [133, 49, 2], "[": [145, 49, 2], "]": [157, 49, 2], "/": [169, 49, 4], "&": [181, 49, 6], "*": [1, 61, 5], "—": [13, 61, 6], "+": [25, 61, 3], "%": [37, 61, 5], "#": [49, 61, 5], "=": [61, 61, 4], "<": [73, 61, 3], ">": [85, 61, 3], "_": [97, 61, 5], "@": [109, 61, 7], "×": [121, 61, 3], "¡": [133, 61, 1], "¿": [145, 61, 4], "«": [157, 61, 4], "»": [169, 61, 4], " ": [181, 61, 3], "á": [1, 73, 5], "à": [13, 73, 5], "â": [25, 73, 5], "ä": [37, 73, 5], "ã": [49, 73, 5], "é": [61, 73, 5], "è": [73, 73, 5], "ê": [85, 73, 5], "ë": [97, 73, 5], "í": [109, 73, 3], "ì": [121, 73, 3], "î": [133, 73, 3], "ï": [145, 73, 3], "ó": [157, 73, 5], "ò": [169, 73, 5], "ô": [181, 73, 5], "ö": [1, 85, 5], "õ": [13, 85, 5], "ú": [25, 85, 5], "ù": [37, 85, 5], "û": [49, 85, 5], "ü": [61, 85, 5], "ñ": [73, 85, 5], "ç": [85, 85, 5], "ß": [97, 85, 5], "ı": [109, 85, 3], "Á": [121, 85, 7], "À": [133, 85, 7], "Â": [145, 85, 7], "Ä": [157, 85, 7], "Ã": [169, 85, 7], "É": [181, 85, 5], "È": [1, 97, 5], "Ê": [13, 97, 5], "Ë": [25, 97, 5], "Í": [37, 97, 3], "Ì": [49, 97, 3], "Î": [61, 97, 3], "Ï": [73, 97, 3], "Ó": [85, 97, 5], "Ò": [97, 97, 5], "Ô": [109, 97, 5], "Ö": [121, 97, 5], "Õ": [133, 97, 5], "Ú": [145, 97, 7], "Ù": [157, 97, 7], "Û": [169, 97, 7], "Ü": [181, 97, 7], "Ñ": [1, 109, 7], "Ç": [13, 109, 5]}}
```

## Luau (Roblox) table - `[char] = {x, y, w}`

```lua
local FONT = {
	["A"] = {1, 1, 7},
	["B"] = {13, 1, 5},
	["C"] = {25, 1, 5},
	["D"] = {37, 1, 5},
	["E"] = {49, 1, 5},
	["F"] = {61, 1, 5},
	["G"] = {73, 1, 5},
	["H"] = {85, 1, 7},
	["I"] = {97, 1, 3},
	["J"] = {109, 1, 4},
	["K"] = {121, 1, 6},
	["L"] = {133, 1, 5},
	["M"] = {145, 1, 7},
	["N"] = {157, 1, 7},
	["O"] = {169, 1, 5},
	["P"] = {181, 1, 5},
	["Q"] = {1, 13, 5},
	["R"] = {13, 13, 6},
	["S"] = {25, 13, 5},
	["T"] = {37, 13, 5},
	["U"] = {49, 13, 7},
	["V"] = {61, 13, 7},
	["W"] = {73, 13, 7},
	["X"] = {85, 13, 7},
	["Y"] = {97, 13, 7},
	["Z"] = {109, 13, 5},
	["a"] = {121, 13, 5},
	["b"] = {133, 13, 6},
	["c"] = {145, 13, 5},
	["d"] = {157, 13, 5},
	["e"] = {169, 13, 5},
	["f"] = {181, 13, 4},
	["g"] = {1, 25, 5},
	["h"] = {13, 25, 6},
	["i"] = {25, 25, 3},
	["j"] = {37, 25, 3},
	["k"] = {49, 25, 5},
	["l"] = {61, 25, 3},
	["m"] = {73, 25, 7},
	["n"] = {85, 25, 5},
	["o"] = {97, 25, 5},
	["p"] = {109, 25, 5},
	["q"] = {121, 25, 5},
	["r"] = {133, 25, 4},
	["s"] = {145, 25, 5},
	["t"] = {157, 25, 4},
	["u"] = {169, 25, 5},
	["v"] = {181, 25, 5},
	["w"] = {1, 37, 5},
	["x"] = {13, 37, 5},
	["y"] = {25, 37, 5},
	["z"] = {37, 37, 4},
	["0"] = {49, 37, 5},
	["1"] = {61, 37, 5},
	["2"] = {73, 37, 5},
	["3"] = {85, 37, 5},
	["4"] = {97, 37, 5},
	["5"] = {109, 37, 5},
	["6"] = {121, 37, 5},
	["7"] = {133, 37, 5},
	["8"] = {145, 37, 5},
	["9"] = {157, 37, 5},
	["."] = {169, 37, 1},
	[","] = {181, 37, 2},
	["!"] = {1, 49, 1},
	["?"] = {13, 49, 4},
	["’"] = {25, 49, 2},
	["‘"] = {37, 49, 2},
	["”"] = {49, 49, 5},
	["“"] = {61, 49, 5},
	[":"] = {73, 49, 1},
	[";"] = {85, 49, 2},
	["-"] = {97, 49, 3},
	["…"] = {109, 49, 5},
	["("] = {121, 49, 2},
	[")"] = {133, 49, 2},
	["["] = {145, 49, 2},
	["]"] = {157, 49, 2},
	["/"] = {169, 49, 4},
	["&"] = {181, 49, 6},
	["*"] = {1, 61, 5},
	["—"] = {13, 61, 6},
	["+"] = {25, 61, 3},
	["%"] = {37, 61, 5},
	["#"] = {49, 61, 5},
	["="] = {61, 61, 4},
	["<"] = {73, 61, 3},
	[">"] = {85, 61, 3},
	["_"] = {97, 61, 5},
	["@"] = {109, 61, 7},
	["×"] = {121, 61, 3},
	["¡"] = {133, 61, 1},
	["¿"] = {145, 61, 4},
	["«"] = {157, 61, 4},
	["»"] = {169, 61, 4},
	[" "] = {181, 61, 3},
	["á"] = {1, 73, 5},
	["à"] = {13, 73, 5},
	["â"] = {25, 73, 5},
	["ä"] = {37, 73, 5},
	["ã"] = {49, 73, 5},
	["é"] = {61, 73, 5},
	["è"] = {73, 73, 5},
	["ê"] = {85, 73, 5},
	["ë"] = {97, 73, 5},
	["í"] = {109, 73, 3},
	["ì"] = {121, 73, 3},
	["î"] = {133, 73, 3},
	["ï"] = {145, 73, 3},
	["ó"] = {157, 73, 5},
	["ò"] = {169, 73, 5},
	["ô"] = {181, 73, 5},
	["ö"] = {1, 85, 5},
	["õ"] = {13, 85, 5},
	["ú"] = {25, 85, 5},
	["ù"] = {37, 85, 5},
	["û"] = {49, 85, 5},
	["ü"] = {61, 85, 5},
	["ñ"] = {73, 85, 5},
	["ç"] = {85, 85, 5},
	["ß"] = {97, 85, 5},
	["ı"] = {109, 85, 3},
	["Á"] = {121, 85, 7},
	["À"] = {133, 85, 7},
	["Â"] = {145, 85, 7},
	["Ä"] = {157, 85, 7},
	["Ã"] = {169, 85, 7},
	["É"] = {181, 85, 5},
	["È"] = {1, 97, 5},
	["Ê"] = {13, 97, 5},
	["Ë"] = {25, 97, 5},
	["Í"] = {37, 97, 3},
	["Ì"] = {49, 97, 3},
	["Î"] = {61, 97, 3},
	["Ï"] = {73, 97, 3},
	["Ó"] = {85, 97, 5},
	["Ò"] = {97, 97, 5},
	["Ô"] = {109, 97, 5},
	["Ö"] = {121, 97, 5},
	["Õ"] = {133, 97, 5},
	["Ú"] = {145, 97, 7},
	["Ù"] = {157, 97, 7},
	["Û"] = {169, 97, 7},
	["Ü"] = {181, 97, 7},
	["Ñ"] = {1, 109, 7},
	["Ç"] = {13, 109, 5},
}
-- per glyph: ImageRectOffset = Vector2.new(x, y); ImageRectSize = Vector2.new(w, 10); place at (penX, lineY - 2); advance = w + 1
-- iterate text with utf8.codes / utf8.char, not string.sub: accented letters and curly quotes are multi-byte
```

## Sheet coordinates (all 1x pixels, origin top-left of each PNG)

**The current dialogue and choice boxes are v3: see `ui_dialogue_data.md`.** The two sections below describe the archived v2 boxes.

### ARCHIVED v2: ui_dialogue_box_v2.png (304x72), ui_dialogue_box_narration_v2.png, ui_dialogue_box_lamp_v2.png

- Portrait box: 48x48 slot at (10, 14) (drop any portrait in; a lighter keyline frames it). Text origin (68, 21), wrap 204 px, 3 lines, 11 px advance. Next-page ink drop at (178, 53).
- Name plate is baked at (64, 0) with a 60 px field; name text origin (73, 3) in light text (PAP0 `f6ebc9`, 1 px shadow `0c2126`). For a longer name draw a wider plate from `ui_hud.png` at the same origin: 3-slice it (left 10 px, right 10 px, stretch the middle), field = text width + 10, maximum field 96 px (plate 108 px). It overdraws the baked plate exactly.
- Narration box (no portrait, no plate) and lamp box (reading-lamp medallion, warm page; use it for save-point text): text origin (16, 21), wrap 262 px. Ink drop at (150, 53).
- The body of the box is y 7-70; rows 0-6 hold only the plate, moon/lamp medallion, ribbon loop and the tucked note. Frame is 9-slice safe with 18 px corners if the ornaments on the top edge are drawn separately.

### ARCHIVED v2: ui_choice_box_v2.png (340x160)

- Panels are 168 wide; height = 19 + 20 per option, plus a 10 px ribbon tail below (at x 56-62). 4-option panel at (0,0); 2-option at (172, 0); 3-option at (172, 71). `make_choice_box(n, w, tail)` builds any size.
- Row i covers y = 8 + 20*i to 27 + 20*i across the whole panel. Text origin (30, 14 + 20*i). Unselected text `3a3348`, selected `1a1824`.
- Selected row: highlight band 152x18 at sheet (0, 125), drawn at panel (8, 9 + 20*i) under the text (crop or 3-slice for other widths: 4 px left tab, 4 px torn right end); quill cursor 16x9 at sheet (0, 113), drawn at panel (10, 13 + 20*i); pen underline at sheet (30, 117), drawn 9 px below the text origin, text width + 2.
- Ink drop 5x8 at sheet (20, 113).

### ui_hud.png (248x154)

- **Ink meter** 120x20. It shows INK (health and pen in one), maximum 20, 3 px per point. Example states: 20 at (0,0), 12 at (0,22), 4 = low at (0,44), 0 = empty at (0,66).
- Meter parts: backs at (124,0) normal, (124,22) low (ink <= 5: red strip edge), (124,44) empty (hollow drop). Fill bands 60x8 at (124,68) normal, (124,78) low, (124,88) damage flash. Draw the band at meter + (39,8) cropped to ink*3 px (`ui.py: ink_meter` also rounds the last 2 columns). Quill nib 8x8 at (188,68): draw at meter + (39 + ink*3 - 1, 2).
- Ink number: two digits at meter + (23, 9) in `1a1824`, or `852534` when low. The sheet leaves that field blank.
- 16x16 icons at y=100, x = 0,18,36,...: book, lamp, quill, shard, key, ink, bookmark, page.
- Interact tags 18x17 at (148,100) blank, (168,100) dots, (188,100) alert; a key letter fits at tag + (6,3).
- Ink drop (210,102); quill cursor (218,102); name plates at (0,122) 72 px and (76,122) 108 px; moon disc 15x15 at (188,122); lamp medallion 20x20 at (206,120); footer fleuron 11x3 at (0,140).

### ui_buttons.png (306x320)

- Cells are 38 px tall on a 40 px row pitch. Rows 0-3: the four fates, 72 px wide, at x = 0, 78, 156, 234 (Shelve teal, Return burgundy, Release leather, Rewrite violet). Rows 4-7: the three battle verbs, 96 px wide, at x = 0, 102, 204 (READ ON teal, UNDERLINE amber, WRITE ink).
- State per row: 0/4 normal, 1/5 selected (lifted 2 px, gold ring, ribbon out), 2/6 pressed (1 px down, dark), 3/7 disabled (grey, no gold).
- Blank label field inside a cell: x 16 to w-7, y = body + 7 to body + 20, where body y is 4 (normal, disabled), 2 (selected) or 5 (pressed). Centre the label; text origin y = field top + 4. Field is 50 px wide on fates, 74 px on verbs. Label ink `1a1824`, disabled `6d6478`.
- Each button carries a 10x10 emblem at cell (4, body + 9): shelf of books, return arrow, drifting page, nib with a struck line; open book, underlined A, nib with a fresh line.
