class_name CombatBossRoom
extends CombatRegionRoom
## R3, the collapsed reading hall: Penance (design/miniboss.md). One screen, camera locked.
## Flow: Inky passes x 70 -> letterbox bars, roots seal the entrance, the heap gets up, its bark, the name
## card, bars out (about 4 s; on a retry none of that: it assembles in 0.5 s) -> the fight (two phases)
## -> last hit: 20 f hitstop, its last bark, the heap sags, the loose pages drift to the small book and
## settle, the roots pull back -> Inky touches the book: boss_book_freed, he lifts it (OV-B4),
## BOOK RECOVERED, flag mission1_book -> the hall's reading lamp lights -> resting there (or walking out)
## goes home to the Librarian's desk (spawn desk_return).
## Flags: boss1_seen (intro shown), boss1_defeated, mission1_book.

const BOOK_TEX := preload("res://art/combat/overdue/mission_book_floor.png")  # 17x13 x2, anchor (8, 13)
const BOOK_ITEM := preload("res://art/combat/overdue/mission_book_item.png")  # 10x8 x2

var boss: Overdue
var fighting := false
var book_ready := false

var bar: BossBar
var _tint_step := 0
var _door_seal: Sprite2D
var _book: Sprite2D
var _book_t := 0
var _started := false


func _after_build() -> void:
	var B: Dictionary = cfg["boss"]
	_door_seal = Sprite2D.new()
	_door_seal.texture = SEAL
	_door_seal.centered = false
	_door_seal.region_enabled = true
	_door_seal.scale = Vector2(S, S)
	_door_seal.position = Vector2(2, 96) * S
	_door_seal.region_rect = Rect2(0, 0, 24, 44)
	add_child(_door_seal)
	_book = Sprite2D.new()
	_book.texture = BOOK_TEX
	_book.centered = false
	_book.region_enabled = true
	_book.region_rect = Rect2(0, 0, 17, 13)
	_book.scale = Vector2(S, S)
	_book.visible = false
	_book.z_index = 1
	add_child(_book)
	boss = Overdue.new()
	boss.setup(arena, float(B["x"]))
	if CombatStory.has_flag("boss1_defeated"):
		# Came back after the fight: the quiet pile, and the book if he hasn't taken it yet.
		boss.state = Overdue.St.DEAD
		arena.add_child(boss)
		book_ready = not CombatStory.has_flag("mission1_book")
		_place_book()
		_book.visible = book_ready
		_started = true
	else:
		arena.add_enemy(boss)
		bar = BossBar.new()
		bar.marker = float(CombatTuning.section("overdue")["phase2_at"]) / float(CombatTuning.section("overdue")["hp"])
		add_child(bar)
		boss.phase_changed.connect(_on_phase2)
		boss.low_hp.connect(func(): CombatStory.bark(arena, "OV-low", boss, 62.0))
		boss.defeated.connect(_on_defeated)
		boss.phase_changed.connect(Music.penance_phase2)  # (Music) phase 2 crossfade
		boss.defeated.connect(Music.penance_defeated)  # (Music) the fight music fades out


func _place_book() -> void:
	_book.position = (boss.book_point() - Vector2(8, 13)).round() * S


func _door_frames(frames: Array) -> void:
	# (Integrator) SFX map: the roots seal / open
	Ambience.sfx("res://audio/sfx/combat/roots_seal.ogg" if int(frames[-1]) == 3 else "res://audio/sfx/combat/roots_unseal.ogg", -3.0 if int(frames[-1]) == 3 else -4.0)
	for f in frames:
		_door_seal.region_rect = Rect2(int(f) * 24, 0, 24, 44)
		await get_tree().create_timer(0.11).timeout


func _room_step() -> void:
	_book_t += 1
	if bar != null:
		bar.set_health(float(boss.hp) / float(CombatTuning.section("overdue")["hp"]), boss.phase)
		bar.tick()
	if _book.visible:
		_book.region_rect = Rect2(17 if (_book_t / 42) % 2 == 1 else 0, 0, 17, 13)
	if not _started and inky.feet.x > float(cfg["boss"]["trigger_x"]):
		_started = true
		_intro()
	elif book_ready and not busy and absf(inky.feet.x - boss.book_point().x) < 7.0 and inky.on_floor():
		_pick_up()
	elif fighting and not arena.locked:
		pass


func _intro() -> void:
	var retry := CombatStory.has_flag("boss1_seen")
	fighting = true
	inky.walk_min = 24.0  # the roots hold the entrance during the fight
	if retry:
		_door_seal.region_rect = Rect2(72, 0, 24, 44)
		boss.wake(true)
		bar.ink_in()
		Music.penance_start()  # (Music) a retry has no name card: phase 1 straight away
		Ambience.sfx("res://audio/sfx/combat/overdue_assemble.ogg", -2.0, 1.0, 1.0, 1.6)  # SFX map: the retry starts 1.6 s in
		return
	CombatStory.set_flag("boss1_seen")
	Music.penance_intro()  # (Music) the ruin fades out before the name card
	busy = true
	arena.locked = true
	overlay.bars(true)
	_door_frames([1, 2, 3])
	await get_tree().create_timer(0.3).timeout
	Ambience.sfx("res://audio/sfx/combat/overdue_assemble.ogg", -2.0)
	boss.wake(false)
	await get_tree().create_timer(0.7).timeout
	CombatStory.bark(arena, "OV-B1", boss, 62.0)
	await get_tree().create_timer(0.9).timeout
	Music.penance_start()  # (Music) phase 1 opens on the name card
	await overlay.card("PENANCE", 1.5, 178.0)
	overlay.bars(false)
	arena.locked = false
	busy = false
	bar.ink_in()  # its health bar inks in as control comes back
	CombatStory.bark(arena, "OV-B1-inky", inky, 38.0)


## Phase 2: the hall goes colder in three steps as the splinter shows (the fighters' light and the room
## layers shift toward the moon's blue), then its line, then Inky's.
func _on_phase2() -> void:
	_phase_heal()
	_cool_room()
	await get_tree().create_timer(0.35).timeout
	CombatStory.bark(arena, "OV-B2", boss, 62.0)
	await get_tree().create_timer(1.8).timeout
	if fighting:
		CombatStory.bark(arena, "OV-B2-inky", inky, 38.0)


func _cool_room() -> void:
	for i in range(1, 4):
		_tint_step = i
		var k := i / 3.0
		arena.tint = MOON_TINT.lerp(Color(0.66, 0.78, 1.0), k)
		for l in _layers:
			(l[0] as Sprite2D).modulate = Color(1, 1, 1).lerp(Color(0.8, 0.86, 1.0), k)
		await get_tree().create_timer(0.18).timeout


func light_sprite(sprite: LitSprite, _at: Vector2, brightness := 1.0, _rim := true) -> void:
	sprite.set_light(arena.tint if arena != null else MOON_TINT, brightness, true)
	sprite.rim_toward = 0.0


func _on_cleared() -> void:
	pass  # the boss has its own ending (_on_defeated)


func _on_defeated() -> void:
	fighting = false
	busy = true
	if bar != null:
		bar.set_health(0.0, boss.phase)
		bar.break_apart()
	CombatStory.set_flag("boss1_defeated")
	CombatStory.drops = comp.drops
	await get_tree().create_timer(0.5).timeout
	CombatStory.bark(arena, "OV-B3", boss, 56.0)
	# the heap sags and the books fall away in two waves (the defeat animation), with loose bits
	for wave in 2:
		for i in 5:
			arena.fx.particle("fleck", boss.feet + Vector2(-24 + i * 12, -40 + wave * 14), Vector2((i - 2) * 0.5, -0.6), 40, 0.08)
		arena.fx.spawn("dust", boss.feet + Vector2(-24 + wave * 48, 0), 1)
		await get_tree().create_timer(0.6).timeout
	while is_inside_tree() and boss.state != Overdue.St.DEAD:
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_place_book()
	_book.visible = true
	Ambience.sfx("res://audio/sfx/combat/book_freed.ogg", -5.0)
	arena.fx.spawn("shard_pop", boss.book_point() + Vector2(0, -8), 1, 6)
	# the lore beat: every loose page in the hall lifts and drifts toward the book, then lies still
	var n := int(CombatTuning.section("overdue")["lore_drift_f"])
	var to := boss.book_point() + Vector2(0, -3)
	for i in 9:
		var from := Vector2(16.0 + i * 23.0, floor_y - 2.0)
		arena.fx.particle("fleck", from, Vector2((to.x - from.x) / float(n) * 0.6, -0.1), n, 0.0016)
	await get_tree().create_timer(n / 60.0).timeout
	await _door_frames([2, 1, 0])
	inky.walk_min = 6.0
	book_ready = true
	busy = false


func _pick_up() -> void:
	book_ready = false
	busy = true
	arena.locked = true
	await get_tree().create_timer(0.2).timeout
	await CombatStory.say("boss_book_freed")
	_book.visible = false
	var at := AtlasTexture.new()
	at.atlas = BOOK_ITEM
	at.region = Rect2(0, 0, 10, 8)
	boss.book_taken = true
	arena.visuals.raise_item = at
	arena.visuals.raise_frame = 0
	Ambience.sfx("res://audio/sfx/combat/item_pickup.ogg", -5.0)
	await get_tree().create_timer(0.2).timeout
	arena.visuals.raise_frame = 1
	CombatStory.bark(arena, "OV-B4", inky, 44.0)
	await get_tree().create_timer(1.4).timeout
	Music.one_shot("book_recovered")  # (Music) the score's sting; the SFX sting is not played too (one, not both)
	await overlay.card(CombatStory.card_title("book_recovered", "BOOK RECOVERED"), 2.0, 60.0)
	arena.visuals.raise_frame = -1
	arena.visuals.raise_item = null
	CombatStory.set_flag("mission1_book")
	light_lamp()  # "can you leave the light on?"
	arena.locked = false
	busy = false


func _lamp_used() -> void:
	# let the lamp finish its save and its "Saved." line first
	await get_tree().process_frame
	while is_inside_tree() and Talk.active:
		await get_tree().process_frame
	if is_inside_tree():
		_go_home()


func _exit(to: Dictionary) -> void:
	if CombatStory.has_flag("mission1_book"):
		_go_home()
	elif not fighting:
		super(to)


## Home with the book: a fade straight to the Librarian's desk.
func _go_home() -> void:
	var h: Dictionary = cfg.get("home", {})
	if _leaving or h.is_empty():
		return
	_leaving = true
	CombatStory.drops = -1
	SceneManager.goto(str(h["room"]), str(h["spawn"]))


## The burst of the phase change shakes loose ink out of the old books: drops of it fly to Inky and he
## gets some of his own back (tuning: overdue.phase2_heal_drops). It keeps a long fight fair.
func _phase_heal() -> void:
	var n := int(CombatTuning.section("overdue").get("phase2_heal_drops", 0))
	var mx := int(comp.T["drops"])
	n = mini(n, mx - comp.drops)
	if n <= 0:
		return
	var from := boss.shard_point()
	for i in n * 3:
		var to := inky.feet + Vector2(0, -14)
		var life := 34 + i * 3
		arena.fx.particle("drop", from + Vector2((i % 3 - 1) * 4, 0), (to - from) / float(life) + Vector2(0, -0.6), life, 0.035)
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree() and fighting:
		comp.drops = mini(mx, comp.drops + n)
		arena.fx.spawn("catch", inky.feet + Vector2(0, -16), 1)
		if ResourceLoader.exists("res://audio/sfx/combat/drop_refill.ogg"):
			Ambience.sfx("res://audio/sfx/combat/drop_refill.ogg", -6.0)
