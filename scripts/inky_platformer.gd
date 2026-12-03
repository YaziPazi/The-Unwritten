class_name InkyPlatformer
extends InkyHkm
## Inky in HKM mode on a roof with more than one height: ground segments and one-way ledges.
## A small extension of InkyHkm; inky_hkm.gd is unchanged and its rooms behave as before. Before each physics
## step it sets `floor_y` to the surface under his feet, so the base class's walk, jump, coyote time and
## landing all work as they are. Surfaces are [x0, x1, y] in native px:
## - `ground`: solid floor pieces. A piece up to STEP_UP px higher is walked onto (no wall), so a shallow
##   dip can never trap him.
## - `ledges`: one-way platforms. He passes them from below and lands on them from above.
## Also: `jumped` / `landed` signals (sounds, tutorial beats) and `hop()` for scripted moves (the film).

signal jumped
signal landed(surface_y: float)

const STEP_UP := 4.0

var ground: Array = []
var ledges: Array = []
var auto_vx := 0.0  # scripted sideways speed while the room blocks input (px/s); stops on landing


## The y of the surface he would stand or land on from `p`.
func support_y(p: Vector2) -> float:
	var best := INF
	for s in ground:
		if p.x >= s[0] and p.x <= s[1] and s[2] >= p.y - STEP_UP:
			best = minf(best, s[2])
	for s in ledges:
		if p.x >= s[0] and p.x <= s[1] and s[2] >= p.y - 0.5:
			best = minf(best, s[2])
	if best == INF:  # past every piece: the lowest ground, so he can never fall out of the room
		for s in ground:
			best = maxf(best if best != INF else s[2], s[2])
	return best


func place(p: Vector2) -> void:
	floor_y = support_y(Vector2(p.x, p.y))
	super.place(p)


func _physics_process(delta: float) -> void:
	if climbing or _posed:
		return
	floor_y = support_y(feet)
	if _on_floor:
		if feet.y > floor_y:
			feet.y = floor_y  # a small step up
		elif feet.y < floor_y - 0.5:
			_on_floor = false  # walked off an edge
			_vy = 0.0
			_air_time = 0.06
	var was_floor := _on_floor
	if auto_vx != 0.0 and room.input_blocked():
		feet.x = clampf(feet.x + auto_vx * delta, walk_min, walk_max)
		facing = "right" if auto_vx > 0.0 else "left"
	super._physics_process(delta)
	if was_floor and not _on_floor and _vy < 0.0:
		jumped.emit()
	elif not was_floor and _on_floor:
		auto_vx = 0.0
		landed.emit(feet.y)


## A scripted hop: up with `vy` (px/s, positive number) and sideways with `vx` until he lands.
func hop(vx: float, vy: float) -> void:
	_vy = -vy
	_on_floor = false
	_air_time = 0.0
	_jump_held = false
	auto_vx = vx
	jumped.emit()


func on_floor() -> bool:
	return _on_floor


func rising() -> bool:
	return _vy < 0.0


## Shows a sheet pose and stops him there (the film holds him in the palm); `release_pose()` ends it.
var _posed := false


func pose_at(p: Vector2, anim: String, frame := 0, shadow_on := false) -> void:
	_posed = true
	feet = p
	_on_floor = false
	_vy = 0.0
	_hold(anim, frame)
	_sync()
	_shadow.visible = shadow_on


func release_pose() -> void:
	if not _posed:
		return
	_posed = false
	floor_y = support_y(feet)
	_on_floor = feet.y >= floor_y - 0.5
	_vy = 0.0
	_air_time = 0.06
	_play("idle")
	_sync()


func sprite() -> LitSprite:
	return _sprite


func shadow() -> ContactShadow:
	return _shadow
