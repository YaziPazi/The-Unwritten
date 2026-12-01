class_name PixelFont
## The game's bitmap font "Marginalia" (art/title/ui_font.png, metrics in art/title/ui_font_data.md,
## glyph table copied to data/ui_font.json). White glyphs on transparent, tinted when drawn.
## Text origin = top of the capitals; each glyph is blitted at (pen_x, y - 2), w x 10 px,
## and advances w + 1. Lines advance 11 px. Unknown characters fall back to "?".

const DATA_PATH := "res://data/ui_font.json"
const LINE_ADVANCE := 11
const ORIGIN_ROW := 2
const GLYPH_H := 10

static var _texture: Texture2D
static var _glyphs := {}   # char -> Vector3i(x, y, w)


static func _ensure_loaded() -> void:
	if _texture != null:
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_texture = load(data["image"])
	for ch in data["glyphs"]:
		var g: Array = data["glyphs"][ch]
		_glyphs[ch] = Vector3i(g[0], g[1], g[2])


static func glyph(ch: String) -> Vector3i:
	_ensure_loaded()
	return _glyphs.get(ch, _glyphs["?"])


static func text_width(text: String) -> int:
	if text.is_empty():
		return 0
	var w := 0
	for i in text.length():
		w += glyph(text[i]).z + 1
	return w - 1


## Straight quotes to the sheet's curly forms (ui.py smart_quotes): opening after start of line,
## space, ( [ - or an em dash; closing otherwise. An apostrophe is the closing single quote.
static func smart_quotes(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == "'" or c == "\"":
			var prev := "" if i == 0 else text[i - 1]
			var opening := prev == "" or prev in [" ", "(", "[", "-", "—", "\n"]
			if c == "'":
				c = "‘" if opening else "’"
			else:
				c = "“" if opening else "”"
		out += c
	return out


## Word-wraps `text` to `max_width` pixels. Returns the lines.
static func wrap(text: String, max_width: int) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" "):
			var candidate := word if line.is_empty() else line + " " + word
			if line.is_empty() or text_width(candidate) <= max_width:
				line = candidate
			else:
				lines.append(line)
				line = word
		lines.append(line)
	return lines


## Draws `text` on `canvas` with its capitals' top-left at `origin`. Returns the pen x after it.
static func draw_text(canvas: CanvasItem, origin: Vector2i, text: String, color: Color) -> int:
	_ensure_loaded()
	var x := origin.x
	for i in text.length():
		var g := glyph(text[i])
		canvas.draw_texture_rect_region(_texture, Rect2(x, origin.y - ORIGIN_ROW, g.z, GLYPH_H),
				Rect2(g.x, g.y, g.z, GLYPH_H), color)
		x += g.z + 1
	return x
