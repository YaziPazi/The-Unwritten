extends Region1Room
## R1, the ruin's entrance: broken arches, dark windows, the yellowed notice; a Spitter and a Dog-Ear in
## the combat build. PLACEHOLDER visuals and enemies.


func _build() -> void:
	setup("region1_ruin", "ruin", 360)
	west = {"room": "region1_forest2", "spawn": "from_east"}
	east = {"room": "region1_ruin2", "spawn": "from_west"}
	clear_flag = "r1_r1_cleared"
	enter_talk = "ruin_enter"
	add_readable(84, "read_ruin_notice", "notice")
	add_foe("dogear", 220, 3)
	add_foe("dogear", 290, 4)
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 130:
		bark_once("RU-windows")
