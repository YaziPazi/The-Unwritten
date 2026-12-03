extends Node
## Starts the scripted first-mission playthrough (tests/first15_flow.gd) as a child of the root, so it
## survives scene changes. Run headless:  godot --headless --path . res://tests/first15_flow.tscn


func _ready() -> void:
	var runner: Node = load("res://tests/first15_flow.gd").new()
	get_tree().root.add_child.call_deferred(runner)
