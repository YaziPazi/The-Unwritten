class_name CombatBot
extends Node
## A scripted player for fight tests and tuning (not shipped: tests/ is excluded from exports). It plays
## the way the design asks a new player to: stop attacking when a red ring shows, block or deflect on the
## ring's close, crouch under high pages, jump floor waves, punish openings, otherwise walk in and attack.
## `skill` 0..1: the chance that a K press is timed inside the deflect window (else it is an early block);
## `miss` 0..1: the chance that it ignores a ring completely (gets hit).

var room: Node
var arena: CombatArena
var comp: CombatComponent
var inky: InkyHkm
var skill := 0.5
var miss := 0.0
var mash := false  # never defends, attacks all the time (the player the design says must not win)
var rng := RandomNumberGenerator.new()
var stats := {"deflect": 0, "block": 0, "hurt": 0, "guard_break": 0, "ticks": 0}

var _plan := {}  # ring key -> "deflect" / "block" / "miss"
var _holding := false
var _hold_until := 0
var _jumped_at := -999
var _last_tick := -1


func attach(p_room: Node) -> void:
	room = p_room
	arena = room.arena
	comp = arena.comp
	inky = arena.inky
	comp.use_real_input = false
	comp.log_csv = false
	arena.events.deflected.connect(func(_a, _f): stats["deflect"] += 1)
	arena.events.blocked.connect(func(_a, _f, _c): stats["block"] += 1)
	arena.events.inky_hurt.connect(func(_d): stats["hurt"] += 1)
	arena.events.guard_broken.connect(func(): stats["guard_break"] += 1)


func release_all() -> void:
	for a in ["move_left", "move_right", "move_down", "jump"]:
		Input.action_release(a)
	if comp != null:
		comp.sim_held.clear()


func _move(dir: int) -> void:
	if dir < 0:
		Input.action_press("move_left")
		Input.action_release("move_right")
	elif dir > 0:
		Input.action_press("move_right")
		Input.action_release("move_left")
	else:
		Input.action_release("move_left")
		Input.action_release("move_right")


func _physics_process(_delta: float) -> void:
	if arena == null or not is_instance_valid(arena) or arena.world_tick == _last_tick:
		return
	_last_tick = arena.world_tick
	stats["ticks"] += 1
	Input.action_release("move_down")
	Input.action_release("jump")
	if arena.input_blocked() or comp.down:
		_move(0)
		return
	# --- threats ---
	var want_block := false
	var press_block := false
	var crouch := false
	var jump := false
	var danger := false
	var flee := 0
	for e in arena.enemies:
		if not is_instance_valid(e) or e.is_freed():
			continue
		for r in e.ring_list():
			var left := int(r.get("left", 99))
			var d: float = absf(e.feet.x - inky.feet.x)
			var reach := 30.0 if e is DogEar else 104.0
			if e is DogEar and e.state == DogEar.St.LUNGE:
				reach = 80.0
			if e is DogEar and e.state == DogEar.St.SPIT:
				continue  # the page carries its own ring
			if e is Overdue and (e.state == Overdue.St.SPIT or e.state == Overdue.St.PULSE):
				continue
			if d > reach:
				continue
			danger = true
			if r.get("kind", "") == "slam" and comp.item.id == "nib" and left > 10:
				flee = -1 if e.feet.x > inky.feet.x else 1  # step back out of the Slam
			var k := "e%d:%d" % [e.get_instance_id(), e.now - e.state_f] + ("b" if e is Overdue and e.state_f > 35 else "")
			_decide(k)
			var lead := 3 if _plan[k] == "deflect" else 14
			if _plan[k] != "miss" and left <= lead:
				want_block = true
				if left == lead:
					press_block = true
				_face(e.feet.x)
	for s in arena.shots:
		if not is_instance_valid(s) or not s.alive or s.reflected:
			continue
		for r in s.ring_list(comp):
			var left := int(r.get("left", 99))
			var k := "s%d" % s.get_instance_id()
			_decide(k)
			if _plan[k] == "miss":
				continue
			if r.get("kind", "") == "wave":
				if left <= 9:
					jump = true
			elif r.get("high", false):
				if left <= 16:
					crouch = true
			else:
				var lead := 3 if _plan[k] == "deflect" else 12
				if left <= lead:
					want_block = true
					if left == lead:
						press_block = true
					_face(s.pos.x)
	if mash:
		want_block = false
		crouch = false
		jump = false
		danger = false
		flee = 0
	if jump and inky.on_floor() and not _holding:
		Input.action_press("jump")
		_move(0)
		return
	if crouch and not want_block:
		Input.action_press("move_down")
		_move(0)
		return
	if want_block:
		_move(0)
		if press_block or not _holding:
			comp.sim_press(&"block")
		comp.sim_held[&"block"] = true
		_holding = true
		_hold_until = arena.world_tick + 6
		return
	if _holding and arena.world_tick > _hold_until:
		_holding = false
		comp.sim_held[&"block"] = false
	# --- offence ---
	var target: Node2D = null
	var best := INF
	for e in arena.enemies:
		if is_instance_valid(e) and not e.is_freed():
			var d: float = absf(e.feet.x - inky.feet.x)
			if d < best:
				best = d
				target = e
	if target == null:
		_move(0)
		return
	if comp.opening_left > 0 and comp.free_or_blocking():
		_face(target.feet.x)
		comp.sim_press(&"counter" if comp.item.id == "nib" else &"attack")
		_move(0)
		return
	if flee != 0:
		_move(flee)
		return
	if danger:
		_move(0)
		return
	var dir := 1 if target.feet.x > inky.feet.x else -1
	var reach := 24.0 if comp.item.id == "nib" else 18.0
	if target is Overdue:
		# its snout is the nearest part: measure to the hurtbox edge, not the anchor
		var hb: Rect2 = target.hurtbox()
		best = maxf(0.0, maxf(hb.position.x - inky.feet.x, inky.feet.x - hb.end.x)) + 6.0
		if target.state == Overdue.St.HEAP:
			_move(dir)
			return
	var folded: bool = target is DogEar and target.folded() and target.state != DogEar.St.STAGGER
	if comp.item is ItemHardcover and best > 34.0 and best < 92.0 and comp.item.shield == ItemHardcover.Shield.HAND \
			and comp.item.cooldown == 0 and comp.state == CombatComponent.State.FREE and not folded:
		_face(target.feet.x)
		if (inky.facing == "right") == (dir > 0):
			comp.sim_press(&"counter")
			_move(0)
			return
	if best > reach:
		_move(dir)
		return
	if (inky.facing == "right") != (dir > 0):
		_move(dir)
		return
	_move(0)
	if folded:
		return  # only a deflect opens it
	if comp.state == CombatComponent.State.FREE or (comp.state == CombatComponent.State.ATTACK and comp.phase() == "recovery"):
		comp.sim_press(&"attack")


func _decide(k: String) -> void:
	if _plan.has(k):
		return
	var r := rng.randf()
	_plan[k] = "miss" if r < miss else ("deflect" if rng.randf() < skill else "block")


func _face(x: float) -> void:
	var want := "right" if x > inky.feet.x else "left"
	if inky.facing != want and comp.state == CombatComponent.State.FREE:
		inky.facing = want
