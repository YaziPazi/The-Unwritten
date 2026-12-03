class_name CombatComponent
extends Node
## Inky's side of combat (design v2, sections 2 and 5.2): J / K / L with an 8 f input buffer, block,
## deflect with the spam shrink, the visible opening, the ink meter and guard break, drops, hit-stun,
## i-frames, recoil and a per-entity hitstop freeze. All numbers come from data/combat_tuning.json.
##
## Frame model: the combat room calls poll_input() every physics tick and tick() once per world step
## (60 per second; fewer in slow motion), then InkyHkm.step(), then resolves hits. "Frame 1" of a move or
## of a K press is the tick it starts. While `freeze` > 0 (hitstop) every timer of Inky is held, the
## input buffer included, and he doesn't move; VFX and the HUD keep running.

enum State { FREE, ATTACK, BLOCK, RIPOSTE, THROW, HITSTUN, GUARD_BREAK }

const A_ATTACK := &"attack"
const A_BLOCK := &"block"
const A_COUNTER := &"counter"
const PRIORITY := [A_BLOCK, A_COUNTER, A_ATTACK]  # same-frame presses: K beats L beats J

var inky: InkyHkm
var room: Node  # the CombatArena
var events: CombatEvents
var item: CombatItem

var state := State.FREE
var state_f := 0  # frames in the current state; 1 on the tick it starts
var freeze := 0  # hitstop frames left

# Resources
var drops := 5
var ink := 100.0
var ink_since_spend := 999

# Attack in progress
var move_id := ""
var move: Dictionary = {}
var move_bonus := false  # started inside the opening (J x1.5 damage, x2 poise)
var hit_targets: Array = []
var string_last := ""  # "j1" / "j2" of the last thrust, for the J1 -> J2 string
var string_idle := 999  # frames since the last thrust ended

# Block / deflect
var k_f := 0  # frames since the K press that raised the current guard (1 = press tick)
var window := 8  # this press's deflect window after the spam shrink
var spam := 0  # 0 full, 1 = 60 %, 2 = 30 %
var since_k_press := 999
var press_hit_nothing := false
var guard_from_catch := false

# Opening after a deflect
var opening_left := 0
var grace_left := 0

# Being hit
var hitstun_left := 0
var iframes := 0
var white_out := 0  # real frames (VFX time) of the white-out flash
var since_hurt := 999

# Pushes applied by InkyHkm.step(): [px per frame, frames left]
var _pushes: Array = []

var refill_on_down := true  # test room / practice goose; real rooms set false and handle inky_down
var down := false  # no drops left: the room takes over (respawn)
var harmless := false  # practice goose: hits never cost a drop

# Input
var _buffer := {}  # action -> age in frames
var _pending := {}  # presses latched by poll_input() since the last tick
var sim_held := {}  # tests: action -> true
var use_real_input := true

# Debug readout / log
var last_result := ""
var last_detail := ""
var log_csv := true
var time_f := 0  # world ticks seen (not frozen-held), for the CSV

var T: Dictionary


func setup(p_inky: InkyHkm, p_room: Node, p_events: CombatEvents) -> void:
	inky = p_inky
	room = p_room
	events = p_events
	T = CombatTuning.section("inky")
	drops = int(T["drops"])
	ink = float(T["ink_max"])
	inky.combat = self


func set_item(id: String) -> void:
	if item != null:
		item.drop()
	match id:
		"hardcover":
			item = ItemHardcover.new()
		"nib":
			item = ItemNib.new()
		_:
			item = CombatItem.new()  # empty hands (the starter scene before a pick-up): J, K and L do nothing
			item.id = "none"
	item.setup(self)
	_enter(State.FREE)
	move_id = ""
	opening_left = 0
	grace_left = 0
	string_last = ""


## Reading lamp / respawn: full drops and ink, every state cleared.
func restore() -> void:
	drops = int(T["drops"])
	ink = float(T["ink_max"])
	down = false
	iframes = 0
	hitstun_left = 0
	freeze = 0
	_pushes.clear()
	_buffer.clear()
	_pending.clear()
	consume_opening()
	move_id = ""
	_enter(State.FREE)


func reload_tuning() -> void:
	T = CombatTuning.section("inky")
	if item != null:
		item.cfg = CombatTuning.item(item.id)


# --- input ---------------------------------------------------------------------------------------

## Tests: a press read on the next tick (like a real key press).
func sim_press(action: StringName) -> void:
	_pending[action] = true


func held(action: StringName) -> bool:
	if sim_held.get(action, false):
		return true
	return use_real_input and InputMap.has_action(action) and Input.is_action_pressed(action)


## Every physics tick, so a press is never lost when the world steps slower (slow motion).
func poll_input() -> void:
	if not use_real_input or room.input_blocked():
		return
	for a in PRIORITY:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			_pending[a] = true


# --- the tick ------------------------------------------------------------------------------------

## True while the arena holds Inky still (a scripted beat, or he is down).
func input_locked() -> bool:
	return room != null and (room.locked or not room.active)


func frozen() -> bool:
	return freeze > 0


func tick() -> void:
	for a in _pending:
		_buffer[a] = 0
		if a == A_BLOCK and since_hurt <= int(T["late_log_f"]) and state == State.HITSTUN:
			_log("LATE", since_hurt)
	_pending.clear()
	if white_out > 0:
		white_out -= 1  # VFX time: runs during hitstop too
	if freeze > 0:
		freeze -= 1
		return
	time_f += 1
	state_f += 1
	since_k_press += 1
	since_hurt += 1
	if state != State.ATTACK and state != State.RIPOSTE:
		string_idle += 1
		if string_idle > int(T["string_reset_f"]):
			string_last = ""
	if since_k_press > int(T["spam_reset_f"]) and spam != 0:
		spam = 0
	_tick_opening()
	if iframes > 0:
		iframes -= 1
	_tick_state()
	if item != null:
		item.tick()
	_try_buffered()
	_tick_ink()


func _tick_opening() -> void:
	if opening_left > 0:
		opening_left -= 1
		if opening_left == 0:
			grace_left = int(T["opening_l_grace_f"])
			events.opening_ended.emit()
	elif grace_left > 0:
		grace_left -= 1


func _tick_state() -> void:
	match state:
		State.ATTACK, State.RIPOSTE:
			var total := int(move["startup"]) + int(move["active"]) + int(move["recovery"])
			_step_forward()
			if state_f > total:
				_end_move()
		State.THROW:
			item.tick_throw_state(state_f)
		State.BLOCK:
			if state_f > 1:
				k_f += 1
			# Guard holds while K is held, and at least for this press's deflect window (a quick tap
			# still gets its window).
			if not held(A_BLOCK) and k_f >= window:
				_enter(State.FREE)
		State.HITSTUN:
			hitstun_left -= 1
			if hitstun_left <= 0:
				_enter(State.FREE)
		State.GUARD_BREAK:
			if state_f > int(T["guard_break_stagger_f"]):
				ink = float(T["guard_break_refill"])
				_enter(State.FREE)


func _step_forward() -> void:
	var px := int(move.get("step_px", 0))
	if px <= 0 or not inky.on_floor():
		return
	var s := int(move["startup"])
	# The step happens over the last `px` startup frames, 1 px each.
	if state_f > s - px and state_f <= s:
		push(facing_sign(), 1)


func _end_move() -> void:
	if move_id == "j1" or move_id == "j2":
		string_last = move_id
		string_idle = 0
	_enter(State.FREE)
	move_id = ""


func _try_buffered() -> void:
	var limit := int(T["buffer_f"])
	for a in PRIORITY:
		if not _buffer.has(a):
			continue
		if _start_action(a):
			_buffer.erase(a)
			# One action per tick: whatever else is buffered waits (and ages).
			for b in _buffer.keys():
				_age(b, limit)
			return
	for b in _buffer.keys():
		_age(b, limit)


func _age(a: StringName, limit: int) -> void:
	_buffer[a] = int(_buffer[a]) + 1
	if int(_buffer[a]) > limit:
		_buffer.erase(a)


func _start_action(a: StringName) -> bool:
	if item.id == "none":
		return true  # the press is used up
	match a:
		A_BLOCK:
			if item.k_press():
				return true  # the item used K (Hardcover recall)
			if _can_block():
				_start_block()
				return true
		A_COUNTER:
			return item.l_press()
		A_ATTACK:
			return item.j_press()
	return false


func _can_block() -> bool:
	if not inky.on_floor():
		return false
	match state:
		State.FREE:
			return true
		State.ATTACK:
			return phase() == "recovery" and recovery_f() >= int(T["block_cancel_from_recovery_f"])
		State.THROW:
			return item.throw_recovering(state_f)
	return false


func _start_block() -> void:
	if since_k_press > int(T["spam_reset_f"]):
		spam = 0
	elif press_hit_nothing:
		spam = mini(spam + 1, 2)
	var steps: Array = T["spam_steps"]
	window = maxi(1, roundi(float(item.cfg["deflect_window_f"]) * float(steps[spam])))
	since_k_press = 0
	press_hit_nothing = true
	k_f = 1
	move_id = ""
	_enter(State.BLOCK)


## Guard up straight away (Hardcover caught while K is held): a fresh window, not a spam press.
func raise_guard_now() -> void:
	var steps: Array = T["spam_steps"]
	window = maxi(1, roundi(float(item.cfg["deflect_window_f"]) * float(steps[spam])))
	k_f = 1
	press_hit_nothing = false
	_enter(State.BLOCK)


func _enter(s: State) -> void:
	state = s
	state_f = 1


## Starts a move from the item's table: J1, J2, bash, riposte.
func start_move(id: String, s := State.ATTACK) -> void:
	move_id = id
	move = item.cfg["moves"][id]
	move_bonus = opening_left > 0 and s == State.ATTACK
	hit_targets.clear()
	_enter(s)
	events.move_started.emit(id)


func start_throw() -> void:
	move_id = "throw"
	move = item.cfg["moves"]["throw"]
	hit_targets.clear()
	_enter(State.THROW)
	events.shield_event.emit("throw")


func phase() -> String:
	if state != State.ATTACK and state != State.RIPOSTE:
		return ""
	var s := int(move["startup"])
	var a := int(move["active"])
	if state_f <= s:
		return "startup"
	if state_f <= s + a:
		return "active"
	return "recovery"


func recovery_f() -> int:
	return state_f - int(move["startup"]) - int(move["active"])


func free_or_blocking() -> bool:
	return state == State.FREE or state == State.BLOCK


## L counts as a counter inside the opening and for 6 f after it.
func l_counts() -> bool:
	return opening_left > 0 or grace_left > 0


func consume_opening() -> void:
	var was := opening_left > 0
	opening_left = 0
	grace_left = 0
	if was:
		events.opening_ended.emit()


func _tick_ink() -> void:
	ink_since_spend += 1
	var mx := float(T["ink_max"])
	if ink_since_spend >= int(T["ink_regen_delay_f"]) and ink < mx and state != State.GUARD_BREAK:
		var per_s := float(T["ink_regen_held_per_s"]) if state == State.BLOCK else float(T["ink_regen_per_s"])
		ink = minf(mx, ink + per_s / 60.0)


# --- boxes ---------------------------------------------------------------------------------------

func facing_sign() -> int:
	return -1 if inky.facing == "left" else 1


func hurtbox() -> Rect2:
	var b: Array = T["hurtbox_crouch"] if inky.crouching else T["hurtbox"]
	return CombatTuning.box(b, inky.feet, 1)


## The hitbox of the move in its active frames (Rect2() when there is none this tick).
func attack_box() -> Rect2:
	if freeze > 0 or phase() != "active":
		return Rect2()
	return CombatTuning.box(move["box"], inky.feet, facing_sign())


## For the debug overlay: a cream box in front while the guard is up.
func guard_box() -> Rect2:
	if state != State.BLOCK:
		return Rect2()
	return CombatTuning.box([3, -22, 4, 22] if not inky.crouching else [3, -15, 4, 15], inky.feet, facing_sign())


func attack_info() -> Dictionary:
	var weight: String = move.get("weight", "light")
	var dmg := float(move["damage"])
	var poise := int(move["poise"])
	if move_bonus and state == State.ATTACK:
		var ob: Dictionary = CombatTuning.section("opening_bonus")
		dmg *= float(ob["damage"])
		poise *= int(ob["poise"])
		weight = "heavy"
	return {"damage": int(round(dmg)), "poise": poise, "weight": weight, "dir": facing_sign(),
			"push_px": int(move.get("push_px", 0)), "move": move_id, "bonus": move_bonus}


# --- results of hits -----------------------------------------------------------------------------

## Inky's move connected. Returns the hitstop both fighters take.
func on_hit_confirmed(result: String, info: Dictionary) -> int:
	var hs := 0
	match result:
		"bounce":
			push(-facing_sign() * float(T["folded_bounce_px"]) / 4.0, 4)
			hs = CombatTuning.hitstop("folded_tick")
		"freed", "hit", "armour":
			var w: String = info["weight"]
			hs = CombatTuning.hitstop("riposte" if w == "riposte" else ("heavy" if w == "heavy" else "light"))
			var rp := int(item.cfg["recoil_px"])
			if rp > 0:
				push(-facing_sign(), rp)
	return hs


## An enemy attack box touched Inky's hurtbox. Returns "miss" (i-frames), "deflect", "block",
## "guard_break" or "hurt", and applies Inky's side of it (the room applies the hitstop).
func receive_attack(attacker: Node2D, info: Dictionary) -> String:
	if iframes > 0 and state != State.BLOCK:
		return "miss"
	var dx: float = attacker.feet.x - inky.feet.x
	var front := dx == 0.0 or signf(dx) == float(facing_sign())
	if state == State.BLOCK and front:
		press_hit_nothing = false
		if k_f <= window:
			_deflect(attacker)
			return "deflect"
		var cost := int(ceil(float(info["guard"]) * float(item.cfg["guard_mult"])))
		if float(cost) > ink:
			ink = 0.0
			ink_since_spend = 0
			_enter(State.GUARD_BREAK)
			freeze = CombatTuning.hitstop("block")
			last_result = "GUARD BREAK"
			last_detail = "cost %d > ink" % cost
			_log("GUARD_BREAK", k_f - window)
			events.guard_broken.emit()
			return "guard_break"
		ink -= cost
		ink_since_spend = 0
		freeze = CombatTuning.hitstop("block")
		push(-facing_sign(), int(T["block_skid_px"]))
		last_result = "BLOCK"
		last_detail = "EARLY %d (pressed %d f before), -%d ink" % [k_f - window, k_f - 1, cost]
		_log("BLOCK_EARLY", k_f - window)
		events.blocked.emit(attacker, k_f, cost)
		return "block"
	if iframes > 0:
		return "miss"
	_hurt(attacker, info)
	return "hurt"


func _deflect(attacker: Node2D) -> void:
	freeze = CombatTuning.hitstop("deflect")
	ink = minf(float(T["ink_max"]), ink + float(item.cfg["deflect_refund"]))
	spam = 0
	opening_left = int(T["opening_f"])
	grace_left = 0
	last_result = "DEFLECT"
	last_detail = "frame %d of %d" % [k_f, window]
	_log("DEFLECT", k_f)
	events.deflected.emit(attacker, k_f)
	events.opening_started.emit()


func _hurt(attacker: Node2D, info: Dictionary) -> void:
	drops = maxi(0, drops - (0 if harmless else int(info["damage"])))
	freeze = CombatTuning.hitstop("inky_hit")
	white_out = 2
	hitstun_left = int(T["hitstun_f"])
	iframes = int(T["iframes_f"])  # counted after the hitstop (timers are frozen during it)
	since_hurt = 0
	move_id = ""
	consume_opening()
	_enter(State.HITSTUN)
	var away := -1.0 if attacker.feet.x > inky.feet.x else 1.0
	push(away * float(T["knockback_px"]) / float(T["knockback_f"]), int(T["knockback_f"]))
	last_result = "HURT"
	last_detail = "drops %d" % drops
	events.inky_hurt.emit(drops)
	if drops <= 0:
		if refill_on_down:
			drops = int(T["drops"])  # test room and practice: no death, the drops refill
			last_detail = "drops refilled"
		else:
			down = true
			events.inky_down.emit()


# --- what InkyHkm asks ---------------------------------------------------------------------------

func push(px_per_frame: float, frames: int) -> void:
	_pushes.append([px_per_frame, frames])


func take_push() -> float:
	var dx := 0.0
	for p in _pushes:
		dx += float(p[0])
		p[1] = int(p[1]) - 1
	_pushes = _pushes.filter(func(p): return int(p[1]) > 0)
	return dx


func walk_speed(base: float, on_floor: bool) -> float:
	match state:
		State.FREE:
			return base
		State.BLOCK:
			return float(item.cfg["block_walk_px_s"])
		State.ATTACK, State.RIPOSTE, State.THROW:
			return 0.0 if on_floor else base  # grounded attacks root him; air attacks keep momentum
	return 0.0


func can_jump() -> bool:
	return state == State.FREE and not held(A_BLOCK)


func can_crouch() -> bool:
	return state == State.FREE or state == State.BLOCK


func facing_locked() -> bool:
	return state != State.FREE


## [anim, frame] of the HKM sheet to hold (empty: normal locomotion).
func pose() -> Array:
	return item.pose() if item != null else []


func sync_visuals() -> void:
	if room != null and room.has_method("sync_inky_visuals"):
		room.sync_inky_visuals()


func state_name() -> String:
	return State.keys()[state]


func ink_frac() -> float:
	return ink / float(T["ink_max"])


# --- CSV log of every defence (design 5.4) -------------------------------------------------------

func _log(result: String, frames: int) -> void:
	if not log_csv:
		return
	var path := "user://combat_defence_log.csv"
	var new_file := not FileAccess.file_exists(path)
	var f := FileAccess.open(path, FileAccess.READ_WRITE if not new_file else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	if new_file:
		f.store_line("time_s,item,result,frames")
	f.store_line("%.3f,%s,%s,%d" % [time_f / 60.0, item.id if item else "", result, frames])
