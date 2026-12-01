# THE UNWRITTEN: handoff

Original 2D pixel-art RPG by Yazzy (Undertale-like presentation, magical library world, moon lore).
Moving from a Roblox prototype to **Godot 4.7 (standard, GDScript)**. Everything in `art/` and `audio/`
is approved, original or user-made, and free to use commercially. Only free, legally usable assets in this
project; no ripped or paid assets.

## Run it

Open this folder in Godot 4.7 and press Play (F5). The game starts in the **lobby** (UDLR), which has two
doors: **Library** (back wall) and **Bar** (right wall). Both lead to HKM side-view rooms with a door on
their left edge back to the lobby.

Controls: move with WASD, the arrow keys or the D-pad; jump with Space or pad A (HKM); crouch with S or
Down (HKM); interact with E or Enter (doors, NPC dialogue; also closes the dialogue box).

Automated play-test (walks through every door both ways, jumps, crouches, wave, both dialogues; 94 checks):

    godot --path . -- --autotest                 # prints PASS/FAIL, exit code 0 if all pass
    godot --path . -- --autotest --shots=/tmp/s  # also saves 320x240 screenshots

`tests/autotest.gd` is an autoload that removes itself unless `--autotest` is passed.

## Code layout (first playable slice)

- `scripts/scene_manager.gd` (autoload `SceneManager`): `change_room(scene, spawn)` does a stepped fade
  (6 steps out, 6 in, 0.05 s each), loads the room and puts Inky on `Spawns/<spawn>`. Each door's target
  spawn is named after where Inky comes from (`from_lobby`, `from_library`, `from_bar`); `start` is used
  when a room is opened directly. Add a room = new scene + door with `target_scene`/`target_spawn` + a
  matching spawn marker.
- `scripts/door.gd`: Area2D door. Touching shows a small prompt, then the fade starts after 0.35 s;
  interact goes at once. A door ignores Inky until he has stepped off it (no bounce on spawning).
- `scripts/dialogue.gd` (autoload `Dialogue`): placeholder text box. `scripts/talk_zone.gd`: NPC talk area.
- `scripts/inky_udlr.gd` + `scenes/actors/inky_udlr.tscn`: top-down Inky (now a CharacterBody2D with a
  10x6 feet collider and a Camera2D clamped to the room by `scripts/room.gd`).
- `scripts/inky_hkm.gd` + `scenes/actors/inky_hkm.tscn`: side-view Inky. Reads every number, frame timing
  and collider from `inky_hkm.json`. Midpoint gravity integration so the held jump peaks at 80 px.
  Crouching stops walking; he only stands up if there is head room. Land splat effect included;
  `run_kick` is not used yet.
- `scripts/bartender_npc.gd`: idle; shake loop while Inky is within 56 px (finishes the loop when he
  leaves). `scripts/apprentice_npc.gd` is unchanged and works as specified (wave 1.0 s, 4 s cooldown).
- Rooms (`scenes/rooms/`): layers in order Background, Props, Floor, Walls, Collision, Doors, NPCs,
  PropsFront, Inky, Spawns (documented in `scripts/room.gd`). Art layers hold placeholder ColorRects;
  collision is separate StaticBody2D shapes, so final art can replace the placeholders without touching
  code. The lobby floor is the real `lobby_wood_floor_96.png` tile (repeat, nearest).

## Display rules

- Native canvas **320x240**, window 960x720, integer scaling, nearest filtering, pixel snap (set in `project.godot`).
- Never scale pixel art by non-integer amounts. Animations are stepped (about 8-10 updates/s), not smooth tweens.
- HKM rooms may later use a **640x480** canvas with HD Inky (48x64); this is a concept, not decided.

## Game structure

- **UDLR**: top-down, 8-direction, instant start/stop, 64 px/s (Undertale-like). Used for the giant Library's
  main lobby (the hub, with a reading-room bar).
- **HKM** ("Hollow Knight Movement"): side view with gravity: walk left/right, jump, crouch. Used in rooms
  reached through doors off the lobby. Doors switch mode (planned transition: page turn or ink splash).
  Physics numbers are in `art/characters/inky/hkm/inky_hkm.json` (walk 60 px/s, jump ~80 px, gravity 900,
  variable jump height, coyote and buffer 100 ms).
- Saves must remember the room and the mode.

## Characters

- **Inky** (protagonist): small ink-drop character, pointed head, big white oval eyes, slim body, short arms.
  Proportions are sacred: no long arms, no skirt-like flare, no big rear. The head is always copied from
  `inky_udlr_sheet.png`, never redrawn.
  - `inky_udlr_sheet.png`: 96x256, 24x32 cells; rows walk down/left/right/up (4), idle down/left/right/up (2).
  - `hkm/`: side-view set (idle, walk, jump anticipation/rise/apex/fall, 3-frame land, crouch) + effects + JSON.
    The critic rated it OK with small poses; arms are tiny.
  - `hd_concept/`: 48x64 HKM concept, a faithful 2x; needs a hand-drawn pass before use.
- **The Librarian** (`art/characters/librarian/`): accepted. Reading loop: page flip, then ~6 s of idle reading,
  then flip again (`librarian_reading_loop.json`). Breathing changes only the silhouette edge.
- **Bar duo** (`art/characters/bar_duo/`): the bartender (glass decanter head with mood liquid, vest, bow tie,
  apron, witty and charming) and his mushroom apprentice (red fly-agaric cap, loud and cheerful). LOCKED v3
  redraw (critic 8/10). Front view only. Frame rects, timings and pivots are in `bar_duo_v3_anims.json`.
  - **Bartender:** new 8-direction design (user's own generated art, cleaned and animated). 56x56 cells,
    pivot (28,53), about 53 px tall. Animations: idle (8 directions, 8 frames, 130 ms), shake (looping cocktail
    shake, 8 directions, 6 frames, 90 ms), and for south only the cheerful/charmed/sour mood idles plus single
    mood-swap frames. Liquid is palette indices 1-4 (eyes 5-6, blush 7), so moods are a ramp swap.
    There is no pour or wipe animation any more.
  - **Apprentice:** 54x52 cells, pivot (27,51), about 40 px tall. Animations: idle 8, carry_tray 8, cheer 8.
    The user chose short, equal arms, so the tray at head height is intended.
    **Wave behaviour (user's decision):** `cheer` is a one-shot wave of exactly 1.0 s. When Inky walks
    by (within about 40 px), she waves once, then returns to idle. A 4 s cooldown stops her waving on loop.
    This is implemented in `scripts/apprentice_npc.gd` (tested in the Bar room by the autotest).
  - **Portraits:** `portraits/`. The old v2 conversion is in `_old_v2/` (do not use).
- Saved for later characters: a masked gothic lady with a frog apprentice; a horned lantern-keeper spirit.

## Screens (built in Roblox, to port)

- **Title screen** (`art/title/`): layers, animation strips, menu option sprites (normal/selected) and
  `title_layout.json`. 10 animation ticks/s on an 80-tick loop: candle flame, glow, page corner,
  seated Inky (63 frames), motes and stars. Menu: New Game, Continue, Settings, Credits. Input: W/S/arrows/D-pad,
  Enter/Space/Z/A, mouse hover and click. The chosen option blinks for 0.8 s.
  Custom pen cursor (`ui_pen_cursor.png`) snapped to game pixels; the system cursor is hidden.
  Sounds: `audio/menu_select.ogg` on select (volume 0.6), `audio/menu_music.ogg` looped (0.35).
  New Game: go to the lobby (`scenes/rooms/lobby.tscn`).
- **Pause menu** (`art/pause/`): **final and locked**. Read `art/pause/BUILD_NOTES.md` and `pause_layout.json`.
  The 1x composite rebuilt from the sprites with the JSON matches `final.png` exactly.
  - Options: Resume, Save, Settings, Main Menu.
  - Opening: P, Esc or Start toggle it; Back/B is Resume; Resume is selected first; the veil fades over 6 frames.
  - Save: shows "Saved" with a gold glint and an Inky nod for 36 frames, or "Not saved".
  - Inky on the floating cushion: his head looks at the cursor, clamped to a quarter turn; with keyboard or
    gamepad he looks at the selected option.
  - The ink moves on a 10 Hz stepped clock.
- **Moon**: the broken moon is core lore. Its crack map must always match the title screen's moon
  (`title_screen.py` geometry is reflected in the art). Use the same crack everywhere.

## Next steps (suggested order)

1. Done: lobby + Library + Bar slice with SceneManager (see above). Old `test_room` removed.
2. Port the title screen, then the pause menu, from the layout JSONs.
3. Save system (local `user://` saves; later Steam Cloud). Continue on the title screen.
4. Put the Librarian in the lobby; replace placeholder walls/doors/signs/text box with real art and a
   pixel font (the default engine font is a stand-in).
5. Tune the HKM feel with the user (values are the JSON's, untuned by eye).
6. Before more art: design the core loop and the ink mechanic on paper, then build a 10-15 minute vertical slice
   and playtest it with strangers.

## Working style the user expects

- He tests and judges by eye; send previews he can see (3x, nearest-neighbour; he often views on an iPad).
- Report honestly what was and wasn't checked. Get art reviewed by a harsh critic pass before showing him.
- Convert his supplied art faithfully rather than redrawing it.
