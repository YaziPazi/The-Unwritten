# Lobby (UDLR top-down): locked frame and visual system

## Technical frame
- Room: 480x320 px (1.5 x 1.33 screens); the camera follows Inky and is clamped to the room. Native pixels, nearest filter.
- View: 3/4 top-down, Undertale-like. The back wall shows its face (y 16-80); the floor runs from y 80 to y 304. Side walls are 16 px trim, and the bottom edge is a 16 px front ledge.
- Inky's UDLR sprite: 24x32, feet at the bottom of the cell. Doors are 32x44, sized so he fits through.
- Layers:
  - lobby_floor.png: wood plus rugs, with light pools baked in.
  - lobby_walls.png: back wall, side and front trim, doors, staircase, fireplace.
  - lobby_chandelier_overhead.png: the chandelier, drawn ABOVE everything (including Inky).
  - props/*.png: one PNG per piece of furniture, each with a position and a collision footprint in lobby_layout.json, so Godot can y-sort them with Inky.
- lobby_layout.json also lists door triggers, spawn points and the blocked staircase.

## Visual system
- Mood: a cozy hotel lobby inside an old library at night.
- Light: warm firelight, floor lamps and sconces are the sources. The amber light shifts warmer, and ambient shadows are cool plum. Light pools are stepped with a 1-row dither. The corners fall off to darker.
- Palette: shares the bar's ramps (wood, wine, gold, cream, plum wall) so the lobby and the bar read as one building.
- Value structure: the floor is mid-dark. The rugs are mid, wine red with gold. Props have lit tops and dark undersides, and each casts a 1-2 px shadow below it.
- Edges: props get a 1 px selective dark outline. The floor and wall art use darker local colours.
- Staircase: grand, with a carpet runner. It is blocked for now by a velvet rope between two brass posts. It unlocks later.
