# Ordan sound style: sound effects for a voxel world

The binding reference for every Ordan sound effect (CLAUDE.md, "SOUND EFFECTS FIT A VOXEL GAME"). The builder
works from it and the effects critic judges against it, together with docs/style/effects_bar.md.

**Guy's order:** the sound effects must fit a voxel-based game and must not sound entirely like the real world.
That does not mean chiptune, cartoon or toy-like silliness. It means a stylized, crafted, slightly
"digital-crafted" world that is punchy and readable, where anything that breaks sounds like it is made of pieces.

**Sources (unchanged):** real CC0 / public-domain recordings and our own synthesis only. This workflow uses no
ElevenLabs and no AI or text-to-speech of any kind. Every file records its source and processing in
art/CREDITS.md. Human voices (the quiet wordless mumble, breaths, efforts, pain) are never processed with
anything in this guide. They get only level, EQ and the same court room so they sit in the mix.
Recordings and synthesis are raw material. Nothing ships the way it was recorded.

## 0. Where the current set stands (measured, sound/sfx @ 1446ef8)

All 84 files in art/audio/sfx were measured and spectrograms were drawn (method in section 7). Summary:

| Group | Measured now | Verdict |
|---|---|---|
| world_column_crash_1/2 | 3.2-3.5 s; tail to -40 dB 2.2-2.5 s; <200 Hz holds -1.4 dB of the energy; one continuous rumble | Realistic rumble. Rebuild (section 5.2) |
| world_column_crack_1-3 | 2.0-2.5 s; tail 1.9-2.4 s; recorded rock break plus a 1.3 s room | Too long, recorded noise. Rebuild around the chunk layer |
| world_column_groan_1/2 | 4.0 s; attack 1.1-1.5 s; noisy stick-slip grains | Realistic creak. Rebuild as a stepped ratchet, 2.0 s or less |
| world_rubble_1-3 | 1.3-1.6 s; tail 0.3-0.6 s; 6-11 onsets; centroid 2.4-3.6 kHz | Closest to target. Retune the pieces, use the short room |
| world_wood_hit_1-3 | tail 0.3-0.46 s; centroid 0.54-2.0 kHz (takes disagree) | Make the takes one family; add wood grains |
| world_step_stone_01-10 | 0.22-0.36 s; centroid 270-410 Hz (boomy); peaks at 86/110 ms on 08/09 | Too low and soft. Add the stone tick, cut 150-300 Hz |
| world_robe_* (9) | 0.29-0.63 s; centroid 0.4-1.35 kHz; >8 kHz -22 to -28 dB | Good base. Shorten, trim the lows |
| world_torch_loop | crest 26.7 dB; >8 kHz -18.9 dB; recorded crackle | Good base. Turn pops into pieces, cut the hiss |
| world_wood_burn_loop | >8 kHz -14.7 dB; loop RMS end/start +10.5 dB | Hissy, and the seam jumps. Fix |
| world_fountain_loop | centroid 2.07 kHz; >8 kHz -13.4 dB; continuous wash | Hiss-like wash. Restyle as droplets (5.6) |
| world_night_bed_loop | continuous broadband noise up to ~10 kHz | A hiss bed (forbidden). Rebuild (5.11) |
| world_owl_far_1-3 | band 300-2.5 kHz; 1.6 s room with 0.55 wet | Keep the owl. Replace the room only |
| body_flesh_hit_1-3 | attack ~10 ms; centroid ~120 Hz; <200 Hz share -0.3 dB | Muddy thump, not punchy. Rebuild |
| body_bone_crack_1-3 | 4-5 snap grains (good idea); centroid 306-386 Hz | Keep the grains, tune them, cut the sub |
| body_sever_1-3 / body_stab_1-3 | centroid 270-330 Hz; mostly <200 Hz | Too low and dull. Rebuild (5.9) |
| body_cut_1-3 | attack 2 ms; tail 0.2 s; centroid 1.2-1.35 kHz | Close. Add the crush layer, tune the pitch |
| cast_spark_1-8 | 45 ms; attack 0.6-9 ms; centroid 3.2-7.5 kHz | Right idea. Quantize the pitch; tame >8 kHz on 4/5 (-5 to -7 dB share) |
| cast_lock_1-3 | two pure partials at ~2.2/3.0 kHz ringing 550 ms | Reads as an electronic beep. Rebuild as a crafted knock with a dyad |
| cast_cancel_1-3 | 0.95-1.15 s; tail 0.71-0.79 s | Too long. Rebuild as descending steps |
| cast_misfire_1-3 | sputter pulses (good); peaks at 411/538 ms on 2/3 | Keep the idea. Make it off-scale (wrongness), 0.6 s or less |
| cast_perfect_bell_1/2 | church-bell partials; centroid ~410 Hz; 2.4 s | Too realistic and churchy. Rebuild as the clean tuned reward |
| cast_ward_hum_loop | harmonic drone at ~127 Hz; seam step 3.4x | Keep. Add stepped texture, fix the seam |
| cast_ward_crack_1-3 | 1.5 s; long glass ring plus low hum | Too long. Rebuild as a shard burst, 0.7 s or less |
| cast_draw_core/shimmer/air_loop | shimmer seam step 6.4x (click risk) | Fix the seam; quantize the riser (5.1) |
| cast_placeholder_cast/impact | impact 1.5 s, centroid ~140 Hz | Placeholders. Rebuild to these rules |

Globally, the tool's `verb()` uses RT60 0.9-1.6 s at a wet level of 0.22-0.55. That is the main source of the
"real world" feel and the mud, and it is replaced by the court room in section 2.9.

## 1. What makes a stylized voxel world sound crafted (principles only)

Principles only. We never copy, sample or imitate any particular game's sounds.

1. **One atom for the whole world.** The picture is built from one unit, the cube, and so is the sound: the
   grain, a 2-6 ms excitation into a few tuned modes. The same grain recipe, with different numbers, makes stone,
   ice, wood, bone and the Ward. Because every material shares one grammar, the world sounds like one made thing.
2. **Discrete beats continuous.** Breaking, crackling, cracking, rubble, splashing and burning are countable
   events with dark gaps between them, not a wash of noise. If a spectrogram shows fog, it is wrong. It should
   show a comb.
3. **Hyper-real attack, sub-real decay.** The onset is sharper and louder than reality (transient boost). The
   decay is shorter than reality, cut off cleanly with a designed fade instead of dying into a room or a noise
   floor.
4. **Tuned material identity.** You can name a material from its pitch register and decay colour, the way a
   palette swatch names a colour. Chunk pitches come from one key, so many pieces sounding together never clash.
5. **Matter is inharmonic, magic is harmonic.** Stone, wood, ice and bone use inharmonic mode ratios (knocks).
   Magic (the Ward, schools, the perfect cast) uses harmonic partials and triads. You can tell spell from
   rubble in 0.2 s.
6. **A simplified spectrum.** The sound is midrange-forward (300 Hz-4 kHz carries the identity), the top is capped
   (above 8 kHz only brief ticks), and the sub is cut (nothing below 45 Hz, little sustained below 120 Hz). This
   simplifies the sound the way voxels simplify shape.
7. **A light stepped texture.** A quiet parallel layer of sample-and-hold and bit reduction adds a crisp,
   digital-crafted grain, felt more than heard. The main layer is never crushed.
8. **Size is pitch plus count.** A bigger break has lower grains and more of them. It is never just louder or
   longer.
9. **The physics drives the sound.** The number of chunks follows the number of voxels freed, and every landing
   chunk can knock. The sound visibly belongs to what the simulation did.
10. **One short room.** Everything happens in the same dry-ish stone court, so it all feels like one built space.
11. **Variation by steps.** Takes differ by scale steps and excitation, never by continuous random detune. Two
    identical takes never play back to back.
12. **Satisfying resolution.** Rising things climb in steps (stacked blocks), and success lands on the tonic.

## 2. The shared pipeline (order and default numbers)

Every effect goes through these stages in this order. Section 5 overrides the numbers per category.

1. **Cleanup.** HP 40 Hz, 24 dB/oct. Light spectral denoise on recordings (12 dB or less of reduction, no
   musical-noise artefacts). Cut the recording to its event: no pre-roll noise, and the first sample above -40 dB
   re peak lands within 5 ms of the file start (impacts) or within 30 ms (swells).
2. **Transient shaper.** A fast envelope (0.3 ms attack, 5 ms release) against a slow one (15 ms attack, 80 ms
   release). Attack gain +6 dB (range +3 to +9) for 2-4 ms from each onset. Sustain gain -6 dB (range -3 to -10)
   from 30-80 ms after the onset.
3. **EQ.** Per-category bands (section 5). Default: HP 45 Hz; a -3 dB bell at 200-300 Hz, Q 1.0 (mud); +2 to +4
   dB of "bite" in the material's band; high shelf -3 to -6 dB above 9 kHz.
4. **Saturation.** Soft tanh on the main layer: drive +3 to +5 dB into tanh, then gain back to unity. 0-0.05
   asymmetric bias for even harmonics. It should take 1-3 dB off the peaks. None on ice, the Ward, the bell or
   UI tonal partials.
5. **Pitch and scale.** One key for the whole game: **D minor pentatonic (D F G A C), A4 = 440 Hz**. The
   pentatonic has no semitones, so any pile of chunks from any materials never clashes. Note table (Hz):
   D2 73.42, F2 87.31, G2 98.00, A2 110.0, C3 130.81, D3 146.83, F3 174.61, G3 196.00, A3 220.0, C4 261.63,
   D4 293.66, F4 349.23, G4 392.00, A4 440.0, C5 523.25, D5 587.33, F5 698.46, G5 783.99, A5 880.0, C6 1046.5,
   D6 1174.66, F6 1396.91, G6 1567.98, A6 1760.0, C7 2093.0, D7 2349.32. Tonal layers and the fundamentals of
   chunk grains sit within ±10 cents of a scale note. Glides move between scale notes in 20-40 ms. Free sweeps
   are allowed only on noise (air, whooshes) and never cover more than 1 octave in under 200 ms. If the music is
   written in another key, the tool's single `ROOT` constant transposes everything.
6. **The chunk layer** (section 3), on everything that cracks, breaks, shatters, splashes or crackles.
7. **The parallel crush layer** (light sample-rate and bit-depth reduction, ON A PARALLEL LAYER ONLY):
   - Duplicate the processed main layer and normalize the copy to a peak of 0.9.
   - Zero-order hold at SR_c (no anti-alias filter: the aliasing is the texture).
   - Quantize to B bits with no dither: `round(x * 2^(B-1)) / 2^(B-1)`.
   - HP 150 Hz, then LP 9 kHz (2nd order) to remove fizz.
   - Gate it with the main layer's envelope (10 ms release). It is open only while the main layer is within
     24 dB of its peak, with 10 ms fades, so it never hisses in a tail.
   - Mix it under the main layer at the category's level (default -18 dB, range -22 to -14).
   - Check: the layer adds 0.7 LU or less to LUFS-M max, and its own energy above 8 kHz is -26 dB or lower
     relative to the file's total.
   - Never on voices. Never louder than -14 dB re the main layer.
8. **Truncation and fades.** Find where the dry envelope falls to the category's cut level (default -24 dB re
   peak). From there, apply a raised-cosine fade over the category's fade time (default 60 ms) to digital zero.
   Each category also has a hard length cap.
9. **The court room** (the only reverb). A short, dry stone court:
   - Pre-delay 10 ms.
   - Early reflections at 7, 11, 17, 23 and 31 ms, at -8, -10, -12, -14 and -16 dB, each LP 5 kHz.
   - A diffuse tail with RT60 0.45 s (allowed 0.35-0.6; up to 0.8 s only for the column crash and the live bell).
   - LP 4.5 kHz and HP 220 Hz on the return.
   - Wet -15 dB re dry by default (world), -18 dB (casting, UI) and -12 dB (far sources). Never wetter than -10 dB.
   - The room tail is cut 600 ms after the dry signal ends, with a 100 ms fade.
   - Baked into the one-shots. The in-game SFX bus adds no further reverb. Voices get the same room at -18 dB on
     their own bus.
   - The future Library map hall: RT60 0.7 s, wet -13 dB, same filters. RT60 above 0.9 s is never used on any
     effect.
10. **Level.** One-shots are measured by LUFS-M max and loops by LUFS-I, at the targets in section 6 (the
    existing `TARGET` table is kept), under a -1 dBTP ceiling. Every file ends with its last 5 ms below
    -60 dBFS.
11. **Variation.** At least 3 takes per one-shot (the existing counts stay). Takes differ by excitation seed and
    by a ±1 scale-step move of their tonal or grain fundamentals. At runtime there is no continuous random
    `pitch_scale`. If the integration wants pitch variety, it picks a scale step (ratios 2^(n/12) for n in the
    pentatonic offsets) and never repeats the last take.

## 3. The voxel chunk layer

Anything that cracks, chips, breaks, shatters, crackles or splashes gets a layer of **N tuned grains**. Each
grain is one freed piece.

### 3.1 The grain (one recipe for all matter)

1. **Excitation.** A 2 ms Hann-windowed noise burst plus a unit impulse (1 : 1).
2. **Modes.** 2-4 two-pole resonators at `note x ratio`, each normalized to unity gain at resonance, mixed at the
   material's mode gains. Mode i decays in `decay / (1 + 0.5 i)`. Modes above 16 kHz are dropped.
3. **Tick.** A 1.5 ms Hann noise burst, band-passed to the material's tick band, added at the tick level
   relative to the grain's peak.
4. **Saturation.** tanh with drive 1.6 (about +4 dB), normalized back.
5. **Length and level.** Length is 4x the fundamental decay plus a 10 ms cos² fade to zero. Peaks: L takes
   -2 dBFS, M -6 dBFS, S -10 dBFS (size is also level).
6. **No room on the grain files.** The room is baked into one-shots after mixing. Runtime grains go to an SFX bus
   with a matching short room (the one allowed exception to "no bus reverb", RT60 0.45 s, wet -15 dB, only for
   the chunk bus).

### 3.2 The material table (each set is a material's base notes by chunk size)

Chunk size by voxel count: **S** 1-2 voxels, **M** 3-12, **L** 13 or more. Each set lists its notes. The render
note (in brackets) is the pitch the grain file is made at. Runtime reaches the other notes of the set with
`pitch_scale` = 2^(semitones/12), never more than ±6 semitones from the render note.

| Material | L notes | M notes | S notes | Mode ratios / gains dB | Decay L/M/S ms | Tick band / level | k | Choke |
|---|---|---|---|---|---|---|---|---|
| stone | D3 F3 G3 A3 [F3] | C4 D4 F4 G4 [D4] | A4 C5 D5 F5 [C5] | 1, 1.58, 2.31 / -6, 0, -4 | 40 / 25 / 14 | 1-4 kHz / -4 dB | 1.2 | if IOI < 15 ms |
| marble | A3 C4 D4 [C4] | F4 G4 A4 C5 [G4] | D5 F5 G5 A5 [F5] | 1, 2.76, 5.40 / 0, -4, -9 | 70 / 45 / 25 | 2-6 kHz / -3 dB | 1.4 | always |
| wood | D3 F3 G3 [F3] | A3 C4 D4 [C4] | F4 G4 A4 C5 [G4] | 1, 2.0, 3.1 / 0, -8, -14 | 35 / 18 / 9 | 0.6-2.5 kHz / -6 dB | 0.9 | if IOI < 15 ms |
| ice | A5 C6 D6 [C6] | D6 F6 G6 A6 [F6] | G6 A6 C7 D7 [A6] | 1, 2.76, 5.40 / 0, -3, -6 | 120 / 70 / 40 | 4-10 kHz / -2 dB | 1.6 | always |
| bone | A3 C4 D4 [C4] | F4 G4 A4 [G4] | C5 D5 F5 [D5] | 1, 2.4 / 0, -6 | 14 / 9 / 6 | 1.5-5 kHz / 0 dB | 1.0 | if IOI < 15 ms |
| flesh | D2 F2 G2 [F2] | A2 C3 D3 [C3] | F3 G3 A3 [G3] | 1, 1.5 / 0, -10, then LP 1.5 kHz | 30 / 22 / 15 | none | 0.6 | never |
| ward (magic) | D4 F4 A4 [F4] | D5 F5 A5 [F5] | D6 F6 A6 [F6] | 1, 2, 3 (harmonic) / 0, -6, -10 | 150 / 90 / 50 | 3-8 kHz / -6 dB | 1.5 | always |

Metal, gold and gems (later maps and armour) follow the same table form, made when a map needs them. Metal uses
ratios 1, 2.76, 5.40, 8.93, decays of 300 ms or less, and its own register above marble.

### 3.3 Density, timing, order

- **Count.** `N = clamp(round(k * F^0.6), 1, 24)`, where F is the number of voxels freed by the event (summed over
  50 ms). Stone: F=5 gives 3, F=30 gives 9, F=150 gives 24 (the cap). Ice: F=5 gives 4, F=30 gives 12.
- **Window.** `T = min(350 ms, 30 + 25 * log2(1 + F))`. F=5 gives 95 ms, F=30 gives 154 ms, F=150 gives 211 ms.
- **Crunch then trickle.**
  - Onset i lands at `T * (i/N)^1.6`, with ±20% jitter of the local gap.
  - Inter-onset time is never under 9 ms. At 4 ms, grains fuse into a buzz and stop being countable (calibrated).
  - Grain 0 sits on the impact sample (sample-accurate), and it is the largest chunk.
  - L grains appear only in the first 40% of the window. Grain levels fall 1.5 dB per grain after the third.
- **Size mix.** Taken from the actual fragment sizes when the physics provides them. Otherwise 15% L, 35% M and
  50% S. Within a size, heavier chunks take lower notes of the set (sort by mass, assign top-down). With no mass
  data, choose by a hash of the chunk id (deterministic).
- **Choke.** For ringing materials, a new grain ducks the previous grains' ring by 6 dB over 5 ms. Without it,
  ice and marble ring into a smear and only half the pieces can be counted (calibrated).
- **Settle knocks.** A debris chunk's first ground contact above 1.5 m/s plays one grain of its size and material
  at -8 dB, scaled by impact speed (+6 dB per doubling, capped at 0 dB). Limits: one per chunk per 120 ms, and
  20 per second across the game. A chunk stops knocking when it sleeps.
- **Hitstop.** On hits with hitstop (40-60 ms, tuning `feel.hitstop_ms`), grain 0 plays at the impact. The other
  grains start when time resumes, so the pieces fly with the picture.
- **Voices.** At most 12 grains sound per event and 24 across the game. The oldest is stolen first.

### 3.4 Baked or runtime (never both)

- **Baked:** scripted one-shots carry a nominal burst. world_column_crack uses F=30, world_column_crash F=150,
  world_rubble F=12, world_wood_hit F=8 (break takes only) and cast_ward_crack F=30 (ward).
- **Runtime:** dynamic voxel breaks (bodies, breakables, ice, the Ward breaking) use the grain bank. When a baked
  file plays for an event, the runtime layer adds only `max(0, N(F) - N_baked)` grains.
- Each sounds.json entry says `"chunk": "baked" | "runtime" | "none"`.

### 3.5 New files (the only additions; every existing name and event stays)

`art/audio/sfx/chunk_<material>_<size>_<take>.wav`, where material is stone, marble, wood, ice, bone, flesh or
ward; size is s, m or l; and take is 1-4. That is 7 x 3 x 4 = **84 files**, mono, 44.1 kHz, 16-bit, each 50-600 ms,
rendered at the set's render note. The data the runtime needs (for data/sounds.json, owned by the integration):

```json
"chunk": {
  "root": "D", "scale": [0, 3, 5, 7, 10], "a4": 440,
  "n": {"exp": 0.6, "max": 24, "window_ms": [30, 25, 350], "min_ioi_ms": 9, "curve": 1.6, "jitter": 0.2},
  "size_voxels": {"s": [1, 2], "m": [3, 12], "l": [13, 9999]},
  "materials": {
    "stone":  {"k": 1.2, "render": {"l": "F3", "m": "D4", "s": "C5"}, "notes": {"l": ["D3","F3","G3","A3"], "m": ["C4","D4","F4","G4"], "s": ["A4","C5","D5","F5"]}, "choke": "fast"},
    "marble": {"k": 1.4, "render": {"l": "C4", "m": "G4", "s": "F5"}, "notes": {"l": ["A3","C4","D4"], "m": ["F4","G4","A4","C5"], "s": ["D5","F5","G5","A5"]}, "choke": "always"},
    "wood":   {"k": 0.9, "render": {"l": "F3", "m": "C4", "s": "G4"}, "notes": {"l": ["D3","F3","G3"], "m": ["A3","C4","D4"], "s": ["F4","G4","A4","C5"]}, "choke": "fast"},
    "ice":    {"k": 1.6, "render": {"l": "C6", "m": "F6", "s": "A6"}, "notes": {"l": ["A5","C6","D6"], "m": ["D6","F6","G6","A6"], "s": ["G6","A6","C7","D7"]}, "choke": "always"},
    "bone":   {"k": 1.0, "render": {"l": "C4", "m": "G4", "s": "D5"}, "notes": {"l": ["A3","C4","D4"], "m": ["F4","G4","A4"], "s": ["C5","D5","F5"]}, "choke": "fast"},
    "flesh":  {"k": 0.6, "render": {"l": "F2", "m": "C3", "s": "G3"}, "notes": {"l": ["D2","F2","G2"], "m": ["A2","C3","D3"], "s": ["F3","G3","A3"]}, "choke": "never"},
    "ward":   {"k": 1.5, "render": {"l": "F4", "m": "F5", "s": "F6"}, "notes": {"l": ["D4","F4","A4"], "m": ["D5","F5","A5"], "s": ["D6","F6","A6"]}, "choke": "always"}
  }
}
```

**Calibration (scratch prototype, not an asset):** stone F=30 gave 9 grains in 140 ms, with a centroid of
0.58 kHz, crest 14.3 dB and 9 of 9 onsets detected. Ice F=30 with choke gave 12 grains, a centroid of
3.9 kHz and 7 onsets detected. Wood F=30 gave 7 grains and 5 detected. The spectrograms show a clean comb with
dark gaps, and the ice partials sit as horizontal lines on scale notes. Hence the detection floors in section 6.

## 4. Runtime rules the integration needs (no new files)

- **The drawing sound rises with the charge in steps** (DESIGN, "a rising sound"). Charge 0-100% is split into
  8 buckets. Each bucket sets the draw loops' `pitch_scale` to the next pentatonic step above the school root
  (offsets 0, 3, 5, 7, 10, 12, 15, 17 semitones), with a 25 ms glide. Volume rises with the charge from -12 dB to
  0 dB. Each step plays one S grain of the school's set at -18 dB, like a block set on a stack.
  - School roots: earth D3, water F4, fire A4, air G5, ice D6, telekinesis C4, and the later schools by their
    element.
  - A perfect symbol ends on the root's octave (the clean resolution). A misread drifts a quarter-tone off the
    scale (+50 cents) as confidence falls under 60%.
- **The perfect cast** (accuracy above 0.85) plays cast_perfect_bell at the release frame, and the draw loops
  stop with a 40 ms fade on the same frame.
- **The final test** (the Ward goes out at 60 s): cast_ward_hum_loop ends with a 4-step power-down (D5 A4 F4 D4,
  70 ms per step, via `pitch_scale` on the hum, then a 60 ms fade). The music change is the music's job. The
  effects do not add a riser or a rumble.

## 5. Categories

Every category below gets: character, recipe, chunk layer, targets (summarized in section 6) and what is
forbidden for it.

### 5.1 Casting and magic (draw loops, spark, lock, cancel, misfire, perfect bell, Ward, school casts and impacts)

**Character.** Harmonic, luminous and precise, like light set into stone. Tonal, but crafted rather than
electronic. Every tone rides on a physical attack (a tick or a knock) so it is never a bare oscillator. Each
school has its own register and root on the one key.

**Recipe.**
- Tonal partials are harmonic (1, 2, 3, 4) with a slight stretch (+3 cents per partial) for life. At most 6
  partials, the top one at or below 6 kHz.
- No saturation on the tones. Crush layer: SR_c 22050 Hz, 10 bits, -20 dB (the Ward hum and the shimmer: 16000 Hz,
  9 bits, -20 dB).
- EQ: HP 120 Hz (the Ward hum 60 Hz). A +2 dB presence lift at 2-3 kHz. Shelf -4 dB above 8 kHz.
- Room: wet -18 dB.
- **cast_draw_core/shimmer/air_loop.** The core is a two-partial drone on the school root, AM-stepped by a
  sample-and-hold LFO (8 levels, 10-12 steps per second, 2 dB deep): the stepped texture. The shimmer is made of
  ward-set S grains at 4-24 per second (density follows the charge), pure partials of 15-40 ms. The air layer is
  band-passed noise 0.8-3 kHz, AM-stepped at 16 Hz, at -10 dB re the core.
  - Loops are 4.0 s and keep their names. Seams follow section 7. The shimmer's wrap step is 6.4x today and must
    be 3x or less.
- **cast_spark_1-8.** 30-60 ms. Tick plus 1-2 pure partials on ward S notes (D6 F6 A6) with a 15-30 ms decay.
  Energy above 8 kHz at -10 dB share or lower.
- **cast_lock_1-3** (the foe hears it when a spell locks on them; also the caster's lock). It is a seat clicking
  into place: a marble M grain (G4) plus a harmonic dyad of root and fifth (D5 + A5), attack 2 ms or less, tail
  150-300 ms. The three takes are D5/A5, F5/C6 and A4/D5. No bare sine.
- **cast_cancel_1-3.** Unbuilding: 3-5 ward grains stepping DOWN the scale, 30-40 ms apart, plus a 60 ms air puff
  (band 0.5-2 kHz). Total 450 ms or less.
- **cast_misfire_1-3.** It must sound wrong but crafted: a sputter of 5-9 grains a quarter-tone OFF the scale
  (+50 cents), the last one a dull stone M knock. The first onset comes within 10 ms. Total 600 ms or less.
  Saturation +6 dB on this one only (the fizzle).
- **cast_perfect_bell_1/2.** The reward, and the one long tail allowed.
  - Partials: a clean tuned bell on D5 (587.33 Hz) with the octave and twelfth (1, 2, 3; gains 0, -6, -10 dB;
    T60 1.4, 0.9 and 0.5 s), plus a minor-third partial at 2.4 x -14 dB for the bell colour, plus a marble S tick
    at the onset.
  - Take 2 is on A5.
  - Tail 900-1600 ms, ending in a 300 ms fade. Centroid 700-1800 Hz, not the old 410 Hz church hum.
- **cast_ward_hum_loop.** A harmonic drone of D3 + A3 + D4 (partials 1-4), with the stepped AM (8 levels, 12 per
  second, 3 dB deep). HP 60 Hz. The 6.0 s loop keeps its name; the seam step must be 3x or less.
- **cast_ward_crack_1-3.** A hit on the Ward: a bright tick, then a ward-set chunk burst (F=30, choke always),
  and the hum ducks 6 dB for 150 ms (runtime). Tail 700 ms or less. The old 1.5 s ring and low hum go.
- **School casts and impacts** (replacing cast_placeholder_cast/impact, then one set per school). Release = a
  2-4 ms tick, a stepped swell of the school's tonal layer over 60-120 ms, and the element's layer. Impact = the
  element's impact (5.2-5.8), plus the hit material's chunk layer, plus a 1-step harmonic flash of the school
  root, 100 ms. Placeholder impacts: 1.0 s or less in total, centroid 400 Hz or more.

**Forbidden here.**
- Pure sine or square beeps alone.
- Arpeggios over 3 notes.
- Upward pitch slides over an octave (cartoon "zing").
- FM laser whine.
- Choir or real-voice pads (voices are the mumble's job).
- A sustain longer than 600 ms anywhere except the bell and the loops.

### 5.2 Stone and marble (earth spells, columns, low walls, statues, rubble, floors)

**Character.** Heavy, dry and chunky, a pile of dense blocks. Stone knocks; marble rings slightly brighter and
glassier. Weight comes from a short low body (60-150 Hz) that stops, not from a rumble.

**Recipe.**
- Body: a stone L grain doubled an octave down (D2/F2 region) for weight, plus a 30-60 ms low thump (sine burst
  on D2 with a 40 ms decay).
- Bite: the recording's first 60-80 ms only (CC0 rock break), transient-shaped (+8 dB attack, -10 dB sustain
  after 40 ms).
- The chunk burst at F (section 3).
- EQ: HP 45 Hz. A -4 dB bell at 250 Hz, Q 1. +3 dB at 1.2-2.5 kHz (stone) or 2-4 kHz (marble). Shelf -5 dB above
  9 kHz.
- Saturation +4 dB, bias 0.05. Crush layer: 11025 Hz, 8 bits, -18 dB, gated to the first 150 ms.
- Truncation: cut at -24 dB, 60 ms fade.
- Room: wet -15 dB, RT60 0.45 s. world_column_crash only: RT60 0.8 s, wet -12 dB.
- **world_column_groan_1/2** (the anticipation before the fall): a stepped ratchet of stone S/M grains,
  accelerating from 12 to 30 per second over 1.2-1.8 s. Their pitch steps DOWN the stone sets one scale step every
  150-250 ms. Under it, a band-passed (150-600 Hz) friction layer at -12 dB, AM-stepped at 20 Hz. Total 2.0 s or
  less.
- **world_column_crash_1/2.** An impact (low body 120 ms), the chunk burst F=150 (24 grains), and a second wave of
  3-8 settle knocks spread over 300-900 ms at -8 to -14 dB. Total 1.5 s or less. Below 120 Hz, energy dies within
  400 ms of the impact.
- **world_column_crack_1-3.** A sharp crack tick (marble S) plus the burst F=30 plus a short low knock. Total
  1.0 s or less.
- **world_rubble_1-3.** 6-14 settle knocks (stone S/M) over 400-900 ms. No continuous gravel noise.

**Forbidden here.**
- Rumbles: more than 400 ms below 120 Hz after the impact.
- Sub below 45 Hz.
- Gravel noise beds.
- Room tails over 0.8 s.
- Crash debris longer than 1 s.

### 5.3 Wood (doors, beams, benches, shelves later, burning wood, wood hits)

**Character.** Hollow, warm and woody knocks: a crafted wood block rather than a comedy coconut. Breaking is
splintery: bright ticks over a mid knock.

**Recipe.**
- Body: a wood L/M grain plus the CC0 hit's first 50 ms, transient-shaped (+6 dB attack, -9 dB sustain after
  30 ms).
- Splinter: 3-8 wood S grains with the tick raised to 0 dB (band 1.5-4 kHz).
- EQ: HP 60 Hz. -3 dB at 300 Hz. +3 dB at 700-1500 Hz. Shelf -5 dB above 8 kHz.
- Saturation +4 dB. Crush layer: 11025 Hz, 8 bits, -20 dB, first 100 ms.
- Cut at -24 dB, 50 ms fade. Room wet -15 dB.
- The world_wood_hit takes become one family: centroid 700-1800 Hz in every take (they span 537-2023 Hz today).

**Forbidden here.**
- "Bonk" cartoon wood blocks (one pure tone with no noise and no inharmonic mode).
- Creaks longer than 1 s.
- Realistic long splinter showers.

### 5.4 Ice (ice spells, freezing, ice walls, frozen bodies, frozen bell clapper)

**Character.** Crisp, bright and glassy shards with sparkle. Clean, never fizzy. It is the cleanest material: the
least saturation and the most exact pitch.

**Recipe.**
- **Freeze** (forming): 6-16 ice S grains stepping UP the ice sets, accelerating (gaps 60 down to 15 ms), ending
  in a crisp M grain plus a 2 ms tick.
- **Shatter:** the ice burst at F (k 1.6, choke always), plus a 15 ms high crackle (BP 4-10 kHz, AM-stepped
  50 Hz).
- **Hit on ice:** an ice L grain plus a short marble-like knock at the ice L notes an octave down.
- EQ: HP 200 Hz. +2 dB at 3-5 kHz. Shelf -4 dB above 10 kHz.
- No saturation. Crush layer: 22050 Hz, 10 bits, -20 dB.
- Cut at -30 dB (ice may ring a little longer), 80 ms fade. Room wet -15 dB.

**Forbidden here.**
- Wind-chime arpeggios.
- Glass-smash realism (dense, unpitched noise).
- Fizz above 10 kHz over 30 ms.
- Ringing over 600 ms.

### 5.5 Water (water spells, splash, wet hits, fountain, steam's droplets)

**Character.** Arcs and splashes made of droplets: round, bubbly plinks over a short body slap. Water is a
handful of tuned bubbles, not a wash.

**Recipe.**
- **Splash:** a 2 ms body slap (LP 1.5 kHz noise burst, 20 ms decay), plus 6-20 droplets, plus spray noise
  band-passed 0.5-4 kHz, 150 ms or less, AM-stepped at 24 Hz.
- **Droplet:** a sine whose frequency rises 20-30% over 8-20 ms (the bubble shape). It starts on a scale note in
  F5-C7 and ends within the rise (endpoints on the scale). Decay 10-25 ms. Count follows the water voxels, with
  the section 3 rule (k 1.0).
- **Arc / travel:** a smooth band-passed noise swell (0.4-2.5 kHz) with 3-6 droplets.
- **Steam** (fire + water): a 200-400 ms puff of band-passed noise (1-6 kHz) with stepped AM at 20 Hz, ending in
  3-5 droplets. This short shaped burst is allowed; a hiss bed is not.
- EQ: HP 80 Hz. Shelf -6 dB above 7 kHz.
- No saturation. Crush layer: 16000 Hz, 10 bits, -22 dB.
- Cut at -24 dB, 60 ms fade. Room wet -15 dB.
- **world_fountain_loop:** a low burble (band 150-900 Hz, slow 0.3 Hz motion), plus droplets at 4-10 per second
  in a non-repeating pattern seeded over the loop. Energy above 6 kHz at -20 dB share or lower (it is -13.4 dB
  today). Keep the name and the length.

**Forbidden here.**
- Continuous broadband water noise.
- Toilet-flush or real-stream realism.
- Cartoon "bloop" sweeps over an octave.

### 5.6 Fire (fire spells, torches, burning wood, scorch)

**Character.** It flickers, rises and breathes: a low-mid whoomph that swells and sinks, with discrete pops and
embers rising in steps. Warm, never hissy.

**Recipe.**
- **Ignite / release:** a whoomph made of noise band-passed 80-600 Hz, attack 20-40 ms, decay 150-300 ms, with a
  rising stepped band (the centre moves up 3 scale steps, 40 ms each). Plus 3-6 ember grains rising (ward-style
  pure grains on the A set: A4, C5, D5, F5, A5), 20 ms each.
- **Burn loops** (world_torch_loop, world_wood_burn_loop):
  - A breathing body: band 80-800 Hz, AM 0.5-1.5 Hz, ±3 dB.
  - Pops at 3-12 per second: 1-3 ms clicks band-passed 2-5 kHz.
  - Wood S grains at 0.5-2 per second for the cracking char (wood burn only).
  - Hiss above 6 kHz at -20 dB share or lower (wood burn is -14.7 dB today). Loop RMS end/start within ±1.5 dB
    (wood burn is +10.5 dB today).
- **Fire hits:** the whoomph, plus the hit material's chunk layer, plus 4-8 embers.
- EQ: HP 50 Hz. -3 dB at 250 Hz. Shelf -6 dB above 7 kHz.
- Saturation +5 dB. Crush layer: 11025 Hz, 8 bits, -18 dB.
- Cut at -24 dB, 80 ms fade. Room wet -15 dB.

**Forbidden here.**
- Realistic roaring wildfire.
- Continuous crackle-and-hiss beds.
- Explosion rumbles over 400 ms.

### 5.7 Air (air spells, gusts, wand swishes, robe-in-wind)

**Character.** Thin, fast streaks, shaped as single clean arcs, with a faint tuned whistle, so air reads as
designed motion rather than weather.

**Recipe.**
- **Swish:** noise band-passed 0.8-3 kHz, its centre swept (free sweep allowed on noise, one octave or less),
  attack 20-40 ms, a single peak, decay 120-250 ms, AM-stepped at 16 Hz for the stepped texture. Plus a whistle
  partial on G5 or D6 at -12 dB that follows the arc's peak.
- **Gust:** 2-4 swishes in rising steps (stairs), 60-90 ms apart. Never continuous.
- **Air impact:** a 3 ms soft thump (LP 400 Hz), plus a swish reversed into the hit, plus the material's chunk
  layer at F/2.
- EQ: HP 150 Hz. Shelf -6 dB above 8 kHz.
- No saturation. Crush layer: 16000 Hz, 9 bits, -22 dB.
- Cut at -24 dB, 60 ms fade. Room wet -18 dB.

**Forbidden here.**
- Howling wind beds.
- Jet or engine whooshes.
- Sweeps over an octave in under 200 ms.
- Hiss above 8 kHz louder than -12 dB share.

### 5.8 Telekinesis (grab, hold, bend, throw)

**Character.** Smooth violet ripples and bending: a soft harmonic hum that bends in scale steps, with a gentle
ripple. Uncanny and calm, never sci-fi.

**Recipe.**
- **Hold loop:** a harmonic pair, C4 + G4 (partials 1-3), with a phaser/chorus ripple at 0.8-1.5 Hz and stepped AM
  at 10 Hz, 2 dB deep.
- **Bending:** as the held object moves, the pitch moves in scale steps with 40 ms glides (±2 steps).
- **Grab:** a 60 ms inverse swell (suction), then a 2 ms tick, then the hum.
- **Throw / release:** a short air swish (5.7), plus the hum stepping DOWN 2 steps in 80 ms.
- Impacts of thrown things carry the thrown object's material.
- EQ: HP 100 Hz. Partials at or below 3 kHz. Shelf -6 dB above 6 kHz.
- No saturation. Crush layer: 16000 Hz, 9 bits, -20 dB.
- Cut at -24 dB, 60 ms fade. Room wet -18 dB.

**Forbidden here.**
- Laser or FM whine.
- Theremin glides over 3 steps.
- Pitch wobble that is not quantized.
- A sub drone below 80 Hz.

### 5.9 Body hits, bones, sever (weighty but stylized, not gory-realistic)

**Character.** Weighty, punchy and readable, like a heavy padded blow on a solid figure made of pieces. The
voxel body chips: flesh voxels thud softly and bones snap in tuned dry clicks. Clean, not wet. You feel the
weight; you do not hear gore.

**Recipe.**
- **body_flesh_hit:** a flesh L/M grain (D2-D3), plus a 3 ms knock (LP 2 kHz), plus a muted cloth slap (the robe:
  band 1.5-4 kHz, 15 ms, -10 dB), plus runtime flesh chunks at F. Transient +8 dB. Sustain -8 dB after 40 ms.
- **body_bone_crack:** 3-6 bone grains (S/M, tick at 0 dB), 12-25 ms apart, over a flesh M grain.
- **body_sever:** a chop (a 2 ms bright tick plus a wood-like M knock on bone notes, plus a 30 ms slice swish
  band 3-6 kHz), then the flesh + bone chunk burst at F (after hitstop at runtime).
- **body_cut:** the slice swish (40 ms), plus a flesh S grain, plus a bone S tick at -10 dB.
- **body_stab:** a 2 ms tick, a narrow flesh M grain, and a short "push" (band 300-900 Hz, 40 ms).
- Any wet component: -12 dB or more below the knock, LP 2.5 kHz, 80 ms or less.
- EQ: HP 50 Hz. -5 dB at 150-250 Hz (the current mud). +3 dB at 800-2000 Hz. Shelf -4 dB above 9 kHz.
- Saturation +4 dB, bias 0.05. Crush layer: 8000 Hz, 8 bits, -20 dB, first 100 ms (weight grit).
- Cut at -24 dB, 50 ms fade. Room wet -15 dB.

**Forbidden here.**
- Squelch, splatter or gush layers.
- Organ, gore or tearing-flesh realism.
- Screams or voice in the effects (voices live on their own bus).
- Sub thumps below 60 Hz holding over 100 ms.
- A centroid under 300 Hz.

### 5.10 Footsteps and cloth (stone steps, robe move, turn, sudden)

**Character.** Light, crisp and tidy: a small tuned heel knock on stone with a soft scuff. Cloth is shaped airy
swishes. Present but never busy. Cloth is the most natural-sounding category, and it is still trimmed and shaped.

**Recipe.**
- **world_step_stone_01-10.** The CC0 step's first 120 ms, plus a stone S grain (A4/C5/D5 by take) at -6 dB re
  the step, plus a scuff (band 1-3 kHz, -12 dB). Transient +6 dB.
  - EQ: HP 80 Hz. -5 dB at 150-300 Hz. +3 dB at 1.5-3 kHz.
  - Crush layer: 11025 Hz, 8 bits, -22 dB.
  - Cut at -24 dB, 40 ms fade. Room wet -15 dB.
  - The late peaks on 08/09 (86/110 ms today) go; the heel comes first.
  - Marble floors (later maps): the marble S grain, -3 dB brighter.
- **world_robe_move/turn/sudden.** The CC0 cloth.
  - EQ: HP 250 Hz, LP 7 kHz. A single arc: swell 15-60 ms, no second bump. "Sudden" adds a 1 ms snap tick.
  - Saturation none. Crush layer: none (cloth stays soft).
  - Cut at -24 dB, 60 ms fade. Room wet -18 dB.

**Forbidden here.**
- Squeaky shoes.
- Boot jingles.
- Repeating the same step twice in a row.
- Steps over 220 ms.
- Cloth hiss tails.

### 5.11 Ambience (night bed, fountain, torches, owl, live bell hazard)

**Character.** A quiet, sparse night court: a soft low tonal wind and small discrete life (an owl far off, a torch
pop, a drip). Mostly near-silence, so the duel's sounds read.

**Recipe.**
- **world_night_bed_loop** (28 s, name kept): a low tonal wind.
  - Noise band-passed 120-900 Hz, with two resonant peaks on D3 and A3 (Q 6, +6 dB), slow 0.07-0.15 Hz motion.
  - Nothing above 4 kHz (energy above 4 kHz at -30 dB share or lower).
  - LUFS-I -44.
- **The event layer.** The game schedules sparse one-shots (owl, far torch pops, drips) 0.1-0.4 per second. No
  continuous high-frequency content in any bed.
- **world_owl_far_1-3.** Keep the real owl (animals stay natural). Band 250-2500 Hz, LP 2.2 kHz for distance, and
  the court room's far setting (RT60 0.6 s, wet -12 dB) replacing the 1.6 s room.
- **Torches and fountain:** 5.6 and 5.5.
- **The live bell hazard** (a later map): a tuned bell on D3 (partials 1, 2, 3, 2.4), T60 1.2 s, RT60 0.8 s. Before
  each ring, a stepped wood ratchet (wood M grains, 8-12 per second, 0.6 s). Its wave is a downward stepped swish.
- Loops: seam rules in section 7.

**Forbidden here.**
- Hiss beds.
- Insect or cricket carpets.
- Realistic city or crowd beds.
- Any loop with energy above 6 kHz louder than -20 dB share.

### 5.12 UI-like cues (lock-on, full-charge click, rhythm chain, round start or bow, final test, hazard warning, mana empty)

**Character.** Crafted from the world's own materials (a knock plus a harmonic partial), so even a "UI" cue feels
carved into the academy, never like a computer beep. Exactly on the key, short and clean.

**Recipe.**
- A marble M or wood M grain plus 1-2 harmonic partials on scale notes, attack 2 ms or less, tail 100-400 ms,
  pitch within ±5 cents.
- **Full-charge click** (DESIGN, "you hear a click"; not yet a file): a stone M grain on D4 plus a D5 partial,
  80 ms.
- **Rhythm chain cue** (DESIGN, "a rhythm sound"; not yet a file): a wood M knock whose pitch climbs with the chain
  index (root, fifth, octave). The third, the crescendo, adds the ward M triad.
- **Final test start** (not yet a file): the Ward power-down (section 4), and nothing louder.
- Crush layer: 22050 Hz, 10 bits, -18 dB. Room wet -18 dB.
- The missing events above are listed for the event owner. They are not part of the restyle.

**Forbidden here.**
- Square, pulse or triangle beeps.
- Jingles over 3 notes.
- "Coin", "power-up" or "level-up" arpeggios.
- Boings and slide whistles.
- Notification-style dings with long sine tails.

## 6. Targets (the critic's numbers)

Attack is the first-onset attack. Tail is from the peak to -40 dB, room included. Crest is peak / RMS over
[peak - 50 ms, peak + 250 ms]. Centroid is the power-weighted mean over the file. Loudness is LUFS-M max for
one-shots and LUFS-I for loops. True peak is -1 dBTP or lower everywhere. Onsets are detected onsets, against the
grain count N the build log prints.

| Category / files | Attack ms | Tail ms | Total cap ms | Crest dB | Centroid Hz | Band rules | Onsets | LUFS |
|---|---|---|---|---|---|---|---|---|
| Stone crack (world_column_crack) | ≤ 3 | 250-600 | 1000 | 18-26 | 900-2200 | <200 Hz ≤ -6 dB; >8 kHz ≤ -18 dB | ≥ 0.7 N (≥ 6) in 300 ms | -22 |
| Stone crash (world_column_crash) | ≤ 4 | 500-900 | 1500 | 16-24 | 500-1500 | <120 Hz energy gone 400 ms after impact; >8 kHz ≤ -18 dB | ≥ 12 in 600 ms | -16 |
| Stone groan (world_column_groan) | swell 200-600 | ≤ 400 | 2000 | 14-22 | 400-1200 | >8 kHz ≤ -20 dB | ratchet ≥ 12 per s at the end | -24 |
| Rubble (world_rubble) | ≤ 3 | 300-700 | 1000 | 18-26 | 900-2500 | <200 Hz ≤ -8 dB | 6-14 | -26 |
| Marble crack or hit | ≤ 2 | 300-700 | 1000 | 18-26 | 1500-3500 | >8 kHz ≤ -14 dB | ≥ 0.5 N | as stone |
| Wood (world_wood_hit) | ≤ 2 | 150-400 | 700 | 18-24 | 700-1800 | <200 Hz ≤ -8 dB; >8 kHz ≤ -18 dB | break ≥ 5 | -21 |
| Ice | ≤ 1.5 | 200-500 | 800 | 18-28 | 2500-5500 | <200 Hz ≤ -20 dB; >10 kHz ≤ -14 dB | ≥ 0.5 N; freeze ≥ 6 | -22 |
| Water splash | 2-6 | 250-600 | 900 | 14-22 | 800-2500 | >8 kHz ≤ -14 dB | droplets ≥ 6 | -24 |
| Fire ignite or hit | 20-40 (whoomph); pops ≤ 1 | 300-700 | 1000 | 12-20 | 500-1600 | >6 kHz ≤ -16 dB | embers ≥ 3 | -22 |
| Air swish or gust | 20-40 | 150-400 | 600 | 10-16 | 800-2500 | >8 kHz ≤ -12 dB | gust ≥ 2 | -26 |
| Telekinesis grab or throw | 5-60 (swell) | 200-500 | 700 | 10-16 | 400-1500 | >6 kHz ≤ -20 dB | n/a | -26 |
| body_flesh_hit | ≤ 4 | 120-300 | 350 | 14-22 | 300-900 | <200 Hz ≤ -3 dB | ≥ 1 + runtime | -21 |
| body_bone_crack | ≤ 2 | 120-300 | 350 | 16-24 | 900-2500 | <200 Hz ≤ -6 dB | ≥ 3 | -20 |
| body_sever / body_stab | ≤ 3 | 150-350 | 450 | 16-24 | 600-1800 | <200 Hz ≤ -5 dB | sever ≥ 2 | -19 / -21 |
| body_cut | ≤ 2 | 100-250 | 300 | 18-24 | 1000-2500 | >8 kHz ≤ -16 dB | n/a | -24 |
| world_step_stone | ≤ 3 | 80-180 | 220 | 16-22 | 500-1400 | <200 Hz ≤ -6 dB | 1-2 | -30 |
| world_robe_* | swell 15-60 | ≤ 150 | 450 (sudden 350) | 14-22 | 600-2000 | >8 kHz ≤ -18 dB; <200 Hz ≤ -8 dB | n/a | -34 / -32 / -29 |
| cast_spark | ≤ 1 | ≤ 40 | 60 | 18-26 | 3000-6000 | >8 kHz ≤ -10 dB | 1 | -40 |
| cast_lock | ≤ 2 | 150-300 | 400 | 16-24 | 900-2500 | pitch ±10 c | 1 | -30 |
| cast_cancel | ≤ 3 | 200-400 | 450 | 16-24 | 1000-3000 | steps on scale, falling | 3-5 | -29 |
| cast_misfire | ≤ 10 to first onset | 200-450 | 600 | 16-26 | 700-2000 | grains +50 c off scale | 5-9 | -26 |
| cast_perfect_bell | ≤ 3 | 900-1600 | 1900 | 12-20 | 700-1800 | partials ±10 c | 1 | -24 |
| cast_ward_crack | ≤ 1.5 | 300-700 | 900 | 18-26 | 1500-3500 | <200 Hz ≤ -12 dB | ≥ 0.5 N | -22 |
| Draw loops / ward hum / beds | n/a | n/a | length kept | n/a | school register | stepped AM visible; bed >4 kHz ≤ -30 dB | n/a | -33 / -37 / -38 / -32 / -44 |
| Torch / wood burn / fountain loops | n/a | n/a | length kept | ≥ 14 (sparse events) | 500-1800 | >6 kHz ≤ -20 dB | pops 3-12 per s; drops 4-10 per s | -34 / -30 / -32 |
| UI-like cues | ≤ 2 | 100-400 | 500 | 16-24 | 800-3000 | pitch ±5 c | 1-3 | -26 to -30 |
| Chunk grain files | ≤ 1 | 4x decay | 600 | ≥ 14 | by set | fundamental ±10 c | 1 | peak L -2 / M -6 / S -10 dBFS |

Every file:
- The first audible sample comes within 5 ms of the start (impacts).
- The last 5 ms are below -60 dBFS.
- The crush layer adds 0.7 LU or less.
- No energy below 45 Hz above -40 dB re the file's band total.

## 7. How to measure (so builder and critic agree)

- **Envelope:** |analytic signal|, smoothed with a 2 ms moving average.
- **First-onset attack:** from the first time the envelope reaches 0.1 x peak, to the first local maximum of the
  envelope that is at least 0.5 x peak.
- **Tail:** from the global peak to the last sample where the envelope is at or above peak x 10^(-40/20).
- **Crest:** 20 log10(max|x| / RMS(x over [t_peak - 50 ms, t_peak + 250 ms])).
- **Centroid and bands:** a spectrogram with a 1024-sample Hann window and a 256-sample hop, summed over time.
  Centroid is the power-weighted mean frequency. Bands are <200, 200-2k, 2k-8k and >8k Hz, as dB share of the
  total (also <120 and >4k/6k/10k where a rule names them).
- **Onsets:** RMS in 64-sample frames (1.45 ms). Count peaks of the frame-to-frame rise that are at least 3 dB,
  at least 6 ms apart, in frames within 36 dB of the maximum. This detector found 9 of 9 stone grains and about
  half of the dense ice grains in calibration, hence the 0.7 N and 0.5 N floors.
- **Pitch:** FFT of 16384 samples (Hann) on the tonal or grain stem. Peaks within 30 dB of the maximum,
  80 Hz-8 kHz. Each fundamental must sit within the stated cents of a D-minor-pentatonic note at A4 = 440.
  Inharmonic overtones follow the ratio table and are exempt.
- **Loudness:**
  - BS.1770: LUFS-M max uses a 400 ms window with a 50 ms hop, and files under 0.8 s are padded with 0.4 s of
    silence. Loops use LUFS-I.
  - True peak is measured at 4x oversampling.
- **Loop seams:**
  - The RMS of the last 20 ms and the first 20 ms are within ±1.5 dB.
  - |x[0] - x[-1]| is at most 3x the median |Δx|.
  - Over the loop, the RMS of the first 500 ms against the last 500 ms is within ±3 dB.
- **Spectrogram look** (the critic must look, not just compute):
  - Breaks show a comb: separate vertical lines with dark gaps.
  - Tonal layers show horizontal lines on scale notes.
  - The top band (above 10-12 kHz) is black except for brief ticks.
  - No grey fog after the tail.
  - No band of low energy lingering after an impact.
  - Loops show their stepped AM as regular steps.

## 8. Forbidden everywhere

- **Chiptune:**
  - Square, pulse or triangle oscillators or a noise channel as the main voice.
  - Arpeggio jingles.
  - A main layer at 8 bits or a low sample rate.
  - A crush layer louder than -14 dB re the main.
- **Cartoon and toy:**
  - Boings, springs, slide whistles, kazoo, squeaks, "bonk" blocks, ricochet pings, comedic pops.
  - Pitch sweeps over 1 octave in under 200 ms.
  - Everything high and thin (respect the centroid floors).
  - The material table's "spring", "rubber", "feather" and "fish" sounds from Wrecksmith (boing, squeak, giggle,
    slap) do not enter Ordan.
- **Realism mud:**
  - Reverb RT60 above 0.9 s.
  - Wet above -10 dB.
  - Unfiltered reverb returns.
  - Natural decays into a recording's noise floor.
  - Tails past the caps.
- **Hiss beds:** any loop with continuous energy above 6 kHz louder than -20 dB share, and any one-shot whose last
  30% is noise above -50 dB re peak.
- **Long realistic rumbles:** energy below 120 Hz more than 400 ms after an impact; any content below 45 Hz.
- **Gore realism:** squelch, splatter, gush, organ or tearing layers.
- **Lazy variation:**
  - Continuous random detune.
  - The same take twice in a row.
  - Variations that differ only in level.
- **Denoise artefacts:** warbling "musical noise".
- **Processing voices:** the crush layer, saturation or the chunk layer on any human voice.
- **AI sources in this workflow:** ElevenLabs, any AI generation, text-to-speech.

## 9. Integration contract and file disposition

- Every existing file name and event stays. The restyled files drop into data/sounds.json unchanged. The only new
  files are the 84 chunk grains (section 3.5). The runtime rules in section 4 need data, not files.
- Rebuild: world_column_crack/crash/groan, world_night_bed_loop, body_flesh_hit, body_sever, body_stab,
  cast_lock, cast_cancel, cast_perfect_bell, cast_ward_crack and cast_placeholder_*.
- Restyle (same source, new processing): world_rubble, world_wood_hit, world_step_stone, world_robe_*,
  world_torch_loop, world_wood_burn_loop, world_fountain_loop, body_bone_crack, body_cut, cast_spark,
  cast_misfire, cast_draw_*_loop and cast_ward_hum_loop.
- Keep and change the room only: world_owl_far.
- tools/gen_sfx.py gets:
  - `ROOT` and `SCALE` constants.
  - A `grain()` built on section 3.1 and `chunk_burst()` built on section 3.3.
  - `crush_layer()` built on section 2, step 7.
  - `court()` replacing `verb()`.
  - A `report` that prints section 6's measurements per file with pass or fail, plus N for every burst.
- art/CREDITS.md says, per file, which recording supplied the raw material and that it was "processed to the voxel
  style (docs/style/sound_style.md)". The grain bank is listed as synthesis (ours).
- The critic's reel groups effects by category, plays each take twice with 400 ms gaps, and shows the labelled
  spectrogram, so the comb and the scale lines can be judged by eye.
