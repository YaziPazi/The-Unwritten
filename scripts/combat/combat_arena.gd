class_name CombatArena
extends Node2D
## The fight itself, as a child of any HkmRoom (the test room, the region rooms, the boss arena and the
## starter-choice scene in the library). It owns Inky's CombatComponent, the enemies, the projectiles,
## the VFX, the HUD, the telegraph rings, hitstop and the screen shake, and steps the fight in a fixed
## order once per world step: Inky's combat tick, Inky's movement, the enemies, the thrown cover, the
## projectiles, body contact, hit checks (Rect2 overlaps on the same tick a box turns on), VFX, shake.
##
## Enemies are duck-typed Node2Ds (DogEar, Overdue, PracticeGoose): feet, facing, freeze, tick(), frozen(),
## attack_box(), attack_info(), on_attack_result(res), hurtbox(), take_hit(info), ring_point(),
## ring_list(), is_freed(), body() and the signal `freed`.

signal cleared  # every enemy that counts is freed
signal inky_down

const S := 3

var host: HkmRoom
var inky: InkyHkm
var floor_y := 140.0
var wall_min := 4.0
var wall_max := 209.0
var events: CombatEvents
var comp: CombatComponent
var fx: CombatFx
var vfx: CombatVfx  # wires the VFX sheets to the fight's events (art/combat/vfx, status/vfx.md)
var visuals: InkyCombatVisuals
var enemies: Array = []
var shots: Array = []
var hud: CombatHud
var debug: Node

var auto_step := true  # tests turn this off and call step_world() themselves
var active := true  # false: nothing steps (cutscene beats); Inky stands still
var locked := false  # true: the fight steps but Inky's input is ignored (boss intro)
var slow_mo := false
var show_boxes := false
var reduce_flashes := false
var screen_shake := true
var world_tick := 0
var tint := Room.CHARACTER_TINT  # the room's light on fighters and items (cool in moonlit rooms)
var rim_top := false
var token_owner: Node = null  # only one enemy may be in its ring at a time (design miniboss 11, F2)
var use_token := false
var reserve := 0  # enemies still to come (a room's second wave): the room is not clear while > 0

var _slow_acc := 0.0
var _slowmo_left := 0  # real frames of the short slow motion (perfect deflect, final blow)
var _slowmo_rate := 0.5
var _shake_dir := 1
var _shake_vertical := false
var _pips: Node2D
var _shake: Array = []
var _shake_i := 0
var _shake_f := 0
var _shake_off := 0
var _ring_pool: Array = []
var _ring_tex := {}
var _shield_sprite: LitSprite
var _cover_tex: Array = []
var _glyph_j: InputHint
var _glyph_k: InputHint
var _glyph_l: InputHint
var _sleep_z := 0
var _barks: Array = []  # {text, node, pos, left, color}
var _text: Node2D
var _was_clear := true


## Call once, after the room has added Inky. `item_id`: "nib" / "hardcover" ("" = unarmed).
func setup(p_host: HkmRoom, item_id: String, p_floor_y: float, p_wall_min: float, p_wall_max: float, with_hud := true) -> void:
	host = p_host
	inky = host.inky
	floor_y = p_floor_y
	wall_min = p_wall_min
	wall_max = p_wall_max
	_read_settings()
	events = CombatEvents.new()
	events.name = "CombatEvents"
	add_child(events)
	inky.external_step = true
	comp = CombatComponent.new()
	comp.name = "CombatComponent"
	add_child(comp)
	comp.setup(inky, self, events)
	visuals = InkyCombatVisuals.new()
	visuals.inky = inky
	visuals.comp = comp
	visuals.reduce_flashes = reduce_flashes
	inky.add_child(visuals)
	comp.set_item(item_id)
	fx = CombatFx.new()
	fx.reduce_flashes = reduce_flashes
	add_child(fx)
	vfx = CombatVfx.new()
	add_child(vfx)
	vfx.setup(self)
	for n in ["ring_single", "ring_double"]:
		_ring_tex[n] = load("res://art/combat/vfx/%s.png" % n)
	for n in ["cover_face", "cover_34", "cover_edge", "cover_back"]:
		_cover_tex.append(load("res://art/combat/items/%s.png" % n))
	_shield_sprite = LitSprite.new()
	_shield_sprite.visible = false
	_shield_sprite.z_index = 5
	add_child(_shield_sprite)
	_make_glyphs()
	_text = _TextDraw.new()
	_text.arena = self
	add_child(_text)
	_pips = _PipDraw.new()
	_pips.arena = self
	add_child(_pips)
	if with_hud:
		hud = CombatHud.new()
		hud.room = self
		add_child(hud)
	events.ring_started.connect(_on_ring_event)
	events.inky_down.connect(func(): inky_down.emit())


func add_debug() -> void:
	debug = CombatDebug.new()
	debug.room = self
	add_child(debug)


## Ends combat in this room (the starter scene): Inky goes back to his normal self-stepped movement.
func detach() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	clear_shots()
	if comp.item != null:
		comp.item.drop()
	inky.combat = null
	inky.external_step = false
	for g in [_glyph_j, _glyph_k, _glyph_l]:
		if is_instance_valid(g):
			g.queue_free()  # no J / K / L hint may stay over him once the practice is over
	if is_instance_valid(visuals):
		visuals.queue_free()
	var sprite: LitSprite = inky._sprite
	if sprite:
		sprite.set_flash(0)
	queue_free()


func _read_settings() -> void:
	var st := get_node_or_null("/root/Settings")
	if st == null:
		return
	if "screen_shake" in st:
		screen_shake = bool(st.screen_shake)
	elif "values" in st and st.values is Dictionary:
		var v: Dictionary = st.values
		for sec in v:
			if v[sec] is Dictionary:
				if v[sec].has("screen_shake"):
					screen_shake = bool(v[sec]["screen_shake"])
				if v[sec].has("reduce_flashes"):
					reduce_flashes = bool(v[sec]["reduce_flashes"])
	if "reduce_flashes" in st:
		reduce_flashes = bool(st.reduce_flashes)


func _make_glyphs() -> void:
	var hd: Dictionary = CombatTuning.section("dog_ear")
	_glyph_j = _glyph(&"attack", float(hd["j_glyph_delay_s"]))
	_glyph_k = _glyph(&"block", 0.0)
	_glyph_l = _glyph(&"counter", 0.0)


func _glyph(action: StringName, delay: float) -> InputHint:
	var g := InputHint.new()
	g.actions = [action]
	g.delay = delay
	g.armed = false
	g.position = Vector2(0, -36 * S)
	inky.add_child(g)
	return g


## A short slow motion (stepped: the world simply steps on fewer frames), for the beats worth savouring.
func slowmo(real_frames: int, rate := 0.5) -> void:
	_slowmo_left = maxi(_slowmo_left, real_frames)
	_slowmo_rate = rate
	_slow_acc = 0.0


## The J glyph above Inky after 3 s without an attack (teaching step 1).
func arm_glyph(which: String) -> void:
	match which:
		"j": _glyph_j.arm()
		"k":
			_glyph_k.used = false
			_glyph_k.arm()
		"l":
			_glyph_l.used = false
			_glyph_l.arm()


func input_blocked() -> bool:
	return host.input_blocked() or not active or locked


# --- enemies ---------------------------------------------------------------------------------------

func add_enemy(e: Node2D) -> void:
	add_child(e)
	enemies.append(e)
	_was_clear = false
	if e.has_signal("ring_started"):
		e.ring_started.connect(_on_enemy_ring.bind(e))
	if e.has_signal("freed"):
		e.freed.connect(_on_enemy_gone.bind(e))


func remove_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	token_owner = null


func spawn_dog_ear(step := 2, x := -1.0, variant := "") -> DogEar:
	var d := DogEar.new()
	d.variant = variant
	var sx: float = float(CombatTuning.section("dog_ear")["spawn_x"]) if x < 0.0 else x
	d.setup(self, events, comp, sx, floor_y, step)
	add_enemy(d)
	return d


func _on_enemy_gone(e: Node) -> void:
	enemies.erase(e)
	release_token(e)


## Enemies still to beat (freed ones that are only playing out their exit don't count).
func living() -> int:
	var n := 0
	for e in enemies:
		if is_instance_valid(e) and not e.is_freed() and (not e.has_method("counts") or e.counts()):
			n += 1
	return n + reserve


func take_token(e: Node) -> bool:
	if not use_token:
		return true
	if token_owner == null or not is_instance_valid(token_owner) or token_owner == e or token_owner.is_freed():
		token_owner = e
		return true
	return false


func release_token(e: Node) -> void:
	if token_owner == e:
		token_owner = null


func add_shot(s: CombatShot) -> void:
	s.arena = self
	add_child(s)
	shots.append(s)


func clear_shots() -> void:
	for s in shots:
		if is_instance_valid(s):
			s.queue_free()
	shots.clear()


# --- stepping --------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if comp == null:
		return
	comp.poll_input()
	if not auto_step or host.input_blocked() or not active:
		return
	if slow_mo or _slowmo_left > 0:
		if _slowmo_left > 0:
			_slowmo_left -= 1
		_slow_acc += 0.25 if slow_mo else _slowmo_rate
		if _slow_acc < 1.0:
			return
		_slow_acc -= 1.0
	step_world()


func step_world() -> void:
	world_tick += 1
	comp.tick()
	inky.step(1.0 / 60.0)
	for e in enemies.duplicate():
		if is_instance_valid(e):
			e.tick()
	if comp.item is ItemHardcover:
		comp.item.tick_shield(_view_min(), _view_max())
	for s in shots.duplicate():
		if is_instance_valid(s):
			s.tick()
			if not s.alive:
				shots.erase(s)
				s.queue_free()
	_body_contact()
	_resolve_hits()
	inky._sync()
	vfx.tick()
	fx.tick()
	_tick_rings()
	_tick_shield_sprite()
	_tick_shake()
	_tick_sleep_z()
	_tick_barks()
	_pips.queue_redraw()
	if hud:
		hud.queue_redraw()
	if debug:
		debug.refresh()
	var clear := living() == 0
	if clear and not _was_clear:
		for g in [_glyph_j, _glyph_k, _glyph_l]:
			g.armed = false  # nothing left to teach in this room
		events.all_freed.emit()
		cleared.emit()
	_was_clear = clear


## The thrown cover turns at the screen edge in wide rooms (and at the walls).
func _view_min() -> float:
	return maxf(wall_min, host.cam.x / S - 4.0)


func _view_max() -> float:
	return minf(wall_max, host.cam.x / S + host.view_native().x + 4.0)


func _body_contact() -> void:
	for e in enemies:
		if not is_instance_valid(e) or e.is_freed():
			continue
		var b: Vector2 = e.body()
		if b.x <= 0.0:
			continue
		if inky.feet.y < floor_y - b.y:
			continue  # above it (jumping over)
		var ex: float = e.body_x() if e.has_method("body_x") else e.feet.x
		var dx: float = inky.feet.x - ex
		if absf(dx) < b.x:
			var side := 1.0 if dx > 0.0 or (dx == 0.0 and inky.facing == "left") else -1.0
			inky.feet.x = clampf(ex + side * b.x, inky.walk_min, inky.walk_max)
			if absf(inky.feet.x - ex) < b.x - 0.01:  # pinned at a wall: push the enemy instead
				e.feet.x = clampf(e.feet.x + (inky.feet.x - side * b.x - ex), wall_min + 8.0, wall_max - 8.0)


func _resolve_hits() -> void:
	# enemy -> Inky (defence first)
	for e in enemies:
		if not is_instance_valid(e) or e.frozen():
			continue
		var box: Rect2 = e.attack_box()
		if not box.has_area() or not box.intersects(comp.hurtbox()):
			continue
		var res := comp.receive_attack(e, e.attack_info())
		if res == "miss":
			continue
		e.on_attack_result(res)
		_defence_fx(res, box, e)
	# projectiles -> Inky, reflected projectiles -> enemies
	for s in shots:
		if not is_instance_valid(s) or not s.alive:
			continue
		var sb: Rect2 = s.box()
		if s.reflected:
			for e in enemies:
				if is_instance_valid(e) and not e.is_freed() and sb.intersects(e.hurtbox()):
					var info: Dictionary = s.reflect_info()
					var r: String = e.take_hit(info)
					e.freeze = CombatTuning.hitstop("freed" if r == "freed" else "throw")
					_hit_fx(r, info, s.pos, CombatTuning.hitstop("throw"), e)
					s.alive = false
					break
			continue
		if not sb.intersects(comp.hurtbox()):
			continue
		var res := comp.receive_attack(s, s.info)
		if res == "miss":
			continue
		_defence_fx(res, sb, null)
		s.on_result(res, comp)
		events.shot_result.emit(s.kind, res)
	# Inky -> enemies
	var ab := comp.attack_box()
	if ab.has_area():
		for e in enemies:
			if not is_instance_valid(e) or comp.hit_targets.has(e) or e.is_freed():
				continue
			if not ab.intersects(e.hurtbox()):
				continue
			comp.hit_targets.append(e)
			var info := comp.attack_info()
			var res: String = e.take_hit(info)
			if res == "none":
				continue
			var hs := comp.on_hit_confirmed(res, info)
			comp.freeze = hs
			e.freeze = hs if res != "freed" else maxi(e.freeze, CombatTuning.hitstop("freed"))
			var point := _overlap_point(ab, e.hurtbox(), comp.facing_sign())
			_hit_fx(res, info, point, hs, e)
	# thrown cover -> enemies (hitstop freezes only the enemy)
	if comp.item is ItemHardcover:
		var hc: ItemHardcover = comp.item
		var sb := hc.shield_box()
		if sb.has_area():
			for e in enemies:
				if not is_instance_valid(e) or hc.shield_hit.has(e) or e.is_freed():
					continue
				if not sb.intersects(e.hurtbox()):
					continue
				hc.shield_hit.append(e)
				var info := hc.shield_info()
				var res: String = e.take_hit(info)
				if res == "none":
					continue
				e.freeze = maxi(e.freeze, CombatTuning.hitstop("freed" if res == "freed" else "throw"))
				_hit_fx(res, info, _overlap_point(sb, e.hurtbox(), int(info["dir"])), CombatTuning.hitstop("throw"), e)


func _defence_fx(res: String, box: Rect2, e: Node) -> void:
	# the guard point: just in front of the guard (higher would put the star over his eyes; vfx.md)
	var point := visuals.hand_world() + Vector2(6 * comp.facing_sign(), -3)
	match res:
		"deflect":
			var J: Dictionary = CombatTuning.section("juice")
			if e:
				e.freeze = CombatTuning.hitstop("deflect")
				if e.has_method("push"):
					e.push(float(J["deflect_push_px"]) * comp.facing_sign(), 6)  # it is knocked back off him
			fx.spawn("deflect", point, 1, CombatTuning.hitstop("deflect"))
			fx.burst("spark_paper" if fx.has("spark_paper") else "fleck", point, 5, comp.facing_sign(), 1.4, 16)  # paper sparks fly off the guard
			if comp.k_f <= int(J["perfect_deflect_f"]):
				slowmo(int(J["perfect_slowmo_f"]), 0.5)
			_glyph_k.armed = false
		"block":
			if e:
				e.freeze = CombatTuning.hitstop("block")
			# Nib: the gold puff, sparks toward the attacker; Hardcover: the clang off the cover
			fx.spawn("shield_clang" if comp.item is ItemHardcover and fx.has("shield_clang") else "block", point, comp.facing_sign(), CombatTuning.hitstop("block"))
			_skid_kick()
		"guard_break":
			if e:
				e.freeze = CombatTuning.hitstop("block")
			fx.spawn("guard_break", point, comp.facing_sign())
			shake("guard_break", -comp.facing_sign())
		"hurt":
			if e:
				e.freeze = CombatTuning.hitstop("inky_hit")
			fx.spawn("hurt_drops", inky.feet + Vector2(0, -12), comp.facing_sign(), CombatTuning.hitstop("inky_hit"))
			fx.burst("drop", inky.feet + Vector2(0, -14), 4, -comp.facing_sign(), 1.0, 20)
			shake("inky_hit", -comp.facing_sign())


func _hit_fx(res: String, info: Dictionary, point: Vector2, hs: int, e: Node) -> void:
	var dir := int(info["dir"])
	var w: String = info["weight"]
	match res:
		"bounce":
			fx.spawn("tick", point, dir, hs)
		"freed":
			fx.spawn("hit_heavy", point, dir, hs)
			fx.burst("drop", point, 5, dir, 1.6, 22)
			if not e.has_method("own_death_fx") or not e.own_death_fx():
				fx.spawn("shard_pop", e.ring_point(), 1, CombatTuning.hitstop("freed"))
				fx.spawn("stain", e.feet + Vector2(0, 0), 1)
				fx.burst("fleck", e.feet + Vector2(0, -8), 8, 0, 1.5, 30)  # the page's loose bits scatter
				if living() == 0:
					slowmo(int(CombatTuning.section("juice")["last_enemy_slowmo_f"]), 0.5)
			shake("freed", dir)
		_:
			if w == "riposte":
				fx.spawn("riposte", point, dir, hs)
				fx.burst("drop", point, 6, dir, 1.8, 24)
				shake("riposte", dir)
				events.countered.emit(e, int(info["damage"]))
			elif w == "heavy":
				fx.spawn("hit_heavy", point, dir, hs)
				if String(info["move"]) == "bash":
					fx.spawn("bash", point - Vector2(2 * dir, 0), dir, hs)
					fx.spawn("dust", inky.feet + Vector2(-3 * dir, 0), dir)
				fx.burst("drop", point, 4, dir, 1.4, 20)
				shake("heavy", dir)
			else:
				fx.spawn("hit_light", point, dir, hs)
				if res != "armour":
					fx.burst("drop", point, 2, dir, 1.1, 16)  # ink spatter the way of the hit
	# Inky's ink spatters off every hit (one of three sheets); the Nib's stroke itself is played by CombatVfx
	# on the move's first active frame, hit or whiff
	if res != "bounce" and fx.has("ink_spatter_a"):
		fx.spawn(["ink_spatter_a", "ink_spatter_b", "ink_spatter_c"][world_tick % 3], point, dir)
	events.hit_landed.emit(inky, e, int(info["damage"]), res)


func _overlap_point(a: Rect2, b: Rect2, dir: int) -> Vector2:
	var r := a.intersection(b)
	if not r.has_area():
		return b.get_center()
	return Vector2(r.position.x if dir > 0 else r.end.x, r.get_center().y)


func _skid_kick() -> void:
	var s := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = InkyHkm.EFFECTS
	at.region = Rect2(0, 10, 24, 10)
	s.texture = at
	s.centered = false
	s.offset = Vector2(-12, -10)
	s.scale = Vector2(S * -comp.facing_sign(), S)
	s.position = inky.feet.round() * S
	add_child(s)
	get_tree().create_timer(0.2, false, true).timeout.connect(s.queue_free)


func _on_ring_event(e: Node, _kind: String) -> void:
	if e is DogEar:
		if e.folded() and not e.glyph_k_shown:
			e.glyph_k_shown = true
			_glyph_k.arm()
		if e.assisted:
			_glyph_k.used = false
			_glyph_k.arm()


func _on_enemy_ring(kind: String, _ring_f: int, d: Node) -> void:
	if d is DogEar and kind == "lunge" and d.teaches and not d.glyph_l_shown:
		d.glyph_l_shown = true
		_glyph_l.arm()


# --- telegraph rings (V23) -------------------------------------------------------------------------

## Every enemy and projectile lists its rings as {pos: native point, t: 0..1 (1 = contact), double: bool};
## the ring shrinks in 10 (single) / 12 (double) steps and closes on the contact frame.
func _tick_rings() -> void:
	var list: Array = []
	for e in enemies:
		if is_instance_valid(e):
			list.append_array(e.ring_list())
	for s in shots:
		if is_instance_valid(s) and s.alive:
			list.append_array(s.ring_list(comp))
	while _ring_pool.size() < list.size():
		var ring := Sprite2D.new()
		ring.centered = false
		ring.region_enabled = true
		ring.scale = Vector2(S, S)
		ring.offset = Vector2(-18, -18)
		ring.z_index = 40
		add_child(ring)
		_ring_pool.append(ring)
	for i in _ring_pool.size():
		var ring: Sprite2D = _ring_pool[i]
		if i >= list.size():
			ring.visible = false
			continue
		var r: Dictionary = list[i]
		var dbl: bool = r.get("double", false)
		var n := 12 if dbl else 10
		var img := clampi(int(float(r["t"]) * n), 0, n - 1)
		ring.texture = _ring_tex["ring_double" if dbl else "ring_single"]
		ring.region_rect = Rect2(img * 37, 0, 37, 37)
		ring.position = Vector2(r["pos"]).round() * S
		ring.visible = true


func _tick_shield_sprite() -> void:
	if not comp.item is ItemHardcover:
		_shield_sprite.visible = false
		return
	var hc: ItemHardcover = comp.item
	if hc.shield == ItemHardcover.Shield.HAND:
		_shield_sprite.visible = false
		return
	var i := (hc.shield_spin_f / 3) % 4
	var t: Texture2D = _cover_tex[i]
	_shield_sprite.texture = t
	_shield_sprite.visible = true
	_shield_sprite.position = (hc.shield_pos - Vector2(floor(t.get_width() / 2.0), 6)).round() * S
	_shield_sprite.set_light(tint, 1.0, false)
	# flecks going out, ink drops coming back (V11 / V12)
	if hc.shield_spin_f % 6 == 0:
		if hc.shield == ItemHardcover.Shield.OUT:
			fx.particle("fleck", hc.shield_pos, Vector2(-0.3 * hc.shield_dir, -0.2), 12)
		else:
			fx.particle("drop", hc.shield_pos, Vector2(0, 0.1), 12)


func shield_turned(p: Vector2) -> void:
	if comp.item is ItemHardcover:
		vfx.wall_hit(p, comp.item.shield_dir)


func shield_caught(p: Vector2) -> void:
	fx.spawn("catch", p, 1)
	events.shield_event.emit("catch")


func _tick_sleep_z() -> void:
	for e in enemies:
		if is_instance_valid(e) and e is DogEar and e.state == DogEar.St.ASLEEP:
			_sleep_z += 1
			if _sleep_z % 60 == 1:
				fx.spawn("zzz", e.feet + Vector2(-4 * e.facing, -14), 1)


# --- shake (whole native px, fixed patterns, one step every 2 f) -----------------------------------

## `dir` (-1 / 1): the first kick goes the way of the hit. `vertical`: a slam shakes up and down.
func shake(kind: String, dir := 1, vertical := false) -> void:
	if not screen_shake:
		return
	_shake = CombatTuning.section("shake")[kind]
	_shake_i = 0
	_shake_f = 0
	_shake_dir = 1 if dir >= 0 else -1
	_shake_vertical = vertical


func _tick_shake() -> void:
	if _shake.is_empty():
		_shake_off = 0
		return
	_shake_off = int(_shake[_shake_i])
	_shake_f += 1
	if _shake_f >= int(CombatTuning.section("shake")["step_f"]):
		_shake_f = 0
		_shake_i += 1
		if _shake_i >= _shake.size():
			_shake = []


## Runs after the room's own _process (children process after their parent), so the shake is added to
## the camera position the room has just set.
func _process(_delta: float) -> void:
	if _shake_off != 0 and host != null:
		# whole native px at the room's own pixel size (3 screen px normally, 2 when zoomed out)
		if _shake_vertical:
			host.position.y += _shake_off * host.camera_scale
		else:
			host.position.x += _shake_off * _shake_dir * host.camera_scale


func sync_inky_visuals() -> void:
	if visuals:
		visuals.sync()


# --- barks: a floating line above a fighter, no talk box, no control loss ---------------------------

## `at`: a node with `feet` (the line follows it) or a native Vector2. `up`: native px above the feet.
func bark(text: String, at: Variant, frames := 110, up := 40.0, color := Color8(0xf6, 0xf0, 0xe0)) -> void:
	if text == "":
		return
	for b in _barks:  # one line per speaker / spot: a new one replaces the old
		if typeof(b["at"]) == typeof(at) and b["at"] == at:
			_barks.erase(b)
			break
	_barks.append({"text": text, "at": at, "left": frames, "up": up, "color": color})
	_text.queue_redraw()


func _tick_barks() -> void:
	if _barks.is_empty():
		return
	for b in _barks.duplicate():
		b["left"] = int(b["left"]) - 1
		if int(b["left"]) <= 0 or (b["at"] is Object and not is_instance_valid(b["at"])):
			_barks.erase(b)
	_text.queue_redraw()


class _TextDraw:
	extends Node2D
	var arena: CombatArena

	func _ready() -> void:
		z_index = 60
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		# UI pixels (2 screen px) whatever the room's pixel size: cancel the room's scale
		var cs := float(arena.host.camera_scale)
		scale = Vector2(2, 2) / arena.host.world_k()
		for b in arena._barks:
			var p: Vector2 = b["at"].feet if b["at"] is Object else b["at"]
			var c := (p + Vector2(0, -float(b["up"]))).round() * cs / 2.0
			# keep the line inside the view
			var w := CombatText.width(CombatText.smart(b["text"]))
			var left: float = arena.host.cam.x / 3.0 * cs / 2.0 + 4.0
			var x := clampf(c.x - w / 2.0, left, left + 312.0 - w)
			# last 8 frames: a 2-step dither-out stand-in (blink), no alpha fade
			if int(b["left"]) < 8 and (int(b["left"]) / 2) % 2 == 0:
				continue
			CombatText.draw(self, Vector2(roundf(x), roundf(c.y)), b["text"], b["color"])


## A tiny row of health pips over a small enemy, only once it is damaged (one pip per 10 HP).
class _PipDraw:
	extends Node2D
	var arena: CombatArena
	const FULL := Color8(0xf6, 0xeb, 0xc9)
	const EMPTY := Color8(0x36, 0x31, 0x4f)
	const EDGE := Color8(0x0c, 0x0a, 0x14)

	func _ready() -> void:
		z_index = 45
		scale = Vector2(3, 3)

	func _draw() -> void:
		for e in arena.enemies:
			if not is_instance_valid(e) or not (e is DogEar) or e.is_freed() or e.folded():
				continue
			var mx := int(e.D["hp"])
			if e.hp >= mx or e.hp <= 0:
				continue
			var n := ceili(mx / 10.0)
			var left := ceili(e.hp / 10.0)
			var w := n * 3 + 1
			var o := Vector2(roundf(e.feet.x - w / 2.0), roundf(e.feet.y) - 23.0)
			draw_rect(Rect2(o, Vector2(w, 4)), EDGE)
			for i in n:
				draw_rect(Rect2(o + Vector2(1 + i * 3, 1), Vector2(2, 2)), FULL if i < left else EMPTY)
