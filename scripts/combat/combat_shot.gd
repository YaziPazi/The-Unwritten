class_name CombatShot
extends Node2D
## A projectile or floor wave (Dog-Ear Spitter's page, the Overdue's pages and Shard Pulse waves).
## Rule (miniboss.md 4.1): a red ring travels with it, sized every frame from (distance to Inky's
## hurtbox / speed), so it always closes the moment it reaches him, even if he moves.
## A deflect with the Hardcover reflects a page (x1.5 speed) back at the enemies; any other deflect
## cuts it. Blocked or hitting, it is gone. Waves run along the floor until a wall.

var arena: Node
var pos := Vector2.ZERO  # native, centre
var feet: Vector2:  # so CombatComponent.receive_attack can tell which side it comes from
	get: return pos
var vel := Vector2.ZERO  # native px per frame
var size := Vector2(7, 5)
var info := {"damage": 1, "guard": 15, "kind": "page"}
var kind := "page"  # "page" / "wave"
var reflectable := true
var reflected := false
var alive := true
var ring_window := 30.0
var cfg := {}  # reflected: speed mult, damage, poise
var age := 0

var _sprite: Sprite2D
var _tex: Texture2D
var _frames := 2  # cells in the strip
var _fly := 2  # cells that loop while it flies
var fly_from := 0  # first looping cell
var trail := false  # two ghost images behind it (so a small page reads over busy scenery)
var _ghosts: Array = []
var _hist: Array = []


func setup(p_kind: String, p_pos: Vector2, p_vel: Vector2, p_size: Vector2, p_info: Dictionary, tex: Texture2D, frames := 2, fly_frames := 2) -> void:
	kind = p_kind
	pos = p_pos
	vel = p_vel
	size = p_size
	info = p_info
	reflectable = p_kind == "page"
	_tex = tex
	_frames = frames
	_fly = fly_frames


func _ready() -> void:
	z_index = 6
	_sprite = Sprite2D.new()
	_sprite.texture = _tex
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.scale = Vector2(3, 3)
	add_child(_sprite)
	_sync()


func box() -> Rect2:
	return Rect2(pos - size / 2.0, size)


func tick() -> void:
	age += 1
	pos += vel
	if pos.x < arena.wall_min - 4.0 or pos.x > arena.wall_max + 4.0:
		alive = false
	_sync()


func _sync() -> void:
	if _sprite == null or _tex == null:
		return
	var cw := _tex.get_width() / _frames
	var ch := _tex.get_height()
	var f := fly_from + (age / 4) % _fly
	_sprite.region_rect = Rect2(f * cw, 0, cw, ch)
	_sprite.flip_h = vel.x > 0.0  # the art faces left (flying left)
	_sprite.position = (pos - Vector2(cw, ch) / 2.0).round() * 3.0
	_sprite.modulate = Color8(0xb6, 0xdc, 0xf6) if reflected else Color.WHITE
	if trail:
		if _ghosts.is_empty():
			for i in 2:
				var g := Sprite2D.new()
				g.texture = _tex
				g.centered = false
				g.region_enabled = true
				g.scale = Vector2(3, 3)
				g.z_index = -1
				add_child(g)
				_ghosts.append(g)
		_hist.push_front(_sprite.position)
		if _hist.size() > 9:
			_hist.pop_back()
		for i in 2:
			var g: Sprite2D = _ghosts[i]
			var k := 4 * (i + 1)
			g.visible = _hist.size() > k and (age + i) % 2 == 0  # a stepped flicker, not an alpha fade
			if g.visible:
				g.position = _hist[k]
				g.region_rect = _sprite.region_rect
				g.flip_h = _sprite.flip_h
				g.modulate = (Color8(0xd8, 0xc0, 0x8a) if i == 0 else Color8(0x94, 0x80, 0x6c)) if not reflected else Color8(0x68, 0x62, 0x7c)


func ring_list(comp: CombatComponent) -> Array:
	if reflected or vel.x == 0.0:
		return []
	var hb := comp.hurtbox()
	var gap := (hb.position.x - box().end.x) if vel.x > 0.0 else (box().position.x - hb.end.x)
	if gap < 0.0:
		return []
	var left := gap / absf(vel.x)
	if left > ring_window:
		return []
	return [{"pos": pos, "t": 1.0 - left / ring_window, "double": info.get("double", false), "left": int(ceil(left)), "kind": kind,
			"high": pos.y < comp.inky.feet.y - 17.0}]


func on_result(res: String, comp: CombatComponent) -> void:
	if res == "deflect" and reflectable and comp.item is ItemHardcover:
		reflected = true
		vel = -vel * float(cfg.get("speed_mult", 1.5))
		vel.y = 0.0
		return
	if kind == "wave" and (res == "hurt"):
		return  # the wave rolls on
	alive = false


func reflect_info() -> Dictionary:
	return {"damage": int(cfg.get("damage", 12)), "poise": int(cfg.get("poise", 2)), "weight": "light",
			"dir": 1 if vel.x > 0.0 else -1, "push_px": 0, "move": "reflect", "bonus": false}
