extends Room
## The lobby (art/rooms/lobby_v2/, UDLR top-down). See its FRAME.md:
## lobby_bg.png, then the props y-sorted with Inky by sort_y_native, then the chandelier on top.
## Solid rectangles, doors and the locked staircase come from lobby_layout.json.

const LAYOUT: JSON = preload("res://art/rooms/lobby_v2/lobby_layout.json")
const DIR := "res://art/rooms/lobby_v2/"
# Lamps for the character rim, estimated from the art (the layout has none): chandelier, the four
# door sconces, the fireplace, the desk lamp and the reception's green lamp.
const LAMPS := [Vector2(172, 112), Vector2(37, 44), Vector2(84, 44), Vector2(222, 44), Vector2(262, 44),
		Vector2(110, 70), Vector2(75, 102), Vector2(266, 130)]

var _inky: InkyUdlr
var _on_stairs := false  # the message shows once per touch


func _build() -> void:
	room_id = "lobby"
	mode = "udlr"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	lamps.assign(LAMPS)
	rim_top = true  # FRAME.md: rim on the top edge as well, so he reads on the dark floor
	add_layer(load(DIR + "lobby_bg.png"))

	var actors := Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	var props: Dictionary = layout["props"]
	for name in props:
		var p: Dictionary = props[name]
		var s := Sprite2D.new()
		s.texture = load(DIR + "props/%s.png" % name)
		s.centered = false
		s.scale = Vector2(S, S)
		# The node sits on the sort line so y-sorting compares it with Inky's feet.
		s.position = Vector2(p["native_pos"][0], p["sort_y_native"]) * S
		s.offset = Vector2(0, float(p["native_pos"][1]) - float(p["sort_y_native"]))
		if p["kind"] == "overhead":
			s.z_index = 10
			add_child(s)
		else:
			actors.add_child(s)

	_inky = InkyUdlr.new()
	_inky.room = self
	for a in layout["walls"]:
		_inky.solids.append(rect(a))
	for list in layout["props_collision"].values():
		for a in list:
			_inky.solids.append(rect(a))
	for a in layout["wall_props_collision"].values():
		_inky.solids.append(rect(a))
	actors.add_child(_inky)
	player = _inky


func _physics_process(_delta: float) -> void:
	if input_blocked():
		return
	var doors: Dictionary = layout["doors"]
	for name in doors:
		if feet_in(doors[name]["rect"]):
			SceneManager.goto(doors[name]["target"], doors[name]["spawn"])
			return
	var stairs: Dictionary = layout["locked_stairs"]
	var touching := _inky.touches(rect(stairs["rect"]))
	if touching and not _on_stairs:
		Talk.start([{"speaker": "", "text": stairs["message"]}])
	_on_stairs = touching
