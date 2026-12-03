class_name CombatFx
extends Node2D
## Plays the combat VFX (art/combat/vfx/, timings in vfx.json) as stepped frame strips at 3x, and
## simple falling particles (flecks, drops). Stepped by the room once per world step, never frozen by
## hitstop (VFX and the HUD keep running). The first image of an impact is given its hitstop length.

const DATA: JSON = preload("res://art/combat/vfx/vfx.json")
const DIR := "res://art/combat/vfx/"
## Old effect names -> the VFX artist's sheets that replace them (status/vfx.md). Callers keep the old
## names; the new sheet plays when it is in vfx.json. Particles too (drop -> ink_drop).
const REPLACE := {
	"thrust": "nib_thrust_j1", "thrust_riposte": "nib_riposte_stroke", "riposte": "riposte_burst",
	"hit_light": "hit_spark_light", "hit_heavy": "hit_spark_heavy", "block": "block_puff",
	"deflect": "deflect_flash", "guard_break": "guard_break_crack", "hurt_drops": "inky_hurt_burst",
	"bash": "bash_impact", "dust": "dust_puff", "catch": "catch_flash", "drop": "ink_drop",
}

var _tex := {}
var _meta := {}
var _live: Array = []  # {sprite, name, frame, left, timing, loop, follow}
var _parts: Array = []  # {sprite, pos, vel, grav, life, frames, ft}
var reduce_flashes := false


func _ready() -> void:
	z_index = 30
	_meta = DATA.data["effects"]
	for n in _meta:
		_tex[n] = load(DIR + String(_meta[n]["file"]))


## Spawns effect `name` with its anchor at native `pos`. `facing` -1 mirrors it. `first_f` overrides the
## first image's length (hitstop). Returns the sprite (for effects that follow something).
func spawn(name: String, pos: Vector2, facing := 1, first_f := -1, timing_override: Array = []) -> Sprite2D:
	name = real_name(name)
	var m: Dictionary = _meta[name]
	var s := Sprite2D.new()
	s.texture = _tex[name]
	s.centered = false
	s.region_enabled = true
	s.scale = Vector2(3 * facing, 3)
	var cell := Vector2(m["cell"][0], m["cell"][1])
	var anchor := Vector2(m["anchor"][0], m["anchor"][1])
	s.region_rect = Rect2(Vector2.ZERO, cell)
	s.offset = -anchor
	s.position = pos.round() * 3
	if facing < 0:
		s.position.x += 3  # mirror about the anchor pixel, not its left edge
	add_child(s)
	var timing: Array = (timing_override if not timing_override.is_empty() else m["timing_f"]).duplicate()
	if first_f >= 0 and timing.size() > 0:
		timing[0] = maxi(1, first_f)
	_live.append({"sprite": s, "name": name, "frame": 0, "left": int(timing[0]), "timing": timing, "cell": cell,
			"loop": false, "facing": facing})
	return s


func real_name(name: String) -> String:
	var n: String = REPLACE.get(name, name)
	return n if _meta.has(n) else name


func has(name: String) -> bool:
	return _meta.has(name)


## A looping effect (the sheet's `loop` sheets: squiggles, shine, drip, whirls, streak, trails, glows). It
## runs until stop(); move() puts its anchor on a new native point (and turns it with `facing`).
func spawn_loop(name: String, pos: Vector2, facing := 1) -> Sprite2D:
	var s := spawn(name, pos, facing)
	_live[-1]["loop"] = true
	return s


func move(s, pos: Vector2, facing := 0) -> void:
	if not is_instance_valid(s):
		return
	for e in _live:
		if e["sprite"] == s:
			if facing != 0 and facing != int(e["facing"]):
				e["facing"] = facing
				s.scale.x = 3 * facing
			s.position = pos.round() * 3 + (Vector2(3, 0) if int(e["facing"]) < 0 else Vector2.ZERO)
			return


func stop(s) -> void:
	if s == null or not is_instance_valid(s):
		return
	for e in _live:
		if e["sprite"] == s:
			s.queue_free()
			_live.erase(e)
			return


func alive(s) -> bool:
	return s != null and is_instance_valid(s) and not (s as Node).is_queued_for_deletion()


func clear() -> void:
	for e in _live:
		e["sprite"].queue_free()
	for p in _parts:
		p["sprite"].queue_free()
	_live.clear()
	_parts.clear()


## A falling particle (fleck / drop) with velocity in native px per frame.
func particle(name: String, pos: Vector2, vel: Vector2, life: int, grav := 0.06) -> void:
	name = real_name(name)
	var s := spawn(name, pos, 1, -1, [life])
	_live.pop_back()  # managed as a particle instead
	_parts.append({"sprite": s, "pos": pos, "vel": vel, "grav": grav, "life": life, "age": 0,
			"cell": Vector2(_meta[name]["cell"][0], _meta[name]["cell"][1]), "frames": int(_meta[name]["frames"])})


## A loose bit thrown with gravity: one `cell`-sized frame `index` of a strip texture (book debris, page bits).
func bit(tex: Texture2D, cell: Vector2, index: int, pos: Vector2, vel: Vector2, life: int, grav := 0.12) -> void:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(Vector2(cell.x * index, 0), cell)
	s.scale = Vector2(3, 3)
	s.position = pos.round() * 3
	add_child(s)
	_parts.append({"sprite": s, "pos": pos, "vel": vel, "grav": grav, "life": life, "age": 0, "cell": cell, "frames": 1,
			"blink": true})


## A burst of `n` particles of effect `name` fanned around direction `dir` (-1 / 1; 0 = all round).
func burst(name: String, pos: Vector2, n: int, dir: int, speed := 1.2, life := 22) -> void:
	for i in n:
		var a := (float(i) + 0.5) / float(n)  # 0..1
		var vx := (0.4 + a) * speed * dir if dir != 0 else (a * 2.0 - 1.0) * speed
		var vy := -0.4 - 1.1 * absf(sin(a * 7.3 + float(n)))
		particle(name, pos, Vector2(vx, vy), life + (i % 3) * 4, 0.12)


func tick() -> void:
	for e in _live.duplicate():
		e["left"] = int(e["left"]) - 1
		if int(e["left"]) > 0:
			continue
		e["frame"] = int(e["frame"]) + 1
		var t: Array = e["timing"]
		if int(e["frame"]) >= t.size() and bool(e.get("loop", false)):
			e["frame"] = 0
		if int(e["frame"]) >= t.size():
			e["sprite"].queue_free()
			_live.erase(e)
			continue
		e["left"] = int(t[int(e["frame"])])
		var cell: Vector2 = e["cell"]
		e["sprite"].region_rect = Rect2(Vector2(cell.x * int(e["frame"]), 0), cell)
	for p in _parts.duplicate():
		p["age"] = int(p["age"]) + 1
		var v: Vector2 = p["vel"]
		v.y += float(p["grav"])
		p["vel"] = v
		p["pos"] = Vector2(p["pos"]) + v
		var s: Sprite2D = p["sprite"]
		var flip := s.scale.x < 0
		s.position = Vector2(p["pos"]).round() * 3 + (Vector2(3, 0) if flip else Vector2.ZERO)
		# last half of its life: the dithered image (frame 1), then gone
		var cell: Vector2 = p["cell"]
		if int(p["frames"]) > 1 and int(p["age"]) > int(p["life"]) / 2:
			s.region_rect = Rect2(Vector2(cell.x, 0), cell)
		if p.get("blink", false) and int(p["age"]) > int(p["life"]) * 2 / 3:
			s.visible = (int(p["age"]) / 2) % 2 == 0  # blinks out (stepped, no fade)
		if int(p["age"]) >= int(p["life"]):
			s.queue_free()
			_parts.erase(p)
