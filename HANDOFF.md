# THE UNWRITTEN: handoff

Original 2D pixel-art RPG by Yazzy (Undertale-like presentation, magical library world, moon lore).
Moving from a Roblox prototype to **Godot 4.7 (standard, GDScript)**.
**Platform decided (Dec 2, 2026): Steam, built in Godot.** Roblox is not the target. Plan for a desktop build
(Windows first) and a free demo (itch.io or Steam Next Fest) for wishlists. Everything in `art/` and `audio/`
is approved, original or user-made, and free to use commercially. Only free, legally usable assets in this
project; no ripped or paid assets.

## Run it

Open this folder in Godot 4.7 and press Play (F5). Checked running in Godot 4.7.2 (Dec 2026).
You get the title screen; New Game starts the opening film, then the Moon Roof (see "The first mission").

- Lobby: WASD/arrows + diagonals. Doors to the library (left) and the bar (right); the roped-off stairs show
  their message. Library, bar and loft: A/D or arrows to walk, Space/Z/A to jump (held = higher), S/Down to
  crouch. F talks (bartender, Shroomy, Librarian) and advances/skips the text. Library: Up or F at the door
  goes back; Up at the ladder climbs to the loft. Loft: Down at the hatch goes back down, F at the bed rests.
- P, Esc or Start: pause menu (only in rooms, not during a talk or a fade).
- Settings: from the title screen or the pause menu (see Screens, Settings).

Code map:
- `scripts/room.gd` (base: native px, 3x drawing, camera snapped to 3 px and clamped, spawns, lamps, saving),
  `scripts/rooms/*.gd` (one per room, built from the layout JSONs), `scenes/rooms/*.tscn`.
- `scripts/inky_udlr.gd` (lobby, collides with the layout rectangles), `scripts/inky_hkm.gd` (side view, every
  number from `inky_hkm.json`; also the ladder climb).
- `scripts/bartender_npc.gd`, `scripts/apprentice_npc.gd` (Shroomy), `scripts/librarian_npc.gd`.
- `scripts/lamp_glow.gd`: a soft emissive glow on every room light (rings in 3x3 blocks, additive, stepped
  flicker). The light positions in the lobby, library and loft were found from the brightest warm pixels in the
  art and also set the character rim; the bar keeps its rim lamps from `bar_layout.json`.
- `scripts/floating_books.gd`: the library and loft books hover (sprites cut out of the backgrounds; see
  `art/rooms/library_v2/FRAME.md`).
- Lighting: `scripts/lit_sprite.gd` + `shaders/character_light.gdshader` (warm tint, 1 px lamp-side rim),
  `scripts/contact_shadow.gd` (2 rows).
- Autoloads: `Settings` (first: loads `user://settings.cfg` and applies it at boot), `SaveGame` (placeholder:
  room, mode and position in `user://save.json`; Continue loads it), `SceneManager` (stepped fade, room loading,
  spawns), `Talk` (talk scenes + blips), `PauseMenu`, `SettingsMenu` (the Settings screen).
- Renderer: **Compatibility (OpenGL 3)**, `rendering_method="gl_compatibility"` (producer-approved, Dec 2026).
  Checked: the title screen is pixel-identical before and after; room, talk and pause screenshots differ only
  by animation timing (same amount as two runs of one build). Note: this machine has no Vulkan, so the old
  Forward+ setting was already falling back to OpenGL here; it has not been compared on a Vulkan GPU.
- Audio buses (`default_bus_layout.tres`): Master, with Music, SFX and Voice sending to it. Every player sets its
  bus: menu music -> Music; menu select (title, pause, settings) -> SFX; talk blips -> Voice. New players must
  set one too, or the Settings volumes won't reach them.
- `export_presets.cfg`: Windows preset; `audio/_placeholders_noncommercial/*`, `tests/*` and `references/*` are
  excluded (talk is silent in an export; checked by exporting a .pck and listing it).
- `tests/playtest.tscn`: scripted playtest of the whole slice (title, every door, ladder, hatch, talks and
  blips, pause Save / Main Menu, Continue, and Settings: open/close from both menus, every page, buses, window
  size, text speed in a real talk, rebinding with swap and Esc cancel, settings.cfg written and re-applied,
  broken file fallback, Reset keys, mouse clicks). It backs up and restores the player's own settings.cfg. Run `godot --headless --path . res://tests/playtest.tscn`; it
  prints PASS/FAIL and exits with the number of failures. Without `--headless` it also saves screenshots to
  `user://playtest_shots/`.
- Talk lines longer than 3 rows are split into pages (after the last full sentence that fits); F goes on.
- The talk box types at the Settings text speed: Slow 20, Normal 40, Fast 80 letters/s, Instant = the whole
  line at once (`Settings.text_chars_per_second()`, 0 for Instant).
- `scripts/input_hint.gd` (`InputHint`): the key-icon hints for teaching controls. API under "Talk and hint API".
- Godot 4.7 gotchas: a texture first loaded inside `_draw()` renders as a white box (load it in `_ready()`);
  canvas shaders cannot read `TEXTURE` inside helper functions (pass it in).

## The first mission ("first 15 minutes", Dec 3 2026)

Flow: Title > New Game > opening film > Moon Roof (fetch the page, drop through the skylight) > loft (lands on the
bed) > library (desk talk) > lobby > bar > desk (starter choice) > the new door > forest F1, F2 > ruin R1 > R2
(reading lamp) > R3 (Penance) > BOOK RECOVERED > the hall lamp > fade home to the desk > end card > title.
`godot --headless --path . res://tests/first15_flow.tscn` plays all of it by script (and Continue afterwards).

- **Story** (autoload, `scripts/story.gd`): flags (`get_flag/set_flag/has_flag`, saved under "flags" in the save;
  a save without flags loads as a finished opening), the dialogue file `data/dialogue_first15.json` (copied from
  the writer's file: `Story.say(id)`, `say_events(id, {event: Callable})` for lines with "after", `bark_at()`),
  the flow steps (`start_new_game`, `film_finished(skipped)`, `roof_done`, `end_demo`) and checkpoints
  (`set_checkpoint`, `respawn()` for a defeat: back to the last lamp or room entry).
- Flags in order: film_seen, film_skipped, page_fetched, roof_done, met_librarian, library_door_used, opening_done
  (first lobby visit; saving is refused before it), bar_hint_seen, met_bartender, met_shroomy, starter_item
  ("nib" / "hardcover" / "book"), mission1_given, region1_door_open, r1_entered, r1_f1_cleared, r1_f2_cleared,
  r1_r1_cleared, lamp_r1_lit, boss1_seen, boss1_defeated, mission1_book, mission1_done, demo_end_seen; plus
  read_<talk id> and seen_<talk id>, and "checkpoint" ({room, spawn}).
- **Objective** (autoload): the one-line goal at the top left in rooms, from `data/objectives.json` (draft wording).
- **Talk** additions: speaker "inky" (no portrait; the listener's portrait stays, dimmed; his own blip; dots pause),
  "auto_next" + "hold", "prompt" / "prompt_options" (`Talk.choice`, `Talk.chosen`), `Talk.speaking()`.
- `Interactable` > `Readable` (F reads a talk), `ReadingLamp` (F: lamp_save, saves, "Saved."), `Bark` (floating
  line), `Banner` (name card / BOOK RECOVERED), `Ambience` (autoload: looping beds with stepped crossfades, one-shots).
- Region 1 rooms are the combat build's: `scripts/rooms/combat_region_room.gd` + `combat_boss_room.gd`, data in
  `data/region1_rooms.json` (ids region1_forest, region1_forest2, region1_ruin, region1_ruin2, region1_boss), art
  and layouts in `art/rooms/region1/`. The library's door goes to the first room in that file. The starter choice
  is `scenes/starter/starter_choice.tscn` (stands, practice goose; the book is greyed out).
- Loft: `loft_bg_skylight_nobed` + the bed as a sprite; spawn `from_roof` drops Inky from the skylight onto the bed.
  Library: `from_loft` arrives at x 162 (outside the ladder zone); the desk talks, the ladder and the door are gated
  by the flags; the region-1 door (x 384-404) appears with the starter item.
- Character animations in: Shroomy idle / wave v2 / talk, bartender idle + talk in four moods, the Librarian's
  blink / spectacle slip / glance up, Inky's climb v2 and shy fidget (after 6 s still).
- **Placeholder or missing (Dec 3):** the code-drawn region door in the library (`RegionDoor`), the region
  ambience (the roof wind bed reused), no music after the title, no mission-complete sting, the objective lines
  (draft wording in `data/objectives.json`), the end card's credit line (left out until confirmed), the talk blips
  in `audio/_placeholders_noncommercial/` (never ship). If `scenes/starter/starter_choice.tscn` is missing the
  library falls back to a plain talk-box chooser.
- Tests: `tests/playtest.tscn` (free-roam slice + settings), `tests/first15_flow.tscn` (the whole mission; fights are
  played by `tests/combat_bot.gd` with Inky's drops kept full), `tests/combat_tests.tscn`, `tests/starter_tests.tscn`,
  `tests/opening_film_tests.tscn`, `tests/region_tests.tscn`.

## Talk and hint API (for cutscenes; added for the opening)

- **Line breaks:** a `\n` in a line's `"text"` starts a new row; rows longer than 172 px still wrap on
  their own. Paging (more than 3 rows) prefers to cut at a `\n`, then after a full sentence.
- **No portrait:** `{"speaker": "librarian", "portrait": false, "text": ...}` plays that speaker's blips
  but shows no portrait and no tail (an off-screen voice, or a speaker already visible in the room).
  `"speaker": ""` is unchanged: no portrait, no tail, no blips.
- **Line finished:** `Talk.line_typed(index: int, skipped: bool)` fires when a line has finished typing,
  or when F skipped it (`skipped` = true), before the continue arrow shows. `index` is the line's position
  in the Array passed to `Talk.start()`; a long line that is paged fires once, when its last page has typed.
  Example: `Talk.line_typed.connect(func(i, _s): if i == 3: twig.fall())`. `Talk.finished` still fires
  when the box has closed.
- **Input hints:** `InputHint` (a Node2D) shows a key icon, no text, after `delay` seconds (default 3) with
  none of its `actions` used, bobs 1 UI px (stepped, 0.4 s), and hides on the first use. `once` (default
  true) keeps it hidden after that. `armed = false` pauses it; `arm()` restarts it. Signals: `shown`,
  `dismissed`. It only polls `Input`, never consumes events. Its position is the icon's bottom centre, and
  it always draws at 2x screen pixels whatever the parent's scale. `icon` is AUTO by default
  (move_left + move_right = left/right keys, all four moves = four-way, move_up = up, jump = jump key,
  anything else = interact bubble); set it to force one.

      var hint := InputHint.new()
      hint.actions = [&"move_left", &"move_right"]
      hint.position = Vector2(0, -34 * Room.S)  # above Inky's head; Inky's node sits at his feet
      inky.add_child(hint)

  Icons are in `art/ui/hints/` (placeholders, drawn at UI scale in the talk-box palette): left_right,
  left, right, up, down, jump, interact, four_way. Keyboard only so far; no gamepad versions yet. Note
  that the talk box's dim (CanvasLayer 40) covers a hint in the room, so hide or disarm it during a talk.

## Display rules

- **Decided (Dec 1, 2026): the game canvas is 640x480** (window 1280x960 or fullscreen), integer scaling,
  nearest filtering, pixel snap (set in `project.godot`). The 320x240
  screens (title, pause menu, talk UI) are shown at exactly 2x inside the 640x480 canvas, so their art doesn't change.
- Mixed pixel sizes are allowed (user decision), but every object keeps one pixel size:
  - Room backgrounds: 1 art pixel = 1 screen pixel (the lobby is 330x220 and the bar 284x160 native, both shown with 3x3 pixels matching the characters; the camera scrolls).
  - Characters: **3x** everywhere (lobby and side-view rooms), same pixel size as the rooms.
  - **Exception (Yazzy, Dec 3): every room where an enemy can be met is ZOOMED OUT to 2x** (rooms and
    characters with 2x2 pixels, a 320x240 native view): region1_forest, region1_forest2, region1_ruin
    (384x240 native) and region1_boss (356x240). Per room: `camera_scale` in `data/region1_rooms.json`
    (`Room.camera_scale`, 3 or 2). At 2 the room node is scaled 2/3 and the camera moves by whole native px,
    so every 3x3 block lands on exactly 2x2 screen px (checked by script on dumped frames). The UI stays 2x
    (it is on CanvasLayers). The scale is set when a room is built, so a change happens under the room fade.
    World code that draws at UI size inside a room (barks, InputHint) cancels the room's scale.
  - UI: 2x.
- Never scale pixel art by non-integer amounts. Animations are stepped (about 8-10 updates/s), not smooth tweens.
- The bar is now `art/rooms/bar_v2/` and the lobby `art/rooms/lobby_v2/` (see their FRAME.md files). `art/rooms/bar/` and `art/rooms/lobby/` are superseded.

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
    This is implemented in `scripts/apprentice_npc.gd` (untested).
  - **Portraits:** `portraits/`. The old v2 conversion is in `_old_v2/` (do not use).
- Saved for later characters: a masked gothic lady with a frog apprentice; a horned lantern-keeper spirit.

## Screens (built in Roblox, to port)

- **Title screen** (`art/title/`): layers, animation strips, menu option sprites (normal/selected) and
  `title_layout.json`. 10 animation ticks/s on an 80-tick loop: candle flame, glow, page corner,
  seated Inky (63 frames), motes and stars. Menu: New Game, Continue, Settings, Credits. Input: W/S/arrows/D-pad,
  Enter/Space/Z/A, mouse hover and click. The chosen option blinks for 0.8 s.
  Custom pen cursor (`ui_pen_cursor.png`) snapped to game pixels; the system cursor is hidden.
  Sounds: `audio/menu_select.ogg` on select (volume 0.6), `audio/menu_music.ogg` looped (0.35).
  New Game: the lobby, spawn `start`. The 320x240 screen is shown at 2x.
  `title_layout.json` does not describe the slowly wheeling star field in the window (the star sparkles drift
  with it), so `anim_sky_stars_from_preview_x80.png` was rebuilt pixel for pixel from
  `references/previews/title_screen.gif` (87x91 frames at (118,5), 1 px gutters).
- **Pause menu** (`art/pause/`): **final and locked**. Read `art/pause/BUILD_NOTES.md` and `pause_layout.json`.
  The 1x composite rebuilt from the sprites with the JSON matches `final.png` exactly.
  - Options: Resume, Save, Settings, Main Menu.
  - Sound (user request, Dec 2026): play `audio/menu_select.ogg` (volume 0.6) whenever an option is chosen
    (Enter/Space/Z/A or a click), exactly like the title menu. The pause sound must still play while the game
    is paused (set the audio player's process mode to Always).
  - Opening: P, Esc or Start toggle it; Back/B is Resume; Resume is selected first; the veil fades over 6 frames.
  - Save: shows "Saved" with a gold glint and an Inky nod for 36 frames, or "Not saved".
  - Inky on the floating cushion: his head looks at the cursor, clamped to a quarter turn; with keyboard or
    gamepad he looks at the selected option.
  - The ink moves on a 10 Hz stepped clock.
- **Talk blips** (text sounds, like Undertale / Animal Crossing): while a talk box types out, play the speaker's
  blip about every 2nd letter (the Librarian: every 3rd), choosing a random file from the speaker's set, pitch
  randomised by ±8 %, volume 0.5, no blip on spaces and punctuation. Sets so far:
  - Librarian: `audio/_placeholders_noncommercial/librarian_blip_01-06.ogg`. **Placeholder only (CC BY-NC):
    never ship it.** See that folder's README.
  - Shroomy (approved pacing, Dec 2026): `audio/_placeholders_noncommercial/shroomy_blip.ogg`, played **every 0.1 s
    while her text is typing**, overlapping into each other, no pitch change (the user liked it exact). Hear
    `shroomy_talk_demo.ogg`. Placeholder until its licence is confirmed.
  - Bartender (approved, Dec 2026): `audio/_placeholders_noncommercial/bartender_blip.ogg`, same rule as Shroomy:
    every 0.1 s while his text types, overlapping, no pitch change. Hear `bartender_talk_demo.ogg`.
  - When: the blips start as soon as the dialogue box opens and the first letter types (F near the bartender or
    Shroomy at the bar), stop the moment that line has finished typing or is skipped, and restart for the next
    line. Only the current speaker's blip plays.
  - Inky: not made yet.
- **Settings** (`scenes/settings_menu.tscn`, `scripts/settings_menu.gd`, values in `scripts/settings.gd`):
  opened by the title's Settings and the pause menu's Settings; Back (Backspace/B, or Esc/P/Start) returns to
  whichever opened it (the title keeps Settings selected; the pause menu comes back with Settings selected and
  the game still paused). It runs while paused (process mode Always) and takes all input while open (`_input`).
  - Pages (tabs; Left/Right on the tab row, LB/RB anywhere, or click): **Audio** (Master, Music, Sound effects,
    Voice blips: 0-100 % in steps of 10, bus volume = linear_to_db, 0 % mutes; changing SFX plays the select
    sound, Voice plays a blip), **Display** (Fullscreen, Window size 1x/2x/3x of 640x480 up to what fits the
    screen, disabled while fullscreen; VSync), **Text** (text speed with a live typing preview in the talk box),
    **Controls** (two keyboard keys per action plus the pad button; Confirm on a key, then press the new key;
    Esc cancels; Reset keys restores the project defaults; "+2" means the action has more keys than the two shown,
    e.g. Confirm also has Space and Z).
  - Rebinding rules: Jump and Confirm may share keys (rooms vs menus). Actions used in the same place may not:
    binding a key that another such action uses gives that action this slot's old key (a swap). Gamepad buttons
    are shown, not rebindable yet.
  - Saved to `user://settings.cfg` on every change ([audio], [display], [text], [keys] = physical keycodes) and
    applied at boot; a broken or missing value falls back to the default.
  - Look: the pause menu's palette, font, plaque construction (`art/settings/make_settings_art.py` rebuilds the
    pause plaque recipe; checked against `plaque_save_normal.png`: only the clouds and text differ), its heading
    ornaments, moon phases, constellations and its animated ink sheet (two pools drawn unchanged on the panel's top
    edge, 10 Hz). New hand-placed art in `art/settings/`: tabs, panel, buttons, selected-row band, crescent cursor,
    moon-knob sliders filled with ink, new-moon/full-moon toggles, gold arrows, silver keycaps; normal, selected
    (4-step glow like the pause), pressed and disabled states. Opened from the title, the screen adds a deeper
    wash (0.55 of the veil tone) over the pause veil, and the title hides its menu words underneath.
  - Not done: gamepad rebinding; left-stick menu navigation (the menus use the D-pad actions, as before).
- **Moon**: the broken moon is core lore. Its crack map must always match the title screen's moon
  (`title_screen.py` geometry is reflected in the art). Use the same crack everywhere.

## Next steps (suggested order)

1. ~~Confirm the test room runs.~~ ~~Port the title screen and pause menu.~~ Done.
2. ~~Playable slice: lobby, bar, library, loft, talk scenes.~~ Done (Dec 2026). Open points: Shroomy v3 needs idle
   and wave frames (the wave is a 1 px hop placeholder); the Librarian needs a portrait (their breathing sheet
   stands in at 2x); Inky climbs using his back-view walk frames from `inky_udlr_sheet.png` (no ground shadow), one rung per foot
   step; a critic pass scored it 3/10 because his hands never grab a rung: proper climb frames with a raised
   arm (head pasted unchanged, short arms) would fix that.
3. Save system (local `user://` saves; later Steam Cloud). Continue on the title screen.
4. The Library lobby (UDLR) with the Librarian and the bar duo; a door into one HKM test room.
5. HKM movement with the JSON physics; tune the feel with the user.
6. Before more art: design the core loop and the ink mechanic on paper, then build a 10-15 minute vertical slice
   and playtest it with strangers.

## Working style the user expects

- He tests and judges by eye; send previews he can see (3x, nearest-neighbour; he often views on an iPad).
- Report honestly what was and wasn't checked. Get art reviewed by a harsh critic pass before showing him.
- Convert his supplied art faithfully rather than redrawing it.

## Combat (first region)

The region-1 mini-boss is called **Penance** (Yazzy, Dec 3; no "the"). It was "the Overdue" while it was built, so
the code, tuning key, bark ids and art files still say `overdue` (`overdue.gd`, `"overdue"`, `OV-*`, `overdue_sheet.png`).

Design: `studio/design/combat_and_starter_items_v2.md` and `studio/design/miniboss.md`; every number is in
`data/combat_tuning.json` (F5 reloads it in the test room).
- `scripts/combat/combat_arena.gd` (CombatArena): the fight as a child of any side-view room. It steps Inky's
  CombatComponent, the enemies, projectiles, VFX, rings, HUD and shake in a fixed order, 60 times a second, with
  per-fighter hitstop. Hit checks are Rect2 overlaps on the tick a box turns on (no Area2D).
- Controls: J / X / pad X attack, K / C / RB block (a press just before the red ring closes = deflect), L / V / pad Y
  the item's trick (Nib: riposte in the opening; Hardcover: throw, K recalls). P does not pause in combat rooms
  (it sits next to L); Esc / Start do.
- Enemies: `dog_ear.gd` (+ Spitter and damp variants from the tuning file), `overdue.gd` (the mini-boss),
  `practice_goose.gd`. `combat_shot.gd` = pages and floor waves with a red ring that travels with them.
- Rooms: `scripts/rooms/combat_region_room.gd` builds the five region-1 rooms from `data/region1_rooms.json` and the
  environment artist's layouts in `art/rooms/region1/`; `combat_boss_room.gd` adds Penance's intro, phases, the
  book and BOOK RECOVERED. `scripts/starter_choice.gd` is the starter scene in the library (the book is greyed
  out: not ready yet). `scripts/combat/combat_story.gd` is the only link to Story (flags, talks, barks, checkpoints).
- Test room: `godot --path . -- --combat` (debug builds). Tests: `tests/combat_tests.tscn` (frame data),
  `tests/region_tests.tscn` (a bot plays forest -> boss -> home with both items; `-- --tune` runs the boss against
  bots of different skill), `tests/starter_tests.tscn`. `tests/boss_shots.tscn` dumps frames of each boss attack.
- The boss hall (Dec 3): 356x240, zoomed out, floor 220, ledges at 184, roots seal at (2,176), Penance starts
  at x 250, the intro at x 90; the freed book drifts from the pile to the moon pool (178,220); the boss bar sits
  under the floor line with the name to its left; the objective line is hidden for the whole fight.
- Penance art is v4 (105x79 body): front edge 55 px ahead of the anchor; see `_doc_v4` under `overdue` for every
  number that came from it (hurtbox, collider, boxes, wall pockets, the third retune: hp 680 / phase 2 at 340).
- VFX: `art/combat/vfx/` holds the VFX artist's 47 sheets (vfx.json). `CombatFx.REPLACE` maps old effect
  names to the new sheets; `spawn_loop / move / stop` play looping sheets; `scripts/combat/combat_vfx.gd`
  (CombatVfx) spawns the event effects by watching the fight once per world step (wiring guide:
  studio/status/vfx.md).
- Tuning that differs from the design docs on purpose (bot runs showed mashing J beat the boss in about 8 s with
  the design numbers): Penance has 360 HP (phase 2 at 180), takes 25 % damage from light hits unless it is
  open (stuck after a Slam, recoiling, staggered or tumbling; bash 50 %, thrown cover 60 %), J alone never
  staggers it, and a riposte takes 4 poise instead of always staggering. All under `overdue` in the tuning file.
  (HP is now 680 / 340 after the wide-hall retune; the 360 above is history.)

## Music (score wired Dec 3 2026)

- Files: `audio/music/` (the composer's original score; `audio/music/MUSIC_MAP.md` = track -> room/event, loop
  points, volumes, crossfades, film cue times). Loops have `loop=true` in their tracked `.import` files (Penance
  phase 2: `loop_offset=2.857143`); `scripts/music.gd` sets the same in code. The title keeps Yazzy's
  `audio/menu_music.ogg`, played by the title itself, unchanged.
- **Music** autoload (`scripts/music.gd`), every player on the Music bus at -9 dB (the menu music's level; the
  Settings Music slider sets the bus). `Room._ready()` calls `Music.enter_room(self)`: the room id picks the track
  (`ROOM_TRACKS`: roof, library + loft, lobby, bar, forest + forest2, ruin + ruin2 + the boss hall). New track:
  old out 0.8 s, new in 0.6 s (forest <-> ruin 3 s, the roof fades in over 4 s); a shared track never restarts.
- Film: the film's `music_cue(id)` markers start `film_cue02/03/04` (the cut stops cue 03 as a safety; "pad out"
  does nothing); when the film hands the roof over, the roof track fades in (a skip fades the cues out).
- Penance (`combat_boss_room.gd`): `penance_intro()` (ruin out 2 s), `penance_start()` on the name card (straight
  away on a retry), `penance_phase2()` on `boss.phase_changed` (p2 at full, p1 out 1 s), `penance_defeated()` on
  `boss.defeated` (0.5 s), `one_shot("book_recovered")` with the banner (the SFX `book_recovered_sting` is no
  longer played: one, not both). Home: library music; the end card fades it and plays `mus_end_card` once.
- The reading lamp calls `Music.lamp_phrase()` (room music -8 dB under the phrase, back over 1.5 s). The pause
  menu ducks all music -10 dB while open (not while Settings is open over it). Fades run on real time.
- Ambience beds (`Ambience`, SFX bus) are separate and keep playing under the music (only the roof has one).
- Tests: `tests/music_tests.tscn`; the film and flow tests also check the cues and that every track played.
