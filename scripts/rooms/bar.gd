extends HkmRoom
## The bar (art/rooms/bar_v2/, HKM side view). See its FRAME.md. Layers back to front: bar_bg.png,
## the bartender, bar_front.png, Shroomy, Inky, bar_edge_fade.png.
## NOTE: bar_layout.json is in room pixels (x3), unlike the other layouts; it is divided by 3 here.

const LAYOUT: JSON = preload("res://art/rooms/bar_v2/bar_layout.json")
const DIR := "res://art/rooms/bar_v2/"
const BARTENDER_LINE := "Sorry mate you're a little small for a drink! I do however have some refreshing juices if you'd like."
const SHROOMY_LINE := "Take the Powder Pear juice! It's delicious!!!"
# Glows [x, y, radius, kind] on the flames as they are painted: four lanterns, the pendant, the wall lamp
# and three candle groups. (bar_layout.json's candle points sit a little off the painted candles; its
# lights still set the character rim, as FRAME.md says.)
const GLOWS := [[52, 35, 9, "lamp"], [109, 34, 9, "lamp"], [155, 35, 9, "lamp"], [268, 35, 9, "lamp"],
		[124, 65, 8, "lamp"], [49, 75, 8, "lamp"], [164, 72, 6, "candle"], [211, 73, 6, "candle"],
		[245, 73, 7, "candle"]]

var _talk_zones := {}
var _bartender: BartenderNpc


func _build() -> void:
	room_id = "bar"
	layout = _to_native(LAYOUT.data)
	size_native = Vector2(layout["native_size"][0], layout["native_size"][1])
	var lights: Dictionary = layout["lights"]
	for key in ["lanterns", "pendants", "wall_lamp", "candles"]:
		for l in lights[key]:
			lamps.append(Vector2(l[0], l[1]))

	add_layer(load(DIR + "bar_bg.png"))
	_bartender = BartenderNpc.new()
	var bartender := _bartender
	bartender.mood = "cheerful" if Story.has_flag("met_bartender") else ""
	bartender.room = self
	bartender.counter_y = layout["counter_back_edge_y"]
	bartender.setup(_v(layout["bartender"]["feet"]))
	add_child(bartender)
	add_layer(load(DIR + "bar_front.png"))

	var shroomy := preload("res://scripts/apprentice_npc.gd").new()
	shroomy.room = self
	shroomy.setup(_v(layout["apprentice"]["feet"]))
	add_child(shroomy)
	add_inky(layout["floor_y"], layout["walk_x"])
	shroomy.inky = inky
	add_layer(load(DIR + "bar_edge_fade.png"))
	add_child(LampGlow.new(GLOWS))
	_talk_zones = layout["talk_zones"]


func _physics_process(_delta: float) -> void:
	if input_blocked():
		return
	var exit: Dictionary = layout["exits"]["to_lobby"]
	if inky.feet.x >= exit["rect"][0]:
		SceneManager.goto(exit["target"], exit["spawn"])


func _on_interact() -> void:
	if _in_zone_x(_talk_zones["bartender"]):
		if Story.has_flag("met_bartender"):
			Story.say("bartender_repeat")
		else:
			await Story.say("bartender_first")
			Story.set_flag("met_bartender")
			_bartender.mood = "cheerful"  # he has had a customer
	elif _in_zone_x(_talk_zones["apprentice"]):
		if not Story.has_flag("met_bartender"):
			talk_line("shroomy", SHROOMY_LINE)  # her canon line; the longer talk needs the juice first
		elif Story.has_flag("met_shroomy"):
			Story.say("shroomy_repeat")
		else:
			await Story.say("shroomy_first")
			Story.set_flag("met_shroomy")


## The talk zones end at y 440 but the floor line is 441, so only their x range is checked.
func _in_zone_x(a: Array) -> bool:
	return inky.feet.x >= a[0] and inky.feet.x <= a[2]


## Converts the room-pixel numbers this script uses to native px (exact: they are all multiples of 3,
## except the floor line 441 / 3 = 147 and the exit 838 / 3).
func _to_native(src: Dictionary) -> Dictionary:
	var d := src.duplicate(true)
	var k := float(S)
	d["floor_y"] = src["floor_y"] / k
	d["counter_back_edge_y"] = src["counter_back_edge_y"] / k
	d["walk_x"] = [src["walk_x"][0] / k, src["walk_x"][1] / k]
	d["bartender"]["feet"] = _div(src["bartender"]["feet"])
	d["apprentice"]["feet"] = _div(src["apprentice"]["feet"])
	d["spawns"]["from_lobby"] = [src["spawns"]["from_lobby"][0] / k, src["floor_y"] / k]
	d["exits"]["to_lobby"]["rect"] = _div(src["exits"]["to_lobby"]["rect"])
	for z in src["talk_zones"]:
		d["talk_zones"][z] = _div(src["talk_zones"][z])
	for key in src["lights"]:
		if src["lights"][key] is Array:
			d["lights"][key] = src["lights"][key].map(func(p): return _div(p))
	return d


func _div(a: Array) -> Array:
	return a.map(func(v): return v / float(S))


func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])
