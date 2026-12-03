class_name Region1Room
extends HkmRoom
## Shared base of the five region-1 rooms (forest F1, F2; ruin R1, R2; the hall R3: miniboss.md section
## 11), built from the environment artist's layouts in art/rooms/region1/<key>_layout.json: painted
## layers (with their parallax), spawns, exits, the door home, readables and the reading lamp.
## This class is the FLOW around the fights: arrival talk, checkpoint, readables, lamp, exits, and the
## east side staying closed (a root tangle) until the room's enemies are down and its clear flag is set.
## PLACEHOLDER: the enemies are PlaceholderFoe and the attack is a bare ink slash, until the combat
## build's enemies replace them. A real enemy needs `feet`, `alive`, `reach`, `hit(from_x)` and the
## signal `defeated`, or the room can simply call `_cleared()` itself when its fight is won.

const ART := "res://art/rooms/region1/"
const MOONLIGHT := Color(0.80, 0.86, 1.0)
const ROOTS := preload("res://art/rooms/region1/sprites/r3_roots_seal_4x24x44.png")
const LAMP := preload("res://art/rooms/region1/sprites/reading_lamp_2x24x44.png")
const ATTACK_REACH := 22.0
const ATTACK_COOLDOWN := 0.28

var key := ""  # "f1", "f2", "r1", "r2", "r3"
var width := 284.0
var floor_y := 140.0
var clear_flag := ""
var enter_talk := ""  # a talk the first time Inky arrives
var foes: Array = []
var checkpoint := true
var lamp: ReadingLamp

var _parallax: Array = []  # [sprite, factor]
var _fg: Array = []  # layer files drawn in front of the characters
var _gate: Sprite2D  # the root tangle on the east side
var _lamp_sprite: Sprite2D
var _lamp_glow: LampGlow
var _attack_cd := 0.0
var _slash_t := 0.0
var _fx: Node2D
var _barked := {}


## Loads the layout and adds the layers behind the characters. Call first in _build().
func setup(room_key: String, flag := "") -> void:
	key = room_key
	clear_flag = flag
	layout = (load(ART + key + "_layout.json") as JSON).data.duplicate(true)
	room_id = layout["room"]
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	width = size_native.x
	floor_y = layout["floor_y"]
	ambience = "res://audio/opening/roof_ambience_loop.ogg"
	ambience_db = -10.0
	var behind := true
	for l in layout["layers_back_to_front"]:
		var file := ""
		var factor := 1.0
		if l is Dictionary:
			file = l["file"]
			factor = l.get("parallax", 1.0)
		elif str(l).begins_with("layers/"):
			file = str(l)
		else:
			if "Inky" in str(l):
				behind = false
			continue
		if not behind:
			_fg.append(file)
			continue
		var s := add_layer(load(ART + file))
		if factor < 1.0:
			_parallax.append([s, factor])


## Adds Inky, the readables, the lamp, the layers in front and the east gate. Call last in _build().
func finish() -> void:
	var lamp_data = layout.get("lamp")
	if lamp_data is Dictionary:
		add_lamp(Vector2(lamp_data["place_at"][0], lamp_data["place_at"][1]), "lamp_r1_lit", true)
		layout["spawns"]["lamp"] = layout["spawns"].get("lamp_respawn", [lamp_data["feet"][0] - 14, floor_y])
	add_inky(floor_y, layout["walk_x"])
	for pl in layout.get("platforms", []):  # one-way ledges: the top edge is the standing line
		inky.platforms.append(Rect2(pl["x"][0], pl["top_y"], pl["x"][1] - pl["x"][0], 4))
	inky.walk_min = maxf(inky.walk_min, 2.0)
	inky.walk_max = minf(inky.walk_max, width - 2.0)
	_fx = Node2D.new()
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	for file in _fg:
		add_layer(load(ART + file))
	var readables: Dictionary = layout.get("readables", {})
	for id in readables:
		var r: Dictionary = readables[id]
		var readable := Readable.new(rect(r["rect"]), id)
		if r.has("prompt_at"):
			readable.hint_at = Vector2(r["prompt_at"][0], r["prompt_at"][1])
		add_child(readable)
	if lamp != null:
		lamp.hint_at = Vector2(lamp.zone.get_center().x, lamp.zone.position.y - 12)
	if clear_flag != "" and not Story.has_flag(clear_flag) and not foes.is_empty():
		_gate = Sprite2D.new()
		_gate.texture = ROOTS
		_gate.centered = false
		_gate.flip_h = true
		_gate.region_enabled = true
		_gate.region_rect = Rect2(72, 0, 24, 44)
		_gate.scale = Vector2(S, S)
		_gate.position = Vector2(width - 26, floor_y - 44) * S
		add_child(_gate)
		inky.walk_max = width - 26.0
	elif clear_flag != "":
		for f in foes:
			f.queue_free()
		foes.clear()


func add_foe(kind: String, x: float, hits: int) -> PlaceholderFoe:
	var f := PlaceholderFoe.new(kind, Vector2(x, floor_y), hits)
	foes.append(f)
	add_child(f)
	f.defeated.connect(_foe_down)
	return f


## The layout's enemies as placeholders (a Dog-Ear takes 3 hits, a Spitter 4).
func add_layout_foes() -> void:
	for e in layout.get("enemies", []):
		add_foe("dogear", e["pos"][0], 4 if str(e["type"]).ends_with("spitter") else 3)


## The reading lamp sprite (24x44, frame 0 unlit, 1 lit) with its top-left at `at`, and its save point.
func add_lamp(at: Vector2, flag: String, lit: bool) -> ReadingLamp:
	_lamp_sprite = Sprite2D.new()
	_lamp_sprite.texture = LAMP
	_lamp_sprite.centered = false
	_lamp_sprite.region_enabled = true
	_lamp_sprite.scale = Vector2(S, S)
	_lamp_sprite.position = at * S
	add_child(_lamp_sprite)
	lamp = ReadingLamp.new(Rect2(at.x - 2, floor_y - 36, 28, 36), flag)
	add_child(lamp)
	lamp.rested.connect(func(): Story.set_checkpoint(room_id, "lamp"))
	set_lamp_lit(lit)
	return lamp


func set_lamp_lit(lit: bool) -> void:
	_lamp_sprite.region_rect = Rect2(24 if lit else 0, 0, 24, 44)
	lamp.enabled = lit
	var flame := _lamp_sprite.position / S + Vector2(12, 15)
	if lit and _lamp_glow == null:
		_lamp_glow = LampGlow.new([[flame.x, flame.y, 12, "lamp"]])
		add_child(_lamp_glow)
		lamps.append(flame)


## Cool moonlight on the characters; a warm rim only on the side of a lit reading lamp close by.
func light_sprite(sprite: LitSprite, at: Vector2, brightness := 1.0, rim := true) -> void:
	var near_lamp := not lamps.is_empty() and absf(lamps[0].x - at.x) < 60.0
	sprite.set_light(CHARACTER_TINT if near_lamp else MOONLIGHT, brightness, false)
	sprite.rim_toward = lamp_side(at) if rim and near_lamp else 0.0


func _arrived() -> void:
	if checkpoint and arrived_at != "":
		Story.set_checkpoint(room_id, arrived_at)
	if enter_talk != "" and not Story.has_flag("seen_" + enter_talk):
		Story.set_flag("seen_" + enter_talk)
		await faded_in()
		Story.say(enter_talk)


func can_save() -> bool:
	return true


## Says a bark over Inky, once per visit.
func bark_once(id: String) -> void:
	if _barked.has(id):
		return
	_barked[id] = true
	var b := Story.bark_at(self, id, inky.feet + Vector2(0, -36))
	b.follow = inky


func _process(delta: float) -> void:
	super(delta)
	for p in _parallax:  # far layers lag behind the camera, on the 3 px grid
		p[0].position.x = floorf(cam.x * (1.0 - float(p[1])) / S) * S


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if _slash_t > 0.0:
		_slash_t -= delta
		_fx.queue_redraw()
	if input_blocked():
		return
	var exits = layout.get("exits")
	if exits is Dictionary:
		for name in exits:
			if _in_x(exits[name]["rect"]):
				_take_exit(name, exits[name])
				return
	_room_step(delta)


## Exits are walked into: only their x range counts (he may be mid-jump).
func _in_x(a: Array) -> bool:
	return inky.feet.x >= a[0] and inky.feet.x <= a[2]


func _take_exit(_name: String, exit: Dictionary) -> void:
	SceneManager.goto(exit["target"], exit["spawn"])


func _on_up() -> void:
	_try_doors()


func _on_interact() -> void:
	_try_doors()


func _try_doors() -> void:
	var doors: Dictionary = layout.get("doors", {})
	for name in doors:
		if doors[name].get("input", "") != "" and _in_x(doors[name]["rect"]):
			SceneManager.goto(doors[name]["target"], doors[name]["spawn"])
			return


## Per-room extras (barks at places), every physics frame while input is free.
func _room_step(_delta: float) -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if not input_blocked() and not event.is_echo() and event.is_action_pressed("attack"):
		_attack()
		return
	super(event)


## PLACEHOLDER attack: a short ink slash in front of Inky; it hits every enemy within reach on that side.
func _attack() -> void:
	if _attack_cd > 0.0 or not Story.has_flag("starter_item"):
		return
	_attack_cd = ATTACK_COOLDOWN
	_slash_t = 0.12
	_fx.queue_redraw()
	var dir := 1.0 if inky.facing == "right" else -1.0
	for f in foes.duplicate():
		var d: float = (f.feet.x - inky.feet.x) * dir
		if f.alive and d > -6.0 and d < ATTACK_REACH + f.reach and absf(inky.feet.y - f.feet.y) < 40.0:
			f.hit(inky.feet.x)


func _draw_fx() -> void:
	if _slash_t <= 0.0:
		return
	var dir := 1.0 if inky.facing == "right" else -1.0
	var o := inky.feet + Vector2(8 * dir, -20)
	for i in 7:  # a stepped arc of ink
		var p := o + Vector2((i if i < 4 else 6 - i) * 2 * dir + 4 * dir, i * 2.5)
		_fx.draw_rect(Rect2((p * S).floor(), Vector2(2 * S, 2 * S)), Color("0c0a14"))
		_fx.draw_rect(Rect2(((p + Vector2(dir, 0)) * S).floor(), Vector2(S, S)), Color("b6dcf6"))


func _foe_down() -> void:
	foes = foes.filter(func(f): return is_instance_valid(f) and f.alive)
	if foes.is_empty():
		_cleared()


## The room's fight is won: set the flag and pull the roots back from the east side.
func _cleared() -> void:
	if clear_flag != "":
		Story.set_flag(clear_flag)
	if _gate != null:
		for frame in [2, 1, 0]:
			await get_tree().create_timer(0.11).timeout
			_gate.region_rect = Rect2(frame * 24, 0, 24, 44)
		_gate.queue_free()
		_gate = null
	inky.walk_max = minf(float(layout["walk_x"][1]), width - 2.0)
