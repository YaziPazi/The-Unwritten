extends HkmRoom
## The loft above the library (art/rooms/library_v2/, HKM side view): Inky's corner, with the skylight in
## the gable over the red bed. Layers: loft_bg_skylight_nobed (the room without the bed), the bed sprite
## (moonlit), the floating books, Inky.
## Arriving by `from_roof` he drops out of the skylight and lands ON the bed (a soft thump, the bed gives
## 1 px), then steps off it to the floor. Down at the hatch goes to the library (spawn from_loft).
## F at the bed rests (placeholder: a fade out and in).

const LAYOUT: JSON = preload("res://art/rooms/library_v2/loft_layout.json")
const DIR := "res://art/rooms/library_v2/"
# The room's lights [x, y, glow radius, kind], found from the brightest warm pixels in the art (the layout
# has none): the wall sconce by the bed, the bedside candle, the lamp by the shelves and a high candle.
# They glow (LampGlow) and set the side of the character rim.
const LIGHTS := [[23, 69, 8, "lamp"], [61, 84, 7, "candle"], [137, 91, 7, "lamp"], [170, 51, 5, "candle"]]
const BED_POS := Vector2(18, 108)  # the bed sprite's top-left (native), from loft_skylight.py
const BED_TOP_Y := 117.0  # where his feet rest on the mattress
const BED_X := [24.0, 84.0]  # the mattress, left to right
const SKYLIGHT_DROP := Vector2(57, 34)  # under the skylight frame (x 50-64, y 15-30)

var _bed: Sprite2D
var _on_bed := false
var _bed_dip := 0.0


func _build() -> void:
	room_id = "loft"
	layout = LAYOUT.data.duplicate(true)
	layout["spawns"]["from_roof"] = [SKYLIGHT_DROP.x, SKYLIGHT_DROP.y]
	size_native = Vector2(layout["room_native_size"][0], layout["room_native_size"][1])
	for l in LIGHTS:
		lamps.append(Vector2(l[0], l[1]))
	add_layer(load(DIR + "loft_bg_skylight_nobed_native_284x160.png"))
	_bed = Sprite2D.new()
	_bed.texture = load(DIR + "loft_bed_moonlit.png")
	_bed.centered = false
	_bed.scale = Vector2(S, S)
	_bed.position = BED_POS * S
	add_child(_bed)
	add_child(FloatingBooks.new("loft"))
	add_inky(layout["floor_y"], layout["walk_x"])
	add_child(LampGlow.new(LIGHTS))
	if SceneManager.pending_spawn == "from_roof" and SceneManager.pending_feet == Vector2.INF:
		_on_bed = true
		inky.floor_y = BED_TOP_Y  # he lands on the mattress first


func _arrived() -> void:
	if arrived_at == "from_roof":
		# He hangs out of sight in the skylight until the fade has lifted, so the whole drop is seen.
		inky.set_physics_process(false)
		inky.visible = false
		await faded_in()
		await get_tree().create_timer(0.25).timeout
		Ambience.sfx("res://audio/opening/drop_whoosh.ogg", -6.0)
		inky.visible = true
		inky.set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _bed_dip > 0.0:
		_bed_dip -= delta
		_bed.position.y = (BED_POS.y + (1 if _bed_dip > 0.0 else 0)) * S
	if not _on_bed:
		return
	if inky.landed_now:
		Ambience.sfx("res://audio/opening/bed_thump.ogg")
		_bed_dip = 0.2
	# Off the mattress: the floor is the floor again and he drops the last few pixels.
	if inky.feet.x < BED_X[0] or inky.feet.x > BED_X[1]:
		_on_bed = false
		inky.floor_y = layout["floor_y"]
		inky.place(inky.feet)


func _on_down() -> void:
	var hatch: Dictionary = layout["hatch"]
	if feet_in(hatch["zone"]):
		SceneManager.goto(hatch["target"], hatch["spawn"])


func _on_interact() -> void:
	if feet_in(layout["bed"]["zone"]):
		SceneManager.fade_through(func(): pass)  # rest placeholder
