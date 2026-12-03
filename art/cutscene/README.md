# Opening film art

- `librarian/`: the cutscene Librarian, whole-pose frames 200x150, feet line y 146, facing left. Every frame is
  the cutscene artist's (code-built, original; studio folder `art/cutscene_librarian/frames`). `film_frames.json`
  lists the sequences (frame names + ms) and per-frame points (palm, nib, eye, where Inky's cell goes).
  To replace a frame, save a PNG with the same name. Re-import with studio `art/film_build/import_artist_frames.py`.
- `plates/`: Shot 2 (`plate_world_213x300` + two drifting cloud strips) and Shot 3 (`plate_lowangle_213x124`),
  painted by code with the Moon Roof artist's own painters and ramps (studio `art/film_build/paint_plates.py`). Original.
- `inky/inky_ink_in.png`: Inky's idle frame 0 revealed top to bottom (nothing redrawn). `vfx/`: ink fleck, nib drip.
