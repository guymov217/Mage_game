# Ordan music tools

Two versions of every piece (docs/style/music_brief.md): ours (this folder) and ElevenLabs (`el_plans.py`,
`elevenlabs/`, blocked until a paid plan).

## Our own version: score in code, CC0 samples, our own synthesis

```bash
tools/music/fetch_samples.sh /some/empty/folder        # VSCO 2 CE + VCSL, only the folders used, pinned, CC0 checked
tools/music/fetch_samples_extra.sh /some/empty/folder  # + Karoryfer War Tuba, Horse Pulse, Meatbass (LIBRARIES.md)
export ORDAN_CC0_SAMPLES=/some/empty/folder
export ORDAN_PREVIEW_DIR=/where/previews/go             # optional: all MP3 previews (else only the main ones)
python3 tools/music/build_ours.py theme courtyard library   # ~1-5 min each; ~1.5 GB RAM peak for the theme
python3 tools/music/write_music_json.py                 # data/music.json from the measurements
python3 tools/music/score_check.py                      # key rule, final-test rule, spell window, motif intervals
python3 tools/music/partmeter.py score.courtyard:layer_b    # balance helper: loudness of each part alone
```

- `score/common.py` the Ordan motif (brief 3) as scale degrees, phrase helpers, `parry()` (enforced rests).
- `score/theme.py`, `score/courtyard.py`, `score/library.py` the pieces; `score/battle.py` builds a map's set
  (loops a / b / final, pre-final bar, win / lose stings, stems, a 90 s round demo, pictures, measurements).
  A layer listed in the map's `ENTRY` gets an entry bar: the file is its bar 1 played fresh (plus a one-shot, e.g.
  the courtyard's floor-drop hit) followed by the loop, and loops from bar 2 (`loop_offset` in data/music.json).
  The theme is 45 bars: bar 37 carries A3's ring-out, the loop is bars 38-45.
- `omusic/` the toolkit: `notes` (modes; a mode lacking the effects' D F G A C is refused), `score` (notes, parts,
  seeded humanize ±8 ms / ±0.06 velocity, grid notes untouched), `samples` (instrument map; every sample's pitch is
  measured, not trusted from its name), `render` (nearest sample by pitch and velocity layer, round-robins,
  resampling within ±2 semitones, legato entries past the attack, swells, pan/width, part EQ), `synth`
  (lithophone, bowed drone, Karplus-Strong dulcimer), `room` (synthesized room), `build` (sections; loops are
  rendered once and their tails folded onto their head, so they repeat without a seam), `master` (35 Hz high-pass,
  2:1 bus compression, loudness, 4x-oversampled true-peak limiter; loops mastered circularly), `check`.
- Outputs: `art/music/ours/*_own.ogg` (OGG q5, 48 kHz) and `stems/` (q4); `screens/audio/` the theme and the two
  round demos (MP3 320k), spectrogram pictures, seam pictures and `music_ours_report.json`.

Which CC0 sets exist, what they measure (ranges, layers, round-robins, gaps), licences, the horn gap and sfizz:
`LIBRARIES.md` (measured with `sample_inventory.py`).
