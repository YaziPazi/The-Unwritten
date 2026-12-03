extends Region1Room
## F1, the moonlit forest edge past the Library's new door: one Dog-Ear (the J/K/L lesson in the combat
## build), the warning board. West goes home to the library. PLACEHOLDER visuals and enemy.


func _build() -> void:
	setup("region1_forest", "forest", 426)
	west = {"room": "library", "spawn": "from_region1"}
	east = {"room": "region1_forest2", "spawn": "from_west"}
	clear_flag = "r1_f1_cleared"
	enter_talk = "forest_enter"
	add_readable(96, "read_forest_board", "board")
	add_foe("dogear", 300, 3)
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 170:
		bark_once("FO-moon")
	if not foes.is_empty() and foes[0].alive and foes[0].feet.x - inky.feet.x < 60:
		bark_once("CB-sleep")


func _cleared() -> void:
	bark_once("CB-freed")
	super()
