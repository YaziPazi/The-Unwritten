extends Area2D
## Talk zone for an NPC: while Inky stands inside it a small "F" prompt shows above the NPC, and
## interact starts `conversation` (an id in data/conversations.json). Give it a CollisionShape2D child.

@export var conversation := ""
## Where the prompt's bottom-centre sits, relative to this zone (put it just above the NPC's head).
@export var prompt_offset := Vector2(0, -60)

var _prompt: Node2D


func _ready() -> void:
	add_to_group("interactable")
	monitorable = false
	_prompt = preload("res://scripts/prompt_bubble.gd").new()
	_prompt.position = prompt_offset
	add_child(_prompt)


func _physics_process(_delta: float) -> void:
	_prompt.visible = is_touching() and not Dialogue.is_open and not SceneManager.busy


func is_touching() -> bool:
	var player := SceneManager.get_player()
	return player != null and overlaps_body(player)


func interact() -> void:
	Dialogue.start(conversation)
