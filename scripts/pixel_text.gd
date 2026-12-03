class_name PixelText
## Draws text with the game's bitmap UI font (art/title/ui_font.png, data/ui_font.json), the same glyphs
## as the talk box. Coordinates are in the caller's canvas units (the 320x240 UI space in 2x layers).

const FONT_TEX: Texture2D = preload("res://art/title/ui_font.png")
const FONT: JSON = preload("res://data/ui_font.json")


static func glyph(c: String) -> Array:
	var g: Dictionary = FONT.data["glyphs"]
	return g.get(c, g[FONT.data["fallback"]])


static func width(text: String) -> int:
	var w := 0
	for c in text:
		w += int(glyph(c)[2]) + 1
	return maxi(w - 1, 0)


## Curly quotes like the talk box.
static func smart(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		if c == "'" or c == "\"":
			var prev := text[i - 1] if i > 0 else " "
			var opening := prev in [" ", "(", "[", "-", "—"]
			c = ("‘" if opening else "’") if c == "'" else ("“" if opening else "”")
		out += c
	return out


## Draws one row of text with its top-left at `pos`. `shadow` draws a 1 px outline under it first.
static func draw(ci: CanvasItem, pos: Vector2, text: String, color: Color, shadow := Color(0, 0, 0, 0)) -> void:
	text = smart(text)
	if shadow.a > 0.0:
		for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1)]:
			_row(ci, pos + o, text, shadow)
	_row(ci, pos, text, color)


static func _row(ci: CanvasItem, pos: Vector2, text: String, color: Color) -> void:
	var x := 0
	for c in text:
		var g := glyph(c)
		if c != " ":
			ci.draw_texture_rect_region(FONT_TEX, Rect2(pos.x + x, pos.y - 2, g[2], 10), Rect2(g[0], g[1], g[2], 10), color)
		x += int(g[2]) + 1


## Splits text into rows no wider than `wrap` px.
static func wrap_rows(text: String, wrap: int) -> Array[String]:
	var rows: Array[String] = []
	for para in text.split("\n"):
		var row := ""
		for word in para.split(" ", false):
			var trial := word if row == "" else row + " " + word
			if row != "" and width(smart(trial)) > wrap:
				rows.append(row)
				row = word
			else:
				row = trial
		rows.append(row)
	return rows
