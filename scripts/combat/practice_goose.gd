class_name PracticeGoose
extends Node2D
## The practice goose of the starter scene (design v2, 1.2): the Librarian means to draw a practice dummy
## and it comes out as a goose. No HP limit; it pecks every 2.5 s with the REAL telegraph (the closing
## red ring, 30 f) and 0 damage, so the first K a player ever presses already uses the real language.
## Art: art/combat/goose/goose_sheet.png (32x24, anchor 13,21, faces right): idle 2, peck 3, hit 3.

enum St { IDLE, PECK, HIT }

const SHEET := preload("res://art/combat/goose/goose_sheet.png")
const RING_F := 30
const ACTIVE_F := 4
const RECOVER_F := 30
const EVERY_F := 150  # 2.5 s

signal ring_started(kind: String, ring_f: int)
signal freed  # never

var room: CombatArena
var target: CombatComponent
var feet := Vector2.ZERO
var facing := 1
var freeze := 0
var state := St.IDLE
var state_f := 0
var now := 0
var hp := 999
var poise := 99
var wait := 90
var hit_done := false
var flash := 0
var hits_taken := 0

var _sprite: LitSprite
var _t := 0


func setup(p_room: CombatArena, x: float) -> void:
	room = p_room
	target = room.comp
	feet = Vector2(x, room.floor_y)


func _ready() -> void:
	add_child(ContactShadow.new(12))
	_sprite = LitSprite.new()
	_sprite.offset = Vector2(-13, -21)
	add_child(_sprite)
	_sync()


func frozen() -> bool:
	return freeze > 0


func is_freed() -> bool:
	return false


func counts() -> bool:
	return false  # it is not an enemy to clear


func body() -> Vector2:
	return Vector2(12, 14)


func distance() -> float:
	return absf(target.inky.feet.x - feet.x)


func state_name() -> String:
	return St.keys()[state]


func hurtbox() -> Rect2:
	return CombatTuning.box([-8, -18, 16, 18], feet, facing)


func ring_point() -> Vector2:
	return feet + Vector2(10 * facing, -14)


func ring_list() -> Array:
	if state == St.PECK and state_f <= RING_F:
		return [{"pos": ring_point(), "t": float(state_f - 1) / RING_F, "double": false, "left": RING_F - state_f + 1}]
	return []


func tick() -> void:
	if flash > 0:
		flash -= 1
	_t += 1
	if freeze > 0:
		freeze -= 1
		_sync()
		return
	now += 1
	state_f += 1
	var dx := target.inky.feet.x - feet.x
	match state:
		St.IDLE:
			if absf(dx) > 2.0:
				facing = 1 if dx > 0.0 else -1
			wait -= 1
			if wait <= 0 and absf(dx) < 60.0 and target.item.id != "none":
				state = St.PECK
				state_f = 1
				hit_done = false
				ring_started.emit("peck", RING_F)
				room.events.ring_started.emit(self, "peck")
		St.PECK:
			if state_f > RING_F + ACTIVE_F + RECOVER_F:
				_idle()
		St.HIT:
			if state_f > 18:
				_idle()
	_sync()


func _idle() -> void:
	state = St.IDLE
	state_f = 1
	wait = EVERY_F - RING_F - ACTIVE_F - RECOVER_F


func attack_box() -> Rect2:
	if hit_done or freeze > 0 or state != St.PECK or state_f <= RING_F or state_f > RING_F + ACTIVE_F:
		return Rect2()
	return CombatTuning.box([0, -16, 28, 14], feet, facing)


func attack_info() -> Dictionary:
	return {"damage": 0, "guard": 20, "kind": "peck"}


func on_attack_result(res: String) -> void:
	hit_done = true
	# the goose's word says how the defence went (they match the deflect and block sounds)
	match res:
		"deflect":
			room.bark("ting!", self, 50, 34.0, Color8(0xff, 0xe9, 0xa6))
		"block", "guard_break":
			room.bark("thud", self, 50, 34.0, Color8(0xd8, 0xc0, 0x8a))


func take_hit(info: Dictionary) -> String:
	flash = 2
	hits_taken += 1
	if state != St.PECK or state_f > RING_F + ACTIVE_F:
		state = St.HIT
		state_f = 1
	return "armour" if state == St.PECK else "hit"


func _sync() -> void:
	position = feet.round() * 3
	if _sprite == null:
		return
	var row := 0
	var f := (_t / 30) % 2
	match state:
		St.PECK:
			row = 1
			f = 0 if state_f <= RING_F else (1 if state_f <= RING_F + ACTIVE_F + 2 else 2)
		St.HIT:
			row = 2
			f = clampi((state_f - 1) / 6, 0, 2)
	_sprite.flip_h = facing < 0  # the art faces right
	_sprite.offset = Vector2(-(32 - 13) if facing < 0 else -13, -21)
	_sprite.show_frame(SHEET, Rect2(f * 32, row * 24, 32, 24))
	_sprite.set_light(room.tint, 1.0, false)
	_sprite.set_flash(2 if flash > 0 else 0, 0.5 if room.reduce_flashes else 1.0)
