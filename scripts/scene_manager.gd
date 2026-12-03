extends CanvasLayer
## Room transitions (autoload "SceneManager"): fade to black, load the room, place Inky at the named
## spawn, fade back in. The fade is stepped (6 steps), like the rest of the game's animation.

const ROOMS := {
	"lobby": "res://scenes/rooms/lobby.tscn",
	"bar": "res://scenes/rooms/bar.tscn",
	"library": "res://scenes/rooms/library.tscn",
	"loft": "res://scenes/rooms/loft.tscn",
	"moon_roof": "res://scenes/rooms/moon_roof.tscn",
	"region1_f1": "res://scenes/rooms/region1_f1.tscn",
	"region1_f2": "res://scenes/rooms/region1_f2.tscn",
	"region1_r1": "res://scenes/rooms/region1_r1.tscn",
	"region1_r2": "res://scenes/rooms/region1_r2.tscn",
	"region1_r3": "res://scenes/rooms/region1_r3.tscn",
	"region1_forest": "res://scenes/rooms/region1_forest.tscn",
	"region1_forest2": "res://scenes/rooms/region1_forest2.tscn",
	"region1_ruin": "res://scenes/rooms/region1_ruin.tscn",
	"region1_ruin2": "res://scenes/rooms/region1_ruin2.tscn",
	"region1_boss": "res://scenes/rooms/region1_boss.tscn",
}
const FADE_STEPS := 6
const STEP_TIME := 0.05  # 6 steps x 50 ms = 0.3 s each way

var busy := false  # true during a fade: rooms and players ignore input
var pending_spawn := ""  # spawn name for the room being loaded
var pending_feet := Vector2.INF  # exact feet position (native px) when continuing a save

@onready var _black: ColorRect = $Black


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black.modulate.a = 0.0


## Fade out, load `room` and place Inky at `spawn`, fade in.
func goto(room: String, spawn: String) -> void:
	await _change(room, spawn, Vector2.INF)


## Continue from a save: same as goto, but at an exact position.
func goto_position(room: String, feet: Vector2) -> void:
	await _change(room, "", feet)


## Fade out, change to a scene that is not a room (the opening film, the end card), fade in.
func goto_scene(path: String) -> void:
	if busy:
		return
	busy = true
	await _fade(1.0)
	get_tree().paused = false
	Ambience.play("")
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0)
	busy = false


## Fade to black, run `action`, fade back in (the loft bed's rest placeholder).
func fade_through(action: Callable) -> void:
	if busy:
		return
	busy = true
	await _fade(1.0)
	action.call()
	await get_tree().create_timer(0.3, true, false, true).timeout
	await _fade(0.0)
	busy = false


func _change(room: String, spawn: String, feet: Vector2) -> void:
	if busy or not ROOMS.has(room):
		return
	busy = true
	await _fade(1.0)
	pending_spawn = spawn
	pending_feet = feet
	get_tree().paused = false
	get_tree().change_scene_to_file(ROOMS[room])
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0)
	busy = false


func _fade(to: float) -> void:
	var from := _black.modulate.a
	for i in range(1, FADE_STEPS + 1):
		await get_tree().create_timer(STEP_TIME, true, false, true).timeout
		_black.modulate.a = lerpf(from, to, float(i) / FADE_STEPS)
