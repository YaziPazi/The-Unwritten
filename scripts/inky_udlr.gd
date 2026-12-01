extends CharacterBody2D
## Inky in UDLR (top-down) mode.
## Sheet: art/characters/inky/inky_udlr_sheet.png, 96x256, 24x32 cells.
## Rows 0-3: walk down/left/right/up (4 frames). Rows 4-7: idle down/left/right/up (2 frames).
## Same feel as the Roblox test room: 64 px/s, 8-direction, instant start/stop.
## The node origin is Inky's feet; the collider is a small box around the feet so he can walk
## in front of walls. Walls are StaticBody2D shapes in each room's Collision layer.

const SHEET := preload("res://art/characters/inky/inky_udlr_sheet.png")
const CELL := Vector2i(24, 32)
const SPEED := 64.0
const WALK_FPS := 8.0
const IDLE_FPS := 2.0
const DIRS := ["down", "left", "right", "up"]

var facing := "down"
@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	add_to_group("player")
	_sprite.sprite_frames = _build_frames()
	_sprite.centered = false
	_sprite.offset = Vector2(-CELL.x / 2, -CELL.y + 2)  # feet on the node's origin
	_sprite.play("idle_" + facing)


func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for i in DIRS.size():
		_add(frames, "walk_" + DIRS[i], i, 4, WALK_FPS)
		_add(frames, "idle_" + DIRS[i], 4 + i, 2, IDLE_FPS)
	return frames


func _add(frames: SpriteFrames, anim: String, row: int, count: int, fps: float) -> void:
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, true)
	for col in count:
		var tex := AtlasTexture.new()
		tex.atlas = SHEET
		tex.region = Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y)
		frames.add_frame(anim, tex)


func _physics_process(_delta: float) -> void:
	if PlayerCommon.handle_interact(self):
		velocity = Vector2.ZERO
		_play("idle_" + facing)
		return
	var dir := Vector2.ZERO
	if not PlayerCommon.input_locked():
		var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		dir = Vector2(signf(input.x), signf(input.y))
	if dir != Vector2.ZERO:
		dir = dir.normalized()
		# On diagonals keep the current facing if it is one of the pressed directions.
		var h := "right" if dir.x > 0 else ("left" if dir.x < 0 else "")
		var v := "down" if dir.y > 0 else ("up" if dir.y < 0 else "")
		if facing != h and facing != v:
			facing = h if h != "" else v
		velocity = dir * SPEED
		move_and_slide()
		_play("walk_" + facing)
	else:
		velocity = Vector2.ZERO
		_play("idle_" + facing)


## Turn to face "down", "up", "left" or "right" (used by spawn points).
func face(dir: String) -> void:
	if dir in DIRS:
		facing = dir
		if _sprite:
			_play("idle_" + facing)


## Jump the camera to Inky at once (after a spawn), still clamped to the room limits.
func snap_camera() -> void:
	_camera.reset_smoothing()
	_camera.force_update_scroll()


func _play(anim: String) -> void:
	if _sprite.animation != anim:
		_sprite.play(anim)
