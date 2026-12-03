class_name CombatStory
## The combat rooms' link to the Integrator's story layer (autoload "Story": flags, dialogue, barks,
## checkpoints; scripts Banner, Bark, ReadingLamp, Readable). Everything is looked up at run time, so the
## combat branch also runs on its own (tests, the test room): without Story, flags live here, talks are
## skipped and barks use the fallback lines below (copies of narrative/dialogue_first15.json v3).

const FALLBACK_BARKS := {
	"CB-sleep": "...it's asleep.", "CB-first-hit": "...sorry.", "CB-folded": "...it went hard.",
	"CB-first-deflect": "...oh.", "CB-hurt-first": "ow...", "CB-freed": "...it's just a page.",
	"CB-pair": "...two?", "CB-low-drops": "...lamp. need a lamp.", "FO-moon": "...it's so far up.",
	"FO-glow": "...is that a light?", "FO-dogears-flee": "...they're running away?", "RU-windows": "...all dark.",
	"RU-book-glint": "...is that it?",
	"OV-B1": "—did you lock the back door?", "OV-B1-inky": "...i. um. ...what door?",
	"OV-B2": "—Bea? Bea, come and look—", "OV-B2-inky": "...oh. that's... that's bea.",
	"OV-low": "—we're out of milk again.", "OV-low-drops": "n-no. not yet. not yet...",
	"OV-B3": "—can you leave the light on?", "OV-B4": "...um. hi, bea.",
	"BK-nib": "It's quick, if you're quick...", "BK-hardcover": "That's for not getting hit. Mostly.",
	"BK-book-grey": "Not that one. It's not ready yet.", "BK-goose-inky": "...sorry.",
	"BK-goose-lib": "Oh, you don't have to say sorry to the—",
}

static var _flags := {}
## Carried from room to room (and refilled at lamps and on a respawn).
static var drops := -1  # -1 = full
static var item_override := ""  # tests / the test room


static func story() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("Story") if loop is SceneTree else null


static func has_flag(name: String) -> bool:
	var s := story()
	if s != null:
		return s.has_flag(name)
	var v = _flags.get(name, false)
	return v != null and not (v is bool and not v) and not (v is String and v == "")


static func get_flag(name: String, default: Variant = false) -> Variant:
	var s := story()
	return s.get_flag(name, default) if s != null else _flags.get(name, default)


static func set_flag(name: String, value: Variant = true) -> void:
	var s := story()
	if s != null:
		s.set_flag(name, value)
	else:
		_flags[name] = value


static func reset_local() -> void:
	_flags.clear()
	drops = -1
	item_override = ""


## The starter item Inky carries ("nib" if none was chosen yet: test entry straight into a region room).
static func item() -> String:
	if item_override != "":
		return item_override
	var it := str(get_flag("starter_item", ""))
	return it if it in ["nib", "hardcover"] else "nib"


static func bark_text(id: String) -> String:
	var s := story()
	if s != null and s.has_method("bark"):
		var t := str(s.bark(id).get("text", ""))
		if t != "":
			return t
	return FALLBACK_BARKS.get(id, "")


## A floating line over `who` (a node with `feet`), `up` native px above its feet.
static func bark(arena: CombatArena, id: String, who: Node2D, up := 40.0) -> void:
	var s := story()
	if s != null and s.has_method("bark_at"):
		var b = s.bark_at(arena.host, id, who.feet + Vector2(0, -up))
		if b != null and "follow" in b:
			# follow the speaker, but keep the line inside the view (he is often against a wall)
			var anchor := _BarkAnchor.new()
			anchor.who = who
			anchor.host = arena.host
			anchor.half = CombatText.width(bark_text(id)) / float(arena.host.camera_scale) + 4.0  # half the UI width in native px
			b.add_child(anchor)
			b.follow = anchor
			b.follow_offset = Vector2(0, -up)
		return
	arena.bark(bark_text(id), who, 120, up)


## Plays a talk from the dialogue data and waits for it to close (nothing without Story).
static func say(id: String) -> void:
	var s := story()
	if s != null and s.has_method("say") and (not s.has_method("has_dialogue") or s.has_dialogue(id)):
		await s.say(id)


static func set_checkpoint(room: String, spawn: String) -> void:
	var s := story()
	if s != null and s.has_method("set_checkpoint"):
		s.set_checkpoint(room, spawn)
	_flags["checkpoint"] = {"room": room, "spawn": spawn}


## Inky is out of drops: back to the checkpoint with full drops.
static func respawn() -> void:
	drops = -1
	var s := story()
	if s != null and s.has_method("respawn"):
		await s.respawn()
		return
	var cp: Dictionary = _flags.get("checkpoint", {"room": "region1_forest", "spawn": "from_west"})
	await SceneManager.goto(str(cp["room"]), str(cp["spawn"]))


static func card_title(id: String, fallback: String) -> String:
	var s := story()
	if s != null and s.has_method("card"):
		return str(s.card(id).get("title", fallback))
	return fallback


class _BarkAnchor:
	extends Node2D
	var who: Node2D
	var host: Room
	var half := 30.0
	var feet: Vector2:
		get:
			if not is_instance_valid(who):
				return Vector2.ZERO
			var left: float = host.cam.x / Room.S
			var lo := left + minf(half, 100.0)
			var hi := left + host.view_native().x - minf(half, 100.0)
			return Vector2(clampf(who.feet.x, lo, maxf(lo, hi)), who.feet.y)
