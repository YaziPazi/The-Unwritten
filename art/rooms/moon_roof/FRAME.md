# Moon Roof (v4) in the game

- Native 284x160, 3x3 pixels, nearest. HKM side view, feet line y 146. Numbers: `moon_roof_layout.json`.
- Layers `01_sky` ... `07_foreground`: the environment artist's v4 layers, unchanged (drawn by code, original;
  source in the studio folder `art/moon_roof/src/build_moon_roof_v4.py`).
- Derived here by the Film builder (scripts in the studio folder `art/film_build/`):
  - `02_moon.png` = the v4 moon disc; its loose chips were split off into `02b_moon_chips.png` (same pixels) so
    they can drift. In the room the moon is placed 92 px right of where v4 painted it (code, `MOON_SHIFT`), so
    it is never behind the Librarian.
  - `skylight_open.png`: 3 frames 54x48 at room (8, 92), the pane lifting (`make_props.py`).
  - `inkwell_and_scrap.png`: 16x8 at room (34, 118), the inkwell and the goose scrap on the rail (hand-placed pixels).
- `_ph_*.png`: the Integrator's old placeholder backdrop, no longer used by the room.
- Collision: ground pieces and the one-way page ledge (x 250-270, top y 112) in the layout JSON.
