extends Area2D
## A door to another room. Give it a CollisionShape2D child covering the doorway.
## While Inky touches it, a small "F" prompt shows; pressing interact (F / Enter / pad X) makes
## SceneManager fade to black and load `target_scene`, placing Inky on its spawn `target_spawn`.

@export_file("*.tscn") var target_scene := ""
@export var target_spawn := ""
@export var label := "Door"
## Where the prompt's bottom-centre sits, relative to the door.
@export var prompt_offset := Vector2(0, -16)

var _prompt: Node2D
var _going := false


func _ready() -> void:
	add_to_group("interactable")
	monitorable = false
	_prompt = preload("res://scripts/prompt_bubble.gd").new()
	_prompt.position = prompt_offset
	add_child(_prompt)


func _physics_process(_delta: float) -> void:
	_prompt.visible = is_touching() and not SceneManager.busy and not Dialogue.is_open


func is_touching() -> bool:
	var player := SceneManager.get_player()
	return player != null and overlaps_body(player)


## Called by Inky when interact is pressed while touching the door.
func interact() -> void:
	if _going or SceneManager.busy:
		return
	_going = true
	SceneManager.change_room(target_scene, target_spawn)
