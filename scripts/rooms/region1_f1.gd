extends Region1Room
## F1, the moonlit forest edge past the Library's new door: one Dog-Ear (the J/K/L lesson in the combat
## build) and the warning board. The door in the west tree goes home (Up or F).


func _build() -> void:
	setup("f1", "r1_f1_cleared")
	enter_talk = "forest_enter"
	add_layout_foes()
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 120:
		bark_once("FO-moon")
	if not foes.is_empty() and foes[0].feet.x - inky.feet.x < 50:
		bark_once("CB-sleep")


func _cleared() -> void:
	bark_once("CB-freed")
	super()
