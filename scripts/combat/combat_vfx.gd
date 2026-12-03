class_name CombatVfx
extends Node
## Wires the VFX artist's sheets (art/combat/vfx/, status/vfx.md) to the fight: it watches Inky's
## CombatComponent, the thrown cover, the enemies and the shots once per world step (after the fight has
## stepped) and spawns one-shot effects on the frame an event happens, and looping effects (shine, drip,
## whirl, streak, trails, glows, stagger marks) for as long as their state lasts. Effects that were
## already called by the fight code (hits, defence, the Slam) are swapped to the new sheets by
## CombatFx.REPLACE or placed there. All of it is room pixels, so it follows the room's camera scale.

var arena: CombatArena
var fx: CombatFx

var _move_seen := ""  # the move whose active-frame effect has been spawned
var _prev_phase := ""
var _opening := false
var _shine: Sprite2D
var _drip_t := 0
var _whirl: Sprite2D
var _whirl_back := false
var _squig: Sprite2D
var _loops := {}  # key -> Sprite2D (per enemy / shot)
var _seen_shots := {}
var _enemy_state := {}  # enemy instance id -> [state, state_f, phase]


func setup(p_arena: CombatArena) -> void:
	arena = p_arena
	fx = arena.fx
	arena.events.inky_hurt.connect(_on_hurt)
	arena.events.enemy_freed.connect(_on_freed)


func tick() -> void:
	_tick_inky()
	_tick_cover()
	for e in arena.enemies:
		if is_instance_valid(e):
			if e is DogEar:
				_tick_dog(e)
			elif e is Overdue:
				_tick_penance(e)
	_tick_shots()
	_sweep()


# --- Inky -----------------------------------------------------------------------------------------

func _tick_inky() -> void:
	var comp := arena.comp
	var f := comp.facing_sign()
	var hand := arena.visuals.hand_world()
	# the Nib's stroke on its first active frame (hit or whiff)
	var ph := comp.phase()
	if ph == "active" and (_prev_phase != "active" or comp.move_id != _move_seen) and comp.item is ItemNib:
		var n: String = {"j1": "nib_thrust_j1", "j2": "nib_thrust_j2", "riposte": "nib_riposte_stroke"}.get(comp.move_id, "")
		if n != "" and fx.has(n):
			fx.spawn(n, hand, f)
	_prev_phase = ph
	_move_seen = comp.move_id if ph == "active" else ""
	# an opening: a twinkle at the item tip as it starts, the Nib shines while it lasts
	var open := comp.opening_left > 0
	if open and not _opening:
		fx.spawn("punish_twinkle", hand + Vector2(4 * f, -2), f)
	_opening = open
	if open and comp.item is ItemNib:
		if not fx.alive(_shine):
			_shine = fx.spawn_loop("punish_shine_nib", hand, f)
		else:
			fx.move(_shine, hand, f)
	elif fx.alive(_shine):
		fx.stop(_shine)
	# low ink: a drip from him every 1.2 s at the last drop (with the low-drop pulse)
	if comp.drops == 1 and not comp.down:
		_drip_t += 1
		if _drip_t % 72 == 1:
			fx.spawn("low_ink_drip", arena.inky.feet + Vector2(-2 * f, -15), 1)
	else:
		_drip_t = 0
	# guard broken: the squiggles over his head while he reels
	if comp.state == CombatComponent.State.GUARD_BREAK:
		var at := arena.inky.feet + Vector2(0, -34)
		if not fx.alive(_squig):
			_squig = fx.spawn_loop("stagger_squiggles", at, 1)
		else:
			fx.move(_squig, at)
	elif fx.alive(_squig):
		fx.stop(_squig)


func _on_hurt(_left: int) -> void:
	fx.spawn("drop_lost_burst", arena.inky.feet + Vector2(0, -36), 1)


## The thrown cover: a whirl under it going out, the other whirl coming back.
func _tick_cover() -> void:
	var item = arena.comp.item
	if not (item is ItemHardcover) or item.shield == ItemHardcover.Shield.HAND:
		if fx.alive(_whirl):
			fx.stop(_whirl)
		return
	var back: bool = item.shield == ItemHardcover.Shield.BACK
	var at: Vector2 = item.shield_pos + Vector2(0, -2)
	if fx.alive(_whirl) and back != _whirl_back:
		fx.stop(_whirl)
	if not fx.alive(_whirl):
		_whirl = fx.spawn_loop("cover_whirl_back" if back else "cover_whirl_out", at, int(item.shield_dir))
		_whirl_back = back
	else:
		fx.move(_whirl, at)


## The cover turned: a spark when it was a wall that turned it (not the end of its range).
func wall_hit(p: Vector2, dir: int) -> void:
	if p.x <= arena.wall_min + 7.0 or p.x >= arena.wall_max - 7.0:
		fx.spawn("wall_spark", p + Vector2(4 * dir, 0), dir)


# --- Dog-Ears ---------------------------------------------------------------------------------------

func _tick_dog(d: DogEar) -> void:
	var id := d.get_instance_id()
	if d.frozen():
		return
	# the Flap: a gust off the fold on its first active frame
	if d.state == DogEar.St.FLAP and d.active_f() == 1:
		fx.spawn("dog_flap_gust", d.ring_point(), d.facing)
	# the Lunge: a streak behind it while the lunge is live
	var key := "lunge%d" % id
	if d.state == DogEar.St.LUNGE and d.attack_box().has_area():
		var at := d.feet + Vector2(0, -8)
		if not fx.alive(_loops.get(key)):
			_loops[key] = fx.spawn_loop("dog_lunge_streak", at, d.facing)
		else:
			fx.move(_loops[key], at, d.facing)
	elif fx.alive(_loops.get(key)):
		fx.stop(_loops[key])
		_loops.erase(key)


func _on_freed(e: Node) -> void:
	if e is DogEar:
		fx.spawn("dog_death_burst", e.feet + Vector2(0, -9), 1, 6)


# --- Penance ----------------------------------------------------------------------------------------

func _tick_penance(o: Overdue) -> void:
	var id := o.get_instance_id()
	var prev: Array = _enemy_state.get(id, [-1, 0, 1])
	_enemy_state[id] = [o.state, o.state_f, o.phase]
	var fresh: bool = prev[0] != o.state or o.state_f < int(prev[1]) or o.state_f != int(prev[1])
	if o.frozen() or not fresh:
		_penance_loops(o)
		return
	var D: Dictionary = o.D
	var front := float(D["front_edge"])
	match o.state:
		Overdue.St.SWIPE:
			var S: Dictionary = D["swipe"]
			var first := int(S["ring_f"]) + 1
			var second := o._swipe2_start() + int(S["ring2_f"])
			if o.state_f == first or (o.phase == 2 and o.state_f == second):
				fx.spawn("pen_swipe_arc", Vector2(o.feet.x + o.facing * (front - 10.0), o.feet.y - 26.0), o.facing)
		Overdue.St.SPIT:
			pass  # the muzzle flash goes with each page (see _tick_shots)
		Overdue.St.PULSE:
			if o.state_f == int(D["pulse"]["ring_f"]) + 1:
				fx.spawn("shard_pulse_origin", Vector2(o.point("splinter", Vector2(14, -44)).x, o.feet.y), o.facing)
		Overdue.St.PHASE:
			if o.state_f == 16:  # phase_change frame 1 (4 images over 60 f)
				fx.spawn("pen_phase2_burst", o.point("splinter", o.shard_point() - o.feet), o.facing, 6)
		Overdue.St.DEFEAT:
			if o.anim_frame() == ["defeat", 2] and not _loops.has("defeat_dust%d" % id):
				_loops["defeat_dust%d" % id] = null
				fx.spawn("pen_defeat_dust", o.feet, o.facing)
	_penance_loops(o)


func _penance_loops(o: Overdue) -> void:
	var id := o.get_instance_id()
	# phase 2: the splinter's glints, on top of the additive glow
	var gk := "glow%d" % id
	if o.phase == 2 and not o.is_freed() and o.state != Overdue.St.PHASE:
		var at := o.point("splinter", o.shard_point() - o.feet)
		if not fx.alive(_loops.get(gk)):
			_loops[gk] = fx.spawn_loop("splinter_glow", at, o.facing)
		else:
			fx.move(_loops[gk], at, o.facing)
	elif fx.alive(_loops.get(gk)):
		fx.stop(_loops[gk])
	# staggered / tumbled: the letters spin over its head
	var sk := "letters%d" % id
	if o.state == Overdue.St.STAGGER or o.state == Overdue.St.TUMBLE:
		var at := o.point("head", Vector2(-40, -60)) + Vector2(0, -18)
		if not fx.alive(_loops.get(sk)):
			_loops[sk] = fx.spawn_loop("pen_stagger_letters", at, 1)
		else:
			fx.move(_loops[sk], at)
	elif fx.alive(_loops.get(sk)):
		fx.stop(_loops[sk])


## The Slam's contact (called by Overdue on slam_slam frame 1): the impact, the dust ring along the floor
## and the book chunks, at the floor under the head-book.
func slam(o: Overdue, impact: Vector2) -> void:
	fx.spawn("pen_slam_impact", impact, o.facing, 4)
	fx.spawn("pen_dust_ring", impact, o.facing)
	var tex: Texture2D = load(CombatFx.DIR + "pen_debris.png")
	for i in 6:
		var a := (float(i) + 0.5) / 6.0
		fx.bit(tex, Vector2(8, 8), (i * 3) % 8, impact + Vector2((a - 0.5) * 30.0, -6),
				Vector2((a * 2.0 - 1.0) * 1.6, -1.4 - 1.2 * absf(sin(a * 9.1))), 36 + (i % 3) * 6)


# --- shots ------------------------------------------------------------------------------------------

func _tick_shots() -> void:
	for s in arena.shots:
		if not is_instance_valid(s) or not s.alive:
			continue
		var id: int = s.get_instance_id()
		if not _seen_shots.has(id):
			_seen_shots[id] = true
			if s.kind == "page":
				_muzzle(s)
		if s.kind == "page":
			var key := "trail%d" % id
			var name := "page_trail_reflected" if s.reflected else "page_trail"
			var dir := 1 if s.vel.x >= 0.0 else -1
			var at: Vector2 = s.pos
			var t = _loops.get(key)
			if fx.alive(t) and t.get_meta("fx", "") != name:
				fx.stop(t)
			if not fx.alive(_loops.get(key)):
				_loops[key] = fx.spawn_loop(name, at, dir)
				_loops[key].set_meta("fx", name)
			else:
				fx.move(_loops[key], at, dir)


## A page just left a mouth: Penance's muzzle flash, or the Spitter's puff.
func _muzzle(s: Node) -> void:
	var best: Node = null
	var bd := 1e9
	for e in arena.enemies:
		if not is_instance_valid(e):
			continue
		var d: float = absf(e.feet.x - s.pos.x)
		if d < bd:
			bd = d
			best = e
	if best is Overdue:
		fx.spawn("pen_spit_muzzle", best.point("mouth", Vector2(-56, -40)), best.facing)
	elif best is DogEar:
		fx.spawn("spit_puff", s.pos - Vector2(4 * best.facing, 0), best.facing)


## Loops whose owner is gone are stopped.
func _sweep() -> void:
	for k in _loops.keys():
		var t = _loops[k]
		if t == null:
			continue
		if not fx.alive(t):
			_loops.erase(k)
			continue
		if str(k).begins_with("trail"):
			var sid := int(str(k).substr(5))
			var live := false
			for s in arena.shots:
				if is_instance_valid(s) and s.alive and s.get_instance_id() == sid:
					live = true
			if not live:
				fx.stop(t)
				_loops.erase(k)
