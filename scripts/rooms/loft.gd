extends HkmRoom
## The loft above the library (art/rooms/library_v2/loft_bg.png, HKM side view).
## Down at the hatch goes back to the library (spawn from_loft, at the ladder's bottom). F at the bed
## rests (placeholder: a fade out and in). The left corner is Inky's corner: nothing is placed there.

const LAYOUT: JSON = preload("res://art/rooms/library_v2/loft_layout.json")
const DIR := "res://art/rooms/library_v2/"
# The room's lights [x, y, glow radius, kind], found from the brightest warm pixels in the art (the layout
# has none): the wall sconce by the bed, the bedside candle, the lamp by the shelves and a high candle.
# They glow (LampGlow) and set the side of the character rim.
const LIGHTS := [[23, 69, 8, "lamp"], [61, 84, 7, "candle"], [137, 91, 7, "lamp"], [170, 51, 5, "candle"]]


func _build() -> void:
	room_id = "loft"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	for l in LIGHTS:
		lamps.append(Vector2(l[0], l[1]))
	add_layer(load(DIR + "loft_bg.png"))
	add_child(FloatingBooks.new("loft"))
	add_inky(layout["floor_y"], layout["walk_x"])
	add_child(LampGlow.new(LIGHTS))


func _on_down() -> void:
	var hatch: Dictionary = layout["hatch"]
	if feet_in(hatch["zone"]):
		SceneManager.goto(hatch["target"], hatch["spawn"])


func _on_interact() -> void:
	if feet_in(layout["bed"]["zone"]):
		SceneManager.fade_through(func(): pass)  # rest placeholder
