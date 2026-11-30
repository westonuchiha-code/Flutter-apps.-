# Chip Tracker

A music tracker for the real channels of old sound chips (Android, Windows,
Linux). Pick a machine and you get exactly its channels: Game Boy (2 pulse +
wave + noise), NES (2 pulse + triangle + noise), Commodore 64 SID (3 voices),
ZX Spectrum AY (3), Master System (3 + noise), Atari 2600 TIA (2), Namco WSG
(3), Genesis FM (6), Famicom + VRC6, MSX SCC, PC Engine, Atari 800 POKEY,
AdLib OPL2 (and rhythm mode), Amiga Paula, Super Nintendo S-DSP, and any chip
added to `packages/chip_synth` later (the machine list comes from its
catalog; speech chips are left out).

## How it sounds like the hardware

- The sound driver runs once per video frame (the machine's own rate, or
  NTSC 60 Hz / PAL 50 Hz): rows, effects and envelopes all step per frame.
- Each frame writes the chip's registers through chip_synth's
  `chip.machine()`: pitch lands on what the frequency registers can make
  (no "fixed" tuning), volume on the chip's real steps, and the channels are
  mixed with the machine's own levels, panning and output filter (shared
  chip state too: SCC wave RAM, POKEY, OPL2 rhythm, S-DSP echo). It never
  clips; a song's master level (1 = the machine's own) can be raised, and
  the demo songs are tested to stay clear of clipping.
- Muting a channel turns its volume register down, like a driver would.
- A new note keys the channel off and on again in the same frame, so FM,
  S-DSP and Paula restart it even over a note that still sounds.
- Timing: the machine's frame rate, NTSC, PAL, or a timer interrupt at any
  rate (10-300 Hz, as SNES, AdLib, Amiga CIA, Genesis and PC Engine
  drivers could run), so songs for different chips share one exact tempo.

## Editing

- Pattern grid: note / instrument / volume / effect per channel, beat and
  bar highlights, follow-play, pattern length per pattern, order list with a
  loop point.
- Effects (FamiTracker style, they keep going until set to 00):
  `0xy` arpeggio, `1xx`/`2xx` slides, `3xx` portamento, `4xy` vibrato,
  `Axy` volume slide, `Vxx` duty / wave / timbre, `Bxx` jump, `Dxx` break,
  `Fxx` speed (below 20) or tempo, `Sxx` delayed cut, `Gxx` delay;
  `===` release, `---` cut.
- Instruments: chip sound, volume / arpeggio / pitch / duty envelopes (draw
  them or type `15 12 | 10 8 / 4 0`: `|` loop, `/` release), Waveform
  Painter waves from the Asset Locker on wave channels (stored the chip's
  way: 4-bit Game Boy / WSG, 8-bit SCC, 5-bit PC Engine), Locker WAVs on
  Amiga (8-bit Paula) and SNES (BRR-encoded) channels; SNES samples keep
  their ADSR registers (attack, decay, sustain level and rate) and whether
  they feed the S-DSP echo.
- Keyboard: Z–M / Q–P rows as a piano, `1` release, `\` cut, F1/F2 or
  numpad / * octave, arrows / Tab / PgUp / PgDn, Shift+arrows select,
  Ctrl+C/X/V, Ctrl+Up/Down transpose (+Shift octave), Ctrl+Z/Y, Space
  play/stop, F5–F8 play song / pattern / from row / stop, Ctrl+S save.
- Touch: piano, hex / effect keypad, big move / clear / release buttons.
- Controller (`packages/pad_input`): d-pad moves, A puts the last note,
  hold A + direction changes the value, B clears, Y release, X play/stop,
  L1/R1 channel, L2/R2 16 rows, Start / Select play.
- Undo / redo for every change, mute / solo, per-channel volume activity.

## Files

- Songs: Asset Locker, Other, kind `chip_song` (JSON); instruments: Presets,
  kind `chip_instrument`. The open song is autosaved.
- Song menu: "Open song file…" opens a `.chip_song` from anywhere (invalid
  files give an error and leave the song alone; "Import into Locker" then
  copies it into the Asset Locker). "Open example…" lists the bundled
  Polygon Skies songs: every part of all 12 tracks, bundled straight from
  `samples/polygon_skies/` (8 MB of JSON, about 4.5 MB in the app).
  Opening replaces the song like New does.
- Export WAV or MP3 (`packages/mp3_kit`) to Recordings, rendered off the UI
  thread, and share.
- Three instrumental demo songs: "Pocket Sunrise" (Game Boy), "Castle
  Stairs" (NES), "Datasette Dreams" (C64).
- `samples/polygon_skies/`: the album "Polygon Skies", one song per chip
  per track, written and mixed by `tool/polygon_skies/`
  (`flutter test tool/polygon_skies/make_polygon_skies_test.dart`, OUT=dir).

## Layouts

Desktop window (grid + side panel), Retroid Pocket Classic (~450×390 dp,
no app bar, rail on the left) and phones (bottom navigation). See
`test/shots_test.dart` (writes `build/shots/`).

## Code

- `lib/src/model/` song format, machines (from chip_synth's catalog)
- `lib/src/engine/` the frame-rate sound driver, offline render, waves and
  samples in chip form
- `lib/src/audio/output.dart` live playback in flutter_soloud's real-time
  stream isolate
- `lib/src/ui/` grid, edit pad, song / instrument panels, main screen
