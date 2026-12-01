extends Node
## SceneManager (autoload): moves Inky between rooms with a stepped fade to black.
##
## Each room scene has a "Spawns" node holding Spawn markers (scripts/spawn.gd), one per door,
## named after where Inky comes from (for example "from_library"). A Door calls
## SceneManager.change_room("res://scenes/rooms/lobby.tscn", "from_library"); the new room loads and
## Inky is placed on that marker, facing the way the marker says.
## A room opened directly (New Game, or F6 in the editor) uses the spawn named "start" if it has one.

signal room_changed(room: Node)

const FADE_STEPS := 6          # stepped fade, like the pause veil (no smooth tween)
const FADE_STEP_TIME := 0.05   # seconds per step -> 0.3 s out, 0.3 s in

## True while a fade or room load is running. Players ignore input while this is set.
var busy := false
var current_spawn := ""

var _layer: CanvasLayer
var _veil: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0
	_layer.add_child(_veil)
	# Place Inky in the room the game started in.
	_place_player.call_deferred("start")


## Fade out, swap to `scene_path`, put Inky on the spawn called `spawn_name`, fade in.
func change_room(scene_path: String, spawn_name: String) -> void:
	if busy:
		return
	busy = true
	await _fade(0.0, 1.0)
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneManager: could not load %s (error %d)" % [scene_path, err])
		await _fade(1.0, 0.0)
		busy = false
		return
	await get_tree().scene_changed
	_place_player(spawn_name)
	await _fade(1.0, 0.0)
	busy = false


## Web builds only: publish a little state to the page (window.unwritten) so a browser test can
## see which screen is up. Does nothing on other platforms.
func _process(_delta: float) -> void:
	if not OS.has_feature("web"):
		return
	var room := get_tree().current_scene
	var p := get_player()
	var state := {
		"scene": room.name if room else "",
		"busy": busy,
		"inky": [p.global_position.x, p.global_position.y] if p else [],
		"touch": TouchControls.active and TouchControls._root.visible,
		"dialogue": Dialogue.is_open,
	}
	JavaScriptBridge.eval("window.unwritten = %s;" % JSON.stringify(state), true)


func get_player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _place_player(spawn_name: String) -> void:
	var room := get_tree().current_scene
	if room == null:
		return
	var spawn := room.get_node_or_null("Spawns/" + spawn_name) as Node2D
	var player := get_player()
	if spawn and player:
		player.global_position = spawn.global_position
		if player.has_method("face") and "facing" in spawn:
			player.face(spawn.facing)
		if player.has_method("snap_camera"):
			player.snap_camera()
	elif spawn == null and spawn_name != "start":
		push_warning("SceneManager: room %s has no spawn '%s'" % [room.name, spawn_name])
	current_spawn = spawn_name
	room_changed.emit(room)


func _fade(from: float, to: float) -> void:
	for i in range(1, FADE_STEPS + 1):
		_veil.modulate.a = lerpf(from, to, float(i) / FADE_STEPS)
		await get_tree().create_timer(FADE_STEP_TIME, true, false, true).timeout
