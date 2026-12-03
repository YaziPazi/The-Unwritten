extends Region1Room
## F2, deeper forest: two Dog-Ears, and the sliver of moon sunk in the roots. PLACEHOLDER visuals and enemies.


func _build() -> void:
	setup("region1_forest2", "forest", 426)
	west = {"room": "region1_forest", "spawn": "from_east"}
	east = {"room": "region1_ruin", "spawn": "from_west"}
	clear_flag = "r1_f2_cleared"
	add_readable(110, "read_forest_shard", "shard")
	add_foe("dogear", 250, 3)
	add_foe("dogear", 320, 3)
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 60:
		bark_once("FO-glow")
	if not foes.is_empty() and inky.feet.x > 180:
		bark_once("CB-pair")
