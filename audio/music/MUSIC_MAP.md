# THE UNWRITTEN: music map

Everything in this folder was made from scratch in Python: `synth.py` (instrument voices, reverb, mastering),
`theme.py` (the themes), `make_music.py` (the arrangements; `python3 make_music.py [track]` rebuilds),
`analyze_music.py` (checks). No samples, loops, SoundFonts or downloaded audio. The main theme is Yazzy's own
menu melody, transcribed from `audio/menu_music.ogg` (see `analysis/menu_notes.txt`).
All files: 44.1 kHz, stereo, Ogg Vorbis q6. **Nobody has listened to them**: they are checked by measurement only.

## One score: theme, key, instruments
- **Main theme (Yazzy's):** A-flat major, 76 BPM, 4 bars over D-flat maj7 | D-flat maj7 | A-flat maj7 | A-flat maj7.
  Tune: (rest) F Eb C Db~ | F F Eb C Eb Bb~ | F Eb Bb' Ab'~ | F Eb Bb Eb C Ab F (C).
  Its head (F-Eb-C-Db) is the short motif used in stings and fragments.
- **Moon motif (new):** a bell playing E-flat, A-flat, then D natural. The D is the "crack" (a tritone from A-flat).
  In CUE-02, Moon Roof, Ruin and Penance phase 2. In the end card the D finally rises to E-flat (the moon is mended).
- **Instruments (same in every track):** felt piano, celesta, soft strings, warm pad, moon bell, glass, upright
  bass and pizzicato; for the lobby and bar also an e-piano, vibraphone and brushes; for the forest a breathy flute;
  for Penance a "paper" kit (a book-drum thud, a page-slap snare, pen-tick hats, wood "nib" clicks) and timpani.
- Kept dark and warm like the menu music (little energy above 1.5 kHz; see Checks).

## Godot import (all files)
- Loops: **Loop on, loop_offset 0**. The whole file is the loop (reverb tails are already folded onto the start).
  Penance phase 2 is the only one with an intro: **loop_offset 2.857143** (sample 126000).
- Leave **bpm = 0, beat_count = 0** in the import settings. Godot can loop on beat_count, and my file lengths are
  rounded to whole samples, not whole beats; the file end is the exact loop end.
- Bus: **Music**. Suggested player volume: **-9 dB** for every track, the same as the menu (linear 0.35).
  The loudness differences between tracks are already in the files.
- Non-loops (film cues, save phrase, sting, end card, medley): Loop off.

## Track table

| File | Room / event | Length (samples) | Loop | LUFS / peak dBTP | Volume | Crossfade / notes |
|---|---|---|---|---|---|---|
| `film_cue02_moon_note.ogg` | Film, `music_cue("CUE-02 moon note")`, t = 8.50 | 10.00 s (441000) | no | -24.0 / -13.3 | -9 dB | One bell note, E-flat 4 (311 Hz), above the wind's rumble (high-passed at 190 Hz). Fades out by itself before CUE-03 |
| `film_cue03_melody.ogg` | Film, `"CUE-03 melody in"` at the one touch, t = 18.78 | **11.20 s (493920)** | no | -17.5 / -5.6 | -9 dB | Ends **exactly** on the blink (t = 29.98) with a 4 ms dead cut, at its loudest point. On `"CUE-03 cut"` call `stop()` too, as a safety. Peak note (A-flat 5) lands at 9.87 s = the eye appearing (28.68) |
| `film_cue04_pad.ogg` | Film, `"CUE-04 pad in"` t = 35.48 | 9.20 s (405720) | no | -22.0 / -9.1 | -9 dB | Everything above 400 Hz (wind-safe). Fades by itself from 6.4 s (= `"CUE-04 pad out"`, 41.88) to silence at 9.2 s: **do nothing on "pad out"** (or a 2 s fade, never a hard stop) |
| `film_score_full.ogg` | Film, the three cues pre-placed on the film's clock, t = 0 to 53.18 | 53.18 s (2345238) | no | -19.8 / -5.6 | -9 dB | Use this **or** the stems, not both. Dead digital silence from 29.98 to 35.48 (checked) |
| `mus_moon_roof.ogg` | Moon Roof (after the film; the film ends inside the room) | 50.53 s (2228211) | 0 to end | -19.0 / -6.4 | -9 dB | Fade in over 4 s when the film hands over to play. High-passed at 150 Hz, no percussion, so the roof wind stays in front. A-flat lydian |
| `mus_library.ogg` | Library ground floor **and** loft | 75.79 s (3342316) | 0 to end | -17.5 / -4.0 | -9 dB | Keep the same stream playing between floor and loft (don't restart). Optional loft colour: low-pass the Music bus at ~3 kHz. Theme on celesta, B section strings, then theme low in strings |
| `mus_lobby.ogg` | Lobby | 62.61 s (2761043) | 0 to end | -17.5 / -3.3 | -9 dB | 92 BPM, light swing: vibes play the theme staccato, pizzicato answers, flute bridge |
| `mus_bar.ogg` | Bar | 91.43 s (4032000) | 0 to end | -17.0 / -2.3 | -9 dB | 84 BPM swing: e-piano, walking bass, brushes and ride, vibes theme at bar 5, glass clinks for the decanter-head bartender |
| `mus_forest.ogg` | Forest (region 1) | 58.18 s (2565818) | 0 to end | -18.5 / -4.1 | -9 dB | F minor, sparse piano, breathy flute plays the theme, soft book-drum heartbeat |
| `mus_ruin.ogg` | Ruin | 76.80 s (3386880) | 0 to end | -19.0 / -4.3 | -9 dB | Cold drone, glass, the moon motif on a far bell with long echoes, a ghost of the theme head |
| `mus_save_lamp.ogg` | Reading lamp lit / save | 6.00 s (264600) | no | -18.0 / -6.4 | -9 dB | Duck the room music by -8 dB over 0.3 s, play this, bring the room back over 1.5 s after it ends |
| `mus_penance_p1.ogg` | Penance, phase 1 | 50.53 s (2228211) | 0 to end | -16.0 / -1.6 | -9 dB | 152 BPM, F minor. Start it on the name card (it opens on a downbeat), after fading the ruin out over 2 s |
| `mus_penance_p2.ogg` | Penance, phase 2 (at 100 HP) | 48.57 s (2142000) | **126000 to end** (offset 2.857143 s) | -16.0 / -3.6 | -9 dB | 168 BPM, same key. On the phase change: start p2 at 0 at full volume and fade p1 out over 1.0 s (equal-power). The 2.86 s intro (timpani + moon bells + build) covers the change, with `overdue_phase2` SFX. Optional: start p2 on p1's next beat (p1 beat = 0.3947 s) |
| `mus_book_recovered.ogg` | BOOK RECOVERED banner | 4.60 s (202859) | no | -16.0 / -4.1 | -9 dB | Fade p2 out over 0.5 s at the defeat; play this with the banner. **The SFX folder already has `combat/book_recovered_sting.ogg`: use one, not both** (I'd use this one with the banner and keep `book_freed` as the SFX) |
| `mus_end_card.ogg` | Return home / "Thank you for playing" end card | 70.33 s (3101700) | no | -17.5 / -3.2 | -9 dB | Full theme: piano alone, then celesta, strings answer, all together, coda with the moon motif mended. Ends in silence. If the card stays up longer: leave silence, or fade into `mus_library` |
| `music_medley_demo.ogg` | Demo only, not for the game | 174.6 s | no | -17.0 / -1.7 | | Film cues, roof, library, lobby, bar, save, forest, ruin, Penance p1 into p2, sting, end card |

Room changes in general: fade the old track out over 0.8 s, start the new one with a 0.6 s fade-in during the door
transition. Forest to ruin: a 3 s crossfade. Every loop starts on a bar line, so starting at 0 is always musical.

## Opening film: exact cue times (from `scripts/opening_film.gd` on team/opening-film)
| Marker | Film time | File |
|---|---|---|
| `CUE-02 moon note` | 8.50 | `film_cue02_moon_note.ogg` (rings to 18.5) |
| `CUE-03 melody in` | 18.78 (s6 + 0.3 + 1.08) | `film_cue03_melody.ogg` |
| `CUE-03 cut` | 29.98 (the blink) | the cue03 file ends here by itself; `stop()` as a safety |
| `CUE-04 pad in` | 35.48 | `film_cue04_pad.ogg` |
| `CUE-04 pad out` | 41.88 | nothing to do: the file fades out itself by 44.68 |

**Stroke nudge (for the film builder, optional):** the four short pen scratches now play at touch + 1.6 / 2.2 / 2.8 / 3.4 s.
The melody's first four notes fall at touch + **1.97 / 2.37 / 2.76 / 3.55 s** (film 20.75 / 21.15 / 21.54 / 22.33).
Moving the scratches there makes each stroke "write" a note. The long scratch (+0.5) can stay.
If the timeline changes, the cue03 length must change with it (it is built as `cut - melody_in`): edit `FILM` in
`make_music.py` and rerun `python3 make_music.py film`.

## Checks (`analysis/music_checks.json`, `analysis/cqt_*.png`)
- Decoded lengths match the rendered lengths sample for sample (so the Vorbis files keep the loop points).
- Every file is at or under -1.6 dBTP after Vorbis decoding (loudest: `mus_penance_p1` -1.65, the medley -1.7).
- Loop seams (last sample to loop start, decoded): the sample jump is 0.03-0.44 of the file's own 99th-percentile
  sample step (no click). Spectral change at the seam compared with the loop's other bar lines: 0.6-1.0 of the
  biggest other bar line, except **Moon Roof 1.44** (the loop's top is its biggest moment: bell + chord change) and
  Ruin 1.00 (the far bell). Penance p2's intro-to-loop join is crossfaded into the loop's own last 80 ms, so it is as
  smooth as the seam (jump 0.005).
- The film's cut: the last 0.3 s before the blink is 2 dB louder than the cue's average; after the cut the decoded
  file is below -66 dB within 20 ms (Vorbis ringing), then digital silence until CUE-04.
- Brightness compared with the menu music (energy at 1.5-4 kHz, menu -25.5 dB): library -25, ruin -25.5, forest
  -33, end card -22, lobby -22, bar -20, Penance -19, **Moon Roof -14** (the glass and high celesta; brightest track).

## Likely weakest (honest guesses, unheard)
1. **Bar**: jazz is the hardest thing to fake with synth voices. The walking bass is rule-based, the swing is
   mechanical, and the noise-based ride may sound cheap.
2. **Penance p1/p2**: most energy sits below 120 Hz (book-drum + low piano), so on laptop speakers the strings
   theme may come through thin and the paper kit may read as plain noise bursts. The 16th-note celesta in p2 may clutter.
3. **Moon Roof**: the glass tones may sound like sine beeps, and the bell at the top of the loop makes the restart
   noticeable every 50 s.
4. **Forest**: the flute plays low (F4-C5), where a simple synth flute can sound like an ocarina or a plain sine.
Strongest bets: library, save phrase, end card and the film cues (piano and celesta are the most convincing voices).
