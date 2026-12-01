extends Node2D
## Bartender NPC: idles, and plays the looping cocktail shake while Inky is close.
## When Inky walks off, he finishes the current shake loop, then goes back to idle.
## Frames, timings and pivot come from art/characters/bar_duo/bar_duo_v3_anims.json.
## The node position is his feet (JSON pivot 28,53).

@export var inky_path: NodePath
@export var shake_radius := 56.0     # px from his feet to Inky's feet
@export_enum("south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west")
var direction := "south"

const ANIMS := "res://art/characters/bar_duo/bar_duo_v3_anims.json"
const BASE := "res://art/characters/bar_duo/"

var _sprite: AnimatedSprite2D
var _inky: Node2D
var _near := false


func _ready() -> void:
	_inky = get_node_or_null(inky_path)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ANIMS))["bartender"]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for kind in ["idle", "shake"]:
		var a: Dictionary = data["animations"][kind + "_" + direction]
		frames.add_animation(kind)
		frames.set_animation_loop(kind, a["loop"])
		frames.set_animation_speed(kind, 1000.0)   # 1 "frame" = 1 ms; durations below scale it
		for i in a["frames"].size():
			frames.add_frame(kind, load(BASE + a["frames"][i]), a["ms"][i])
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.centered = false
	var pivot: Array = data["pivot"]
	_sprite.offset = Vector2(-pivot[0], -pivot[1])   # node position = his feet
	add_child(_sprite)
	_sprite.animation_looped.connect(_on_looped)
	_sprite.play("idle")


func _process(_delta: float) -> void:
	if _inky == null:
		_inky = SceneManager.get_player()
		if _inky == null:
			return
	_near = global_position.distance_to(_inky.global_position) <= shake_radius
	if _near and _sprite.animation == "idle":
		_sprite.play("shake")


func _on_looped() -> void:
	if _sprite.animation == "shake" and not _near:
		_sprite.play("idle")


## For tests: the animation currently playing ("idle" or "shake").
func current_animation() -> String:
	return _sprite.animation
