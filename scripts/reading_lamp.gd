class_name ReadingLamp
extends Interactable
## A reading lamp: the save point. F inside its zone shows `lamp_save`, saves the game, then "Saved."
## (or a "Not saved" line if the write failed), sets `flag` and emits Story.lamp_rested (combat refills
## Inky's drops). The lamp's glow itself is drawn by the room (LampGlow), like every other light.

signal rested

var flag := ""


func _init(r: Rect2 = Rect2(), lamp_flag := "") -> void:
	super(r)
	flag = lamp_flag


func activate() -> void:
	Ambience.sfx("res://audio/sfx/combat/lamp_light.ogg", -3.0)
	Music.lamp_phrase()  # ducks the room music under the save phrase
	await Story.say("lamp_save")
	if flag != "":
		Story.set_flag(flag)
	Story.lamp_rested.emit()
	rested.emit()
	var ok := SaveGame.save_current()
	Ambience.sfx("res://audio/sfx/combat/drop_refill.ogg", -6.0)
	if ok:
		Ambience.sfx("res://audio/sfx/combat/save_chime.ogg", -7.0)
	await Story.play(Story.dialogue("lamp_save_confirm") if ok else [{"speaker": "", "text": "Not saved."}])
