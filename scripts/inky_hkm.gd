extends CharacterBody2D
## Inky in HKM (side view) mode: walk, variable-height jump, crouch.
## Every number and frame comes from art/characters/inky/hkm/inky_hkm.json, read at startup:
## walk 60 px/s, gravity 900, jump velocity 379.5 (80 px), terminal fall 420, jump cut 0.5 on
## release while rising, coyote 100 ms, jump buffer 100 ms, the sheet layout, frame timings,
## the airborne frame thresholds and the standing/crouch colliders.
##
## Node origin = Inky's feet: the cell point (12, 31), i.e. the bottom of feet row 30.
## Facing left mirrors the whole 24 px cell in place (the art is symmetric about x 11.5).

const JSON_PATH := "res://art/characters/inky/hkm/inky_hkm.json"
const SHEET := preload("res://art/characters/inky/hkm/inky_hkm_sheet.png")
const EFFECTS := preload("res://art/characters/inky/hkm/inky_hkm_effects.png")
const ANCHOR := Vector2(12, 31)   # cell pixel that sits on the node origin

var facing := "right"
var crouching := false
var state := "idle"   # idle, walk, air, land, crouch (for tests and debugging)

# Physics (overwritten from the JSON in _ready).
var walk_speed := 60.0
var gravity := 900.0
var jump_velocity := 379.5
var terminal_fall := 420.0
var jump_cut := 0.5
var coyote_time := 0.1
var buffer_time := 0.1

var _cell := Vector2i(24, 32)
var _label_px := 96
var _rows := {}           # anim name -> sheet row
var _ms := {}             # anim name -> Array of ms per frame
var _loops := {}          # anim name -> bool

var _anim := ""
var _frame := 0
var _frame_t := 0.0
var _anim_done := false

var _coyote := 0.0
var _buffer := 0.0
var _jump_held := false
var _was_on_floor := true
var _air_time := 0.0      # time since take-off; anticipation pose shows for the first 50 ms

@onready var _sprite: Sprite2D = $Sprite
@onready var _stand_shape: CollisionShape2D = $StandShape
@onready var _crouch_shape: CollisionShape2D = $CrouchShape
@onready var _camera: Camera2D = $Camera


func _ready() -> void:
	add_to_group("player")
	_load_json()
	_sprite.texture = SHEET
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = -ANCHOR
	_set_crouch_shape(false)
	_play("idle")


func _load_json() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	_cell = Vector2i(data["cell"][0], data["cell"][1])
	_label_px = int(data["sheet"]["label_column_px"])
	var rows: Array = data["sheet"]["rows"]
	for i in rows.size():
		_rows[rows[i]] = i
	_ms = data["ms_per_frame"]
	_loops = data["loops"]
	var p: Dictionary = data["physics"]
	walk_speed = p["walk_speed_px_s"]
	gravity = p["gravity_px_s2"]
	jump_velocity = p["jump_velocity_px_s"]
	terminal_fall = p["terminal_fall_px_s"]
	coyote_time = p["coyote_ms"] / 1000.0
	buffer_time = p["jump_buffer_ms"] / 1000.0
	# Colliders: cell-relative boxes, converted to shapes around the feet origin.
	var boxes: Dictionary = data["boxes"]
	_apply_box($StandShape, boxes["collider_standing"])
	_apply_box($CrouchShape, boxes["collider_crouch"])


func _apply_box(shape_node: CollisionShape2D, b: Dictionary) -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(b["w"], b["h"])
	shape_node.shape = rect
	shape_node.position = Vector2(b["x"] + b["w"] / 2.0, b["y"] + b["h"] / 2.0) - ANCHOR


func _physics_process(delta: float) -> void:
	var locked := PlayerCommon.input_locked()
	var used_interact := PlayerCommon.handle_interact(self)
	locked = locked or used_interact

	var move := 0.0
	var want_crouch := false
	var jump_pressed := false
	if not locked:
		move = signf(Input.get_axis("move_left", "move_right"))
		want_crouch = Input.is_action_pressed("crouch")
		jump_pressed = Input.is_action_just_pressed("jump")
	var jump_down := Input.is_action_pressed("jump") and not locked

	var on_floor := is_on_floor()

	# Coyote time and jump buffer.
	if on_floor:
		_coyote = coyote_time
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	if jump_pressed:
		_buffer = buffer_time
	else:
		_buffer = maxf(_buffer - delta, 0.0)

	# Crouch: only on the floor; Inky stands still while crouched. He only stands up if there is room.
	if on_floor and want_crouch and not crouching:
		_set_crouch(true)
	elif crouching and (not want_crouch or not on_floor) and _can_stand():
		_set_crouch(false)

	# Horizontal: instant start/stop, no walking while crouched.
	if crouching:
		move = 0.0
	velocity.x = move * walk_speed
	if move != 0.0:
		facing = "right" if move > 0 else "left"

	# Jump (from the floor or within coyote time), using a buffered press.
	if _buffer > 0.0 and _coyote > 0.0 and (not crouching or _can_stand()):
		if crouching:
			_set_crouch(false)
		velocity.y = -jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_jump_held = true
		_air_time = 0.0
		on_floor = false
	# Variable jump height: releasing jump while rising halves the vertical speed (once).
	if _jump_held and not jump_down:
		_jump_held = false
		if velocity.y < 0.0:
			velocity.y *= jump_cut

	# Half the gravity before the move and half after (midpoint integration), so the jump peaks
	# at the JSON's 80 px instead of ~77 px with a plain per-frame step.
	velocity.y = minf(velocity.y + gravity * delta * 0.5, terminal_fall)
	move_and_slide()
	velocity.y = minf(velocity.y + gravity * delta * 0.5, terminal_fall)

	var landed := is_on_floor() and not _was_on_floor
	if landed:
		_jump_held = false
		_spawn_land_splat()
	if is_on_floor() and velocity.y > 0.0:
		velocity.y = 0.0
	_was_on_floor = is_on_floor()
	if not is_on_floor():
		_air_time += delta

	_update_anim(delta, landed, move)


func _update_anim(delta: float, landed: bool, move: float) -> void:
	_sprite.flip_h = facing == "left"
	_advance(delta)
	if not is_on_floor():
		state = "air"
		if _air_time < 0.05 and velocity.y < 0.0:
			_play("jump_anticipation")
		elif velocity.y < -200.0:
			_hold("jump_rise", 0)
		elif velocity.y < -60.0:
			_hold("jump_rise", 1)
		elif velocity.y < 60.0:
			_hold("jump_apex", 0)
		else:
			_play("jump_fall")
		return
	if crouching:
		state = "crouch"
		if _anim == "crouch_enter" and _anim_done:
			_play("crouch_hold")
		elif _anim != "crouch_enter" and _anim != "crouch_hold":
			_play("crouch_enter")
		return
	if _anim == "crouch_hold" or _anim == "crouch_enter":
		_play("crouch_exit")
	if _anim == "crouch_exit" and not _anim_done and move == 0.0:
		state = "crouch"
		return
	if landed:
		_play("land")
	if _anim == "land" and not _anim_done:
		# Walk input may cancel the landing from frame 2 on (per the JSON).
		if move == 0.0 or _frame < 1:
			state = "land"
			return
	state = "walk" if move != 0.0 else "idle"
	_play("walk" if move != 0.0 else "idle")


# --- Frame animator (stepped, ms timings from the JSON) ---

func _play(anim: String) -> void:
	if _anim == anim:
		return
	_anim = anim
	_frame = 0
	_frame_t = 0.0
	_anim_done = false
	_show_frame()


## Show one fixed frame (used for the velocity-driven jump frames).
func _hold(anim: String, frame: int) -> void:
	_anim = anim
	_frame = frame
	_frame_t = 0.0
	_anim_done = true
	_show_frame()


func _advance(delta: float) -> void:
	if _anim_done or _anim == "":
		return
	var ms: Array = _ms[_anim]
	_frame_t += delta * 1000.0
	while _frame_t >= ms[_frame]:
		_frame_t -= ms[_frame]
		if _frame + 1 < ms.size():
			_frame += 1
		elif _loops.get(_anim, false):
			_frame = 0
		else:
			_anim_done = true
			break
	_show_frame()


func _show_frame() -> void:
	var row: int = _rows[_anim]
	_sprite.region_rect = Rect2(_label_px + _frame * _cell.x, row * _cell.y, _cell.x, _cell.y)


# --- Crouch helpers ---

func _set_crouch(on: bool) -> void:
	crouching = on
	_set_crouch_shape(on)


func _set_crouch_shape(on: bool) -> void:
	_stand_shape.set_deferred("disabled", on)
	_crouch_shape.set_deferred("disabled", not on)


func _can_stand() -> bool:
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = _stand_shape.shape
	params.transform = Transform2D(0.0, global_position + _stand_shape.position)
	params.collision_mask = collision_mask
	params.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(params, 1).is_empty()


# --- Effects ---

func _spawn_land_splat() -> void:
	var fx := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.set_animation_loop("default", false)
	frames.set_animation_speed("default", 1000.0 / 66.0)
	for i in 4:
		var tex := AtlasTexture.new()
		tex.atlas = EFFECTS
		tex.region = Rect2(i * 24, 0, 24, 10)
		frames.add_frame("default", tex)
	fx.sprite_frames = frames
	fx.centered = false
	fx.offset = Vector2(-12, -10)   # bottom row on the feet line, centred on x 11.5
	fx.position = global_position
	fx.z_index = 1
	get_parent().add_child(fx)
	fx.animation_finished.connect(fx.queue_free)
	fx.play()


func face(dir: String) -> void:
	if dir == "left" or dir == "right":
		facing = dir
		if _sprite:
			_sprite.flip_h = facing == "left"


func snap_camera() -> void:
	_was_on_floor = true
	_camera.reset_smoothing()
	_camera.force_update_scroll()
