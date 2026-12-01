# CLAUDE.md

Read `HANDOFF.md` first: it has the game design, the art rules and the next steps.

- Engine: Godot 4.7, standard build, GDScript only (no C#).
- Pixel-perfect: 320x240 canvas, integer scaling, nearest filtering. Never smooth-scale or blur sprites.
- Never redraw Inky's head or change his proportions; reuse the sprite sheets.
- The pause menu art is final; build it from `art/pause/pause_layout.json` without changing the art.
- Use only original or user-made assets; never add downloaded or ripped art, music or fonts.
- After each change, run the project and fix errors before reporting. Say plainly what you tested and what you didn't.
