# Pause menu (FINAL, decluttered): build notes for Roblox

**Canvas and timing**
- Canvas is 320x240 at 1x. Scale by whole numbers only (3x = 960x720) with nearest-neighbour filtering.
- 30 fps, 120-frame loop (4 s).
- Coordinates are 1x screen pixels, origin top-left.

**Data files**
- `pause_layout.json`: menu data. The `final` section lists every 1x layer file and per-frame data.
- `inky_cushion/inky_cushion_layout.json`: Inky data. The `final_sprites` section has his parts.
- `pause_layout.json → frame0_assembly` lists every sprite and position for frame 0, in draw order. Rebuilding from it reproduces `final.png` exactly (0 px differ, checked; see `rebuild_check_from_json.png`).

**Scripts:** `pause_menu_FINAL.py`, `pause_inky_FINAL.py`, `pause_final_export_FINAL.py`. Run `python3 pause_final_export.py` to rebuild everything. Decluttered is the default; `DECLUTTER=0` gives the older full version.

## Draw order (back to front)

1. **Game with veil:** multiply the game by 0.30 (0.25 in the outer 24 px band), then add (3,2,10). `sprites/bg_room_veiled_mock.png` is only a mock of this.
2. **Moon halo:** `sprites/moon_halo_<0..8>.png`. The step for frame f is `final.halo_step_per_frame[f]`.
3. **Constellations** (Big Dipper, Cassiopeia): `sprites/sky_constellations.png`.
4. **Moon** (body and displaced wedge, chunky 2x2 blocks, title crack map): `sprites/moon_body_and_wedge.png`.
5. **Heading:** `sprites/heading_paused.png`.
6. **Phase row:** `sprites/phase_row.png`.
7. **Moon dust:** single pixels from `dust_points_per_frame[f]` as [x, y, colour index].
8. **Fragments** (6 chips): `sprites/fragment_<n>.png` at `final.fragments[n].path[f]`.
9. **Plaques** (see States). Each sprite sits at the option rect's (x − 3, y − 3).
10. **Ink:** `final.ink.sheet` at (80, 52).
    - The ink runs on a 10 Hz clock: frame f shows sheet index f // 3.
    - The sheet has 10 columns; index k is at column k % 10, row k // 10.
11. **Charms** (4 under Main Menu): `sprites/charm_<n>_<centre|right|left>.png` at `final.charms[n].pos`. The sway per frame is in `sway_per_frame`.
12. **Sparkles:** `sprites/sparkle_<white|gold>_<k>.png`. Positions, start frames and sequence are in `final.sparkles`.
13. **Inky group** (positions are relative to body pos (34,178) plus the bob of round(sin(2πf/120))):
    1. glow strip
    2. cushion (sway frame)
    3. body (+22, +1)
    4. head (+22, +1 + head dy + breath)
    5. eyes (same position, plus the eye offset)
    6. dent rim

## Options and states

- Rects: Resume, Save, Settings and Main Menu. Exact values are in `pause_layout.json`.
- Navigation rows: [[Resume], [Save, Settings], [Main Menu]].
- Touch hit rects: padded 3 px top and bottom.

| State | Sprite(s) | Notes |
|---|---|---|
| Normal | `plaque_<name>_normal.png` | |
| Selected | `plaque_<name>_selected_<0..3>.png` | Glow state per frame is in `final.selection_glow_per_frame_60`. Crescents sit 8 px from the text on Resume, Save and Main Menu, 4 px on Settings and on "Saved". |
| Hover | (same as Selected) | Hover selects the option. When the mouse leaves all plaques, keep the last selection. |
| Pressed | `plaque_<name>_pressed.png` | 2 frames. Face one tone darker, text 1 px lower. |

**Save feedback**
- Save is pressed (2 frames). While saving, ignore input on Save.
- On success, show "Saved" (`plaque_save_saved_<0..3>.png`) for 36 frames.
  - A 4 px gold glint runs along Save's top edge at y = rect.y + 1, over those 36 frames.
  - A 2 px spark appears at the right end in the last 6 frames.
  - Inky nods: head 1 px down for 2 frames.
- On failure, show "Not saved" (`plaque_save_notsaved_<0..3>.png`) for 36 frames.
  - No glint.
  - No crescents: the longer label leaves no room for them.
- Then the label reverts to "Save".

## Open and close

- **Open:** the veil fades in over 6 frames and the plaques appear in place (no slide). Selection starts on Resume, and Inky starts in the `right` pose.
- **Close:** the same in reverse.
- **Keys:** P, Esc and gamepad Start toggle the menu. Back / B means Resume.

## Inky

**Body**
- 24x32 cell, the title screen's seated Inky mirrored to face the menu.
- Files: `sprites/inky_body_near<n>_far<f>_pat<0|1>.png`.
- Leg kicks: near leg at frames 24 and 84, far leg 9 frames later, at 3 frames per tick.
- Hand pat at frames 50-52 and 56-58.

**Head**
- Files: `sprites/inky_head_<pose>.png` (24x19), with eyes `sprites/inky_eyes_<pose>_<open|closed>.png`.
- Poses run in order: idle → right → up_right → up. Never a backward look.
- In-betweens: `idle__right`, `right__up_right`, `up_right__up`. Show each for 3 frames; move at most one step per 3 frames.
- Breath: head 1 px down when (f % 60) ≥ 33.
- Blink: frames 70-73.

**Gaze**
- Head pivot for the angle: (68,188) on screen.
  - a = atan2(pivot.y − target.y, target.x − pivot.x), in degrees.
  - right: −150 to 30; up_right: 30 to 67.5; up: anything else.
  - So a target behind him resolves to up when level or above, right when below.

| Last input | Gaze target | Idle? |
|---|---|---|
| Mouse | The cursor | Goes idle after 24 still frames |
| Keyboard / gamepad / touch | Centre of the selected option (Resume, Save, Settings → up_right; Main Menu → right) | Hold the pose; never idle while the selection changes |

- Eye offset: ±1 px toward the target, 0 during in-betweens.

**Cushion**
- Files: `sprites/inky_cushion_sway<-1|+0|+1>.png`, where sway = round(sin(2πf/60)). Draw `sprites/inky_cushion_dent_rim.png` last.
- Glow: `sprites/inky_glow_x120_strip_vertical.png`. Frame f is rows f·10 to f·10+9, drawn at body pos + (0, 35).

**Cursor:** `sprites/pen_cursor.png`. The hotspot is (0,0), the nib at its top-left pixel.

## Preview files

**Stills**
- `final.png` (1x)
- `final_3x.png` (Resume selected)
- `final_save_selected_3x.png`
- `final_settings_selected_3x.png`
- `final_mainmenu_selected_3x.png`
- `final_save_pressed_3x.png`
- `final_saved_3x.png`
- `final_not_saved_3x.png`

**`final_3x.gif` timeline**
- Frames 0-41: mouse, including the clamp passes left of and above Inky.
- Frames 42-79: keyboard, moving the selection through all four options and back to Save.
- Frames 80-81: Save pressed.
- Frames 82-117: Saved, with the nod.
