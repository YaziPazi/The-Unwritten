class_name Room
extends Node2D
## Base for every room. Layout JSON coordinates are native pixels; rooms and characters are drawn with
## 3x3 pixels, so 1 character pixel = 1 room pixel. The room node itself is the world: the camera
## moves it by whole multiples of 3 screen px, clamped to the room.
## Subclasses fill in _build() (layers, NPCs, the player) and the _on_* input hooks.

const S := 3
const VIEW := Vector2(640, 480)
const CHARACTER_TINT := Color(1.0, 0.88, 0.76)

var room_id := ""
var mode := "hkm"  # "udlr" or "hkm", saved with the room
var layout: Dictionary
var size_native := Vector2.ZERO
var lamps: Array[Vector2] = []  # native positions of the room's lamps (for the character rim)
var rim_top := false
var player: Node2D  # Inky: exposes `feet` (native Vector2) and `place(feet)`
var cam := Vector2.ZERO  # top-left of the view, screen px
var ambience := ""  # looping bed for this room ("" = silence), see Ambience
var ambience_db := -6.0
var arrived_at := ""  # the spawn name Inky came in by ("" when continuing a save)


func _ready() -> void:
	add_to_group("pausable")
	_build()
	var feet: Vector2 = SceneManager.pending_feet
	if feet == Vector2.INF:
		feet = spawn_point(SceneManager.pending_spawn)
	arrived_at = SceneManager.pending_spawn if SceneManager.pending_feet == Vector2.INF else ""
	SceneManager.pending_feet = Vector2.INF
	SceneManager.pending_spawn = ""
	player.place(feet)
	_update_camera()
	Ambience.play(ambience, ambience_db)
	Music.enter_room(self)  # the room's track (scripts/music.gd); a shared track keeps playing
	_arrived.call_deferred()


## Runs once the room is in the tree and Inky is placed (the fade-in is still running).
func _arrived() -> void:
	pass


## Waits until the room change's fade has finished (for talks that start on arrival).
func faded_in() -> void:
	while SceneManager.busy:
		await get_tree().process_frame


func _build() -> void:
	pass


## Native position of a named spawn from the layout (the first spawn if the name is unknown).
func spawn_point(name: String) -> Vector2:
	var spawns: Dictionary = layout["spawns"]
	var p: Array = spawns.get(name, spawns.values()[0])
	return Vector2(p[0], p[1])


## A full-room layer: `tex` is either the shipped 3x image or a native one (then drawn at 3x).
func add_layer(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	if tex.get_size().x < size_native.x * S:
		s.scale = Vector2(S, S)
	add_child(s)
	return s


## Screen-side sign (-1 left, 1 right) of the lamp nearest to a native point; 0 if the room has none.
func lamp_side(p: Vector2) -> float:
	if lamps.is_empty():
		return 0.0
	var best := lamps[0]
	for l in lamps:
		if l.distance_squared_to(p) < best.distance_squared_to(p):
			best = l
	return -1.0 if best.x < p.x else 1.0


func light_sprite(sprite: LitSprite, at: Vector2, brightness := 1.0, rim := true) -> void:
	sprite.set_light(CHARACTER_TINT, brightness, rim_top and rim)
	sprite.rim_toward = lamp_side(at) if rim else 0.0


func _process(_delta: float) -> void:
	_update_camera()


func _update_camera() -> void:
	if player == null:
		return
	var room_px := size_native * S
	var target: Vector2 = player.feet * S - VIEW / 2.0 - Vector2(0, 16 * S)  # centre on his body
	target.x = clampf(target.x, 0.0, maxf(room_px.x - VIEW.x, 0.0))
	target.y = clampf(target.y, 0.0, maxf(room_px.y - VIEW.y, 0.0))
	cam = (target / S).floor() * S  # snap to the 3 px grid
	position = -cam


func input_blocked() -> bool:
	return SceneManager.busy or Talk.active or get_tree().paused or Story.event_running or cutscene


var cutscene := false  # a room script is moving things: input is locked


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked() or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		_on_interact()
	elif event.is_action_pressed("move_up"):
		_on_up()
	elif event.is_action_pressed("move_down"):
		_on_down()


func _on_interact() -> void:
	pass


func _on_up() -> void:
	pass


func _on_down() -> void:
	pass


static func rect(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])  # layout rects are [x0, y0, x1, y1]


func feet_in(a: Array) -> bool:
	var r := rect(a)
	return player.feet.x >= r.position.x and player.feet.x <= r.end.x \
			and player.feet.y >= r.position.y and player.feet.y <= r.end.y


func get_save_data() -> Dictionary:
	return {"room": room_id, "mode": mode, "x": player.feet.x, "y": player.feet.y}
