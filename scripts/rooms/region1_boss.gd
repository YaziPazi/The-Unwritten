extends Region1Room
## R3, the collapsed reading hall: the Overdue (miniboss.md). One screen, camera locked.
## Flow: Inky passes x 70 -> the heap wakes, its bark, the name card, Inky's bark (skipped on a retry:
## flag boss1_seen) -> the fight -> last hit: its last bark, the heap sags, the small book lies there ->
## Inky touches the book: boss_book_freed, his bark, BOOK RECOVERED, flag mission1_book -> the hall's
## reading lamp lights -> resting there saves and fades home to the Librarian's desk (so does walking out).
## PLACEHOLDER: the boss is a PlaceholderFoe (no attacks), the hall is code-drawn, there is no sting.
## The combat build replaces the fight; keep the flags and the after-fight sequence (or call
## `boss_defeated()` from the real boss).

const BOSS_X := 140.0
const TRIGGER_X := 70.0
const LAMP_X := 196.0

var _boss: PlaceholderFoe
var _lamp: ReadingLamp
var _book_ready := false
var _busy := false


func _build() -> void:
	setup("region1_boss", "hall", 213)
	checkpoint = false  # a defeat goes back to the lamp in R2
	west = {"room": "region1_ruin2", "spawn": "from_east"}
	add_readable(40, "boss_loose_page", "scrapes")
	if Story.has_flag("boss1_defeated"):
		_boss = PlaceholderFoe.new("overdue", Vector2(BOSS_X, FLOOR_Y), 1)
		add_child(_boss)
		_boss.alive = false
		_boss._die = 5.0
		_boss.visible = not Story.has_flag("mission1_book")
		_book_ready = not Story.has_flag("mission1_book")
	else:
		_boss = add_foe("overdue", BOSS_X, 12)
		_boss.phase2.connect(_phase2)
		_boss.low.connect(func(): Story.bark_at(self, "OV-low", Vector2(BOSS_X, FLOOR_Y - 66)))
	_lamp = add_lamp(LAMP_X, "", Story.has_flag("mission1_book"))
	_lamp.rested.connect(_go_home)
	finish()
	inky.walk_max = width - 6.0
	_backdrop.gate_x = -1.0


func hide_objective() -> bool:
	return _busy


func _room_step(_delta: float) -> void:
	if _busy:
		return
	if not Story.has_flag("boss1_defeated") and not _boss._awake and inky.feet.x > TRIGGER_X:
		_intro()
	elif _book_ready and absf(inky.feet.x - BOSS_X) < 8.0:
		_pick_up()


func _intro() -> void:
	_busy = true
	cutscene = true
	var retry := Story.has_flag("boss1_seen")
	_boss.wake()
	if not retry:
		Story.set_flag("boss1_seen")
		await get_tree().create_timer(0.8).timeout
		Story.bark_at(self, "OV-B1", Vector2(BOSS_X, FLOOR_Y - 66))
		await get_tree().create_timer(1.6).timeout
		await Banner.show_on(self, "THE OVERDUE", 1.5).done
		bark_once("OV-B1-inky")
	else:
		await get_tree().create_timer(0.5).timeout
	cutscene = false
	_busy = false


func _phase2() -> void:
	Story.bark_at(self, "OV-B2", Vector2(BOSS_X, FLOOR_Y - 66))
	await get_tree().create_timer(1.8).timeout
	bark_once("OV-B2-inky")


func _exit_west() -> void:
	if Story.has_flag("mission1_book"):
		_go_home()
	elif _boss._awake and _boss.alive:
		inky.feet.x = inky.walk_min + 1.0  # roots hold the entrance during the fight
	else:
		super()


func _cleared() -> void:
	boss_defeated()


## The fight is won (the real boss calls this too).
func boss_defeated() -> void:
	Story.set_flag("boss1_defeated")
	Story.bark_at(self, "OV-B3", Vector2(BOSS_X, FLOOR_Y - 60))
	await get_tree().create_timer(1.6).timeout
	_book_ready = true


func _pick_up() -> void:
	_book_ready = false
	_busy = true
	await Story.say("boss_book_freed")
	cutscene = true
	_boss.visible = false
	bark_once("OV-B4")
	await get_tree().create_timer(1.4).timeout
	await Banner.show_on(self, str(Story.card("book_recovered").get("title", "BOOK RECOVERED")), 2.0, 60.0).done
	Story.set_flag("mission1_book")
	# The hall's reading lamp lights itself ("can you leave the light on?").
	for p in _backdrop.props:
		if p[0] == "lamp_dark":
			p[0] = "lamp"
	_backdrop.queue_redraw()
	add_child(LampGlow.new([[LAMP_X, FLOOR_Y - 27, 12, "lamp"]]))
	_lamp.enabled = true
	cutscene = false
	_busy = false


## Home with the book: a fade straight to the Librarian's desk.
func _go_home() -> void:
	SceneManager.goto("library", "desk_return")
