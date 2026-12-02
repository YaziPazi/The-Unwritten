extends Node2D
## Shroomy, the mushroom apprentice: idles, waves once (1.0 s) when Inky walks by, then goes back to
## idle. A 4 s cooldown stops her waving on loop (user's decision, HANDOFF.md).
## Sprite: art/characters/shroomy_v3/shroomy_v3_front.png, drawn at 3x, brightness 0.88, warm rim.
## PLACEHOLDER: Shroomy v3 has only a front still (no idle or wave frames yet), so the wave is shown
## as a small 1-pixel hop of the same still. Swap in her wave frames when they exist.

const SPRITE := preload("res://art/characters/shroomy_v3/shroomy_v3_front.png")
const PIVOT := Vector2(27, 55)  # bottom-centre of her lowest opaque row (row 54)
const BRIGHTNESS := 0.88
const SHADOW_WIDTH := 20
const HOP_PERIOD := 0.25  # placeholder wave: up 1 px for half of each 0.25 s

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


func setup(feet: Vector2) -> void:
	_feet = feet
	position = feet * Room.S


func _ready() -> void:
	add_child(ContactShadow.new(SHADOW_WIDTH))
	_sprite = LitSprite.new()
	_sprite.offset = -PIVOT
	add_child(_sprite)
	_sprite.show_frame(SPRITE)
	room.light_sprite(_sprite, _feet, BRIGHTNESS)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if waving:
		_wave_t += delta
		if _wave_t >= wave_time:
			waving = false
	var near := inky != null and _feet.distance_to(inky.feet) <= wave_radius
	# Wave only when Inky arrives (not every frame he stays close), and not during the cooldown.
	if near and not _was_near and _cooldown == 0.0 and not waving:
		waving = true
		_wave_t = 0.0
		_cooldown = wave_cooldown
	_was_near = near
	var hop := waving and fmod(_wave_t, HOP_PERIOD) < HOP_PERIOD / 2.0
	_sprite.position.y = -Room.S if hop else 0
