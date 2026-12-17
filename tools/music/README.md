# Ordan music tools

Two versions of every piece (docs/style/music_brief.md): ours (this folder) and ElevenLabs (`el_plans.py`,
`elevenlabs/`, blocked until a paid plan).

## Our own version: score in code, CC0 samples, our own synthesis

```bash
tools/music/fetch_samples.sh /some/empty/folder        # VSCO 2 CE + VCSL, only the folders used, pinned, CC0 checked
tools/music/fetch_samples_extra.sh /some/empty/folder  # + Karoryfer War Tuba, Horse Pulse, Meatbass, Smolken bass;
                                                        #   Iowa MIS horn/bassoon/brass (terms checked, cut by iowa_mis.py)
export ORDAN_CC0_SAMPLES=/some/empty/folder
export ORDAN_PREVIEW_DIR=/where/previews/go             # optional: all MP3 previews (else only the main ones)
python3 tools/music/build_ours.py theme courtyard library   # ~1-5 min each; ~1.5 GB RAM peak for the theme
python3 tools/music/write_music_json.py                 # data/music.json from the measurements
python3 tools/music/score_check.py                      # key rule, final-test rule, spell window, motif intervals
python3 tools/music/partmeter.py score.courtyard:layer_b    # balance helper: loudness of each part alone
python3 tools/music/horn_coverage.py                    # theme climax horn: shift / layer / flip per phrase, swap table
```

- `score/common.py` the Ordan motif (brief 3) as scale degrees, phrase helpers, `parry()` (enforced rests).
- `score/theme.py`, `score/courtyard.py`, `score/library.py` the pieces; `score/battle.py` builds a map's set
  (loops a / b / final, pre-final bar, win / lose stings, stems, a 90 s round demo, pictures, measurements).
  A layer listed in the map's `ENTRY` gets an entry bar: the file is its bar 1 played fresh (plus a one-shot, e.g.
  the courtyard's floor-drop hit) followed by the loop, and loops from bar 2 (`loop_offset` in data/music.json).
  The theme is 53 bars: bar 37 carries A3's ring-out, the loop is bars 38-53 (16 bars, two 8-bar tail variants).
- `omusic/` the toolkit (engine 2, docs in each module):
  - `samples` the instrument map (VSCO 2 CE, VCSL, Karoryfer Meatbass, War Tuba and Smolken bass: LICENSE files
    checked; Iowa MIS horn `ihorn_sus` and bassoon `ibassoon_sus`: the saved terms page checked for its "without
    restrictions" wording; a set whose layers cover different ranges compares layer levels on their common notes,
    `level_common`); every
    sample's pitch is measured, and every sample is calibrated once (body level, speaking time, attack end, where
    its recorded release starts and dies), cached in `$ORDAN_CC0_SAMPLES/.ordan_index2.json`.
  - `render` the sampler: no note shifted more than 2 semitones (a build error otherwise; re-voice the score or give
    the part an `alt` player for whole phrases); velocity is a dynamic in dB and chooses the timbre: the softest
    layer that needs at most 2.5 dB of lift, else a louder layer pulled down (never a soft layer turned up; a
    pulled-down layer is darkened a little, a short note never brightened); section strings between two layers
    crossfade both (single notes and whole slurred phrases), long swells crossfade layers with the swell; one source
    and layer per slurred phrase (among the layers all its notes have) with a continuous expression line; a
    round-robin pool per note (its takes, its other layers, a second section's takes via `Part.rr_with`) from which
    the file this part has not played on this pitch in the last 2 s plays, else the one heard longest ago (a take
    rotation, never the file just heard); a shifted neighbouring recording stands in only for a note with a single
    file heard within the last second;
    drum strokes rotate every take within 6 dB of the dynamic, ±1 dB, ±10 cents; every note ends with an 8 ms fade;
    an explicit short release (`Note.rel` under 0.6 s) dies away over the recorded release; `Note.send_db` sends a
    note more to the room (the parry rests, `parry()`); `Part.eq` takes peaking filters and high shelves
    (`(hz, dB, slope, 'hs')`): no low-pass at 2-3 kHz on an attack;
    round-robins plus substitutes so a repeat never replays the file just heard; onsets moved early by each
    sample's speaking time; legato at the attack end with an equal-power crossfade (strings 75 ms, winds 40,
    brass 50) and occasional portamento on solo violin and cellos; natural releases from the file's own release;
    looped bodies for long notes; every note logged.
  - `score` notes, parts, scores; `humanize` = section lag + phrase-shaped drift (not dice); `Score.rubato` lets a
    phrase breathe into its cadence while its start and end stay on the grid (theme only; battle tempo is exact).
  - `seating` one stage plan: pan, width, row (front / mid / back) and timing habit per section.
  - `space` our own simulated rooms (pyroomacoustics image sources for the early reflections of six stage seats,
    a statistical late tail; per row pre-delay and clarity) plus a quiet longer "bloom" hall (`ORDAN_BLOOM=0` off).
  - `mixbus` per stem: 30 Hz high-pass, low-mid clean-up, the battle layers' wide spell-band dip at 2.2 kHz (-2.5 to
    -4 dB, Q 0.7; the finals' extra -5 dB window was removed in the third fix round), mono below 120 Hz, glue
    compression (1.5:1, at most 1.5 dB).
  - `synth` (lithophone, bowed drone, Karplus-Strong dulcimer), `build` (sections; loops are rendered once and their
    tails folded onto their head), `master` (35 Hz high-pass, mono lows, 2:1 bus compression, loudness,
    4x-oversampled true-peak limiter; loops mastered circularly; a loop with an entry bar keeps its circularly
    mastered loop as the loop region and crossfades the entry's last 30 ms into it, so neither the seam nor the entry
    join steps), `check` (loudness, bands, seams, and the quality
    gates: shift histogram, layer use, soft layers pushed over 3 dB, the same file within 2 s on the same pitch
    (counted against every earlier note in the window), 1/3-octave balance, low-band correlation, left/right
    balance, spell masking against an SFX reel given as `ORDAN_SFX_REEL` (the gate `spell_masking`, and beside it
    `spell_masking_aligned`, the effect against the music while it sounds; duck depth per layer `check.DUCK_DEPTH`,
    8 dB in the final test), every gate again on the decoded OGG (`ogg_gates`), plain and under the game's duck
    (`check.DUCK`, brief 5.3), bar loudness and event jumps for the menu loop, sixteenth-grid flux).
  - `room` the first engine's synthesized room (its tail generator is reused for the bloom).
- Outputs: `art/music/ours/*_own.ogg` (OGG q5, 48 kHz) and `stems/` (q4); `screens/audio/` the theme and the two
  round demos (MP3 320k), spectrogram pictures, seam pictures and `music_ours_report.json`.

Which CC0 sets exist, what they measure (ranges, layers, round-robins, gaps), licences, the horn gap and sfizz:
`LIBRARIES.md` (measured with `sample_inventory.py`).
