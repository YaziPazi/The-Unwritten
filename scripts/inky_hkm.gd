class_name InkyHkm
extends Node2D
## Inky in HKM (side view) mode: walk, variable-height jump, crouch. Drawn at 3x.
## Every number and frame comes from art/characters/inky/hkm/inky_hkm.json: walk 60 px/s, gravity 900,
## jump velocity 379.5 (80 px), terminal fall 420, jump cut 0.5 on release while rising, coyote and
## jump buffer 100 ms, the sheet layout, the frame timings and the airborne frame thresholds.
## These rooms are one floor line (`floor_y`) between `walk_min` and `walk_max`, all in native px.
## Facing left mirrors the whole cell in place (the art is symmetric about x 11.5).

const DATA: JSON = preload("res://art/characters/inky/hkm/inky_hkm.json")
const SHEET := preload("res://art/characters/inky/hkm/inky_hkm_sheet.png")
const EFFECTS := preload("res://art/characters/inky/hkm/inky_hkm_effects.png")
const ANCHOR := Vector2(12, 31)  # cell point on the feet
# Climbing: the climb sheet (inky_climb_v2: back view, the high hand grips the rail beside his head and
# becomes the low hand after the step; 4 frames, head unchanged). He steps up one rung when frames 0 and
# 2 start and holds on the others, so his feet land on the rungs instead of sliding past them.
const CLIMB_SHEET := preload("res://art/characters/inky/hkm/inky_climb_v2.png")
const CLIMB_FRAMES := 4
const CLIMB_FRAME_TIME := 0.125  # 8 frames/s
# Shy fidget: a one-shot after FIDGET_AFTER s of standing still (inky_hkm_shy_fidget_v2: hands behind his
# back, a look away, two toe scuffs). Any input cancels it. Drawn facing right, mirrored like the rest.
const FIDGET_SHEET := preload("res://art/characters/inky/hkm/inky_hkm_shy_fidget_v2.png")
const FIDGET: JSON = preload("res://art/characters/inky/hkm/inky_hkm_shy_fidget_v2.json")
const FIDGET_AFTER := 6.0

var feet := Vector2.ZERO
var floor_y := 0.0
var walk_min := 0.0
var walk_max := 0.0
var facing := "right"
var crouching := false
var climbing := false  # the room moves him along the ladder; input and gravity are off
var room: Room
var landed_now := false  # true for the physics frame he touches down
var scripted_move := 0.0  # -1 / 1: a room script walks him while input is locked (cutscenes)
## Combat rooms only (null everywhere else): a CombatComponent that can freeze him (hitstop), root
## him, slow his walk, lock his facing, push him and override his pose. See scripts/combat/.
var combat: Node = null
## When true the room calls step() itself (the combat room steps every fighter in a fixed order).
var external_step := false
## One-way platforms (native Rect2, top edge = the standing line); combat rooms only.
var platforms: Array[Rect2] = []

var _vy := 0.0
var _on_floor := true
var _coyote := 0.0
var _buffer := 0.0
var _jump_held := false
var _air_time := 0.0

var _cell := Vector2i(24, 32)
var _label_px := 96
var _rows := {}
var _ms := {}
var _loops := {}
var _anim := ""
var _frame := 0
var _frame_t := 0.0
var _anim_done := false

var _walk_speed := 60.0
var _gravity := 900.0
var _jump_velocity := 379.5
var _terminal := 420.0
var _jump_cut := 0.5
var _coyote_time := 0.1
var _buffer_time := 0.1

var _sprite: LitSprite
var _shadow: ContactShadow
var _climb_frame := 0
var _still_t := 0.0
var _fidget := -1  # frame of the shy fidget (-1 = not playing)
var _fidget_t := 0.0


func _ready() -> void:
	var d: Dictionary = DATA.data
	_cell = Vector2i(d["cell"][0], d["cell"][1])
	_label_px = int(d["sheet"]["label_column_px"])
	var rows: Array = d["sheet"]["rows"]
	for i in rows.size():
		_rows[rows[i]] = i
	_ms = d["ms_per_frame"]
	_loops = d["loops"]
	var p: Dictionary = d["physics"]
	_walk_speed = p["walk_speed_px_s"]
	_gravity = p["gravity_px_s2"]
	_jump_velocity = p["jump_velocity_px_s"]
	_terminal = p["terminal_fall_px_s"]
	_coyote_time = p["coyote_ms"] / 1000.0
	_buffer_time = p["jump_buffer_ms"] / 1000.0
	_shadow = ContactShadow.new(12)
	add_child(_shadow)
	_sprite = LitSprite.new()
	_sprite.offset = -ANCHOR
	add_child(_sprite)
	_play("idle")


func place(p: Vector2) -> void:
	feet = Vector2(p.x, floor_y if p.y >= floor_y - 1 else p.y)
	_on_floor = feet.y >= floor_y
	_vy = 0.0
	_sync()


func _physics_process(delta: float) -> void:
	if not external_step:
		step(delta)


func on_floor() -> bool:
	return _on_floor


func step(delta: float) -> void:
	if climbing:
		return  # climb() drives him
	if combat != null and combat.frozen():
		return  # hitstop: no movement, no animation
	var locked: bool = room.input_blocked() or (combat != null and combat.input_locked())
	var move := 0.0
	var want_crouch := false
	var jump_pressed := false
	var jump_down := false
	if not locked:
		move = signf(Input.get_axis("move_left", "move_right"))
		want_crouch = Input.is_action_pressed("move_down")
		jump_pressed = Input.is_action_just_pressed("jump")
		jump_down = Input.is_action_pressed("jump")
	elif scripted_move != 0.0:
		move = scripted_move

	_coyote = _coyote_time if _on_floor else maxf(_coyote - delta, 0.0)
	_buffer = _buffer_time if jump_pressed else maxf(_buffer - delta, 0.0)

	var speed := _walk_speed
	if combat != null:
		speed = combat.walk_speed(_walk_speed, _on_floor)
		if not combat.can_jump():
			jump_pressed = false
			_buffer = 0.0
		if not combat.can_crouch():
			want_crouch = false

	# Crouch only on the floor; he stands still while crouched.
	crouching = _on_floor and want_crouch
	if crouching:
		move = 0.0
	if move != 0.0 and (combat == null or not combat.facing_locked()):
		facing = "right" if move > 0 else "left"
	if speed == 0.0:
		move = 0.0
	feet.x = clampf(feet.x + move * speed * delta, walk_min, walk_max)
	if combat != null:
		feet.x = clampf(feet.x + combat.take_push(), walk_min, walk_max)

	if _buffer > 0.0 and _coyote > 0.0:
		crouching = false
		_vy = -_jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_jump_held = true
		_air_time = 0.0
		_on_floor = false
	if _jump_held and not jump_down:
		_jump_held = false
		if _vy < 0.0:
			_vy *= _jump_cut

	var landed := false
	if _on_floor and feet.y < floor_y and not _on_platform():
		_on_floor = false  # walked off a ledge
		_vy = 0.0
		_air_time = 0.1
	if not _on_floor:
		# Half the gravity before the move and half after, so the held jump peaks at 80 px.
		_vy = minf(_vy + _gravity * delta * 0.5, _terminal)
		var was_y := feet.y
		feet.y += _vy * delta
		_vy = minf(_vy + _gravity * delta * 0.5, _terminal)
		_air_time += delta
		var land_y := _platform_landing(was_y, feet.y)
		if feet.y >= floor_y or land_y < INF:
			feet.y = minf(floor_y, land_y)
			_vy = 0.0
			_on_floor = true
			_jump_held = false
			landed = true
			_spawn_land_splat()
	landed_now = landed
	_update_anim(delta, landed, move)
	_update_fidget(delta, combat == null and _anim == "idle" and not locked and not jump_down and not want_crouch)
	_sync()


func _update_fidget(delta: float, still: bool) -> void:
	if not still:
		_still_t = 0.0
		_fidget = -1
		return
	if _fidget < 0:
		_still_t += delta
		if _still_t >= FIDGET_AFTER:
			_fidget = 0
			_fidget_t = 0.0
		return
	var ms: Array = FIDGET.data["ms"]
	_fidget_t += delta * 1000.0
	while _fidget >= 0 and _fidget_t >= float(ms[_fidget]):
		_fidget_t -= float(ms[_fidget])
		_fidget += 1
		if _fidget >= ms.size():
			_fidget = -1
			_still_t = 0.0


## The platform top he lands on when falling from `y0` to `y1` (INF if none).
func _platform_landing(y0: float, y1: float) -> float:
	if _vy < 0.0:
		return INF
	for r in platforms:
		if feet.x >= r.position.x and feet.x <= r.end.x and y0 <= r.position.y and y1 >= r.position.y:
			return r.position.y
	return INF


func _on_platform() -> bool:
	for r in platforms:
		if feet.x >= r.position.x and feet.x <= r.end.x and absf(feet.y - r.position.y) < 0.5:
			return true
	return false


func _update_anim(delta: float, landed: bool, move: float) -> void:
	_advance(delta)
	if combat != null:
		var pose: Array = combat.pose()
		if not pose.is_empty():
			_hold(pose[0], pose[1])
			return
	if not _on_floor:
		if _air_time < 0.05 and _vy < 0.0:
			_play("jump_anticipation")
		elif _vy < -200.0:
			_hold("jump_rise", 0)
		elif _vy < -60.0:
			_hold("jump_rise", 1)
		elif _vy < 60.0:
			_hold("jump_apex", 0)
		else:
			_play("jump_fall")
		return
	if crouching:
		if _anim == "crouch_enter" and _anim_done:
			_play("crouch_hold")
		elif _anim != "crouch_enter" and _anim != "crouch_hold":
			_play("crouch_enter")
		return
	if _anim == "crouch_hold" or _anim == "crouch_enter":
		_play("crouch_exit")
	if _anim == "crouch_exit" and not _anim_done and move == 0.0:
		return
	if landed:
		_play("land")
	if _anim == "land" and not _anim_done and (move == 0.0 or _frame < 1):
		return  # walk input may cancel the landing from frame 2 on
	_play("walk" if move != 0.0 else "idle")


func _play(anim: String) -> void:
	if _anim == anim:
		return
	_anim = anim
	_frame = 0
	_frame_t = 0.0
	_anim_done = false


func _hold(anim: String, frame: int) -> void:
	_anim = anim
	_frame = frame
	_frame_t = 0.0
	_anim_done = true


func _advance(delta: float) -> void:
	if _anim_done or _anim == "":
		return
	var ms: Array = _ms[_anim]
	_frame_t += delta * 1000.0
	while _frame_t >= float(ms[_frame]):
		_frame_t -= float(ms[_frame])
		if _frame + 1 < ms.size():
			_frame += 1
		elif _loops.get(_anim, false):
			_frame = 0
		else:
			_anim_done = true
			break


func _sync() -> void:
	position = feet.round() * Room.S
	if _sprite == null:
		return
	_shadow.visible = not climbing
	if climbing:
		_sprite.flip_h = false
		_sprite.show_frame(CLIMB_SHEET, Rect2(_climb_frame * _cell.x, 0, _cell.x, _cell.y))
	elif _fidget >= 0:
		_sprite.flip_h = facing == "left"
		_sprite.show_frame(FIDGET_SHEET, Rect2(_fidget * _cell.x, 0, _cell.x, _cell.y))
	else:
		_sprite.flip_h = facing == "left"
		var row: int = _rows[_anim]
		_sprite.show_frame(SHEET, Rect2(_label_px + _frame * _cell.x, row * _cell.y, _cell.x, _cell.y))
	if room:
		room.light_sprite(_sprite, feet)
	if combat != null:
		combat.sync_visuals()  # may swap in a combat pose frame, and places the held item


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
	fx.offset = Vector2(-12, -10)  # bottom row on the feet line, centred on x 11.5
	fx.scale = Vector2(Room.S, Room.S)
	fx.position = position
	get_parent().add_child(fx)
	fx.animation_finished.connect(fx.queue_free)
	fx.play()


## Climbs him up a list of footholds (native px, one per rung, bottom to top): a step to the next rung
## on each foot-step frame, a hold on the frames between. Returns when he stands on the last one.
func climb(rungs: Array[Vector2]) -> void:
	climbing = true
	_fidget = -1
	_still_t = 0.0
	crouching = false
	_on_floor = true
	_vy = 0.0
	_climb_frame = 0
	_sync()
	var next := 0
	while next < rungs.size():
		await get_tree().create_timer(CLIMB_FRAME_TIME, false, true).timeout
		_climb_frame = (_climb_frame + 1) % CLIMB_FRAMES
		if _climb_frame % 2 == 0:
			feet = rungs[next]
			next += 1
		_sync()
