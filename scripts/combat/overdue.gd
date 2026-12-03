class_name Overdue
extends Node2D
## "The Overdue", region 1's mini-boss (design/miniboss.md): a heap of lost, rain-swollen books fused by
## a moon splinter around the mission book. Every number is under "overdue" in data/combat_tuning.json.
## HP 200 (phase 2 at 100), poise 8, no contact damage, 1 drop per hit, one attack at a time:
##   Page Swipe (single ring 30 f; phase 2: Double Swipe, a second 24 f ring), Spine Slam (double ring
##   40 f, guard-crush, then STUCK 50 f with no armour), Page Spit (mouth ring, then pages with their own
##   rings: mid / high), Shard Pulse (phase 2, every 3rd pick: double ring, two floor waves to jump).
## Armoured from the ring's first frame to the last active frame (J does damage, no poise).
## Art: a sheet + JSON in the Dog-Ear format (cell, anchor, anims{row, frames}); faces left.

enum St { HEAP, ASSEMBLE, IDLE, SWIPE, SLAM, SPIT, PULSE, PHASE, RECOIL, STAGGER, TUMBLE, DEFEAT, DEAD }

const DIR := "res://art/combat/overdue/"
const PAGE_TEX := preload("res://art/combat/dog_ear/page_spit_sheet.png")
const WAVE_TEX := preload("res://art/combat/vfx/wave_shot.png")

signal ring_started(kind: String, ring_f: int)
signal freed  # never emitted: the heap stays in the room as scenery
signal woke
signal phase_changed
signal low_hp
signal defeated

var room: CombatArena
var events: CombatEvents
var target: CombatComponent
var feet := Vector2.ZERO
var facing := -1
var state := St.HEAP
var state_f := 0
var freeze := 0
var hp := 200
var poise := 8
var phase := 1
var now := 0
var flash := 0
var hit_done := false
var idle_left := 0
var stun_left := 0
var picks := 0
var last_attacks: Array = []
var deflect_contrib := false
var since_poise_dmg := 999
var poise_regen_t := 0
var last_light_stagger := -99999
var behind_f := 0
var ledge_f := 0
var low_done := false
var rng := RandomNumberGenerator.new()
var forced_next := ""  # tests: the next attack to pick
var assemble_len := 72
var pages_out := 0

var D: Dictionary
var _sprite: LitSprite
var _overlay: Sprite2D
var _sheet: Texture2D
var _overlay_tex: Texture2D
var _frames := {}
var _cell := Vector2i(96, 80)
var _anchor := Vector2(48, 78)
var _anim_t := 0


func _init() -> void:
	D = CombatTuning.section("overdue")
	hp = int(D["hp"])
	poise = int(D["poise"])
	rng.seed = 20261203


func setup(p_room: Node, x: float) -> void:
	room = p_room
	events = room.events
	target = room.comp
	feet = Vector2(x, room.floor_y)


func _ready() -> void:
	var sd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "overdue_sheet.json"))
	_cell = Vector2i(int(sd["cell"][0]), int(sd["cell"][1]))
	_anchor = Vector2(float(sd["anchor"][0]), float(sd["anchor"][1]))
	_frames = sd["anims"]
	_sheet = load(DIR + "overdue_sheet.png")
	if ResourceLoader.exists(DIR + "overdue_overlay_p2.png"):
		_overlay_tex = load(DIR + "overdue_overlay_p2.png")
	_sprite = LitSprite.new()
	_sprite.offset = -_anchor
	add_child(_sprite)
	_overlay = Sprite2D.new()
	_overlay.centered = false
	_overlay.region_enabled = true
	_overlay.scale = Vector2(3, 3)
	_overlay.offset = -_anchor
	_overlay.texture = _overlay_tex
	_overlay.visible = false
	add_child(_overlay)
	_sync()


# --- interface the arena uses ----------------------------------------------------------------------

func frozen() -> bool:
	return freeze > 0


func is_freed() -> bool:
	return state == St.DEFEAT or state == St.DEAD


func counts() -> bool:
	return true


func own_death_fx() -> bool:
	return true


func body() -> Vector2:
	return Vector2(float(D["body_half_w"]), float(D["body_h"]))


func hurtbox() -> Rect2:
	return CombatTuning.box(D["hurtbox"], feet, 1)


func distance() -> float:
	return absf(target.inky.feet.x - feet.x)


func state_name() -> String:
	return "%s p%d" % [St.keys()[state], phase]


func ring_point() -> Vector2:
	var key := "swipe"
	match state:
		St.SLAM: key = "slam"
		St.SPIT: key = "spit"
		St.PULSE: key = "pulse"
	var a: Array = D[key]["ring_point"]
	return feet + Vector2(float(a[0]) * facing, float(a[1]))


func shard_point() -> Vector2:
	var a: Array = D["pulse"]["ring_point"]
	return feet + Vector2(float(a[0]) * facing, float(a[1]))


func ring_list() -> Array:
	match state:
		St.SWIPE:
			var S: Dictionary = D["swipe"]
			var r1 := int(S["ring_f"])
			if state_f <= r1:
				return [{"pos": ring_point(), "t": float(state_f - 1) / r1, "double": false, "left": r1 - state_f + 1}]
			var s2 := _swipe2_start()
			if phase == 2 and state_f >= s2 and state_f < s2 + int(S["ring2_f"]):
				return [{"pos": ring_point(), "t": float(state_f - s2) / float(S["ring2_f"]), "double": false, "left": s2 + int(S["ring2_f"]) - state_f}]
		St.SLAM:
			var r := int(D["slam"]["ring_f"])
			if state_f <= r:
				return [{"pos": ring_point(), "t": float(state_f - 1) / r, "double": true, "left": r - state_f + 1, "kind": "slam"}]
		St.SPIT:
			var r := int(D["spit"]["ring_f"])
			if state_f <= r:
				return [{"pos": ring_point(), "t": float(state_f - 1) / r, "double": false}]
		St.PULSE:
			var r := int(D["pulse"]["ring_f"])
			if state_f <= r:
				return [{"pos": ring_point(), "t": float(state_f - 1) / r, "double": true}]
	return []


# --- flow ------------------------------------------------------------------------------------------

## The heap gets up. `quick`: the 0.5 s retry version (no intro).
func wake(quick := false) -> void:
	if state != St.HEAP:
		return
	assemble_len = int(D["assemble_retry_f"] if quick else D["assemble_f"])
	state = St.ASSEMBLE
	state_f = 1
	woke.emit()


func tick() -> void:
	if flash > 0:
		flash -= 1
	_anim_t += 1
	if freeze > 0:
		freeze -= 1
		_sync()
		return
	now += 1
	state_f += 1
	since_poise_dmg += 1
	_regen_poise()
	match state:
		St.ASSEMBLE:
			if state_f > assemble_len:
				_to_idle(int(D["idle_f"][0]) / 2)
		St.IDLE:
			_tick_idle()
		St.SWIPE:
			_tick_swipe()
		St.SLAM:
			_tick_slam()
		St.SPIT:
			_tick_spit()
		St.PULSE:
			_tick_pulse()
		St.PHASE:
			if state_f > int(D["phase_change_f"]):
				_to_idle(int(D["idle_f"][1]))
		St.RECOIL, St.STAGGER, St.TUMBLE:
			stun_left -= 1
			if stun_left <= 0:
				_to_idle(int(D["idle_f"][phase - 1]) / 2)
		St.DEFEAT:
			if state_f > 60:
				state = St.DEAD
	_sync()


func _regen_poise() -> void:
	var mx := int(D["poise"])
	if poise >= mx or since_poise_dmg < int(D["poise_regen_delay_f"]):
		poise_regen_t = 0
		return
	poise_regen_t += 1
	if poise_regen_t >= int(D["poise_regen_every_f"]):
		poise_regen_t = 0
		poise += 1


func _to_idle(wait: int) -> void:
	state = St.IDLE
	state_f = 1
	idle_left = maxi(1, wait)
	hit_done = false


func _tick_idle() -> void:
	var inky: InkyHkm = target.inky
	var dx := inky.feet.x - feet.x
	# It turns to face him 20 f after he gets behind it.
	if dx != 0.0 and signf(dx) != float(facing):
		behind_f += 1
		if behind_f >= int(D["turn_delay_f"]):
			facing = 1 if dx > 0.0 else -1
			behind_f = 0
	else:
		behind_f = 0
	ledge_f = ledge_f + 1 if inky.on_floor() and inky.feet.y < room.floor_y - 8.0 else 0
	var d := absf(dx)
	var keep: Array = D["keep_dist"]
	if d > float(keep[1]) and behind_f == 0:
		feet.x = clampf(feet.x + float(facing) * float(D["walk_px_s"]) / 60.0, room.wall_min + 26.0, room.wall_max - 26.0)
	idle_left -= 1
	if idle_left <= 0 and behind_f == 0:
		_pick()


func _pick() -> void:
	var d := distance()
	var choice := ""
	picks += 1
	if forced_next != "":
		choice = forced_next
		forced_next = ""
	elif phase == 2 and picks % int(D["pulse"]["every"]) == 0:
		choice = "pulse"
	elif d > float(D["spit"]["use_dist"]) or ledge_f >= int(D["ledge_spit_after_f"]):
		choice = "spit"
	elif d > float(D["swipe"]["use_dist"]):
		choice = "slam"
	else:
		choice = "swipe" if rng.randf() < float(D["swipe"]["chance"]) else "slam"
	# Never the same attack 3 times in a row.
	if last_attacks.size() >= 2 and last_attacks[-1] == choice and last_attacks[-2] == choice:
		match choice:
			"swipe": choice = "slam"
			"slam": choice = "swipe" if d <= float(D["swipe"]["use_dist"]) else "spit"
			"spit": choice = "slam" if d <= float(D["slam"]["use_dist"][1]) else "walk"
	if choice == "walk":
		last_attacks.clear()
		idle_left = 40
		return
	last_attacks.append(choice)
	if last_attacks.size() > 2:
		last_attacks.pop_front()
	_start(choice)


func _start(kind: String) -> void:
	state = {"swipe": St.SWIPE, "slam": St.SLAM, "spit": St.SPIT, "pulse": St.PULSE}[kind]
	state_f = 1
	hit_done = false
	pages_out = 0
	var rf := int(D[kind]["ring_f"])
	ring_started.emit(kind, rf)
	if events:
		events.ring_started.emit(self, kind)


func _swipe2_start() -> int:
	var S: Dictionary = D["swipe"]
	return int(S["ring_f"]) + int(S["active_f"]) + 1


func _tick_swipe() -> void:
	var S: Dictionary = D["swipe"]
	var r1 := int(S["ring_f"])
	var a := int(S["active_f"])
	if phase == 2:
		var s2 := _swipe2_start()
		if state_f == s2:
			hit_done = false  # the second swipe is a new hit
			ring_started.emit("swipe2", int(S["ring2_f"]))
		if state_f > s2 + int(S["ring2_f"]) + a + int(S["recovery2_f"]) - 1:
			_to_idle(int(D["idle_f"][1]))
	elif state_f > r1 + a + int(S["recovery_f"]):
		_to_idle(int(D["idle_f"][0]))


func _tick_slam() -> void:
	var S: Dictionary = D["slam"]
	var r := int(S["ring_f"])
	if state_f == r + 1:
		room.shake("slam")
		var front := feet + Vector2(facing * 36.0, 0)
		room.fx.spawn("dust", front + Vector2(-6, 0), -1)
		room.fx.spawn("dust", front + Vector2(6, 0), 1)
		room.fx.spawn("bash", front + Vector2(0, -4), facing, 5)
	if state_f > r + int(S["active_f"]) + int(S["stuck_f"]):
		_to_idle(int(D["idle_f"][phase - 1]))


func _tick_spit() -> void:
	var S: Dictionary = D["spit"]
	var r := int(S["ring_f"])
	var pages: Array = S["pages"][phase - 1]
	var gap := int(S["gap_f"][phase - 1])
	var k := state_f - (r + 1)
	if k >= 0 and k % gap == 0 and k / gap < pages.size() and pages_out == k / gap:
		pages_out += 1
		# A page is only released when Inky is far enough for its ring to show at least 24 f.
		if distance() >= float(S["min_release_dist"]):
			_release_page(String(pages[k / gap]), S)
	if state_f > r + (pages.size() - 1) * gap + int(S["recovery_f"]):
		_to_idle(int(D["idle_f"][phase - 1]))


func _release_page(height: String, S: Dictionary) -> void:
	var y: Array = S["mid_y" if height == "mid" else "high_y"]
	var inky: InkyHkm = target.inky
	var base_y := inky.feet.y if inky.on_floor() else room.floor_y  # a ledge camper gets pages at his height
	var shot := CombatShot.new()
	var speed := float(S["page_speed"]) / 60.0
	var from := ring_point()
	shot.setup("page", Vector2(from.x, base_y - (float(y[0]) + float(y[1])) / 2.0), Vector2(speed * facing, 0),
			Vector2(7, 6), {"damage": int(S["damage"]), "guard": int(S["guard"]), "kind": "page"}, PAGE_TEX, 5, 2)
	shot.cfg = S["reflected"]
	room.add_shot(shot)
	room.fx.spawn("fleck", from, facing)


func _tick_pulse() -> void:
	var P: Dictionary = D["pulse"]
	var r := int(P["ring_f"])
	if state_f == r + 1:
		room.shake("pulse")
		var b: Array = P["box"]
		for dir in [-1, 1]:
			var shot := CombatShot.new()
			shot.setup("wave", Vector2(feet.x + dir * 24.0, room.floor_y - float(b[1]) / 2.0),
					Vector2(float(P["speed"]) / 60.0 * dir, 0), Vector2(float(b[0]), float(b[1])),
					{"damage": int(P["damage"]), "guard": int(P["guard"]), "kind": "wave", "double": true}, WAVE_TEX)
			shot.ring_window = 24.0
			room.add_shot(shot)
	if state_f > r + int(P["recovery_f"]):
		_to_idle(int(D["idle_f"][1]))


func _active_window() -> Array:  # [first, last] state_f of the current hitbox, or []
	match state:
		St.SWIPE:
			var S: Dictionary = D["swipe"]
			var r1 := int(S["ring_f"])
			var a := int(S["active_f"])
			if state_f > r1 and state_f <= r1 + a:
				return [r1 + 1, r1 + a]
			var e2 := _swipe2_start() + int(S["ring2_f"])
			if phase == 2 and state_f >= e2 and state_f < e2 + a:
				return [e2, e2 + a - 1]
		St.SLAM:
			var r := int(D["slam"]["ring_f"])
			if state_f > r and state_f <= r + int(D["slam"]["active_f"]):
				return [r + 1, r + int(D["slam"]["active_f"])]
	return []


func armoured() -> bool:
	match state:
		St.SWIPE:
			var S: Dictionary = D["swipe"]
			var last := int(S["ring_f"]) + int(S["active_f"])
			if phase == 2:
				last = _swipe2_start() + int(S["ring2_f"]) + int(S["active_f"]) - 1
			return state_f <= last
		St.SLAM:
			return state_f <= int(D["slam"]["ring_f"]) + int(D["slam"]["active_f"])
		St.SPIT:
			return state_f <= int(D["spit"]["ring_f"])
		St.PULSE:
			return state_f <= int(D["pulse"]["ring_f"])
		St.PHASE, St.ASSEMBLE:
			return true
	return false


func attack_box() -> Rect2:
	if hit_done or freeze > 0 or _active_window().is_empty():
		return Rect2()
	return CombatTuning.box(D["swipe" if state == St.SWIPE else "slam"]["box"], feet, facing)


func attack_info() -> Dictionary:
	var k := "swipe" if state == St.SWIPE else "slam"
	return {"damage": int(D[k]["damage"]), "guard": int(D[k]["guard"]), "kind": k}


func on_attack_result(res: String) -> void:
	hit_done = true
	if res != "deflect":
		return
	deflect_contrib = true
	poise -= 1
	since_poise_dmg = 0
	if state == St.SLAM:
		_stun(St.TUMBLE, int(D["tumble_f"]))
	elif poise <= 0:
		_stagger()
	else:
		_stun(St.RECOIL, int(D["recoil_on_deflect_f"]))


func _stagger() -> void:
	poise = int(D["poise"])
	deflect_contrib = false
	_stun(St.STAGGER, int(D["stagger_f"]))


func _stun(s: St, frames: int) -> void:
	state = s
	state_f = 1
	stun_left = frames
	hit_done = true


func take_hit(info: Dictionary) -> String:
	if state == St.HEAP or state == St.ASSEMBLE or is_freed():
		return "none"
	flash = 3 if String(info["weight"]) != "light" else 2
	if state == St.PHASE:
		return "armour"
	hp -= int(info["damage"])
	if hp <= 0:
		hp = 0
		_defeat()
		return "freed"
	if phase == 1 and hp <= int(D["phase2_at"]):
		_start_phase()
		return "hit"
	if not low_done and hp <= int(D["low_hp_bark_at"]):
		low_done = true
		low_hp.emit()
	if armoured():
		return "armour"
	since_poise_dmg = 0
	var w: String = info["weight"]
	if w == "riposte":
		deflect_contrib = true
		poise -= int(D["riposte_poise"])
	else:
		var capped := not deflect_contrib and now - last_light_stagger < int(D["light_stagger_cap_f"])
		var p := int(info["poise"])
		poise = maxi(poise - p, 1) if capped else poise - p
	if poise <= 0:
		if not deflect_contrib:
			last_light_stagger = now
		_stagger()
	return "hit"


func _start_phase() -> void:
	phase = 2
	hp = int(D["phase2_at"])
	poise = int(D["poise"])
	state = St.PHASE
	state_f = 1
	hit_done = true
	picks = 0
	room.shake("phase")
	room.clear_shots()
	phase_changed.emit()


func _defeat() -> void:
	state = St.DEFEAT
	state_f = 1
	hit_done = true
	freeze = int(D["defeat_hitstop_f"])
	room.clear_shots()
	room.shake("defeat")
	if events:
		events.enemy_freed.emit(self)
	defeated.emit()


# --- drawing ---------------------------------------------------------------------------------------

func anim_frame() -> Array:
	match state:
		St.HEAP:
			return ["heap", 0]
		St.ASSEMBLE:
			return ["assemble", clampi(state_f * 3 / maxi(assemble_len, 1), 0, 2)]
		St.IDLE:
			var walking := distance() > float(D["keep_dist"][1])
			return ["walk" if walking else "idle", (_anim_t / (10 if walking else 16)) % 2]
		St.SWIPE:
			var w := _active_window()
			if not w.is_empty():
				return ["swipe", 1]
			var S: Dictionary = D["swipe"]
			if state_f <= int(S["ring_f"]):
				return ["swipe", 0]
			if phase == 2 and state_f < _swipe2_start() + int(S["ring2_f"]):
				return ["swipe", 0]
			return ["swipe", 2]
		St.SLAM:
			var r := int(D["slam"]["ring_f"])
			if state_f <= r:
				return ["slam", 0]
			if state_f <= r + int(D["slam"]["active_f"]):
				return ["slam", 1]
			if state_f <= r + int(D["slam"]["active_f"]) + int(D["slam"]["stuck_f"]) - 8:
				return ["slam", 2]
			return ["slam", 3]
		St.SPIT:
			return ["spit", 0 if state_f <= int(D["spit"]["ring_f"]) else ((_anim_t / 6) % 2)]
		St.PULSE:
			return ["pulse", 0 if state_f <= int(D["pulse"]["ring_f"]) else 1]
		St.PHASE:
			return ["phase", 0 if state_f < 30 else 1]
		St.RECOIL, St.STAGGER:
			return ["stagger", 0]
		St.TUMBLE:
			return ["tumble", 0]
		St.DEFEAT:
			return ["defeat", clampi(state_f / 20, 0, 2)]
		St.DEAD:
			return ["defeat", 2]
	return ["idle", 0]


func _sync() -> void:
	position = feet.round() * 3
	if _sprite == null:
		return
	var af := anim_frame()
	var info: Dictionary = _frames.get(af[0], _frames["idle"])
	var f := mini(int(af[1]), int(info["frames"]) - 1)
	var rect := Rect2(f * _cell.x, int(info["row"]) * _cell.y, _cell.x, _cell.y)
	var right := facing > 0
	_sprite.flip_h = right  # the art faces left
	_sprite.show_frame(_sheet, rect)
	_sprite.set_light(room.tint if room != null else Room.CHARACTER_TINT, 1.0, room != null and room.rim_top)
	# 1 px shake while the outer books fall (phase change)
	_sprite.position.x = (3 if (state == St.PHASE and (_anim_t / 2) % 2 == 0) else 0)
	var reduce: bool = room != null and room.reduce_flashes
	_sprite.set_flash(2 if flash > 0 else 0, 0.5 if reduce else 1.0)
	_overlay.visible = _overlay_tex != null and phase == 2 and state != St.DEAD and flash <= 0
	if _overlay.visible:
		_overlay.region_rect = rect
		_overlay.flip_h = right
		# the mission book and the splinter pulse (stepped): 2 brightness steps
		_overlay.modulate = Color(1, 1, 1) if (_anim_t / 12) % 2 == 0 else Color(0.82, 0.86, 1.0)
