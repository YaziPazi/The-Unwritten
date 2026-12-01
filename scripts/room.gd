extends Node2D
## Base script for every room scene. Sets Inky's camera limits to the room size so the camera
## follows him but never shows outside the room.
##
## Room scene layout (keep this order so final art can replace placeholders without code changes):
##   Background   - back wall / sky colour (placeholder ColorRects; the Bar uses bar_bg.png)
##   Props        - background decoration (shelves, bottles), behind the walls and platforms
##   Floor        - floor art (the lobby uses the 96x96 wood tile; in the Bar this is bar_floor.png,
##                  which sits under everything)
##   Walls        - wall and platform art (placeholder ColorRects for now)
##   Placeholder  - stand-in art still waiting for real art (e.g. the Bar's exit door)
##   Collision    - StaticBody2D with the solid shapes; invisible, independent of the art
##   Doors        - Door areas (scripts/door.gd)
##   NPCs         - characters and their talk zones
##   PropsFront   - furniture drawn in front of NPCs but behind Inky (the bar counter)
##   Inky         - the player scene for this room's mode (UDLR or HKM)
##   Foreground   - art drawn over Inky (the Bar's pendant lamps)
##   Spawns       - Spawn markers, one per door, plus "start"

@export var room_size := Vector2i(320, 240)


func _ready() -> void:
	var cam := get_node_or_null("Inky/Camera") as Camera2D
	if cam:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = room_size.x
		cam.limit_bottom = room_size.y
