# CLAUDE.md

Read `HANDOFF.md` first: it has the game design, the art rules and the next steps.

- Engine: Godot 4.7, standard build, GDScript only (no C#).
- Pixel-perfect: 640x480 canvas (decided Dec 2026), integer scaling, nearest filtering. Never smooth-scale or blur sprites. The 320x240 menu and UI art is shown at 2x; rooms and characters are drawn with 3x3 pixels, except rooms where you can meet an enemy (the region-1 fight rooms and boss halls), which use the zoomed-out 2x camera with a 320x240 view (Yazzy's decision, Dec 3 2026; per-room `camera_scale` in data/region1_rooms.json; see HANDOFF.md, Display rules).
- Never redraw Inky's head or change his proportions; reuse the sprite sheets.
- The pause menu art is final; build it from `art/pause/pause_layout.json` without changing the art.
- Use only original or user-made assets; never add downloaded or ripped art, music or fonts. The only exception is `audio/_placeholders_noncommercial/` (temporary, non-commercial licence): never include it in a public or exported release build. Exclude it in the export presets.
- After each change, run the project and fix errors before reporting. Say plainly what you tested and what you didn't.
