extends Control
## Draws wrapped text in the game's bitmap font (PixelFont). Set `text`; `visible_chars` < 0 shows
## all of it, otherwise only that many characters (for the typewriter effect). Line breaks are
## worked out once for the whole text, so words don't jump lines while they type out.

@export var color := Color("2a1c2a")
@export var wrap_width := 172

var text := "":
	set(value):
		text = PixelFont.smart_quotes(value)
		_lines = PixelFont.wrap(text, wrap_width)
		queue_redraw()

var visible_chars := -1:
	set(value):
		visible_chars = value
		queue_redraw()

var _lines := PackedStringArray()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # text never blocks clicks or taps


## Number of drawable characters (spaces between wrapped lines are not counted).
func total_chars() -> int:
	var n := 0
	for line in _lines:
		n += line.length()
	return n


func line_count() -> int:
	return _lines.size()


func _draw() -> void:
	var left := visible_chars if visible_chars >= 0 else 1 << 30
	for i in _lines.size():
		if left <= 0:
			break
		var line := _lines[i]
		var shown := line.substr(0, mini(left, line.length()))
		PixelFont.draw_text(self, Vector2i(0, i * PixelFont.LINE_ADVANCE), shown, color)
		left -= line.length()
