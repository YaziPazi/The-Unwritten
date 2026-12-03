class_name Readable
extends Interactable
## A thing Inky can read (a ledger, a sign, a plaque): F inside its zone shows the talk `talk_id` from the
## dialogue data (written as room messages, speaker ""). Sets the flag "read_<talk_id>" the first time.

var talk_id := ""


func _init(r: Rect2 = Rect2(), id := "") -> void:
	super(r)
	talk_id = id


func activate() -> void:
	await Story.say(talk_id)
	Story.set_flag("read_" + talk_id)
