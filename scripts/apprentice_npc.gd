extends Node2D
## Shroomy, the mushroom apprentice: idles (two bobs and a blink), waves once (1.0 s) when Inky walks
## by, then goes back to idle; a 4 s cooldown stops her waving on loop (user's decision, HANDOFF.md).
## While her talk line types she plays talk_happy.
## Sheets: art/characters/shroomy_v3/anims/ (shroomy_anims_v2.json: idle, wave v2, talk_happy), 56x56
## cells, pivot (27,55). Drawn at 3x, brightness 0.88, warm rim.

const ANIMS := "res://art/characters/shroomy_v3/anims/shroomy_anims_v2.json"
const PIVOT := Vector2(27, 55)  # bottom-centre of her lowest opaque row (row 54)
const BRIGHTNESS := 0.88
const SHADOW_WIDTH := 20

@export var wave_radius := 40.0  # native px from her feet
@export var wave_cooldown := 4.0  # seconds before she can wave again
@export var wave_time := 1.0

var inky: Node2D  # anything with `feet` (native px)
var room: Room
var waving := false

var _feet := Vector2.ZERO
var _cooldown := 0.0
var _wave_t := 0.0
var _was_near := false
var _sprite: LitSprite
var _anim: SheetAnim


func setup(feet: Vector2) -> void:
	_feet = feet
	position = feet * Room.S


func _ready() -> void:
	add_child(ContactShadow.new(SHADOW_WIDTH))
	_sprite = LitSprite.new()
	_sprite.offset = -PIVOT
	add_child(_sprite)
	_anim = SheetAnim.new(_sprite, ANIMS)
	_anim.play("idle")
	room.light_sprite(_sprite, _feet, BRIGHTNESS)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if waving:
		_wave_t += delta
		if _wave_t >= wave_time:
			waving = false
	var near := inky != null and _feet.distance_to(inky.feet) <= wave_radius
	# Wave only when Inky arrives (not every frame he stays close), and not during the cooldown.
	if near and not _was_near and _cooldown == 0.0 and not waving and not Talk.active:
		waving = true
		_wave_t = 0.0
		_cooldown = wave_cooldown
		_anim.play("wave", true)
	_was_near = near
	if Talk.speaking() == "shroomy":
		waving = false
		_anim.play("talk_happy")
	elif not waving:
		_anim.play("idle")
	_anim.advance(delta)
