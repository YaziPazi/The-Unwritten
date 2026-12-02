extends Node
## Starts the scripted playtest (tests/playtest_runner.gd) as a child of the root, so it survives
## scene changes. Run headless:  godot --headless --path . res://tests/playtest.tscn


func _ready() -> void:
	var runner: Node = load("res://tests/playtest_runner.gd").new()
	get_tree().root.add_child.call_deferred(runner)
