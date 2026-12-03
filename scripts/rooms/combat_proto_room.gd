class_name CombatProtoRoom
extends HkmRoom
## Combat prototype 1 test room (design v2, 5.1): one screen, 213x160 native, floor y 140, walls x 4 / 209,
## a 48 px ledge at x 140-188, 40 px up. Inky (x 30) vs Dog-Ear (x 160).
## The room steps the fight in a fixed order once per world step: Inky's combat tick, Inky's movement,
## Dog-Ear, the thrown cover, body contact, hit checks (Rect2 overlaps, the same tick a box turns on),
## VFX, shake. Debug: 1 / 2 switch item (Nib / Hardcover; 3 = book, not in scope), R respawn Dog-Ear
## (folded, step 2), Shift+R from asleep, T slow motion 0.25x, H boxes, F5 reload tuning,
## B library backdrop (readability check). Esc / Start pause (P is next to L, so it doesn't pause here).

const BG := Color8(0x06, 0x04, 0x09)
const FLOOR := Color8(0x16, 0x09, 0x0a)
const FLOOR_Y := 140.0
const LIB_BG := preload("res://art/rooms/library_v2/library_bg_native_410x230.png")

var wall_min := 4.0
var wall_max := 209.0
var events: CombatEvents
var comp: CombatComponent
var fx: CombatFx
var visuals: InkyCombatVisuals
var enemies: Array = []
var hud: Node
var debug: Node

var auto_step := true  # tests turn this off and call step_world() themselves
var slow_mo := false
var show_boxes := false
var reduce_flashes := false
var screen_shake := true
var world_tick := 0

var _slow_acc := 0.0
var _shake: Array = []
var _shake_i := 0
var _shake_f := 0
var _shake_off := 0
var _rings := {}  # enemy -> Sprite2D
var _ring_tex := {}
var _shield_sprite: LitSprite
var _cover_tex: Array = []
var _backdrop: Sprite2D
var _glyph_j: InputHint
var _glyph_k: InputHint
var _glyph_l: InputHint
var _sleep_z := 0
var _first_step := 1


func _build() -> void:
	room_id = "combat_proto"
	mode = "hkm"
	size_native = Vector2(213, 160)
	layout = {"spawns": {"start": [30, FLOOR_Y]}}
	_read_settings()
	var bg := _RoomDraw.new()
	bg.room = self
	add_child(bg)
	_backdrop = Sprite2D.new()
	_backdrop.texture = LIB_BG
	_backdrop.centered = false
	_backdrop.region_enabled = true
	_backdrop.region_rect = Rect2(150, 70, 213, 160)  # the library's ground floor around the desk
	_backdrop.scale = Vector2(S, S)
	_backdrop.visible = false
	_backdrop.z_index = -5
	add_child(_backdrop)
	events = CombatEvents.new()
	events.name = "CombatEvents"
	add_child(events)
	add_inky(FLOOR_Y, [wall_min + 5.0, wall_max - 5.0])
	inky.external_step = true
	inky.platforms = [Rect2(140, 100, 48, 1)]
	comp = CombatComponent.new()
	comp.name = "CombatComponent"
	add_child(comp)
	comp.setup(inky, self, events)
	visuals = InkyCombatVisuals.new()
	visuals.inky = inky
	visuals.comp = comp
	visuals.reduce_flashes = reduce_flashes
	inky.add_child(visuals)
	comp.set_item(_start_item())
	fx = CombatFx.new()
	fx.reduce_flashes = reduce_flashes
	add_child(fx)
	for n in ["ring_single", "ring_double"]:
		_ring_tex[n] = load("res://art/combat/vfx/%s.png" % n)
	for n in ["cover_face", "cover_34", "cover_edge", "cover_back"]:
		_cover_tex.append(load("res://art/combat/items/%s.png" % n))
	_shield_sprite = LitSprite.new()
	_shield_sprite.visible = false
	_shield_sprite.z_index = 5
	add_child(_shield_sprite)
	_make_glyphs()
	spawn_dog_ear(1)
	hud = CombatHud.new()
	hud.room = self
	add_child(hud)
	debug = CombatDebug.new()
	debug.room = self
	add_child(debug)
	_connect_feedback()


func _start_item() -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--hardcover":
			return "hardcover"
	return "nib"


func _read_settings() -> void:
	var st := get_node_or_null("/root/Settings")
	if st != null:
		if "screen_shake" in st:
			screen_shake = bool(st.screen_shake)
		if "reduce_flashes" in st:
			reduce_flashes = bool(st.reduce_flashes)


func _make_glyphs() -> void:
	var hd: Dictionary = CombatTuning.section("dog_ear")
	_glyph_j = InputHint.new()
	_glyph_j.actions = [&"attack"]
	_glyph_j.delay = float(hd["j_glyph_delay_s"])
	_glyph_j.position = Vector2(0, -36 * S)
	inky.add_child(_glyph_j)
	_glyph_k = InputHint.new()
	_glyph_k.actions = [&"block"]
	_glyph_k.delay = 0.0
	_glyph_k.armed = false
	_glyph_k.position = Vector2(0, -36 * S)
	inky.add_child(_glyph_k)
	_glyph_l = InputHint.new()
	_glyph_l.actions = [&"counter"]
	_glyph_l.delay = 0.0
	_glyph_l.armed = false
	_glyph_l.position = Vector2(0, -36 * S)
	inky.add_child(_glyph_l)


func spawn_dog_ear(step := 2, x := -1.0) -> DogEar:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
		if _rings.has(e):
			_rings[e].queue_free()
	enemies.clear()
	_rings.clear()
	var d := DogEar.new()
	var sx: float = float(CombatTuning.section("dog_ear")["spawn_x"]) if x < 0.0 else x
	d.setup(self, events, comp, sx, FLOOR_Y, step)
	add_child(d)
	enemies.append(d)
	var ring := Sprite2D.new()
	ring.centered = false
	ring.region_enabled = true
	ring.scale = Vector2(S, S)
	ring.visible = false
	ring.z_index = 40
	add_child(ring)
	_rings[d] = ring
	d.ring_started.connect(_on_ring_started.bind(d))
	d.freed.connect(func(): if _rings.has(d): _rings[d].queue_free(); _rings.erase(d); enemies.erase(d))
	return d


# --- stepping --------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if comp == null:
		return
	comp.poll_input()
	if not auto_step or input_blocked():
		return
	if slow_mo:
		_slow_acc += 0.25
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
		comp.item.tick_shield(wall_min, wall_max)
	_body_contact()
	_resolve_hits()
	inky._sync()
	fx.tick()
	_tick_rings()
	_tick_shield_sprite()
	_tick_shake()
	_tick_sleep_z()
	if hud:
		hud.queue_redraw()
	if debug:
		debug.refresh()


func _body_contact() -> void:
	var T: Dictionary = comp.T
	var c := float(T["body_contact_px"])
	for e in enemies:
		if not is_instance_valid(e) or e.state == DogEar.St.FREED:
			continue
		if inky.feet.y < FLOOR_Y - float(T["body_height_px"]):
			continue  # above it (jumping over)
		var dx: float = inky.feet.x - e.feet.x
		if absf(dx) < c:
			var side := 1.0 if dx > 0.0 or (dx == 0.0 and inky.facing == "left") else -1.0
			inky.feet.x = clampf(e.feet.x + side * c, inky.walk_min, inky.walk_max)
			if absf(inky.feet.x - e.feet.x) < c - 0.01:  # pinned at a wall: push the enemy instead
				e.feet.x = clampf(inky.feet.x - side * c, wall_min + 8.0, wall_max - 8.0)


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
		var point := _overlap_point(box, comp.hurtbox(), comp.facing_sign())
		match res:
			"deflect":
				e.freeze = CombatTuning.hitstop("deflect")
				fx.spawn("deflect", point, 1, CombatTuning.hitstop("deflect"))
				_glyph_k.armed = false
			"block":
				e.freeze = CombatTuning.hitstop("block")
				fx.spawn("block", point, -comp.facing_sign(), CombatTuning.hitstop("block"))
				_skid_kick()
			"guard_break":
				e.freeze = CombatTuning.hitstop("block")
				fx.spawn("guard_break", inky.feet + Vector2(0, -14), 1)
				shake("guard_break")
			"hurt":
				e.freeze = CombatTuning.hitstop("inky_hit")
				fx.spawn("hurt_drops", inky.feet + Vector2(0, -14), comp.facing_sign(), CombatTuning.hitstop("inky_hit"))
				shake("inky_hit")
	# Inky -> enemies
	var ab := comp.attack_box()
	if ab.has_area():
		for e in enemies:
			if not is_instance_valid(e) or comp.hit_targets.has(e) or e.state == DogEar.St.FREED:
				continue
			if not ab.intersects(e.hurtbox()):
				continue
			comp.hit_targets.append(e)
			var info := comp.attack_info()
			var res: String = e.take_hit(info)
			var hs := comp.on_hit_confirmed(res, info)
			comp.freeze = hs
			if res != "freed":
				e.freeze = hs
			else:
				e.freeze = CombatTuning.hitstop("freed")
			var point := _overlap_point(ab, e.hurtbox(), comp.facing_sign())
			_hit_fx(res, info, point, hs, e)
	# thrown cover -> enemies (hitstop freezes only the enemy)
	if comp.item is ItemHardcover:
		var hc: ItemHardcover = comp.item
		var sb := hc.shield_box()
		if sb.has_area():
			for e in enemies:
				if not is_instance_valid(e) or hc.shield_hit.has(e) or e.state == DogEar.St.FREED:
					continue
				if not sb.intersects(e.hurtbox()):
					continue
				hc.shield_hit.append(e)
				var info := hc.shield_info()
				var res: String = e.take_hit(info)
				e.freeze = CombatTuning.hitstop("freed" if res == "freed" else "throw")
				_hit_fx(res, info, _overlap_point(sb, e.hurtbox(), int(info["dir"])), CombatTuning.hitstop("throw"), e)


func _hit_fx(res: String, info: Dictionary, point: Vector2, hs: int, e: Node) -> void:
	var dir := int(info["dir"])
	var w: String = info["weight"]
	match res:
		"bounce":
			fx.spawn("tick", point, dir, hs)
		"freed":
			fx.spawn("hit_heavy", point, dir, hs)
			fx.spawn("shard_pop", e.ring_point(), 1, CombatTuning.hitstop("freed"))
			fx.spawn("stain", e.feet + Vector2(0, 0), 1)
			shake("freed")
		_:
			if w == "riposte":
				fx.spawn("riposte", point, dir, hs)
				shake("riposte")
				events.countered.emit(e, int(info["damage"]))
			elif w == "heavy":
				fx.spawn("hit_heavy", point, dir, hs)
				if String(info["move"]) == "bash":
					fx.spawn("bash", point - Vector2(2 * dir, 0), dir, hs)
					fx.spawn("dust", inky.feet + Vector2(-3 * dir, 0), dir)
				shake("heavy")
			else:
				fx.spawn("hit_light", point, dir, hs)
	if String(info["move"]).begins_with("j") or String(info["move"]) == "riposte":
		var hand := visuals.hand_world()
		fx.spawn("thrust_riposte" if w == "riposte" else "thrust", hand + Vector2(2 * dir, -1), dir, hs)
	events.hit_landed.emit(inky, e, int(info["damage"]), res)


func _overlap_point(a: Rect2, b: Rect2, dir: int) -> Vector2:
	var r := a.intersection(b)
	if not r.has_area():
		return b.get_center()
	return Vector2(r.position.x if dir > 0 else r.end.x, r.get_center().y)


func _skid_kick() -> void:
	var tex: Texture2D = InkyHkm.EFFECTS
	var s := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(0, 10, 24, 10)
	s.texture = at
	s.centered = false
	s.offset = Vector2(-12, -10)
	s.scale = Vector2(S * -comp.facing_sign(), S)
	s.position = inky.feet.round() * S
	add_child(s)
	get_tree().create_timer(0.2, false, true).timeout.connect(s.queue_free)


func _connect_feedback() -> void:
	events.ring_started.connect(func(e, _k):
		if e.folded() and not e.glyph_k_shown:
			e.glyph_k_shown = true
			_glyph_k.arm()
		if e.assisted:
			_glyph_k.used = false
			_glyph_k.arm())


func _on_ring_started(kind: String, _ring_f: int, d: DogEar) -> void:
	if kind == "lunge" and not d.glyph_l_shown:
		d.glyph_l_shown = true
		_glyph_l.arm()


func _tick_rings() -> void:
	for e in _rings.keys():
		var ring: Sprite2D = _rings[e]
		if not is_instance_valid(e):
			continue
		var rf: int = e.ring_frame()
		if rf <= 0:
			ring.visible = false
			continue
		var kind := "ring_double" if e.state == DogEar.St.LUNGE else "ring_single"
		var n := 12 if kind == "ring_double" else 10
		var per := maxi(1, e.ring_f / n)
		var img := clampi((rf - 1) / per, 0, n - 1)
		ring.texture = _ring_tex[kind]
		ring.region_rect = Rect2(img * 37, 0, 37, 37)
		ring.offset = Vector2(-18, -18)
		ring.position = e.ring_point().round() * S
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
	_shield_sprite.set_light(CHARACTER_TINT, 1.0, false)
	# flecks going out, ink drops coming back (V11 / V12)
	if hc.shield_spin_f % 6 == 0:
		if hc.shield == ItemHardcover.Shield.OUT:
			fx.particle("fleck", hc.shield_pos, Vector2(-0.3 * hc.shield_dir, -0.2), 12)
		else:
			fx.particle("drop", hc.shield_pos, Vector2(0, 0.1), 12)


func shield_turned(_p: Vector2) -> void:
	pass


func shield_caught(p: Vector2) -> void:
	fx.spawn("catch", p, 1)


func _tick_sleep_z() -> void:
	for e in enemies:
		if is_instance_valid(e) and e.state == DogEar.St.ASLEEP:
			_sleep_z += 1
			if _sleep_z % 60 == 1:
				fx.spawn("zzz", e.feet + Vector2(-4 * e.facing, -14), 1)


# --- shake (whole native px, fixed patterns, one step every 2 f) -----------------------------------

func shake(kind: String) -> void:
	if not screen_shake:
		return
	_shake = CombatTuning.section("shake")[kind]
	_shake_i = 0
	_shake_f = 0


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


func _update_camera() -> void:
	super._update_camera()
	position.x += _shake_off * S


func sync_inky_visuals() -> void:
	if visuals:
		visuals.sync()


# --- debug keys ------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if input_blocked() or not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	match event.physical_keycode:
		KEY_1:
			comp.set_item("nib")
		KEY_2:
			comp.set_item("hardcover")
		KEY_3:
			debug.flash_note("the book isn't in prototype 1")
		KEY_R:
			spawn_dog_ear(1 if event.shift_pressed else 2)
		KEY_T:
			slow_mo = not slow_mo
		KEY_H:
			show_boxes = not show_boxes
		KEY_B:
			_backdrop.visible = not _backdrop.visible
		KEY_F5:
			CombatTuning.reload()
			comp.reload_tuning()
			debug.flash_note("tuning reloaded")


## P sits next to L, so in combat rooms only Esc / Start pause (design 2.3). Asked by PauseMenu.
func pause_event_allowed(event: InputEvent) -> bool:
	return not (event is InputEventKey and event.physical_keycode == KEY_P)


## Debug room: never written to the save slot (it would replace a real save).
func can_save() -> bool:
	return false


class _RoomDraw:
	extends Node2D
	var room: CombatProtoRoom

	func _ready() -> void:
		z_index = -10

	func _draw() -> void:
		var s := Room.S
		draw_rect(Rect2(0, 0, 213 * s, 160 * s), BG)
		draw_rect(Rect2(0, FLOOR_Y * s, 213 * s, (160 - FLOOR_Y) * s), FLOOR)
		draw_rect(Rect2(0, 0, 4 * s, 160 * s), FLOOR)
		draw_rect(Rect2(209 * s, 0, 4 * s, 160 * s), FLOOR)
		draw_rect(Rect2(140 * s, 100 * s, 48 * s, 3 * s), FLOOR)
