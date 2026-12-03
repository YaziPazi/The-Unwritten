class_name PixelLine
extends Node2D
## One line of text in the game's pixel font (art/title/ui_font.png), drawn at 2x screen pixels and
## centred on this node's position. `shown` letters are drawn (for typed captions); -1 = all of them.

const FONT_TEX: Texture2D = preload("res://art/title/ui_font.png")
const FONT: JSON = preload("res://data/ui_font.json")

var text := "":
	set(v):
		text = v
		_layout()
var colour := Color.WHITE:
	set(v):
		colour = v
		queue_redraw()
var shown := -1:
	set(v):
		shown = v
		queue_redraw()
var shadow := Color(0, 0, 0, 0)  # a 1 px drop shadow under the letters when it has alpha

var _glyphs: Array = []  # [src rect, x]
var _width := 0


func _init() -> void:
	scale = Vector2(2, 2)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func width() -> int:
	return _width


func _layout() -> void:
	_glyphs.clear()
	var g: Dictionary = FONT.data["glyphs"]
	var x := 0
	for c in text:
		var r: Array = g.get(c, g[FONT.data["fallback"]])
		_glyphs.append([Rect2(r[0], r[1], r[2], 10), x, c == " "])
		x += int(r[2]) + 1
	_width = maxi(x - 1, 0)
	queue_redraw()


func _draw() -> void:
	var n := _glyphs.size() if shown < 0 else mini(shown, _glyphs.size())
	var x0 := -floorf(_width / 2.0)
	for i in n:
		var gl: Array = _glyphs[i]
		if gl[2]:
			continue
		var src: Rect2 = gl[0]
		var dst := Rect2(x0 + gl[1], -5, src.size.x, 10)
		if shadow.a > 0.0:
			draw_texture_rect_region(FONT_TEX, Rect2(dst.position + Vector2(0, 1), dst.size), src, shadow)
		draw_texture_rect_region(FONT_TEX, dst, src, colour)
