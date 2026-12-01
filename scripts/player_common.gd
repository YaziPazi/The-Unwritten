class_name PlayerCommon
## Shared helpers for both Inky controllers (UDLR and HKM).


## True while a fade or dialogue is running: Inky ignores movement input.
static func input_locked() -> bool:
	return SceneManager.busy or Dialogue.is_open


## Handles the interact button. Returns true if something used the press.
static func handle_interact(player: Node2D) -> bool:
	if not Input.is_action_just_pressed("interact"):
		return false
	if Dialogue.is_open:
		Dialogue.advance()
		return true
	if SceneManager.busy:
		return false
	# Nearest interactable Inky is touching wins.
	var best: Node2D = null
	var best_d := INF
	for node in player.get_tree().get_nodes_in_group("interactable"):
		if node.has_method("is_touching") and node.is_touching():
			var d: float = node.global_position.distance_to(player.global_position)
			if d < best_d:
				best_d = d
				best = node
	if best:
		best.interact()
		return true
	return false
