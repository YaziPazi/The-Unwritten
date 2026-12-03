extends Region1Room
## R1, the ruin's front: a Dog-Ear and a Spitter (in the combat build), the yellowed notice.


func _build() -> void:
	setup("r1", "r1_r1_cleared")
	enter_talk = "ruin_enter"
	add_layout_foes()
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 90:
		bark_once("RU-windows")
