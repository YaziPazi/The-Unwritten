extends Region1Room
## F2, the leaning wood: two Dog-Ears, and the sliver of moon sunk in the roots.


func _build() -> void:
	setup("f2", "r1_f2_cleared")
	add_layout_foes()
	finish()


func _room_step(_delta: float) -> void:
	if inky.feet.x > 60:
		bark_once("FO-glow")
	if foes.size() == 2 and inky.feet.x > 84:
		bark_once("CB-pair")
