extends Area2D
## Talk zone for an NPC: when Inky stands inside it a small prompt shows, and interact opens the
## Dialogue box with `lines`. Give it a CollisionShape2D child.

@export var speaker := "???"
@export var lines: PackedStringArray = ["..."]
@export var prompt_text := "E: Talk"
@export var prompt_offset := Vector2(0, -60)

var _prompt: Node2D


func _ready() -> void:
	add_to_group("interactable")
	monitorable = false
	_prompt = preload("res://scripts/prompt_bubble.gd").new()
	_prompt.text = prompt_text
	_prompt.position = prompt_offset
	add_child(_prompt)


func _physics_process(_delta: float) -> void:
	_prompt.visible = is_touching() and not Dialogue.is_open


func is_touching() -> bool:
	var player := SceneManager.get_player()
	return player != null and overlaps_body(player)


func interact() -> void:
	Dialogue.show_lines(speaker, lines)
