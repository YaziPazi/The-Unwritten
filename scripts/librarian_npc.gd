extends Node2D
## The Librarian: plays her breathing loop (art/characters/librarian/librarian_breathing.png,
## 6 frames of 136x116, timings `breathing_ms` from librarian_reading_loop.json).
## The node position is the ground point under her: cell x 68, the bottom of `ground_y` row 112.

const JSON_PATH := "res://art/characters/librarian/librarian_reading_loop.json"
const SHEET := preload("res://art/characters/librarian/librarian_breathing.png")


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	var cell := Vector2i(data["cell"][0], data["cell"][1])
	var ms: Array = data["breathing_ms"]
	var frames := SpriteFrames.new()
	frames.set_animation_loop("default", true)
	frames.set_animation_speed("default", 1000.0)   # 1 "frame" = 1 ms; durations below scale it
	for i in ms.size():
		var tex := AtlasTexture.new()
		tex.atlas = SHEET
		tex.region = Rect2(i * cell.x, 0, cell.x, cell.y)
		frames.add_frame("default", tex, ms[i])
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = Vector2(-cell.x / 2, -(int(data["ground_y"]) + 1))
	add_child(sprite)
	sprite.play()
