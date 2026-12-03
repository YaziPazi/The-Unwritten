class_name DogEar
extends Node2D
## Dog-Ear, the test enemy (design v2, section 4): a page folded into a little creature by a moon
## shard's warp. HP 40, poise 4, Flap (mid, 30 f ring) and Lunge (guard-crush, double 36 f ring, contact
## always on active frame 6, stops on contact). Teaching steps: 1 asleep (J wakes it), 2 folded shut
## (J bounces, only a deflected Flap opens it; assisted half-speed rings after 4 un-deflected Flaps,
## unfolds anyway after 3 assisted tries), 3 open (Lunge unlocked).
## Stepped by the combat room once per world step (tick()); `freeze` is its own hitstop.

enum St { ASLEEP, IDLE, WALK, FLAP, LUNGE, HITSTUN, RECOIL, STAGGER, TUMBLE, FREED, SPIT }

const SHEETS := {
	"": preload("res://art/combat/dog_ear/dog_ear_sheet.png"),
	"spitter": preload("res://art/combat/dog_ear/dog_ear_spitter_sheet.png"),
	"damp": preload("res://art/combat/dog_ear/dog_ear_damp_sheet.png"),
}
const SHEET_DATA: JSON = preload("res://art/combat/dog_ear/dog_ear_sheet.json")
const PAGE_TEX := preload("res://art/combat/dog_ear/page_spit_sheet.png")
## Variants are tuning and palette swaps (miniboss.md 11): "" the Dog-Ear, "spitter" (the Flap is
## replaced by one mid page spat from range, HP 30). Their numbers are merged over "dog_ear" from
## "dog_ear_variants" in the tuning file.
var variant := ""
var teaches := false  # the tutorial Dog-Ear (F1): shows the L glyph on its first Lunge
var hang_back := false  # no attack token: it keeps its distance
var spit_done := false

signal ring_started(kind: String, ring_f: int)
signal freed

var room: Node
var events: CombatEvents
var target: Node  # CombatComponent of Inky

var feet := Vector2.ZERO
var facing := -1  # -1 faces left (toward Inky at the start)
var state := St.ASLEEP
var state_f := 0
var freeze := 0
var step_num := 1  # teaching step 1 / 2 / 3
var hp := 40
var poise := 4
var now := 0  # own ticks (held during hitstop)

var ring_f := 30  # this attack's ring length
var assisted := false
var hit_done := false
var lunge_speed := 0.0
var lunge_stopped := false
var stun_left := 0
var idle_left := 0
var flaps_undeflected := 0
var assists := 0
var deflect_contrib := false
var since_poise_dmg := 999
var poise_regen_t := 0
var last_light_stagger := -99999
var flash := 0  # real frames of the inked flash (VFX time)
var flash_heavy := false
var _pushes: Array = []
var lunge_unlocked := false
var glyph_l_shown := false
var glyph_k_shown := false

var D: Dictionary
var _sprite: LitSprite
var _shadow: ContactShadow
var _frames := {}
var _cell := Vector2i(24, 24)
var _anchor := Vector2(12, 21)
var _anim_t := 0
var _freed_f := 0


func _ready() -> void:
	D = _cfg()
	var sd: Dictionary = SHEET_DATA.data
	_cell = Vector2i(int(sd["cell"][0]), int(sd["cell"][1]))
	_anchor = Vector2(float(sd["anchor"][0]), float(sd["anchor"][1]))
	_frames = sd["anims"]
	hp = int(D["hp"])
	poise = int(D["poise"])
	_shadow = ContactShadow.new(12)
	add_child(_shadow)
	_sprite = LitSprite.new()
	_sprite.offset = -_anchor
	add_child(_sprite)
	_sync()


func _cfg() -> Dictionary:
	var base: Dictionary = CombatTuning.section("dog_ear")
	if variant == "":
		return base
	var out := base.duplicate(true)
	var v: Dictionary = CombatTuning.get_data().get("dog_ear_variants", {}).get(variant, {})
	for k in v:
		out[k] = v[k]
	return out


func is_freed() -> bool:
	return state == St.FREED


## Half-width Inky is kept out of, and the height he must clear to jump over.
func body() -> Vector2:
	var T: Dictionary = target.T
	return Vector2(float(T["body_contact_px"]), float(T["body_height_px"]))


func ring_list() -> Array:
	var rf := ring_frame()
	if rf <= 0:
		return []
	return [{"pos": ring_point(), "t": float(rf - 1) / float(ring_f), "double": state == St.LUNGE, "left": ring_f - rf + 1}]


func setup(p_room: Node, p_events: CombatEvents, p_target: Node, x: float, floor_y: float, p_step := 1) -> void:
	room = p_room
	events = p_events
	target = p_target
	feet = Vector2(x, floor_y)
	step_num = p_step
	state = St.ASLEEP if p_step == 1 else St.IDLE
	state_f = 1
	D = _cfg()
	hp = int(D["hp"])
	idle_left = int(D["idle_between_f"])
	lunge_unlocked = p_step >= 3 and variant != "spitter"
	teaches = p_step < 3


func frozen() -> bool:
	return freeze > 0


func folded() -> bool:
	return step_num == 2


## The name the debug readout shows (the doc's state list).
func state_name() -> String:
	if state == St.IDLE and folded():
		return "FOLDED"
	if state == St.FLAP or state == St.LUNGE:
		var a := active_f()
		if a <= 0:
			return String(St.keys()[state]) + " ring"
		if not attack_active():
			return "RECOVER"
	return St.keys()[state]


func inky_x() -> float:
	return target.inky.feet.x


func distance() -> float:
	return absf(inky_x() - feet.x)


# --- tick ------------------------------------------------------------------------------------------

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
	_apply_pushes()
	match state:
		St.ASLEEP:
			pass
		St.IDLE:
			_face_target()
			idle_left -= 1
			if idle_left <= 0:
				_decide()
		St.WALK:
			_face_target()
			_walk()
		St.FLAP:
			_tick_flap()
		St.LUNGE:
			_tick_lunge()
		St.SPIT:
			_tick_spit()
		St.HITSTUN, St.RECOIL, St.STAGGER, St.TUMBLE:
			stun_left -= 1
			if stun_left <= 0:
				_to_idle(int(D["idle_between_f"]) / 2)
		St.FREED:
			_freed_f += 1
			if _freed_f >= int(D["freed_remove_f"]):
				freed.emit()
				queue_free()
				return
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


func _apply_pushes() -> void:
	var dx := 0.0
	for p in _pushes:
		dx += float(p[0])
		p[1] = int(p[1]) - 1
	_pushes = _pushes.filter(func(p): return int(p[1]) > 0)
	if dx != 0.0:
		feet.x = clampf(feet.x + dx, _wall_lo(), _wall_hi())


func push(total_px: float, frames: int) -> void:
	_pushes.append([total_px / float(frames), frames])


func _face_target() -> void:
	var dx := inky_x() - feet.x
	if absf(dx) > 0.5:
		facing = 1 if dx > 0.0 else -1


func _to_idle(wait: int) -> void:
	state = St.IDLE
	state_f = 1
	idle_left = maxi(1, wait)
	hit_done = false


func _decide() -> void:
	_face_target()
	var d := distance()
	var L: Dictionary = D["lunge"]
	if variant == "spitter":
		var SP: Dictionary = D["spit"]
		if d >= float(SP["min_distance"]) and d <= float(SP["max_distance"]) and _token():
			_start_spit()
		else:
			state = St.WALK
			state_f = 1
		return
	if lunge_unlocked and d >= float(L["min_distance"]) and d <= float(L["max_distance"]) and _token():
		_start_lunge()
	elif d <= float(D["flap"]["max_distance"]) and _token():
		_start_flap()
	else:
		state = St.WALK
		state_f = 1


func _token() -> bool:
	hang_back = not (room == null or not room.has_method("take_token") or room.take_token(self))
	return not hang_back


func _release_token() -> void:
	if room != null and room.has_method("release_token"):
		room.release_token(self)


func _wall_lo() -> float:
	return room.wall_min + 8.0


func _wall_hi() -> float:
	return room.wall_max - 8.0


## Spitter: keeps 48-80 px away. Without the attack token: hangs back about 44 px away.
func _walk_keep(lo: float, hi: float) -> void:
	var d := distance()
	var v := float(D["walk_px_s"]) / 60.0
	if d < lo:
		var nx := clampf(feet.x - float(facing) * v, _wall_lo(), _wall_hi())
		if absf(nx - feet.x) < 0.01:
			_decide_cornered()
			return
		feet.x = nx
	elif d > hi:
		feet.x = clampf(feet.x + float(facing) * v, _wall_lo(), _wall_hi())
	elif state_f > 20:
		_decide()


func _decide_cornered() -> void:
	# backed into a wall: a spitter spits anyway (its page is released at any range then)
	if variant == "spitter" and state_f > 30 and _token():
		_start_spit()


func _walk() -> void:
	var d := distance()
	var L: Dictionary = D["lunge"]
	if variant == "spitter":
		var SP: Dictionary = D["spit"]
		_walk_keep(float(SP["min_distance"]), float(SP["max_distance"]))
		return
	if hang_back:
		if room.take_token(self):
			hang_back = false
			room.release_token(self)  # free again: _decide() takes it when an attack really starts
		else:
			var hb := float(D.get("hang_back_distance", 44))
			if d < hb - 2.0:
				feet.x = clampf(feet.x - float(facing) * float(D["walk_px_s"]) / 60.0, _wall_lo(), _wall_hi())
			elif d > hb + 10.0:
				feet.x = clampf(feet.x + float(facing) * float(D["walk_px_s"]) / 60.0, _wall_lo(), _wall_hi())
			return
	if lunge_unlocked and d >= float(L["min_distance"]) and d <= float(L["max_distance"]):
		_decide()
		return
	if d <= float(D["stop_distance"]):
		_decide()
		return
	feet.x = clampf(feet.x + float(facing) * float(D["walk_px_s"]) / 60.0, _wall_lo(), _wall_hi())


# --- attacks ---------------------------------------------------------------------------------------

func _start_flap() -> void:
	var F: Dictionary = D["flap"]
	assisted = false
	ring_f = int(F["ring_f"])
	if folded() and flaps_undeflected >= int(D["folded_assist_after_blocks"]):
		assisted = true
		ring_f *= int(D["folded_assist_ring_mult"])
		flaps_undeflected = 0
		assists += 1
	state = St.FLAP
	state_f = 1
	hit_done = false
	ring_started.emit("flap", ring_f)
	if events:
		events.ring_started.emit(self, "flap")


func _start_lunge() -> void:
	ring_f = int(D["lunge"]["ring_f"])
	assisted = false
	state = St.LUNGE
	state_f = 1
	hit_done = false
	lunge_stopped = false
	ring_started.emit("lunge", ring_f)
	if events:
		events.ring_started.emit(self, "lunge")


## Frames of wind-up before the first active frame. The ring closes on the contact frame: the Flap's
## contact is active frame 1, the Lunge's active frame 6, so the Lunge's ring starts 5 f before its
## first active frame ends... i.e. it runs during the first 5 active frames too.
func windup_f() -> int:
	if state == St.LUNGE:
		return ring_f - (int(D["lunge"]["contact_f"]) - 1)
	return ring_f


## Active frame number (1-based; <= 0 during the wind-up).
func active_f() -> int:
	return state_f - windup_f()


## Frame of the ring (1..ring_f while it shows; contact on ring_f + 1).
func ring_frame() -> int:
	if state != St.FLAP and state != St.LUNGE and state != St.SPIT:
		return 0
	return state_f if state_f <= ring_f else 0


func contact_frame_reached() -> bool:
	return state_f == ring_f + 1


func _tick_flap() -> void:
	var F: Dictionary = D["flap"]
	var a := active_f()
	if a > int(F["active_f"]) + int(F["recovery_f"]):
		_end_attack()


func _tick_lunge() -> void:
	var L: Dictionary = D["lunge"]
	var a := active_f()
	if a == 1:
		lunge_speed = (distance() - float(L["contact_distance"])) / float(L["contact_f"])
	if a >= 1 and not lunge_stopped:
		feet.x = clampf(feet.x + float(facing) * lunge_speed, _wall_lo(), _wall_hi())
		if a >= int(L["active_f"]):
			_stop_lunge()
	if lunge_stopped and active_f() - _stop_at >= int(L["recovery_f"]):
		_end_attack()


var _stop_at := 0


func _stop_lunge() -> void:
	if not lunge_stopped:
		lunge_stopped = true
		_stop_at = active_f()


func _start_spit() -> void:
	ring_f = int(D["spit"]["ring_f"])
	assisted = false
	state = St.SPIT
	state_f = 1
	hit_done = false
	spit_done = false
	ring_started.emit("spit", ring_f)
	if events:
		events.ring_started.emit(self, "spit")


## The mouth ring closes on the release; the page then carries its own ring (miniboss.md 4.1).
func _tick_spit() -> void:
	var SP: Dictionary = D["spit"]
	if state_f == ring_f + 1 and not spit_done:
		spit_done = true
		var shot := CombatShot.new()
		var y: Array = SP["y"]
		var speed := float(SP["page_speed"]) / 60.0
		shot.setup("page", Vector2(feet.x + facing * 8.0, feet.y - (float(y[0]) + float(y[1])) / 2.0),
				Vector2(speed * facing, 0), Vector2(7, 5),
				{"damage": int(SP["damage"]), "guard": int(SP["guard"]), "kind": "page"}, PAGE_TEX, 5, 2)
		shot.cfg = SP.get("reflected", {})
		room.add_shot(shot)
	if state_f > ring_f + int(SP["recovery_f"]):
		_end_attack()


func _end_attack() -> void:
	_stop_at = 0
	_release_token()
	if state == St.FLAP and folded() and assisted and assists >= int(D["folded_unfold_after_assists"]):
		_unfold()
		return
	_to_idle(int(D["idle_between_f"]))


func armoured() -> bool:
	if state == St.SPIT:
		return state_f <= ring_f
	if state == St.FLAP:
		return active_f() <= int(D["flap"]["active_f"])
	if state == St.LUNGE:
		return active_f() <= int(D["lunge"]["active_f"]) and not lunge_stopped
	return false


func attack_active() -> bool:
	if state == St.FLAP:
		var a := active_f()
		return a >= 1 and a <= int(D["flap"]["active_f"])
	if state == St.LUNGE:
		var a := active_f()
		return a >= 1 and a <= int(D["lunge"]["active_f"]) and not lunge_stopped
	return false


func attack_box() -> Rect2:
	if hit_done or freeze > 0 or not attack_active():
		return Rect2()
	var b: Array = D["flap"]["box"] if state == St.FLAP else D["lunge"]["box"]
	return CombatTuning.box(b, feet, facing)


func attack_info() -> Dictionary:
	var A: Dictionary = D["flap"] if state == St.FLAP else D["lunge"]
	return {"damage": int(A["damage"]), "guard": int(A["guard"]), "kind": "flap" if state == St.FLAP else "lunge"}


func hurtbox() -> Rect2:
	return CombatTuning.box(D["hurtbox"], feet, 1)


## Where the ring sits: the striking fold corner.
func ring_point() -> Vector2:
	var a: Array = D["ring_anchor"]
	return feet + Vector2(float(a[0]) * facing, float(a[1]))


## The attack touched Inky: what came of it ("deflect", "block", "guard_break", "hurt").
func on_attack_result(res: String) -> void:
	hit_done = true
	var lunge := state == St.LUNGE
	if lunge:
		_stop_lunge()  # stops on contact, blocked, deflected or hit
	match res:
		"deflect":
			deflect_contrib = true
			poise -= 1
			since_poise_dmg = 0
			if folded():
				_unfold()
			elif lunge:
				_stun(St.TUMBLE, int(D["tumble_f"]))
			elif poise <= 0:
				_stagger()
			else:
				_stun(St.RECOIL, int(D["recoil_f"]))
		_:
			if state == St.FLAP and folded():
				flaps_undeflected += 1


func _unfold() -> void:
	step_num = 3
	lunge_unlocked = true
	_stagger()


func _stagger() -> void:
	poise = int(D["poise"])
	deflect_contrib = false
	_stun(St.STAGGER, int(D["stagger_f"]))


func _stun(s: St, frames: int) -> void:
	_release_token()
	state = s
	state_f = 1
	stun_left = frames
	hit_done = true
	_stop_at = 0


## Inky's move hit it. Returns "bounce" (folded), "armour", "hit" or "freed".
func take_hit(info: Dictionary) -> String:
	if state == St.FREED:
		return "none"
	var dir := int(info["dir"])
	if folded() and state != St.STAGGER:
		flash = 2
		return "bounce"
	var w: String = info["weight"]
	flash_heavy = w != "light" and w != "throw"
	flash = 3 if flash_heavy else 2
	hp -= int(info["damage"])
	if hp <= 0:
		hp = 0
		_die()
		return "freed"
	if state == St.ASLEEP:
		step_num = 2  # it wakes and folds shut
		_to_idle(int(D["idle_between_f"]))
		return "hit"
	if armoured():
		return "armour"
	var EH: Dictionary = CombatTuning.section("enemy_hit")
	var kf := int(EH["knockback_f"])
	if w == "riposte":
		_stagger()
		push(float(EH["riposte"]["knockback_px"]) * dir, kf)
		return "hit"
	var p := int(info["poise"])
	since_poise_dmg = 0
	var capped := not deflect_contrib and now - last_light_stagger < int(D["light_stagger_cap_f"])
	poise = maxi(poise - p, 1) if capped else poise - p
	var push_px := float(info.get("push_px", 0))
	if poise <= 0:
		if not deflect_contrib:
			last_light_stagger = now
		_stagger()
		push(maxf(push_px, float(EH["heavy"]["knockback_px"])) * dir, kf)
		return "hit"
	var heavy := w == "heavy"
	var kb := float(EH["heavy" if heavy else "light"]["knockback_px"])
	if push_px > 0.0:
		kb = push_px
	push(kb * dir, kf)
	if state == St.STAGGER or state == St.TUMBLE or state == St.RECOIL:
		return "hit"  # already open: no hit-stun on top
	_stun(St.HITSTUN, int(EH["heavy" if heavy else "light"]["hitstun"]))
	return "hit"


func _die() -> void:
	_release_token()
	state = St.FREED
	state_f = 1
	_freed_f = 0
	hit_done = true
	if events:
		events.enemy_freed.emit(self)


# --- drawing ---------------------------------------------------------------------------------------

func anim_frame() -> Array:
	var key := "idle"
	var f := 0
	match state:
		St.ASLEEP:
			key = "asleep"
			f = (_anim_t / 30) % 2
		St.IDLE:
			key = "folded" if folded() else "idle"
			f = (_anim_t / 12) % 2
		St.WALK:
			key = "folded_hop" if folded() else "hop"
			f = (_anim_t / 6) % 4
		St.FLAP:
			var a := active_f()
			key = "folded_flap" if folded() else "flap"
			if a <= 0:
				f = 0 if state_f < ring_f / 2 else 1  # wind-up: the ear lifts
			elif a <= int(D["flap"]["active_f"]):
				f = 2  # strike
			else:
				f = 3 if a < int(D["flap"]["active_f"]) + 12 else 1
		St.LUNGE:
			var a := active_f()
			if a <= 0:
				key = "lunge_windup"
				f = 0 if state_f < 18 else 1
			elif not lunge_stopped:
				key = "lunge"
				f = 0
			else:
				key = "lunge_windup"
				f = 1
		St.SPIT:
			key = "spit" if _frames.has("spit") else "flap"
			f = (0 if state_f < ring_f / 2 else 1) if state_f <= ring_f else (2 if state_f <= ring_f + 6 else 3)
		St.HITSTUN:
			key = "hurt"
			f = 0
		St.RECOIL:
			key = "recoil" if _frames.has("recoil") else "hurt"
			f = 0 if state_f <= 12 else 1
		St.STAGGER:
			key = "stagger"
			f = (_anim_t / 8) % 2
		St.TUMBLE:
			key = "tumble"
			f = (_anim_t / 6) % 2
		St.FREED:
			key = "freed"
			# flat 4, 4 / smooth 4, 4 after the glint pops (the room draws the glint and stain).
			f = clampi((_freed_f - 6) / 4, 0, 3)
			if _freed_f > 22 and _frames.has("freed_drift"):
				key = "freed_drift"
				f = ((_freed_f - 22) / 8) % 4
	return [key, f]


func _sync() -> void:
	position = feet.round() * 3
	if _sprite == null:
		return
	var af := anim_frame()
	var info: Dictionary = _frames.get(af[0], _frames["idle"])
	var row := int(info["row"])
	var n := int(info["frames"])
	var f := mini(int(af[1]), n - 1)
	_sprite.flip_h = facing > 0  # the art faces left
	_sprite.show_frame(SHEETS.get(variant, SHEETS[""]), Rect2(f * _cell.x, row * _cell.y, _cell.x, _cell.y))
	_sprite.set_light(room.tint if room != null else Room.CHARACTER_TINT, 1.0, room != null and room.rim_top)
	var reduce: bool = room != null and room.reduce_flashes
	if flash > 0:
		_sprite.set_flash(2, 0.5 if reduce else 1.0)
	else:
		_sprite.set_flash(0)
	_shadow.visible = state != St.FREED or _freed_f < 14
	# Freed page drifts up 1 px every 4 f after it smooths out, then dithers away (room draws dither).
	if state == St.FREED and _freed_f > 22:
		var up := (_freed_f - 22) / 4
		_sprite.position.y = -up * 3
		_sprite.visible = up < 32 and not (up > 26 and (_freed_f / 2) % 2 == 0)
	else:
		_sprite.position.y = 0
		_sprite.visible = true
