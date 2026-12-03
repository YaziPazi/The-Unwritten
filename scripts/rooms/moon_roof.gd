extends HkmRoom
## PLACEHOLDER Moon Roof (the Film builder's room replaces this file and scene; keep the id "moon_roof"
## and the spawn "start"): the first play after the film. The Librarian's page blew onto the ledge by
## the lantern: walk right, jump for it, bring it back, then drop through the skylight (Down or F)
## into the loft. Uses the approved Moon Roof v4 picture as one flat backdrop: no gap, no real ledge.

const DIR := "res://art/rooms/moon_roof/"
const FLOOR_Y := 146.0
const PAGE_ZONE := Rect2(246, 96, 30, 36)  # he has to jump into it
const SKYLIGHT := [12, 100, 56, 146]
const LIBRARIAN_FEET := Vector2(112, 146)
const TALK_X := [70.0, 160.0]

var _page: Sprite2D
var _librarian: LitSprite
var _told := false  # roof_with_page has played: the skylight is open
var _hint: InputHint
var _jump_barked := false
var _breath_t := 0.0


func _build() -> void:
	room_id = "moon_roof"
	size_native = Vector2(284, 160)
	layout = {"spawns": {"start": [128, FLOOR_Y]}}
	ambience = "res://audio/opening/roof_ambience_loop.ogg"
	ambience_db = -3.0
	add_layer(load(DIR + "_ph_roof_bg.png"))
	_page = add_layer(load(DIR + "_ph_roof_page.png"))
	_page.visible = not Story.has_flag("page_fetched")
	_librarian = LitSprite.new()
	_librarian.offset = -Vector2(68, 113)
	_librarian.position = LIBRARIAN_FEET * S
	add_child(_librarian)
	_librarian.set_light(Color(0.78, 0.84, 1.0), 0.95, false)  # cool moonlight
	_librarian.show_frame(load("res://art/characters/librarian/librarian_breathing.png"), Rect2(0, 0, 136, 116))
	add_inky(FLOOR_Y, [8.0, 276.0])
	add_layer(load(DIR + "_ph_roof_fg.png"))
	_hint = InputHint.new()
	_hint.actions = [&"move_left", &"move_right"]
	_hint.position = Vector2(0, -34 * S)
	inky.add_child(_hint)


func can_save() -> bool:
	return false


func light_sprite(sprite: LitSprite, _at: Vector2, brightness := 1.0, _rim := true) -> void:
	sprite.set_light(Color(0.78, 0.84, 1.0), brightness, false)
	sprite.rim_toward = 0.0


func _arrived() -> void:
	await faded_in()
	if Story.has_flag("film_skipped") and not Story.has_flag("page_fetched"):
		_hint.armed = false
		await Story.say("roof_skip_task")
		_hint.arm()


func _physics_process(delta: float) -> void:
	_breath_t += delta
	_librarian.show_frame(_librarian.texture, Rect2(int(_breath_t / 0.6) % 6 * 136, 0, 136, 116))
	if input_blocked():
		return
	if not Story.has_flag("page_fetched"):
		if inky.feet.y < FLOOR_Y - 4 and not _jump_barked:
			_jump_barked = true
			var b := Bark.new(str(Story.dialogue("roof_ledge_first")[0]["text"]), LIBRARIAN_FEET + Vector2(10, -100))
			add_child(b)
		if PAGE_ZONE.has_point(inky.feet):
			Story.set_flag("page_fetched")
			_page.visible = false
			Ambience.sfx("res://audio/opening/page_flutter.ogg", -8.0)
	elif not _told and inky.feet.x < TALK_X[1] + 10:
		_with_page()


func _with_page() -> void:
	_told = true
	await Story.say_events("roof_with_page", {"skylight_open": func():
		Ambience.sfx("res://audio/opening/skylight_open.ogg")
		await get_tree().create_timer(1.0).timeout})
	var hint := InputHint.new()
	hint.actions = [&"move_down"]
	hint.delay = 0.5
	hint.once = false
	hint.position = Vector2(34, 118) * S
	add_child(hint)


func _on_interact() -> void:
	if feet_in(SKYLIGHT) and _told:
		_drop()
	elif inky.feet.x >= TALK_X[0] and inky.feet.x <= TALK_X[1]:
		if not Story.has_flag("page_fetched"):
			Story.say("roof_before_page")
		elif not _told:
			_with_page()
		else:
			Story.play([Story.dialogue("roof_with_page")[2]])


func _on_down() -> void:
	if feet_in(SKYLIGHT) and _told:
		_drop()


func _drop() -> void:
	Story.roof_done()
