extends Room
## The lobby (art/rooms/lobby_v2/, UDLR top-down). See its FRAME.md:
## lobby_bg.png, then the props y-sorted with Inky by sort_y_native, then the chandelier on top.
## Solid rectangles, doors and the locked staircase come from lobby_layout.json.

const LAYOUT: JSON = preload("res://art/rooms/lobby_v2/lobby_layout.json")
const DIR := "res://art/rooms/lobby_v2/"
# The room's lights [x, y, glow radius, kind], found from the brightest warm pixels in the art (the layout
# has none): three door sconces, the standing lamp, the fireplace, two desk candles, the desk lamp and the
# chandelier's six candles. They glow (LampGlow) and set the side of the character rim.
const LIGHTS := [[37, 44, 8, "lamp"], [84, 44, 8, "lamp"], [223, 44, 8, "lamp"], [84, 65, 9, "lamp"],
		[110, 69, 12, "candle"], [37, 98, 6, "candle"], [62, 101, 5, "candle"], [75, 101, 9, "lamp"],
		[160, 107, 7, "candle"], [183, 107, 7, "candle"], [152, 115, 7, "candle"], [191, 115, 7, "candle"],
		[161, 122, 7, "candle"], [183, 122, 7, "candle"]]

const BAR_HINT_AT := Vector2(249, 100)  # just below the bar door
const BAR_HINT_RADIUS := 34.0

var _inky: InkyUdlr
var _on_stairs := false  # the message shows once per touch


func _build() -> void:
	room_id = "lobby"
	mode = "udlr"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	for l in LIGHTS:
		lamps.append(Vector2(l[0], l[1]))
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
	add_child(LampGlow.new(LIGHTS))


func _arrived() -> void:
	# The opening ends the first time Inky steps into the lobby (script v3, Part 5): saving is allowed from here.
	if Story.has_flag("met_librarian") and not Story.has_flag("opening_done"):
		Story.set_flag("opening_done")
		await faded_in()
		Story.say("lobby_first_enter")


func _physics_process(_delta: float) -> void:
	if input_blocked():
		return
	if not Story.has_flag("met_bartender") and not Story.has_flag("bar_hint_seen") \
			and _inky.feet.distance_to(BAR_HINT_AT) < BAR_HINT_RADIUS:
		Story.set_flag("bar_hint_seen")
		Story.say("lobby_bar_door_hint")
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
