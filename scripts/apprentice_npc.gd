extends Node2D
## Mushroom apprentice NPC: idles, waves once (1.0 s) when Inky walks by, then goes back to idle.
## Put this node in a room (it is in the Bar). Set `inky_path` to the Inky node.

@export var inky_path: NodePath
@export var wave_radius := 40.0      # px from the apprentice's feet
@export var wave_cooldown := 4.0     # seconds before she can wave again

const ANIMS := "res://art/characters/bar_duo/bar_duo_v3_anims.json"
const BASE := "res://art/characters/bar_duo/"

var _sprite: AnimatedSprite2D
var _inky: Node2D
var _cooldown := 0.0
var _was_near := false

func _ready() -> void:
	_inky = get_node_or_null(inky_path)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ANIMS))["apprentice"]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for name in ["idle", "cheer"]:
		var a: Dictionary = data["animations"][name]
		frames.add_animation(name)
		frames.set_animation_loop(name, a["loop"])
		frames.set_animation_speed(name, 1000.0)   # 1 "frame" = 1 ms; durations below scale it
		for i in a["frames"].size():
			frames.add_frame(name, load(BASE + a["frames"][i]), a["ms"][i])
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.centered = false
	var pivot: Array = data["pivot"]
	_sprite.offset = Vector2(-pivot[0], -pivot[1])   # node position = her feet
	add_child(_sprite)
	_sprite.animation_finished.connect(_on_anim_finished)
	_sprite.play("idle")

func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _inky == null:
		return
	var near := global_position.distance_to(_inky.global_position) <= wave_radius
	# Wave only when Inky arrives (not every frame he stays close), and not during cooldown.
	if near and not _was_near and _cooldown == 0.0 and _sprite.animation == "idle":
		_sprite.play("cheer")
		_cooldown = wave_cooldown
	_was_near = near

func _on_anim_finished() -> void:
	if _sprite.animation == "cheer":
		_sprite.play("idle")
