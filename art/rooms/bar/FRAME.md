# Bar room (HKM): locked frame and visual system

## Technical frame
- Canvas: 320x240, one screen for the first target. Layers export separately.
- Floor line: y = 208. Inky's HKM feet stand here, and he is 32 px tall.
- The bartender stands behind the counter with his feet at y = 205. The counter top is at y = 184, which reaches his waist, so the counter front hides his legs and the glass reset.
- Layer order, back to front:
  1. bg (wall, cabinets, ladder, painting, lamps)
  2. bartender and apprentice
  3. counter
  4. stools
  5. Inky
  6. floor (the floor sits under everything)
- Nearest filter, integer scale, no semi-transparent pixels.

## Visual system
- **Lighting key:** warm amber backlight from the two bottle cabinets is the main light. Two pendant lamps throw warm pools down onto the counter top. Ambient light is a cool, dark plum, so shadows shift cooler and purple and light shifts warmer and yellow.
- **Value structure:** the background stays mid-to-dark and lower in contrast than the characters. The brightest values are reserved for the cabinet glow cores, the lamp bulbs and the counter's lit edge. Characters must read on top.
- **Edges:** 1 px selective outline on foreground props (counter and stools). Background elements are outlined only with darker local colours, never black, so they recede.
- **Shapes:** strong verticals (cabinets, ladder) against horizontals (shelves, counter), with rounded bottle and stool silhouettes for contrast.
- **Detail density:** highest on the cabinets (bottles), medium on the counter, lowest on the wall.
- **Gallery wall:** maximalist wall of 16 original miniature paintings in mixed frames (no moon).

## Layers (all 320x240, transparent, place at 0,0)
- bar_floor.png (bottom), bar_bg.png, [bartender + apprentice], bar_counter.png, bar_stools.png, [Inky], bar_lamps.png (top).
- Pendant lamps hang at x 134 and 186; wall sconces at x 34 and 286 light Inky's walkway.
- Bartender: feet at y 205, behind the counter. Apprentice and Inky: feet on the floor line y 208.
