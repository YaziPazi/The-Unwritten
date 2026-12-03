class_name StarterChoice
extends Node2D
## The starter choice in the library (design v2, section 1; contract in studio/status/integrator.md):
##   var s = load("res://scenes/starter/starter_choice.tscn").instantiate(); room.add_child(s)
##   s.begin(room); var item = await s.chosen      # "nib" | "hardcover" ("book" is never emitted yet)
## Flow: the Librarian's four boxes (starter_intro), the goose and three ink stands are drawn in, then
## Inky is free: walking into a stand picks that item up (the one in his hand goes back; 1 s re-pick lock),
## the first pick-up of each gets a floating bark, J / K / L work on the practice goose (real ring, no
## damage, "ting!" / "thud"), and Up / F at the desk while holding an item asks "That one?" (yes / not yet).
## THE BOOK: greyed out, "not ready yet" (Yazzy has not decided it, and no book combat frames exist):
## its stand shows the book dimmed; touching it only gets the Librarian's line BK-book-grey.
## This is the one place outside combat rooms where J / K / L work. Interact and Up are owned by this
## scene while it runs (no door, no ladder: the choice is made first; the door gets starter_gate_door).

signal chosen(item: String)

const ITEMS := "res://art/combat/items/"
const GOOSE_X := 172.0
const STANDS := {"nib": 210.0, "hardcover": 228.0, "book": 246.0}
const PICK_RANGE := 5.0
const REPICK_LOCK_F := 60

var room: HkmRoom
var arena: CombatArena
var goose: PracticeGoose
var held := ""
var running := false

var _stand_nodes := {}  # id -> {stand: Sprite2D, item: Sprite2D}
var _lock := 0
var _lock_id := ""
var _barked := {}
var _grey_cd := 0
var _busy := false
var _floor := 199.0
var _desk_at := Vector2(300, 150)
var _first_hit := false


func begin(p_room: HkmRoom) -> void:
	room = p_room
	_floor = room.inky.floor_y
	z_index = 1
	var zones: Dictionary = room.layout.get("talk_zones", {})
	if room.layout.has("librarian"):
		var f: Array = room.layout["librarian"]["feet"]
		_desk_at = Vector2(float(f[0]), float(f[1]) - 52.0)
	_run()


func _set_cutscene(on: bool) -> void:
	if "cutscene" in room:
		room.cutscene = on


func _run() -> void:
	# 1. the four boxes; the goose and the stands are drawn on the last one
	_set_cutscene(true)
	var st := CombatStory.story()
	if not CombatStory.has_flag("starter_intro_seen"):
		CombatStory.set_flag("starter_intro_seen")
		if st != null and st.has_method("say_events"):
			await st.say_events("starter_intro", {"draw_goose_and_stands": _draw_in})
		else:
			await CombatStory.say("starter_intro")
	if arena == null:
		await _draw_in()
	# 2. free play
	_set_cutscene(false)
	running = true


## The Librarian draws them: the stands and the goose step in one after another (stepped, no fades).
func _draw_in() -> void:
	arena = CombatArena.new()
	room.add_child(arena)
	arena.setup(room, "none", _floor, room.inky.walk_min - 2.0, room.inky.walk_max + 2.0)
	arena.hud.origin = Vector2(6, 20)
	arena.hud.visible = false
	arena.comp.harmless = true
	arena.comp.refill_on_down = true
	arena.events.deflected.connect(_on_deflect)
	arena.events.hit_landed.connect(_on_hit)
	for id in ["nib", "hardcover", "book"]:
		var x: float = STANDS[id]
		var stand := _sprite(ITEMS + "stand_ink.png", Vector2(x - 6, _floor - 10))
		var world := "%s_world.png" % id
		var tex: Texture2D = load(ITEMS + world)
		var item := _sprite(ITEMS + world, Vector2(x - floorf(tex.get_width() / 2.0), _floor - 10 - tex.get_height()))
		if id == "book":
			item.modulate = Color(0.42, 0.42, 0.5)  # greyed out: not ready yet
		_stand_nodes[id] = {"stand": stand, "item": item}
		await _blink_in([stand, item])
	goose = PracticeGoose.new()
	goose.setup(arena, GOOSE_X)
	arena.add_enemy(goose)
	goose.ring_started.connect(func(_k, _f): arena.arm_glyph("k"), CONNECT_ONE_SHOT)
	await _blink_in([goose])


func _sprite(path: String, native_top_left: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.scale = Vector2(Room.S, Room.S)
	s.position = native_top_left.round() * Room.S
	s.visible = false
	add_child(s)
	return s


func _blink_in(nodes: Array) -> void:
	for i in 4:
		for n in nodes:
			n.visible = i % 2 == 1
		await get_tree().create_timer(0.07).timeout
	for n in nodes:
		n.visible = true


func _physics_process(_delta: float) -> void:
	if not running or _busy or room.input_blocked():
		return
	_lock = maxi(_lock - 1, 0)
	_grey_cd = maxi(_grey_cd - 1, 0)
	var x: float = room.inky.feet.x
	if not room.inky.on_floor():
		return
	for id in STANDS:
		if absf(x - float(STANDS[id])) > PICK_RANGE:
			continue
		if id == "book":
			if _grey_cd == 0:
				_grey_cd = 240
				arena.bark(CombatStory.bark_text("BK-book-grey"), _desk_at, 150, 0.0)
		elif id != held and not (_lock > 0 and _lock_id == id):
			_pick_up(id)


func _pick_up(id: String) -> void:
	if held != "":
		_stand_nodes[held]["item"].visible = true
		_lock_id = held  # the one just put back can't be re-picked for 1 s (no flicker on the edge)
		_lock = REPICK_LOCK_F
	held = id
	_stand_nodes[id]["item"].visible = false
	arena.comp.set_item(id)
	arena.hud.visible = true
	arena.fx.spawn("catch", room.inky.feet + Vector2(0, -16), 1)
	arena.arm_glyph("j")
	if not _barked.has(id):
		_barked[id] = true
		arena.bark(CombatStory.bark_text("BK-" + id), _desk_at, 150, 0.0)


func _on_deflect(_attacker: Node, _f: int) -> void:
	if not _barked.has("l"):
		_barked["l"] = true
		arena.arm_glyph("l")


func _on_hit(_a: Node, _t: Node, _d: int, _k: String) -> void:
	if _first_hit:
		return
	_first_hit = true
	arena.bark(CombatStory.bark_text("BK-goose-inky"), room.inky, 90, 38.0)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(arena):
		arena.bark(CombatStory.bark_text("BK-goose-lib"), _desk_at, 150, 0.0)


# --- the desk: Up / F while holding an item ---------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not running or event.is_echo():
		return
	var talk := get_node_or_null("/root/Talk")
	if talk != null and talk.active:
		return  # (Integrator) a talk box is open: F belongs to it (this node gets input before the Talk autoload)
	if not (event.is_action_pressed("interact") or event.is_action_pressed("move_up")):
		return
	if _busy or room.input_blocked():
		return  # a talk box is open (it needs the press), or a fade is running
	# This scene owns interact / up while it runs: the room's doors and ladder wait for the choice.
	get_viewport().set_input_as_handled()
	if not room.inky.on_floor():
		return
	var zones: Dictionary = room.layout.get("talk_zones", {})
	var doors: Dictionary = room.layout.get("doors", {})
	if zones.has("librarian") and room.feet_in(zones["librarian"]):
		if held != "":
			_confirm()
	elif doors.has("to_lobby") and room.feet_in(doors["to_lobby"]["rect"]):
		_gate()


func _gate() -> void:
	_busy = true
	await CombatStory.say("starter_gate_door")
	_busy = false


func _confirm() -> void:
	_busy = true
	arena.active = false
	var yes := true
	var st := CombatStory.story()
	if st != null and st.has_method("play"):
		await st.play(st.dialogue("starter_confirm"))
		var talk := get_node_or_null("/root/Talk")
		if talk != null and "choice" in talk:
			yes = int(talk.choice) == 0
	if not yes:
		arena.active = true
		_busy = false
		return
	running = false
	_set_cutscene(true)
	await CombatStory.say("starter_chosen_" + held)
	# the two others go back in the drawer; the stands and the goose step out
	var nodes: Array = [goose]
	for id in _stand_nodes:
		nodes.append(_stand_nodes[id]["stand"])
		nodes.append(_stand_nodes[id]["item"])
	for i in 4:
		for n in nodes:
			if is_instance_valid(n):
				n.visible = i % 2 == 0 and not (n is Sprite2D and n == _stand_nodes[held]["item"])
		await get_tree().create_timer(0.07).timeout
	for n in nodes:
		if is_instance_valid(n):
			n.visible = false
	var item := held
	arena.detach()
	arena = null
	chosen.emit(item)
