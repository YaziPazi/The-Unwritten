extends Marker2D
## Where Inky appears when he enters a room. Put it under the room's "Spawns" node and name it
## after the door he came through (for example "from_library"). The marker is his feet position.

## "down", "up", "left" or "right" (HKM rooms only use left and right).
@export_enum("down", "up", "left", "right") var facing := "down"
