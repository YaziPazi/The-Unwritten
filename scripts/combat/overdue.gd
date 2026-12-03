class_name Overdue
extends Node2D
## "Penance", region 1's mini-boss (design/miniboss.md): a heap of lost, rain-swollen books fused by
## a moon splinter around the mission book. Every number is under "overdue" in data/combat_tuning.json.
## HP and phase from the tuning file (640 / 320 now), poise 8, no contact damage, 1 drop per hit, one attack at a time:
##   Page Swipe (single ring 30 f; phase 2: Double Swipe, a second 24 f ring), Spine Slam (double ring
##   40 f, guard-crush, then STUCK 50 f with no armour), Page Spit (mouth ring, then pages with their own
##   rings: mid / high), Shard Pulse (phase 2, every 3rd pick: double ring, two floor waves to jump).
## Armoured from the ring's first frame to the last active frame (J does damage, no poise).
## Art: the boss artist's sheet (art/combat/overdue/overdue_sheet.png + .json: 144x112 cells, anchor = the
## ground point under the body, faces left, ring centres per frame under "points"); phase 2 swaps to
## overdue_sheet_phase2_full.png. The art is much longer than the collider: ranges are gaps measured from
## its front edge (snout / claw line), see front_gap().

enum St { HEAP, ASSEMBLE, IDLE, SWIPE, SLAM, SPIT, PULSE, PHASE, RECOIL, STAGGER, TUMBLE, DEFEAT, DEAD }

const DIR := "res://art/combat/overdue/"
const PAGE_TEX := preload("res://art/combat/overdue/page_projectile.png")
const WAVE_TEX := preload("res://art/combat/overdue/shockwave.png")
const DEBRIS_TEX := preload("res://art/combat/overdue/debris_bits.png")  # 8 bits, 3x3 each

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
var chain_next := ""  # phase 2: an attack that follows the last one after a short beat
var assemble_len := 72
var pages_out := 0

var D: Dictionary
var _sprite: LitSprite
var _sheet: Texture2D
var _sheet_p2: Texture2D
var _frames := {}
var _cell := Vector2i(144, 112)
var _anchor := Vector2(76, 108)
var _anim_t := 0
var _cur := ["heap", 0]  # the frame on show (for the ring points)
var _glow: Node2D
var dead_f := 0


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
	_sheet_p2 = load(DIR + "overdue_sheet_phase2_full.png") if ResourceLoader.exists(DIR + "overdue_sheet_phase2_full.png") else _sheet
	z_index = -1  # behind Inky: he must always read in front of the big body
	_sprite = LitSprite.new()
	_sprite.offset = -_anchor
	add_child(_sprite)
	_glow = _Glow.new()
	_glow.visible = false
	add_child(_glow)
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


## The collider sits a little behind the anchor (the long snout is in front of it).
func body_x() -> float:
	return feet.x + float(D["body_offset"]) * facing


func hurtbox() -> Rect2:
	return CombatTuning.box(D["hurtbox"], feet, facing)


func distance() -> float:
	return absf(target.inky.feet.x - feet.x)


## Signed gap from its front edge (snout / claw line) to Inky along its facing: 0 = at the snout,
## negative = under the chin or behind it.
func front_gap() -> float:
	return (target.inky.feet.x - feet.x) * facing - float(D["front_edge"])


func state_name() -> String:
	return "%s p%d" % [St.keys()[state], phase]


## A named point of the frame on show (cell px in the sheet JSON), in native room px.
func point(name: String, fallback := Vector2(-40, -40)) -> Vector2:
	var info: Dictionary = _frames.get(_cur[0], {})
	var pts: Array = info.get("points", [])
	var f := int(_cur[1])
	if f < pts.size() and pts[f] is Dictionary and pts[f].has(name):
		var p: Array = pts[f][name]
		fallback = Vector2(float(p[0]) - _anchor.x, float(p[1]) - _anchor.y)
	return feet + Vector2(-fallback.x * facing, fallback.y)  # the art faces left


func ring_point() -> Vector2:
	match state:
		St.SLAM: return point("head", Vector2(-40, -70))
		St.SPIT: return point("mouth", Vector2(-50, -45))
		St.PULSE: return point("heart", Vector2(18, -44))
	return point("hand", Vector2(-30, -60))


func shard_point() -> Vector2:
	return point("heart", Vector2(18, -44))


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
			walking = false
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
			if state_f == 24:
				debris(point("body", Vector2(6, -44)), 10, 0, 1.8)  # the second wave of books falling off
				room.shake("heavy")
			if state_f > int(D["phase_change_f"]):
				_to_idle(int(D["idle_f"][1]))
		St.RECOIL, St.STAGGER, St.TUMBLE:
			stun_left -= 1
			if stun_left <= 0:
				_to_idle(int(D["idle_f"][phase - 1]) / 2)
		St.DEFEAT:
			if state_f > 96:
				state = St.DEAD
		St.DEAD:
			dead_f += 1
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
	if state != St.IDLE and state != St.PHASE and chain_next != "" and not (state in [St.RECOIL, St.STAGGER, St.TUMBLE]):
		wait = mini(wait, int(D.get("p2_chain_idle_f", 16)))  # the follow-up comes quickly
	elif state in [St.RECOIL, St.STAGGER, St.TUMBLE]:
		chain_next = ""  # knocked off balance: the chain is broken
	state = St.IDLE
	state_f = 1
	idle_left = maxi(1, wait)
	hit_done = false


func _tick_idle() -> void:
	var inky: InkyHkm = target.inky
	var dx := inky.feet.x - feet.x
	# It turns to face him 20 f after he gets behind its body.
	if absf(dx) > 4.0 and signf(dx) != float(facing):
		behind_f += 1
		if behind_f >= int(D["turn_delay_f"]):
			facing = 1 if dx > 0.0 else -1
			behind_f = 0
	else:
		behind_f = 0
	ledge_f = ledge_f + 1 if inky.on_floor() and inky.feet.y < room.floor_y - 8.0 else 0
	var gap := front_gap()
	var keep: Array = D["keep_gap"]
	var v := float(D["walk_px_s"]) / 60.0
	if behind_f == 0:
		if gap > float(keep[1]):
			_walk(v)
		elif gap < float(keep[0]) - 14.0:
			_walk(-v)  # he is under its chin: it shuffles back to get him in front of the claw
	idle_left -= 1
	if idle_left <= 0 and behind_f == 0:
		_pick()


## Keeps the whole creature inside the hall (its rear is long).
func _walk(v: float) -> void:
	# Its snout never comes closer than corner_gap to the wall it faces: Inky always has a pocket to step
	# back into, out of the Slam.
	var fwd := float(D["front_edge"]) + float(D.get("corner_gap", 60))
	var lo: float = room.wall_min + (float(D["rear_px"]) if facing > 0 else fwd)
	var hi: float = room.wall_max - (float(D["rear_px"]) if facing < 0 else fwd)
	var nx := clampf(feet.x + v * facing, lo, hi)
	walking = absf(nx - feet.x) > 0.001
	feet.x = nx
	if walking and now % 22 == 0 and events:
		events.boss_step.emit()


var walking := false


func _pick() -> void:
	var gap := front_gap()
	var choice := ""
	picks += 1
	if forced_next != "":
		choice = forced_next
		forced_next = ""
	elif phase == 2 and picks % int(D["pulse"]["every"]) == 0:
		choice = "pulse"
		chain_next = ""
	elif chain_next != "":
		# phase 2 mixes: a Double Swipe that wasn't stopped runs straight into a Slam; a Spit from range is
		# followed by its walk-in Swipe. (The Pulse keeps its every-3rd slot.)
		choice = chain_next
		chain_next = ""
	elif gap > float(D["spit"]["use_gap"]) or ledge_f >= int(D["ledge_spit_after_f"]):
		choice = "spit"
	elif gap > float(D["swipe"]["use_gap"]):
		choice = "slam"
	else:
		choice = "swipe" if rng.randf() < float(D["swipe"]["chance"]) else "slam"
	# Never the same attack 3 times in a row.
	if last_attacks.size() >= 2 and last_attacks[-1] == choice and last_attacks[-2] == choice:
		match choice:
			"swipe": choice = "slam"
			"slam": choice = "swipe" if gap <= float(D["swipe"]["use_gap"]) else "spit"
			"spit": choice = "slam" if gap <= float(D["slam"]["use_gap"]) else "walk"
	if choice == "walk":
		last_attacks.clear()
		idle_left = 40
		return
	last_attacks.append(choice)
	if last_attacks.size() > 2:
		last_attacks.pop_front()
	if phase == 2 and bool(D.get("p2_chains", true)):
		match choice:
			"swipe": chain_next = "slam"
			"spit": chain_next = "swipe" if front_gap() <= float(D["slam"]["use_gap"]) + 20.0 else ""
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
		room.shake("slam", 1, true)
		# the head-book hits the floor about 16 px behind the snout (slam_slam frame 1); the dust runs from
		# there across the Slam box, so the puffs show how far it reaches
		var impact := feet + Vector2(facing * (float(D["front_edge"]) - 16.0), 0)
		var box: Array = S["box"]
		var reach := float(box[0]) + float(box[2]) - (float(D["front_edge"]) - 16.0)
		if room.vfx != null and room.fx.has("pen_slam_impact"):
			room.vfx.slam(self, impact)  # the VFX sheets: impact, dust ring along the floor, book chunks
			debris(impact + Vector2(0, -4), 4, 0, 1.6)
		else:
			for i in 4:
				room.fx.spawn("dust", impact + Vector2(facing * roundf(reach * i / 3.0), 0), facing if i > 0 else -facing)
			debris(impact + Vector2(0, -4), 7, 0, 1.6)
			room.fx.spawn("bash", impact + Vector2(0, -4), facing, 5)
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
		if front_gap() >= float(S["min_release_gap"]) or ledge_f > 0:
			_release_page(String(pages[k / gap]), S)
	if state_f > r + (pages.size() - 1) * gap + int(S["recovery_f"]):
		_to_idle(int(D["idle_f"][phase - 1]))


func _release_page(height: String, S: Dictionary) -> void:
	var y: Array = S["mid_y" if height == "mid" else "high_y"]
	var inky: InkyHkm = target.inky
	var base_y := inky.feet.y if inky.on_floor() else room.floor_y  # a ledge camper gets pages at his height
	var shot := CombatShot.new()
	var speed := float(S["page_speed"]) / 60.0
	var from := point("mouth", Vector2(-56, -40))
	shot.setup("page", Vector2(from.x, base_y - (float(y[0]) + float(y[1])) / 2.0), Vector2(speed * facing, 0),
			Vector2(7, 6), {"damage": int(S["damage"]), "guard": int(S["guard"]), "kind": "page"}, PAGE_TEX, 2, 2)
	shot.trail = true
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
			var heart_x := shard_point().x  # the waves start either side of the splinter, not the anchor
			shot.setup("wave", Vector2(roundf(heart_x + dir * float(P.get("spawn_dx", 30))), room.floor_y - float(b[1]) / 2.0),
					Vector2(float(P["speed"]) / 60.0 * dir, 0), Vector2(float(b[0]), float(b[1])),
					{"damage": int(P["damage"]), "guard": int(P["guard"]), "kind": "wave", "double": true}, WAVE_TEX, 6, 2)
			shot.fly_from = 2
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


## Knocked back off a deflect: the big body only gives a couple of px.
func push(total_px: float, _frames: int) -> void:
	var lo: float = room.wall_min + 30.0
	var hi: float = room.wall_max - 30.0
	feet.x = clampf(feet.x + signf(total_px) * 2.0, lo, hi)


func _stagger() -> void:
	poise = int(D["poise"])
	deflect_contrib = false
	_stun(St.STAGGER, int(D["stagger_f"]))


func _stun(s: St, frames: int) -> void:
	if (s == St.STAGGER or s == St.TUMBLE) and events:
		events.enemy_staggered.emit(self)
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
	var dmg := float(info["damage"])
	if not is_open():
		dmg *= float(D.get("guarded_mult_by_weight", {}).get(String(info["weight"]), D["guarded_mult"]))
	hp -= maxi(1, roundi(dmg))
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
		var capped := not deflect_contrib and (not bool(D.get("light_can_stagger", true)) \
				or now - last_light_stagger < int(D["light_stagger_cap_f"]))
		var p := int(info["poise"])
		poise = maxi(poise - p, 1) if capped else poise - p
	if poise <= 0:
		if not deflect_contrib:
			last_light_stagger = now
		_stagger()
	return "hit"


## Open = it takes full damage: wedged after a Slam, or knocked off balance by a deflect / poise break.
func is_open() -> bool:
	if state == St.SLAM:
		return state_f > int(D["slam"]["ring_f"]) + int(D["slam"]["active_f"])
	return state == St.RECOIL or state == St.STAGGER or state == St.TUMBLE


## Book bits thrown off it (Slam, the phase change, the defeat).
func debris(at: Vector2, n: int, dir: int, speed := 1.5) -> void:
	for i in n:
		var a := (float(i) + 0.5) / float(n)
		var vx := (a * 2.0 - 1.0) * speed if dir == 0 else (0.3 + a) * speed * dir
		room.fx.bit(DEBRIS_TEX, Vector2(3, 3), (i * 3 + n) % 8, at + Vector2((a - 0.5) * 16.0, 0),
				Vector2(vx, -1.0 - 1.4 * absf(sin(a * 9.1))), 34 + (i % 4) * 5)


## The phase change is a moment: a hitstop on both fighters, a long shake, the outer books burst off, the
## small book and its splinter show (the art), and it can't be hurt for the 60 f it takes.
func _start_phase() -> void:
	phase = 2
	hp = int(D["phase2_at"])
	poise = int(D["poise"])
	state = St.PHASE
	state_f = 1
	hit_done = true
	picks = 0
	chain_next = ""
	var hs := int(CombatTuning.section("juice")["phase_hitstop_f"])
	freeze = hs
	target.freeze = maxi(target.freeze, hs)
	room.shake("phase")
	room.clear_shots()
	debris(point("body", Vector2(6, -44)), 14, 0, 2.2)
	phase_changed.emit()


func _defeat() -> void:
	state = St.DEFEAT
	state_f = 1
	hit_done = true
	freeze = int(D["defeat_hitstop_f"])
	room.clear_shots()
	room.shake("defeat")
	room.slowmo(int(CombatTuning.section("juice")["final_blow_slowmo_f"]), 0.34)
	debris(point("body", Vector2(6, -44)), 16, 0, 2.4)
	if events:
		events.enemy_freed.emit(self)
	defeated.emit()


# --- drawing ---------------------------------------------------------------------------------------

func _spread(anim: String, f: int, total: int) -> Array:
	var n := int(_frames.get(anim, {"frames": 1})["frames"])
	return [anim, clampi(f * n / maxi(total, 1), 0, n - 1)]


## Frames by their ms (60 fps), holding the last one (or looping).
func _by_ms(anim: String, f: int, loop := false) -> Array:
	var info: Dictionary = _frames.get(anim, {})
	var ms: Array = info.get("ms", [100])
	var total := 0.0
	for m in ms:
		total += float(m)
	var t := f * 1000.0 / 60.0
	if loop and total > 0.0:
		t = fmod(t, total)
	var acc := 0.0
	for i in ms.size():
		acc += float(ms[i])
		if t < acc:
			return [anim, i]
	return [anim, ms.size() - 1]


var book_taken := false  # the room sets it at the pick-up: the pile without the book


func anim_frame() -> Array:
	match state:
		St.HEAP:
			return ["heap", 0]
		St.ASSEMBLE:
			return _spread("assemble", state_f - 1, assemble_len)
		St.IDLE:
			return _by_ms("walk" if walking else "idle", _anim_t, true)
		St.SWIPE:
			var S: Dictionary = D["swipe"]
			var r1 := int(S["ring_f"])
			var a := int(S["active_f"])
			if state_f <= r1:
				return _by_ms("swipe_windup", state_f - 1)
			if state_f <= r1 + a:
				return ["swipe_strike", 0 if state_f - r1 <= 2 else 1]
			if phase == 2:
				var s2 := _swipe2_start()
				var r2 := int(S["ring2_f"])
				if state_f < s2 + r2:
					return _spread("swipe_windup", state_f - s2 + 6, r2 + 6)
				if state_f < s2 + r2 + a:
					return ["swipe_strike", 0 if state_f - (s2 + r2) < 2 else 1]
				return _by_ms("swipe_recover", state_f - (s2 + r2 + a))
			return _by_ms("swipe_recover", state_f - (r1 + a) - 1)
		St.SLAM:
			var r := int(D["slam"]["ring_f"])
			var a := int(D["slam"]["active_f"])
			var stuck := int(D["slam"]["stuck_f"])
			if state_f <= r - 2:
				return _by_ms("slam_rear", state_f - 1)
			if state_f <= r:
				return ["slam_slam", 0]
			if state_f <= r + a:
				return ["slam_slam", 1]
			if state_f <= r + a + stuck - 18:
				return _by_ms("slam_stuck", state_f - (r + a), true)
			return _by_ms("slam_pull", state_f - (r + a + stuck - 18))
		St.SPIT:
			var r := int(D["spit"]["ring_f"])
			if state_f <= r:
				return _by_ms("spit_open", state_f - 1)
			var gap := int(D["spit"]["gap_f"][phase - 1])
			return _by_ms("spit_spit", (state_f - r - 1) % gap)
		St.PULSE:
			var r := int(D["pulse"]["ring_f"])
			if state_f <= r:
				return _by_ms("pulse_windup", state_f - 1)
			return _by_ms("pulse_release", state_f - r - 1)
		St.PHASE:
			return _spread("phase_change", state_f - 1, int(D["phase_change_f"]))
		St.RECOIL:
			return ["stagger", 0]
		St.STAGGER:
			return _by_ms("stagger", _anim_t, true)
		St.TUMBLE:
			return _by_ms("tumble", state_f - 1)
		St.DEFEAT:
			return _by_ms("defeat", state_f - 1)
		St.DEAD:
			return ["pile", 0]
	return ["idle", 0]


func _sync() -> void:
	position = feet.round() * 3
	if _sprite == null:
		return
	_cur = anim_frame()
	var info: Dictionary = _frames.get(_cur[0], _frames["idle"])
	var f := mini(int(_cur[1]), int(info["frames"]) - 1)
	_cur[1] = f
	var rect := Rect2(f * _cell.x, int(info["row"]) * _cell.y, _cell.x, _cell.y)
	var right := facing > 0
	_sprite.flip_h = right  # the art faces left; a flipped cell has its anchor at cell width - anchor
	_sprite.offset = Vector2(-(_cell.x - _anchor.x) if right else -_anchor.x, -_anchor.y)
	var p2: bool = phase == 2 and bool(info.get("phase2_overlay", false))
	_sprite.show_frame(_sheet_p2 if p2 else _sheet, rect)
	_sprite.set_light(room.tint if room != null else Room.CHARACTER_TINT, 1.0, false)
	# 1 px shake while the outer books fall (phase change)
	_sprite.position.x = (3 if (state == St.PHASE and (_anim_t / 2) % 2 == 0) else 0)
	var reduce: bool = room != null and room.reduce_flashes
	_sprite.set_flash(2 if flash > 0 else 0, 0.5 if reduce else 1.0)
	# phase 2: the splinter's cold light, a stepped additive glow on the heart point
	_glow.visible = phase == 2 and not is_freed() and state != St.PHASE
	if _glow.visible:
		_glow.position = ((shard_point() - feet).round()) * 3.0
		_glow.step = (_anim_t / 14) % 2
		_glow.queue_redraw()


## The splinter's glow: rings of 3x3 blocks, additive, two brightness steps (like the room lamps' glow).
class _Glow:
	extends Node2D
	var step := 0

	func _ready() -> void:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = m

	func _draw() -> void:
		var r := 9 + step
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var d := sqrt(float(x * x + y * y))
				if d > r:
					continue
				var a := 0.05 if d > r * 0.66 else (0.10 if d > r * 0.33 else 0.17)
				draw_rect(Rect2(x * 3, y * 3, 3, 3), Color(0.43, 0.5, 0.95, a))


## Where the small book lies once the heap has fallen apart (the "book" point of the defeat frames).
func book_point() -> Vector2:
	var pts: Array = _frames.get("defeat", {}).get("points", [])
	if not pts.is_empty() and pts[-1] is Dictionary and pts[-1].has("book"):
		var p: Array = pts[-1]["book"]
		return feet + Vector2(-(float(p[0]) - _anchor.x) * facing, float(p[1]) - _anchor.y)
	return feet + Vector2(12.0 * -facing, 0)
