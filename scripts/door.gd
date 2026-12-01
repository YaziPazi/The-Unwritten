extends Area2D
## A door to another room. Give it a CollisionShape2D child covering the doorway.
## Walking into it shows a small prompt, then (after `auto_delay`) SceneManager fades to the target
## room. Pressing interact while touching it goes at once. Inky lands on `target_spawn` there.

@export_file("*.tscn") var target_scene := ""
@export var target_spawn := ""
@export var label := "Door"
## Seconds the prompt shows before the fade starts when Inky just walks in.
@export var auto_delay := 0.35
## Where the prompt sits, relative to the door.
@export var prompt_offset := Vector2(0, -16)

var _prompt: Node2D
var _touching := false
var _armed := false   # false while Inky spawned inside the door; set once he has stepped off
var _timer := 0.0
var _going := false


func _ready() -> void:
	add_to_group("interactable")
	monitorable = false
	_prompt = preload("res://scripts/prompt_bubble.gd").new()
	_prompt.text = "> " + label
	_prompt.position = prompt_offset
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	var player := SceneManager.get_player()
	var touching := player != null and overlaps_body(player)
	if not _armed:
		_armed = not touching
		return
	if touching != _touching:
		_touching = touching
		_timer = 0.0
	_prompt.visible = touching or _going
	if touching and not _going:
		_timer += delta
		if _timer >= auto_delay:
			go()


func is_touching() -> bool:
	return _armed and _touching


## Called by Inky when interact is pressed while touching the door.
func interact() -> void:
	go()


func go() -> void:
	if _going or SceneManager.busy:
		return
	_going = true
	_prompt.visible = true
	SceneManager.change_room(target_scene, target_spawn)
