extends HkmRoom
## The loft above the library (art/rooms/library_v2/loft_bg.png, HKM side view).
## Down at the hatch goes back to the library (spawn from_loft, at the ladder's bottom). F at the bed
## rests (placeholder: a fade out and in). The left corner is Inky's corner: nothing is placed there.

const LAYOUT: JSON = preload("res://art/rooms/library_v2/loft_layout.json")
const DIR := "res://art/rooms/library_v2/"
# Lamps for the character rim, estimated from the art (the layout has none): the wall sconce by the
# bed, the bedside candle, the lamp by the shelves and the window light.
const LAMPS := [Vector2(20, 72), Vector2(60, 86), Vector2(138, 92), Vector2(190, 35)]


func _build() -> void:
	room_id = "loft"
	layout = LAYOUT.data
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	lamps.assign(LAMPS)
	add_layer(load(DIR + "loft_bg.png"))
	add_child(FloatingBooks.new("loft"))
	add_inky(layout["floor_y"], layout["walk_x"])


func _on_down() -> void:
	var hatch: Dictionary = layout["hatch"]
	if feet_in(hatch["zone"]):
		SceneManager.goto(hatch["target"], hatch["spawn"])


func _on_interact() -> void:
	if feet_in(layout["bed"]["zone"]):
		SceneManager.fade_through(func(): pass)  # rest placeholder
