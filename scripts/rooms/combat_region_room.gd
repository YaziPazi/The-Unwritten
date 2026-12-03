class_name CombatRegionRoom
extends HkmRoom
## A region-1 combat room, built from data: `key` picks its entry in data/region1_rooms.json, and the art
## and geometry come from the environment artist's layout (art/rooms/region1/<art>_layout.json: parallax
## layers, floor, walk range, one-way platforms, spawns, readables). Without the art the room is a
## code-drawn PLACEHOLDER (flat colours, marked as such). The fight is a CombatArena with the starter item.
## East is closed by a root tangle until every enemy is freed (then the room's clear flags are set).
## Inky's drops carry from room to room; reading lamps refill them; with no drops left he goes back to
## the last checkpoint (the room's entrance, or the lamp he rested at).

const CFG_PATH := "res://data/region1_rooms.json"
const ART := "res://art/rooms/region1/"
const SEAL := preload("res://art/rooms/region1/sprites/r3_roots_seal_4x24x44.png")
const LAMP_TEX := preload("res://art/rooms/region1/sprites/reading_lamp_2x24x44.png")  # frames: unlit, lit
const MOON_TINT := Color(0.84, 0.9, 1.0)

@export var key := "region1_forest"

var cfg := {}
var lay := {}
var arena: CombatArena
var comp: CombatComponent
var overlay: CombatOverlay
var width := 284.0
var floor_y := 140.0
var open_east := true
var gate_x := 0.0
var has_art := false
var busy := false  # a scripted beat is running (hides the objective line)
var arrived_spawn := ""

var _layers: Array = []  # [sprite, parallax]
var _seal: Sprite2D
var _seal_frame := 0
var _barks_done := {}
var _lamp: Node
var _lamp_sprite: Sprite2D
var _lamp_lit := false
var _down := false
var _leaving := false


func _build() -> void:
	arrived_spawn = SceneManager.pending_spawn
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	cfg = all[key]
	room_id = key
	mode = "hkm"
	var lay_path := ART + str(cfg["art"]) + "_layout.json"
	if FileAccess.file_exists(lay_path):
		lay = JSON.parse_string(FileAccess.get_file_as_string(lay_path))
		has_art = true
	width = float(lay["room_native_size"][0]) if has_art else float(cfg["width"])
	floor_y = float(lay.get("floor_y", 140))
	size_native = Vector2(width, float(lay["room_native_size"][1]) if has_art else 160.0)
	camera_scale = int(cfg.get("camera_scale", 3))  # 2 = the zoomed-out framing (the boss hall)
	rim_top = true  # moonlight from above
	var walk: Array = lay.get("walk_x", [6, width - 6])
	var walk_min := maxf(float(walk[0]), 6.0)
	var walk_max := minf(float(walk[1]), width - 6.0)
	layout = {"spawns": {"from_west": [walk_min + 12.0, floor_y], "from_east": [walk_max - 12.0, floor_y]}}
	if has_art:
		for n in lay.get("spawns", {}):
			layout["spawns"][n] = lay["spawns"][n]
	if cfg.has("lamp"):
		layout["spawns"]["lamp"] = layout["spawns"].get("lamp_respawn", [float(cfg["lamp"]["x"]) - 14.0, floor_y])
	var fg: Array = _add_art()
	_add_lamp()
	_add_readables()
	add_inky(floor_y, [walk_min, walk_max])
	for p in lay.get("platforms", []):
		inky.platforms.append(Rect2(float(p["x"][0]), float(p["top_y"]), float(p["x"][1]) - float(p["x"][0]), 1))
	arena = CombatArena.new()
	add_child(arena)
	arena.setup(self, CombatStory.item(), floor_y, walk_min - 2.0, walk_max + 2.0)
	arena.tint = MOON_TINT
	arena.rim_top = true
	arena.use_token = bool(cfg.get("token", false))
	arena.hud.origin = Vector2(6, 20)
	comp = arena.comp
	comp.refill_on_down = false
	if CombatStory.drops > 0:
		comp.drops = CombatStory.drops
	arena.inky_down.connect(_on_down)
	arena.cleared.connect(_on_cleared)
	var s := CombatStory.story()
	if s != null and s.has_signal("lamp_rested"):
		s.lamp_rested.connect(_refill)
	for f in fg:
		add_child(f)  # foreground layers go over the fighters
	overlay = CombatOverlay.new()
	add_child(overlay)
	_spawn_enemies()
	_make_gate()
	_after_build()


func _after_build() -> void:
	pass


func _ready() -> void:
	super()
	_arrive.call_deferred()


func _arrive() -> void:
	if bool(cfg.get("checkpoint", true)) and arrived_spawn != "":
		CombatStory.set_checkpoint(room_id, arrived_spawn)
	var talk := str(cfg.get("enter_talk", ""))
	if talk != "" and not CombatStory.has_flag("seen_" + talk):
		CombatStory.set_flag("seen_" + talk)
		while SceneManager.busy:
			await get_tree().process_frame
		await CombatStory.say(talk)


# --- art -------------------------------------------------------------------------------------------

## Adds the back layers; returns the foreground layers (added after the fighters).
func _add_art() -> Array:
	var fg: Array = []
	if not has_art:
		var ph := _Placeholder.new()
		ph.room = self
		add_child(ph)
		return fg
	var after_fighters := false
	for entry in lay.get("layers_back_to_front", []):
		var file := ""
		var par := 1.0
		if entry is Dictionary:
			file = str(entry["file"])
			par = float(entry.get("parallax", 1.0))
		elif str(entry).begins_with("layers/") and str(entry).ends_with(".png"):
			file = str(entry)
		elif "Inky" in str(entry):
			after_fighters = true
			continue
		else:
			continue
		var sp := Sprite2D.new()
		sp.texture = load(ART + file)
		sp.centered = false
		sp.scale = Vector2(S, S)
		if after_fighters:
			sp.z_index = 25  # over the fighters, under the VFX and rings
			fg.append(sp)
		else:
			sp.z_index = -20
			add_child(sp)
		_layers.append([sp, par])
	return fg


func _update_camera() -> void:
	super()
	for l in _layers:
		var par: float = l[1]
		if par < 1.0:
			# a far layer moves slower than the room: shift it by whole native px
			(l[0] as Sprite2D).position.x = roundf(cam.x / S * (1.0 - par)) * S


func light_sprite(sprite: LitSprite, _at: Vector2, brightness := 1.0, _rim := true) -> void:
	sprite.set_light(MOON_TINT, brightness, true)
	sprite.rim_toward = 0.0


# --- lamp, readables -------------------------------------------------------------------------------

func _add_lamp() -> void:
	if not cfg.has("lamp"):
		return
	var L: Dictionary = cfg["lamp"]
	var x := float(L["x"])
	var lit_flag := str(L.get("lit_flag", ""))
	_lamp_lit = lit_flag == "" or CombatStory.has_flag(lit_flag)
	var art = lay.get("lamp")
	var at := Vector2(x - 12, floor_y - 44)
	var zone := Rect2(x - 14, floor_y - 36, 30, 36)
	_flame = Vector2(x, floor_y - 29)
	if art is Dictionary:
		at = Vector2(art["place_at"][0], art["place_at"][1])
		var r: Array = art["interact_rect"]
		zone = Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		_flame = Vector2(art["flame_at"][0], art["flame_at"][1])
	_lamp_sprite = Sprite2D.new()
	_lamp_sprite.texture = LAMP_TEX
	_lamp_sprite.centered = false
	_lamp_sprite.region_enabled = true
	_lamp_sprite.scale = Vector2(S, S)
	_lamp_sprite.position = at * S
	_lamp_sprite.z_index = -1
	add_child(_lamp_sprite)
	if ResourceLoader.exists("res://scripts/reading_lamp.gd"):
		_lamp = load("res://scripts/reading_lamp.gd").new(zone, str(L.get("flag", "")))
		_lamp.rested.connect(_on_lamp_rested)
	else:
		_lamp = _FallbackLamp.new()
		_lamp.zone = zone
		_lamp.room = self
		_lamp.rested.connect(_on_lamp_rested)
	add_child(_lamp)
	_show_lamp()


var _flame := Vector2.ZERO


func _show_lamp() -> void:
	if _lamp_sprite:
		_lamp_sprite.region_rect = Rect2(24 if _lamp_lit else 0, 0, 24, 44)
	if _lamp and "enabled" in _lamp:
		_lamp.enabled = _lamp_lit
	if _lamp_lit and not has_node("LampGlowR1"):
		var g := LampGlow.new([[_flame.x, _flame.y, 12, "lamp"]])
		g.name = "LampGlowR1"
		add_child(g)


func light_lamp() -> void:
	_lamp_lit = true
	_show_lamp()


func _on_lamp_rested() -> void:
	_refill()
	CombatStory.set_checkpoint(room_id, "lamp")
	_lamp_used()


func _lamp_used() -> void:
	pass


func _refill() -> void:
	if comp != null:
		comp.restore()
		CombatStory.drops = -1


func _add_readables() -> void:
	if not ResourceLoader.exists("res://scripts/readable.gd"):
		return
	var script: GDScript = load("res://scripts/readable.gd")
	var done := {}
	for id in lay.get("readables", {}):
		var R: Dictionary = lay["readables"][id]
		var r: Array = R["rect"]
		var rd: Node2D = script.new(Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]), id)
		if R.has("prompt_at") and "hint_at" in rd:
			rd.hint_at = Vector2(float(R["prompt_at"][0]), float(R["prompt_at"][1]))
		add_child(rd)
		done[id] = true
		if R.has("object_rect"):
			# zoomed out, the board / notice / sliver are small on screen: a glint on the object while Inky is
			# near and has not read it yet (the F hint shows over it once he stands in the zone)
			var g := _Glint.new()
			g.room = self
			g.flag = "read_" + str(id)
			var o: Array = R["object_rect"]
			g.at = Vector2(float(o[2]) - 2.0, float(o[1]) + 2.0)
			g.near = Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]).grow_individual(56, 0, 56, 0)
			add_child(g)
	for r in cfg.get("readables", []):
		if not done.has(r["talk"]):
			var a: Array = r["rect"]
			add_child(script.new(Rect2(a[0], a[1], a[2], a[3]), str(r["talk"])))


# --- enemies, gate ---------------------------------------------------------------------------------

func cleared_before() -> bool:
	var flags: Array = cfg.get("clear_flags", [])
	return flags.is_empty() or CombatStory.has_flag(str(flags[0]))


func _spawn_enemies() -> void:
	if cleared_before():
		return
	for e in cfg.get("enemies", []):
		var d := arena.spawn_dog_ear(int(e.get("step", 3)), float(e["x"]), str(e.get("variant", "")))
		d.teaches = bool(cfg.get("tutorial", false))
		d.facing = -1
	# a second wave hops in once the first is freed (it counts toward the room from the start)
	_wave2 = cfg.get("wave2", []).duplicate()
	arena.reserve = _wave2.size()
	if bool(cfg.get("tutorial", false)):
		arena.arm_glyph("j")
		arena.events.hit_landed.connect(func(_a, _t, _d, _k): _bark_once("CB-first-hit"), CONNECT_ONE_SHOT)
		arena.events.deflected.connect(func(_a, _f): _bark_once("CB-first-deflect"), CONNECT_ONE_SHOT)
	arena.events.inky_hurt.connect(_on_hurt)


func _make_gate() -> void:
	if not cfg.has("east"):
		return
	open_east = arena.living() == 0
	gate_x = inky.walk_max - 20.0
	_seal = Sprite2D.new()
	_seal.texture = SEAL
	_seal.centered = false
	_seal.region_enabled = true
	_seal.flip_h = true  # the roots grow in from the east edge here
	_seal.scale = Vector2(S, S)
	_seal.position = Vector2(width - 26.0, floor_y - 44.0) * S
	_seal.z_index = 2
	add_child(_seal)
	_set_seal(0 if open_east else 3)
	if not open_east:
		_east_limit = inky.walk_max
		inky.walk_max = gate_x
		arena.wall_max = gate_x + 2.0


var _east_limit := 0.0
var _wave2: Array = []
var _wave_t := 0


## The second wave: when only the reserve is left, they come in from the far side after a short beat,
## each with a puff of page bits, and wait a moment before their first attack.
func _tick_waves() -> void:
	if _wave2.is_empty() or arena.living() > arena.reserve:
		_wave_t = 0
		return
	_wave_t += 1
	if _wave_t < 50:
		return
	for e in _wave2:
		var x := float(e["x"])
		if absf(x - inky.feet.x) < 50.0:  # never on top of him
			x = clampf(inky.feet.x + (60.0 if inky.feet.x < width / 2.0 else -60.0), arena.wall_min + 12.0, arena.wall_max - 12.0)
		var d := arena.spawn_dog_ear(3, x, str(e.get("variant", "")))
		d.idle_left = 70
		arena.fx.burst("fleck", Vector2(x, floor_y - 8.0), 7, 0, 1.3, 26)
		arena.fx.spawn("dust", Vector2(x, floor_y), 1)
	_wave2.clear()
	arena.reserve = 0
	_bark_once("CB-pair" if cfg.get("barks", []).is_empty() else "FO-dogears-flee")


func _set_seal(f: int) -> void:
	_seal_frame = f
	if _seal:
		_seal.region_rect = Rect2(f * 24, 0, 24, 44)


func _on_cleared() -> void:
	if _down:
		return
	for f in cfg.get("clear_flags", []):
		CombatStory.set_flag(str(f))
	CombatStory.drops = comp.drops
	if bool(cfg.get("tutorial", false)):
		_bark_once("CB-freed")
	if _seal and not open_east:
		Ambience.sfx("res://audio/sfx/combat/roots_unseal.ogg", -4.0)  # (Integrator) SFX map: the roots open
		for f in [2, 1, 0]:
			await get_tree().create_timer(0.11).timeout
			_set_seal(f)
		open_east = true
		inky.walk_max = _east_limit
		arena.wall_max = _east_limit + 2.0


func _on_hurt(left: int) -> void:
	_bark_once("CB-hurt-first")
	if left == 1:
		_bark_once("OV-low-drops" if cfg.has("boss") else "CB-low-drops")


func _bark_once(id: String) -> void:
	if _barks_done.has(id) or CombatStory.has_flag("bark_" + id):
		return
	_barks_done[id] = true
	CombatStory.set_flag("bark_" + id)
	CombatStory.bark(arena, id, inky, 38.0)


## Out of drops: a clear beat (slow motion on the last hit, the room dims in steps), then back to the
## checkpoint with full drops.
func _on_down() -> void:
	if _down:
		return
	_down = true
	arena.locked = true
	arena.slowmo(40, 0.34)
	arena.fx.burst("drop", inky.feet + Vector2(0, -14), 8, 0, 1.6, 34)
	await get_tree().create_timer(0.7).timeout
	await overlay.dim_out()
	await get_tree().create_timer(0.25).timeout
	CombatStory.respawn()


# --- exits, input ----------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if inky == null or input_blocked() or _down or _leaving:
		return
	for b in cfg.get("barks", []):
		if inky.feet.x > float(b["x"]):
			_bark_once(str(b["id"]))
	if bool(cfg.get("tutorial", false)):
		for e in arena.enemies:
			if is_instance_valid(e) and e is DogEar:
				if e.state == DogEar.St.ASLEEP and e.feet.x - inky.feet.x < 60.0:
					_bark_once("CB-sleep")
				elif e.folded():
					_bark_once("CB-folded")
	var w: Dictionary = cfg.get("west", {})
	if not w.is_empty() and not w.has("door") and inky.feet.x <= inky.walk_min + 0.5 and inky.on_floor():
		_exit(w)
	elif cfg.has("east") and open_east and inky.feet.x >= inky.walk_max - 0.5 and inky.on_floor():
		_exit(cfg["east"])
	_tick_waves()
	_room_step()


func _room_step() -> void:
	pass


func _exit(to: Dictionary) -> void:
	if _leaving or not SceneManager.ROOMS.has(str(to["room"])):
		return
	_leaving = true
	CombatStory.drops = comp.drops
	SceneManager.goto(str(to["room"]), str(to["spawn"]))


func _on_up() -> void:
	_door()


func _on_interact() -> void:
	_door()


func _door() -> void:
	var w: Dictionary = cfg.get("west", {})
	if w.has("door") and feet_in(w["door"]) and not _fight_on():
		_exit(w)


func _fight_on() -> bool:
	for e in arena.enemies:
		if is_instance_valid(e) and not e.is_freed() and not (e is DogEar and e.state == DogEar.St.ASLEEP):
			return true
	return false


## P sits next to L, so in combat rooms only Esc / Start pause (design 2.3). Asked by PauseMenu.
func pause_event_allowed(event: InputEvent) -> bool:
	return not (event is InputEventKey and event.physical_keycode == KEY_P)


func hide_objective() -> bool:
	return busy


func can_save() -> bool:
	return true


func get_save_data() -> Dictionary:
	# A save in a combat room comes back at the room's entrance (or its lamp), never mid-fight.
	var sp: Array = layout["spawns"].get("lamp", layout["spawns"]["from_west"])
	return {"room": room_id, "mode": mode, "x": sp[0], "y": sp[1]}


class _Placeholder:
	extends Node2D
	## Code-drawn stand-in until the painted room lands: flat night colours, a floor, a moon, and the word
	## PLACEHOLDER so nobody mistakes it for final art.
	var room: CombatRegionRoom

	func _ready() -> void:
		z_index = -20

	func _draw() -> void:
		var s := Room.S
		var w := room.width
		var ruin: bool = str(room.cfg.get("theme", "")) != "forest"
		draw_rect(Rect2(0, 0, w * s, 160 * s), Color8(0x12, 0x12, 0x26))
		draw_rect(Rect2(0, 0, w * s, 60 * s), Color8(0x0c, 0x0c, 0x1e))
		draw_circle(Vector2(w * 0.5, 22) * s, 12 * s, Color8(0xa9, 0xb8, 0xf2))
		var col := Color8(0x23, 0x23, 0x35) if ruin else Color8(0x16, 0x1e, 0x2a)
		var x := 10.0
		while x < w:
			if ruin:
				draw_rect(Rect2(x * s, 40 * s, 14 * s, 100 * s), col)
				draw_rect(Rect2((x - 3) * s, 36 * s, 20 * s, 5 * s), col)
			else:
				draw_rect(Rect2(x * s, 0, 10 * s, 140 * s), col)
			x += 46.0
		draw_rect(Rect2(0, room.floor_y * s, w * s, (160 - room.floor_y) * s), Color8(0x0c, 0x0a, 0x14))
		draw_rect(Rect2(0, room.floor_y * s, w * s, s), Color8(0x36, 0x31, 0x4f))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
		CombatText.draw(self, Vector2(8, 222), "PLACEHOLDER ROOM (art pending)", Color8(0x68, 0x62, 0x7c))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A small stepped sparkle (a plus of 3x3 room-pixel blocks, 4 images) on a readable object: shown while
## Inky is within reach of it and it has not been read yet. Room pixels, so it scales with the camera.
class _Glint:
	extends Node2D
	var room: CombatRegionRoom
	var at := Vector2.ZERO
	var near := Rect2()
	var flag := ""
	var _t := 0
	const C := [Color8(0xf6, 0xeb, 0xc9), Color8(0xe4, 0xeb, 0xff)]

	func _ready() -> void:
		z_index = 26  # over the room's foreground layer, under the HUD

	func _process(_d: float) -> void:
		_t += 1
		var f: Vector2 = room.inky.feet if room.inky else Vector2(-999, -999)
		var on := near.has_point(Vector2(f.x, near.position.y + 1.0)) and not CombatStory.has_flag(flag) \
				and not room.input_blocked()
		if on != visible:
			visible = on
		if visible and _t % 6 == 0:
			queue_redraw()

	func _draw() -> void:
		var s := Room.S
		var step := (_t / 9) % 6  # 0 1 2 1 0 then a rest
		var r: int = [0, 1, 2, 1, 0, -1][step]
		if r < 0:
			return
		var p := at.round()
		draw_rect(Rect2(p * s, Vector2(s, s)), C[0])
		for i in range(1, r + 1):
			for d in [Vector2(i, 0), Vector2(-i, 0), Vector2(0, i), Vector2(0, -i)]:
				draw_rect(Rect2((p + d) * s, Vector2(s, s)), C[1] if i == r else C[0])


class _FallbackLamp:
	extends Node2D
	## Stand-in for the Integrator's ReadingLamp when Story is not in the build: F inside the zone refills.
	signal rested
	var zone := Rect2()
	var room: CombatRegionRoom
	var enabled := true

	func _unhandled_input(event: InputEvent) -> void:
		if not enabled or event.is_echo() or not event.is_action_pressed("interact") or room.input_blocked():
			return
		var f: Vector2 = room.inky.feet
		if zone.has_point(f + Vector2(0, -1)):
			get_viewport().set_input_as_handled()
			rested.emit()
			room.arena.bark("Your drops are full.", room.inky, 90, 38.0)
