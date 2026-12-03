extends Node
## Starts a test runner script as a child of the root, so it survives scene changes.
@export_file("*.gd") var runner := ""


func _ready() -> void:
	var r: Node = load(runner).new()
	get_tree().root.add_child.call_deferred(r)
