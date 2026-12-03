class_name CombatText
## Draws text with the game's bitmap UI font (art/title/ui_font.png + data/ui_font.json), for combat
## barks, the goose's "ting!" / "thud" words and banners. Positions are in the caller's canvas units.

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


static func smart(text: String) -> String:
	return text.replace("'", "’")


## One row, top-left at `pos`, with a 1 px dark outline so it reads over any room.
static func draw(ci: CanvasItem, pos: Vector2, text: String, color: Color, outline := Color8(0x0c, 0x0a, 0x14)) -> void:
	text = smart(text)
	if outline.a > 0.0:
		for o in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_row(ci, pos + o, text, outline)
	_row(ci, pos, text, color)


static func draw_centered(ci: CanvasItem, center_x: float, y: float, text: String, color: Color,
		outline := Color8(0x0c, 0x0a, 0x14)) -> void:
	draw(ci, Vector2(roundf(center_x - width(smart(text)) / 2.0), y), text, color, outline)


static func _row(ci: CanvasItem, pos: Vector2, text: String, color: Color) -> void:
	var x := 0
	for c in text:
		var g := glyph(c)
		if c != " ":
			ci.draw_texture_rect_region(FONT_TEX, Rect2(pos.x + x, pos.y - 2, g[2], 10), Rect2(g[0], g[1], g[2], 10), color)
		x += int(g[2]) + 1
