class_name CombatEvents
extends Node
## Combat signals (design v2, 5.2). Lives in the CombatArena as a child named "CombatEvents" until the
## Systems Architect's EventBus exists; then these move there unchanged.

signal ring_started(enemy: Node, kind: String)
signal hit_landed(attacker: Node, target: Node, damage: int, kind: String)
signal blocked(attacker: Node, frames_since_press: int, ink_cost: int)
signal deflected(attacker: Node, frames_since_press: int)
signal opening_started
signal opening_ended
signal countered(target: Node, damage: int)
signal guard_broken
signal inky_hurt(drops_left: int)
signal inky_down  # the last drop is gone
signal enemy_freed(enemy: Node)
signal all_freed  # the last enemy that counts for the room is down
