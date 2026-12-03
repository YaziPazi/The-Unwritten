class_name Region1Room
extends HkmRoom
## Shared base of the five region-1 rooms (forest F1, F2; ruin R1, R2, R3: miniboss.md section 11).
## One floor line; walking off the west or east edge changes room; the east side is closed (a tangle of
## roots at `gate_x`) until the room's enemies are down and its clear flag is set.
## PLACEHOLDER: the backdrop and props are drawn by code (Region1Backdrop) and the enemies are
## PlaceholderFoe; painted layers from the environment artist and the combat build's enemies replace
## them. Keep the room ids, the spawns (from_west, from_east, lamp) and the flags.

const FLOOR_Y := 140.0
const ATTACK_REACH := 22.0
const ATTACK_COOLDOWN := 0.28

var theme := "forest"
var width := 284.0
var west := {}  # {"room", "spawn"} ({} = wall)
var east := {}
var clear_flag := ""
var enter_talk := ""  # a one-line talk the first time Inky arrives
var foes: Array[PlaceholderFoe] = []
var gate_x := 0.0  # where the root tangle stands while the room is not cleared
var checkpoint := true

var _backdrop: Region1Backdrop
var _attack_cd := 0.0
var _slash_t := 0.0
var _fx: Node2D
var _barked := {}


func setup(id: String, room_theme: String, room_width: float) -> void:
	room_id = id
	theme = room_theme
	width = room_width
	size_native = Vector2(width, 160)
	layout = {"spawns": {"from_west": [14, FLOOR_Y], "from_east": [width - 14, FLOOR_Y]}}
	ambience = "res://audio/opening/roof_ambience_loop.ogg"
	ambience_db = -10.0
	_backdrop = Region1Backdrop.new(theme, size_native)
	add_child(_backdrop)


func finish() -> void:
	add_inky(FLOOR_Y, [6.0, width - 6.0])
	_fx = Node2D.new()
	_fx.draw.connect(_draw_fx)
	add_child(_fx)
	gate_x = width - 26.0
	if clear_flag != "" and not Story.has_flag(clear_flag) and not foes.is_empty():
		inky.walk_max = gate_x - 6.0
		_backdrop.gate_x = gate_x
	else:
		for f in foes:
			f.queue_free()
		foes.clear()


func add_foe(kind: String, x: float, hits: int) -> PlaceholderFoe:
	var f := PlaceholderFoe.new(kind, Vector2(x, FLOOR_Y), hits)
	foes.append(f)
	add_child(f)
	f.defeated.connect(_foe_down)
	return f


func add_readable(x: float, talk: String, prop: String) -> void:
	_backdrop.props.append([prop, x])
	add_child(Readable.new(Rect2(x - 12, FLOOR_Y - 40, 24, 40), talk))


func add_lamp(x: float, flag: String, lit := true) -> ReadingLamp:
	layout["spawns"]["lamp"] = [x - 12, FLOOR_Y]
	_backdrop.props.append(["lamp" if lit else "lamp_dark", x])
	var lamp := ReadingLamp.new(Rect2(x - 14, FLOOR_Y - 40, 28, 40), flag)
	lamp.enabled = lit
	add_child(lamp)
	if lit:
		add_child(LampGlow.new([[x, FLOOR_Y - 27, 12, "lamp"]]))
		lamps.append(Vector2(x, FLOOR_Y - 27))
	lamp.rested.connect(func(): Story.set_checkpoint(room_id, "lamp"))
	return lamp


func _arrived() -> void:
	if checkpoint and arrived_at != "":
		Story.set_checkpoint(room_id, arrived_at)
	if enter_talk != "" and not Story.has_flag("seen_" + enter_talk):
		Story.set_flag("seen_" + enter_talk)
		await faded_in()
		Story.say(enter_talk)


func can_save() -> bool:
	return true


## Says a bark over Inky once per visit.
func bark_once(id: String) -> void:
	if _barked.has(id):
		return
	_barked[id] = true
	var b := Story.bark_at(self, id, inky.feet + Vector2(0, -36))
	b.follow = inky


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if _slash_t > 0.0:
		_slash_t -= delta
		_fx.queue_redraw()
	if input_blocked():
		return
	if not west.is_empty() and inky.feet.x <= inky.walk_min + 0.5:
		_exit_west()
	elif not east.is_empty() and inky.feet.x >= width - 6.5:
		_exit_east()
	_room_step(delta)


func _exit_west() -> void:
	SceneManager.goto(west["room"], west["spawn"])


func _exit_east() -> void:
	SceneManager.goto(east["room"], east["spawn"])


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
	if _attack_cd > 0.0:
		return
	_attack_cd = ATTACK_COOLDOWN
	_slash_t = 0.12
	_fx.queue_redraw()
	var dir := 1.0 if inky.facing == "right" else -1.0
	for f in foes:
		var d := (f.feet.x - inky.feet.x) * dir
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
	for f in foes:
		if f.alive:
			return
	_cleared()


func _cleared() -> void:
	if clear_flag != "":
		Story.set_flag(clear_flag)
	await _backdrop.open_gate()
	inky.walk_max = width - 6.0
