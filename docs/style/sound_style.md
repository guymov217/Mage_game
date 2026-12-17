# Ordan sound style: grounded sound effects for a voxel world

The binding reference for every Ordan sound effect (CLAUDE.md, "SOUND EFFECTS FIT A VOXEL GAME, GROUNDED").
The builder (tools/gen_sfx.py) works from it; critics judge against it. Critics can fail a sound. Only Guy's
ear can pass one.

**Guy's correction.** The first restyle (branch sound/sfx-voxel) put every effect through bit-crush, stepped
amplitude, scale-tuned pitch and synthesized "tuned grains". Guy heard it against the original and said it
"sounds really, really weird and not good". That direction is abandoned. The model now is how well-liked voxel
games actually sound: **real recordings, game-polished.** That means punchy clean attacks, short trimmed tails,
a short dry court room, layers (impact + body + real debris), a little extra weight, a satisfying crunch of
real small pieces when things break, and natural variation between takes. The blocky look comes from the art.
The audio does not have to sound "blocky" too.

**Base.** The original set (sound/sfx @ 1446ef8) is the starting point. Its recordings stay the core. This pass
fixes its real weaknesses: long wet rooms, rumble and mud, sub-tone body hits, boomy steps, hiss beds, and beepy
casting cues. It does not add a texture effect on top.

**Sources.** Real CC0 / public-domain recordings and our own synthesis only (synthesis for magic, never for
matter). No ElevenLabs, no AI, no text-to-speech. Every file's sources and processing go in art/CREDITS.md.
Human voices are outside this guide; they only get level, EQ and the court room.

## 0. Why the restyle sounded weird (measured; keep this list in mind)

1. **Synthetic grains replaced the recordings.** 80-90% of the crash, crack and rubble energy became resonator
   pings, each almost one decaying sine: stone, bone, wood and the Ward became one mallet instrument.
2. **Pitch snapped to a scale.** Rubble played a rising pentatonic run, footsteps cycled 3 notes: a toy xylophone.
3. **Machine timing.** Crash grains came exactly 13.0 ms apart (a 77 Hz buzz), every onset the same spectrum.
4. **Body removed.** Crash centroid 536 to 1385 Hz, flesh hit 96 to 783 Hz: columns sounded like small blocks.
5. **Digital clicks.** Every grain started on a unit impulse; every file started loud on sample 0.
6. **Stacked saturation** squashed the hits and added fizz to the tuned modes.
7. **Boxed shapes.** Every step or robe file had one fixed length and a designed fade; cloth became a swish.
8. **UI-tone magic.** The bell became a notification ding, the lock a chime.
9. **Secondary:** bit-crush grit on clean sounds, stepped AM flutter on loops.

Not causes: loudness levelling and mp3 encoding. Keep the restyle's good ideas: a single limiter pass capped at
2 dB, fixed loop seams, tamed sparks 4/5, and shorter tails, but tails that are not boxed.

## 1. Principles

1. **Material is a recording.** Stone, wood, ice, water, fire, cloth and body sounds are built from recordings
   of those materials, or of close real stand-ins (for example glass for ice, or snapped wood for bone). Synthesis
   never stands in for matter.
2. **Polish, don't disguise.** Stylization means choosing the right take, then lightly exaggerating it: a
   snappier attack, a little more weight, a shorter tail, and pitching down for size. If you can name the
   effect that was applied ("that's a bit-crusher", "that's a gate"), it is too much.
3. **Organize by material x size x event.** Each material has small, medium and large takes of hit, break,
   debris and scrape. The game picks by impact energy. One break is one sized event, never one sound per voxel.
4. **Irregular is natural.** Real debris has uneven gaps, varied pieces and varied pitch. Nothing periodic,
   nothing quantized, nothing identical twice in a row.
5. **Contrast makes punch.** A clean fast attack after quiet, and level differences between categories, make
   things hit. Do not squash everything to equal loudness.
6. **Magic is organic.** Magic layers recorded bowls, glass, bells, cymbals, whooshes, fire and water, with soft,
   moving synthesis underneath. It is musical and alive, never a chip, a beep or a UI ding.

## 2. The shared pipeline (in this order; section 4 overrides numbers per category)

1. **Source selection.** This is the most important step. Audition several candidates per role and pick takes
   with a clear attack, the right material colour and a low noise floor. Prefer a better recording to fixing a
   poor one. Keep 3-6 distinct takes per event, from different recordings or from different moments of one
   recording. Variants of one take do not count.
2. **Trim.** Cut each take to its event. Start at the last zero crossing before the attack, with a 0.5-2 ms
   raised-cosine fade-in so the file starts at digital zero. End with a natural fade (raised cosine, 40-150 ms)
   once the material's own decay reaches -40 to -50 dB re peak. Remove pre-roll noise and double hits
   (steps 08/09). Lengths follow the material: they are never one fixed length per category.
3. **Transient shaping (gentle).** Use it only where the attack is soft or smeared. Give +2 to +4 dB on the
   first 3-10 ms, and optionally -2 to -4 dB on the sustain. The 10-90% rise of an impact stays 1-5 ms (the
   originals measure 2.4-3.9 ms). Never sharpen a rise below 0.5 ms, and never add an impulse.
4. **EQ cleanup.** Use plain static filters. Default: HP 30-40 Hz (12 dB/oct). Cut mud at 150-300 Hz by
   2-5 dB where measured boomy. Add up to +3 dB of presence in the material's band. Use a gentle high shelf
   (-2 to -6 dB above 7-9 kHz) only where the top is hiss or harsh. Do not high-pass impacts above 60 Hz: weight
   is wanted, and only the rumble *tail* goes (step 6).
5. **Denoise.** Light spectral denoise on hissy recordings and beds, 6-10 dB of reduction at most. No musical
   noise: if warbling is audible in the spectrogram, back off.
6. **Layering.** Impacts are three real layers in their own bands, aligned on the attack (±2 ms), each keeping
   its recorded envelope: **impact** (the attack, 1-6 kHz); **body** (60-300 Hz, decaying within 250-400 ms;
   shelve its tail -8 to -12 dB below 150 Hz from 300-400 ms on instead of removing low end); **debris** (the
   breaking layer, section 3) or the room.
7. **Saturation, only where it adds weight.** One soft stage: the crash body, the flesh-hit body or the fire
   whoomph. Drive +1 to +2 dB, at most 1 dB off the peaks. None on debris, cracks, ice, glass, cloth, magic tones
   or ambience. No saturation inside another saturation.
8. **The court room** (replaces the old long `verb()`): short and dry, but a real room. Our synthetic IR, early
   reflections at 8-30 ms then a diffuse tail; RT60 0.5 s (0.4-0.7; column crash up to 0.8, far sources 0.7).
   Wet -14 dB re dry (energy) for world sounds, -18 dB casting and UI, -10 dB far sources; return HP 150 Hz,
   LP 6 kHz. Baked into one-shots, no reverb on the game bus; the future Library hall uses RT60 0.8 s. The
   tail fades naturally with the room, never gated.
9. **Loudness.** Keep the `TARGET` table in tools/gen_sfx.py (LUFS-M max for one-shots, LUFS-I for loops) and
   the -1 dBTP ceiling. Use gain, then one limiter pass with at most 2 dB of gain reduction. If the target
   needs more, the file stays quieter: never stack passes. Loudness differences between categories are
   intentional.
10. **Take variation.** Baked: 3-6 takes per event, each from different source material. Runtime: a random take
    that is not the last one played, a continuous random pitch offset (stone and wood ±5%, steps ±4%, debris
    ±8%, magic ±2%) and volume ±1.5 dB. Never snap pitch to steps or notes. Big things may be pitched down as a
    whole (varispeed 0.7-0.9): a size choice, not a scale.

## 3. The breaking layer (real recorded debris)

When stone, wood, ice or the Ward breaks, the "crunch of pieces" is **real recorded small debris**: stone chips,
gravel, wood splinters, glass or ice fragments. It is never synthesized grains.

- **Prefer whole recorded runs.** A recording of stones tumbling (rubble, rock_falling) already has natural
  timing and varied pieces. Trim it and use it as it is.
- **Scatter only to size an event,** from a piece pool: 20-60 single pieces per material cut from recordings,
  each with its own natural decay and 1-2 ms fades at zero crossings.
  - Onsets from a decaying random process: most pieces in the first 100-200 ms, thinning over 300-900 ms. Gap
    CV at least 0.4, no minimum-gap clamp beyond 3 ms, no repeated gap value.
  - Per piece: a continuous random rate (0.85-1.25; smaller pieces faster), a level of -3 to -15 dB falling over
    time (±3 dB jitter), sometimes a bounce (a second hit 20-80 ms later, -6 to -10 dB).
  - Counts: small break 3-6, medium 6-12, large 12-24. Never the same piece twice in a row.
- **Mix.** The debris sits 4-10 dB under the impact at the hit and carries the tail after it. Keep the HF
  natural, and shelve gently only if the pool's top is harsh.
- **Runtime.** One sized break event per object, by voxel count: S, M or L. The game groups simultaneous chunk
  breaks into one event, caps break voices at 3-4, and lets small loose chunks use the debris takes at most
  once per 120 ms per area.

## 4. Categories (recipes)

Source names refer to packs through lavenderdotpet/cc0-public-domain-sounds (pinned in CREDITS), the hoffspot
cuts already in CREDITS, and the local CC0 stash (VCSL, VSCO-2-CE). Every new source is added to CREDITS before
it ships.

### 4.1 Casting and magic (draw loops, spark, lock, cancel, misfire, perfect bell, Ward, school casts)
**Character.** Luminous, alive and musical; believable but otherworldly. Real resonant objects (wine glass,
Nepalese hand bells, finger cymbals, mark trees, bowed or struck cymbal, ocean drum) and air or fire, with
soft synthesis underneath.

Synthesis is allowed here only when it is organic: 2-6 slightly detuned or inharmonic partials, slow drift or
vibrato (0.1-6 Hz, a few cents), a breath-noise layer, smooth exponential envelopes. It is never a lone fixed sine, a square or pulse wave, FM laser whine, or a scale-locked arpeggio. A tonal layer
may sit at a pitch that agrees with the music, but takes are not snapped to scale notes.

- **cast_draw_core / shimmer / air_loop.** Core: a warm drone with slow drift. Shimmer: bowed glass or mark
  trees (VCSL Wine Glasses, Mark Trees), no periodic pattern. Air: a soft breath. The charge rise is continuous
  (the game glides `pitch_scale` up to +5 semitones and opens a filter), never stepped. Crossfade the seams over
  200 ms or more: wrap step at most 1.5x the median sample step (today shimmer 6.4x, Ward hum 3.4x, core 2.9x).
- **cast_spark_1-8.** Keep the idea (tiny bright ticks, 30-60 ms). Shelve 4/5 (>8 kHz share -5 to -7 dB) down
  to -12 dB or less. A real tiny glass or finger-cymbal tap may replace a synthetic one.
- **cast_lock_1-3.** Replace the two-partial beep (2.2/3.0 kHz) with a tactile real click. Sources: a small
  stone or wood knock (item_stone, claves, lock_01-03 from the 80 CC0 RPG pack), plus a soft glass or hand-bell
  bloom at -10 to -14 dB under it. Attack 1-3 ms, tail 200-400 ms.
- **cast_cancel_1-3.** A soft falling exhale: a low-passed whoosh (Micro Pack Gentle Swish), its filter closing,
  over a fading glass shimmer. 0.5-0.7 s, tail to -40 dB 0.3-0.5 s.
- **cast_misfire_1-3.** Keep the sputter idea, made of real fizzle: fire crackles and pops (Campfire, fire
  crackles) and a dull puff. First onset within 30 ms (2/3 peak at 411/538 ms today). 0.5-0.7 s. It may sound
  wrong through choking and sputtering, never through detuning.
- **cast_perfect_bell_1/2.** The reward. A real bright bell (Nepalese hand bell or finger cymbal, not a church
  bell), with a breath of mark tree or bowed glass and an optional soft synthetic partial bed. Tail 1.0-1.6 s,
  centroid 600-1500 Hz. No plateau and no pure sine sustain.
- **cast_ward_hum_loop.** A warm drone with natural slow motion (0.1-0.5 Hz), optionally bowed glass layered
  in. Fix the seam. No stepped AM.
- **cast_ward_crack_1-3.** A real glass crack or break (bfh1_glass_breaking, impactGlass_heavy), pitched down
  3-5 semitones for weight. Add a short soft thump (real impactSoft) and real glass debris (section 3, S size).
  Tail to -40 dB 0.4-0.7 s. Remove the 220-233 Hz hum ring. The game ducks the Ward hum 6 dB for 150 ms.
- **School casts and impacts** (replacing cast_placeholder_*).
  - Release: a real whoosh (Micro Pack Swish or Twirl) plus the school's element (4.6-4.9) plus a soft tonal
    bloom.
  - Impact: the element's impact plus the hit material's break or debris (section 3). At most 1.0 s.
  - The 1.5 s sub thump placeholder is retired.

### 4.2 Stone and marble (columns, walls, statues, rubble, floors, earth spells)
**Character.** Heavy, dry, gritty stone breaking. The weight is a short thud that stops; the size is the debris.
Marble is the same stone, a touch brighter (+2 dB at 2-4 kHz) and with more ring in its knocks.

- **world_column_crack_1-3.** Keep the rock_breaking recordings. Replace the room with the court room
  (tail to -40 dB 0.4-0.8 s, total 1.0-1.5 s; today 2.0-2.5 s). If the knock under them measures tonal (a
  single band holding more than -3 dB of the energy), replace it with a real rock hit (bfh1_rock_hit_01,
  impactMining).
- **world_column_crash_1/2.** Keep rock_falling at half speed and the body-fall weight; add recorded settle
  debris (stones_01-04, sfx100v2_stones) over 300-900 ms. Shelve the rumble tail from 300-400 ms on (today
  <200 Hz holds -1.5 dB of the energy as one 3.5 s rumble). Court room at RT60 0.8 s; total 1.8-2.4 s, tail to
  -40 dB 0.8-1.4 s. The impact stays low and full: centroid 400-900 Hz.
- **world_column_groan_1/2.** Keep the real stone grains in a stick-slip drag. Shorten to at most 2.5 s, with
  the swell reaching its peak within 0.8 s (1.2-1.6 s today). If the low mode is a sustained sine, replace it
  with a slowed real stone scrape, or keep it 10 dB or more under the grains.
- **world_rubble_1-3.** Keep. Use the court room instead of the long one. This set is the reference for natural
  debris.
- **Floor and wall hits** (new). Real rock hits plus a short thud. Size by take and varispeed, not by scale.

### 4.3 Wood (doors, beams, benches, wood hits, burning wood)
**Character.** Warm, hollow knocks. Breaking is a dry crack with real splinters, not a coconut "bonk".
- **world_wood_hit_1-3.** Keep the recordings and use the court room. Make the takes one family by choosing
  takes, not by heavy EQ: their centroids should sit within about an octave of each other (today 0.41-1.9 kHz).
  On hit 2, cut 150-300 Hz by 3-4 dB (<200 Hz share is -3.2 dB today).
- **Wood break** (new). A real crack (wood_cracking_01-04, wood_breaking_01/02, bfh1_wood_breaking), plus a wood
  hit as the body, plus splinter debris (section 3, from wood_falling and small wood_hit pieces). Total 0.6-1.2 s.
- **Burning wood.** See 4.6.

### 4.4 Ice (ice spells, freezing, ice walls, frozen bodies)
**Character.** Crisp, glassy crunch and sparkle, slightly heavier than window glass.
- **Sources.** Real glass (bfh1_glass_breaking/falling/hit, sfx100v2_glass, impactGlass_light/medium/heavy)
  pitched down 2-5 semitones, so it reads as thick ice, not a window. Use real ice recordings when found under
  CC0 (record them in CREDITS). Snow crunch (Kenney footstep_snow) adds grit.
- **Shatter.** An impact (impactGlass_heavy, pitched down), a crack, and glass or ice debris (section 3), with
  no synthetic shimmer. Total 0.6-1.0 s.
- **Freeze.** Small real crackles (impactGlass_light pieces, snow crunch) scattered with accelerating but
  irregular density over 0.4-0.8 s, ending in one crisp crack.
- **Hit on ice.** An ice knock plus a light crunch. A short glass ring is allowed (ice is glassy); it is gone
  within 300 ms.
- **EQ.** HP 120 Hz; shelve -3 to -5 dB above 9 kHz so it sparkles without fizz.

### 4.5 Water (water spells, splashes, wet hits, fountain)
- **Splash.** Real splashes (40 CC0 water splash pack, splash_01-15), sized by take and varispeed, with a short
  real slap under large ones. 0.4-0.9 s.
- **Arc or travel.** A real whoosh plus a real water pour or flow (water_flowing, loop_water), band-limited.
- **Steam** (fire + water). A real hiss burst cut from a kettle, boiling or water recording, 200-400 ms, with a
  natural fade. It is not a hiss bed.
- **world_fountain_loop.** Keep the stream, shelve -4 to -6 dB above 6 kHz (>8 kHz share is -13 dB today), and
  lower it so it is not a wash. A calmer source (loop_water) is an acceptable alternative.

### 4.6 Fire (fire spells, torches, burning wood, scorch)
**Character.** Warm whoomph, flicker and real crackle. Never hiss.
- **Ignite or release.** Real fire whooshes (spell_fire_01-07, fire-whoosh by hnhnh, Bonfire Being Lit). Light
  saturation is allowed on the low whoomph.
- **Fire impact.** A whoomph (80-600 Hz), a real burst crackle (Campfire / fire crackles pops), and the hit
  material's debris. 0.6-1.0 s, tail to -40 dB at most 0.7 s.
- **world_torch_loop, world_wood_burn_loop.** Keep the recordings.
  - Light denoise between crackles (hiss floor today: wood burn -15 dB, torch -19 dB share >8 kHz; target -22 dB
    or lower).
  - Fix the wood burn seam: the loop's end-to-start RMS is +10.5 dB today; it must be within ±1.5 dB.

### 4.7 Air (air spells, gusts, swishes)
- **Swish.** Real whooshes (Micro Pack Swish/Twirl/Whistle, Classic Swish). One arc, 150-400 ms.
- **Gust.** Real wind (the felix.blume dry-grass wind, band-limited to 150-3000 Hz) with a swish riding on it,
  0.4-1.0 s.
- **Air impact.** A soft real thump (impactSoft_medium), a swish into the hit, and the hit material's debris at
  half count.

### 4.8 Telekinesis (grab, hold, bend, throw)
- **Hold loop.** A soft organic hum (bowed glass or detuned partials with slow drift), plus a faint airy layer.
  Bending moves pitch continuously, ±2 semitones at most, with 40-100 ms glides.
- **Grab.** A reversed real whoosh into a soft thump. **Throw:** a real swish while the hum falls away.
- Impacts of thrown things use the thrown object's material. No laser, theremin or sci-fi whine.

### 4.9 Body hits, bones, sever (weighty, not gory)
**Character.** Solid, punchy, readable. You feel the weight; you do not hear gore. Today's files are synthetic
sub-sine thumps (flesh centroid 96-106 Hz, tonal share 0.81-0.99, attack 11-12 ms) and are rebuilt from
recordings.
- **body_flesh_hit.** Real punches and soft impacts (Kenney impactPunch_medium/heavy, impactSoft_medium/heavy)
  with a short cloth slap (Nox_Sound cloth or Classic Swish onset) at -8 to -12 dB. Punch 100-250 Hz, slap
  1-4 kHz, single-pass limiting.
- **body_bone_crack.** A real snap: small dry wood or twig cracks (wood_cracking, sfx100v2_wood, short
  bfh1_wood_breaking pieces), rate 1.1-1.4, over a punch. Keep the old 2-3-snap timing idea, with irregular gaps.
- **body_sever.** A heavy punch, a real blade or slash whoosh (blade_01-03, Micro Pack Slash) and a bone snap.
- **body_cut.** A slash whoosh and a light punch. **body_stab:** a short punch and a dull push (impactSoft).
- **Wet layers.** At most -12 dB under the punch, LP 2.5 kHz, ≤ 80 ms. No squelch, splatter or gush.

### 4.10 Footsteps and cloth
- **world_step_stone_01-10.** Keep the recordings (Nox_Sound, Kenney). EQ only: cut 150-300 Hz by 3-5 dB, +2 dB
  at 2-4 kHz. Trim to the heel; re-cut 08/09 so the heel comes first (today they peak at 84-86 ms). No pitched
  layer. Kenney footstep_concrete can supply alternates.
- **world_robe_move / turn / sudden.** Keep as they are: natural cloth, 0.3-0.6 s, with its own rustle texture.
  Only use the court room (wet -18 dB) and an HP at 120-150 Hz. No smoothing and no fixed length.

### 4.11 Ambience
- **world_night_bed_loop.** Today it is broadband noise up to 8-10 kHz (a hiss bed). Either shelve above
  3-4 kHz by 8-12 dB and denoise lightly, or pick a quieter, less broadband real wind or night source. Target
  >6 kHz share -30 dB or lower. Sparse real life (the owl, a far torch pop) comes as separate one-shots.
- **world_owl_far_1-3.** Keep the owl. Use the court room's far setting (RT60 0.7 s, wet -10 dB) instead of the
  1.6 s room. LP 3 kHz for distance.
- **Torches and fountain.** See 4.6 and 4.5.

### 4.12 UI-like cues (lock-on, full-charge click, rhythm chain, round start, warnings)
- Made from the world's real materials: a small stone, wood or glass tick (claves, item_stone, impactGlass_light),
  plus a soft bell or glass bloom where a tone helps. Attack ≤ 3 ms, tail 100-400 ms.
- A rhythm chain may rise in pitch. Each step is a continuous rate change (for example ×1.06 per step), with
  takes varied. No square beeps, no coin or level-up arpeggios, and no notification dings with long sine tails.

## 5. Forbidden (on every effect)

- Bit-crush, sample-rate reduction, or any quantization of the signal, parallel or not.
- Stepped or sample-and-hold amplitude, gating that chops a sound into steps, and rhythmic tremolo on matter.
- Quantizing pitch to a scale or key, at build time or at runtime (tuned takes, stepped `pitch_scale`).
- Synthesized "tuned grains" or resonator pings standing in for a real material, including stone, wood, ice,
  bone, flesh and the Ward's crack.
- Anything that sounds digital, metallic-ringy (unless the material is metal), or toy-like: boings, slide
  whistles, squeaks, xylophone or marimba-like knocks, coin or level-up jingles.
- Bare synthetic tones as magic: a lone sine, square, pulse or FM laser.
- Unit impulses and steps from silence: every file starts at digital zero.
- Periodic or clamped timing in debris, crackle or sputter.
- Identical fixed lengths with designed fades for a whole category.
- Long baked rooms (RT60 above 0.8 s, except the Library hall at 0.8 s), rumble tails, and hiss beds.
- Stacked saturation, or stacked limiter passes (more than 2 dB of gain reduction).
- Gore realism (squelch, splatter, tearing).
- ElevenLabs, any AI generation, text-to-speech.

## 6. Measurable targets

Rise: 10-90% rise of the first onset on a 1 ms envelope. Tail: peak to the last point at or above -40 dB re peak,
room included. Shares: dB share of total energy in a band (1024 Hann, hop 256). LUFS as in `TARGET`; true peak
at 4x oversampling.

| Group | Rise ms | Tail ms | Length s | Centroid Hz | <200 Hz share | >8 kHz share |
|---|---|---|---|---|---|---|
| Column crack | 1-5 | 400-800 | 1.0-1.5 | 1500-3000 | ≤ -8 | ≤ -20 |
| Column crash | 2-8 | 800-1400 | 1.8-2.4 | 400-900 | -2 to -8, and <150 Hz down 10 dB by 500 ms | ≤ -30 |
| Column groan | swell ≤ 800 | ≤ 600 | ≤ 2.5 | 250-700 | ≤ -2 | ≤ -40 |
| Rubble / debris | 1-5 per onset | 300-600 | 0.8-1.6 | 1800-3600 | ≤ -15 | ≤ -24 |
| Wood hit | 1-5 | 250-450 | 0.4-0.8 | 500-1600 | ≤ -6 | ≤ -20 |
| Wood break | 1-5 | 300-700 | 0.6-1.2 | 700-2000 | ≤ -8 | ≤ -20 |
| Ice shatter | 0.5-3 | 300-600 | 0.6-1.0 | 2000-4500 | ≤ -18 | ≤ -14 |
| Water splash | 2-8 | 250-600 | 0.4-0.9 | 800-2500 | ≤ -10 | ≤ -16 |
| Fire impact | 5-30 | 300-700 | 0.6-1.0 | 400-1500 | -3 to -10 | ≤ -20 |
| Air swish | 15-60 | 100-350 | 0.15-0.5 | 700-2500 | ≤ -15 | ≤ -14 |
| Flesh hit | 1-5 | 120-250 | 0.2-0.35 | 250-800 | -3 to -8 | ≤ -26 |
| Bone crack | 1-4 | 120-250 | 0.2-0.35 | 700-2500 | ≤ -6 | ≤ -20 |
| Sever / cut / stab | 1-5 | 120-300 | 0.2-0.45 | 400-2000 | ≤ -4 | ≤ -18 |
| Stone step | 1-6 | 100-200 | 0.15-0.3 | 450-1200 | ≤ -7 | ≤ -26 |
| Robe | swell 30-300 | 100-400 | 0.3-0.65 | 400-1400 | ≤ -2 (as now) | ≤ -22 |
| Spark | ≤ 3 | ≤ 40 | 0.03-0.06 | 3000-5500 | - | ≤ -12 |
| Lock | 1-3 | 200-400 | 0.3-0.5 | 800-2500 | ≤ -20 | ≤ -24 |
| Cancel / misfire | first onset ≤ 30 | 300-500 | 0.5-0.7 | 700-2500 | ≤ -8 | ≤ -18 |
| Perfect bell | ≤ 5 | 1000-1600 | 1.4-2.0 | 600-1500 | ≤ -15 | ≤ -30 |
| Ward crack | 0.5-3 | 400-700 | 0.6-1.0 | 1200-3000 | ≤ -10 | ≤ -16 |
| Loops / beds | - | - | length kept | as now | as now | beds ≤ -30 (>6 kHz); fire, fountain ≤ -22 |

Every file: sample 0 and the last 5 ms below -60 dBFS; true peak ≤ -1 dBTP; limiter gain reduction ≤ 2 dB;
LUFS within 1 LU of `TARGET`. Loop seams: first and last 20 ms RMS within ±1.5 dB, wrap step ≤ 1.5x the median.

## 7. Naturalness checks (a sound that fails any of these is not ready, whatever its numbers)

1. **No quantization noise.** The tool has no bit-depth or sample-rate reduction stage at all (check by code
   review). In tails and quiet passages, the noise floor is smooth and follows the source. Tonal or clean
   sounds (bell, lock, sparks, loops) have no >8 kHz energy unless their source has it (no aliasing mirrors).
2. **No stepped envelopes.** On the 10 ms RMS envelope of any sustained part, the 90th-percentile jump between
   windows is ≤ 1.0 dB (Ward hum: original 0.49, restyle 2.67). There is no regular 8-30 Hz peak in the
   modulation spectrum.
3. **No metallic ring unless the material is metal.** For stone, wood, body, rubble, water and fire, measure
   12-60 ms after each onset: no single 100 Hz band holds more than -3 dB of the energy (real rock and wood
   measure -3 to -11 dB; the restyle's grains measured -0.1 to -0.6 dB). Ice and glass may ring up to 300 ms.
   Magic bells are judged by ear.
4. **Irregular timing.** In any event with 4 or more onsets, the CV of the onset gaps is ≥ 0.3 (the originals
   measure 0.45-0.8; the restyle measured 0.01-0.06). No gap value repeats within 1 ms more than twice.
5. **Varied pieces.** The median spectral similarity between successive onsets is below 0.75 (the restyle
   measured 0.76-0.92). This threshold is provisional: calibrate it on the originals.
6. **No pitch lattice.** The fundamentals of tonal content across the takes of an event do not cluster on scale
   notes. Takes differ by continuous amounts.
7. **Clean onsets.** No file starts loud. No impact rises faster than 0.5 ms (10-90%). No full-band tick in the
   first 3 ms beyond what the recording has (the >10 kHz share in the first 3 ms stays within 6 dB of the
   source take).
8. **Real body.** A big impact keeps its low end at the hit (column crash and flesh hit <200 Hz share as in the
   table), and that low end has stopped by 500 ms.
9. **Spectrogram look** (look, do not only compute): breaks dense, irregular and varied, not rows of identical
   stripes; no horizontal lines on matter; no grey fog after a tail or low band lingering after an impact;
   no visible periodic pattern in loops.

## 8. File disposition and the A/B

- **Keep, with room and trim fixes only:** world_column_crack, world_rubble, world_wood_hit, world_robe_*,
  world_owl_far, cast_spark (shelve 4/5), cast_misfire (re-cut).
- **Fix:** world_column_crash (rumble tail, room, settle debris), world_column_groan (length), world_step_stone
  (EQ, trims), the torch, wood burn, fountain and night bed loops (denoise, shelves, seams), cast_draw_*_loop
  and cast_ward_hum_loop (seams).
- **Rebuild from recordings:** body_* (all five), cast_lock, cast_cancel, cast_perfect_bell, cast_ward_crack,
  cast_placeholder_*.
- **New (when the events exist):** wood break, ice shatter/freeze/hit, splash, fire impact, air swish/gust,
  telekinesis. They use the same file-name scheme and the S/M/L sizes.
- **tools/gen_sfx.py.** `verb()` becomes the court room. `level()` makes a single limiter pass. Each build
  prints a report per file with the section 6 numbers and the section 7 checks.
- **A/B for Guy.** Every pass is a reel against the previous set (previous first, then new, each take twice),
  loudness-matched within 1 LU, with a labelled spectrogram. New events with no previous file play next to the
  stand-in they replace. Critics may fail a sound; only Guy's ear passes it.

## 9. Style levels (the stylization ladder)

**Why.** Guy watched an in-game video with the real-recording set and said the effects are "too realistic for
the game". The first restyle was too far the other way ("weird and not good"). The target lies between them:
clearly stylized for a voxel game, as the best-loved blocky games sound (short, dry, simple, chunky, a little
lo-fi in a charming way), but with none of section 0's artifacts. So that Guy's ear can find the spot, the
builder has a reusable **style stage** on top of the picked grounded takes (level 0):

    python3 tools/sfx_grounded.py --src SRC --style [N ...] [--ladder STEM]

This writes `art/audio/sfx_ladder/<event>_L<n>.wav` (default levels 0-3) and, with `--ladder`, the listening
reel: per event L0, L1, L2 and L3, 0.7 s apart, matched to the event's quietest level, with 2 s between events.
Levels 1-3 rebuild the pick from the **same real recordings**. They are not a filter on the finished file,
because a filter cannot thin out debris. The numbers live in `STYLE` in the tool.

| Level | Tail (peak to -40 dB) | Room | Pieces | Band | Colour |
|---|---|---|---|---|---|
| **L0 grounded** | the pick's | the court room (section 2.8) | the pick's real debris | the pick's | the pick's |
| **L1 game-crisp** | 0.5x the pick's | court, RT60 0.25 s, wet -24 dB (almost dry) | the main hit + 4-5 different big real pieces of the same recordings; the falls, settle and chip beds go | HP 70 Hz / LP 10 kHz (4th order) | +3 dB over the first ~6 ms, +2 dB at 110 Hz; saturation only where the pick had its one stage (crash body, fire whoomph) |
| **L2 chunky voxel** | 0.4x | a tiny box: early reflections 1.5-9 ms, RT60 0.14 s, wet -15 dB (wet band 180 Hz-4 kHz, +3 dB at 500 Hz) | **the blocks lead**: every break or debris becomes a handful (3-7) of different chunky **real block clacks**, the first 0-1 dB under the hit; the body or whoomph is cut to 100-150 ms and 6-9 dB down; a single knock gets a block thock at -3 dB; a step's heel and scuff are replaced by a block; body hits become a muffled thump-pop | HP 70 Hz / LP 7 kHz | one soft tanh stage (peaks -1 dB) on the body/whoomph/thump layer only, before the mix; +3 dB attack, +2 dB at 110 Hz |
| **L3 retro voxel** | 0.3x | the box, RT60 0.10 s, wet -18 dB | L2 with fewer pieces (3-4), pitched up 1.12-1.35x (continuous) so they read as small blocks, falling faster; single hits played 1.06-1.12x | HP 120 Hz / LP 5 kHz (an old game's band: filters only) | the same body-only soft stage, then 4:1 compression (threshold -16 dB re the loudest 1 ms, so it densifies the hit and leaves the falling pieces their fall; attack 1 ms with 1.5 ms look-ahead, release 60 ms); no attack boost (the compressor's dense body is the punch); +1 dB at 110 Hz |

**The block clacks (L2, L3)** are real recordings of hard small objects, never synthesis. A block is a real
piece over the same piece at a bigger size (a varispeed, band-passed, a few dB down: the chunk), aligned on the
attack. A block that rings is left out: section 7.3 measured from 100 Hz (so a low "thock" mode counts), at
-3 dB for stone and -5 dB for wood and ice.
- **Stone.** A real stone (rubberduck's item_stone_01, bfh1_rock_hit_01, and the biggest single stones of
  stones_01-03 and rock_falling_01/04/07) over itself at 0.6 (150 Hz-2.5 kHz, -3 dB). **Rubble** uses the same
  stones without the bigger layer, high-passed at 150 Hz: small debris stays small and out of the crash's register.
- **Wood.** Dry real wood knocks with little ring (item_wood_01-03, wood_01/02/04/05) over themselves at 0.6
  (120 Hz-2.5 kHz, -3 dB), held to 120 ms. Kenney's wooden-block bars are not used: most of their energy sits in
  one ±60 Hz band at 300-360 Hz, the woodblock/claves colour section 5 forbids.
- **Ice.** Noisy real glass pieces (bfh1_glass_falling_01-04, glass_breaking_01-04/06; a piece that rings is
  dropped when it is cut) at 0.75 over themselves at 0.5 (300 Hz-3 kHz, -4 dB), held to 110 ms. A thick glass
  knock is not an ice block: it is a ping (65% of its energy within ±60 Hz of one frequency), and a handful of
  one ping at random rates is a little tune. In L2/L3 the glass hit layer is damped from 15 ms (280 dB/s), so its
  3 kHz partial does not hold as a "tink".
- **Fire.** Single real campfire pops slowed to 0.8 (fat ember pops), and small real stones (item_stone_02-04,
  HP 400 Hz) landing as embers. No wood: embers are not wooden blocks.

**Every piece is different.** A handful draws n different pieces (never one twice in an event), each from a
recording not used yet where the pool has one. A pool with fewer than n pieces, or with pieces from fewer than
3 recordings, fails the build: one recording replayed at a few random pitches is section 0's tuned grain in
real-recording form. The walk's four steps get four different blocks.

**Timing and pitch.** A handful spreads over about 45 ms per gap. Gaps are log-normal draws (sigma 0.5) that
widen as the pieces settle. The set is redrawn until its gap CV is at least 0.35 and no gap is under 25 ms.
Each piece gets its own continuous random rate and a falling level with ±2 dB jitter, and the first piece is the
loudest. Rubble, whose few stones are close together, is redrawn until the finished file measures irregular
(7.4) with a natural first rise (7.7). The tail is shortened by a smooth exponential decay. For events with
pieces, the decay starts only after the last piece has landed and had 70 ms (L3: 50 ms) of its own decay, so a
handful stays a handful. A single hit keeps at least 60 ms of tail. The file then ends where it has fallen 50 dB
under its peak **and** 30 dB under its last sound's own peak, and stays more than 44 dB under from there: no piece
is faded before it has decayed, and no faint late re-entry is cut mid-rise.

**Still forbidden at every level** (section 5): bit-crush or sample-rate reduction (the L3 colour is two plain
filters), stepped amplitude (the compressor's gain is smoothed and continuous), tuned grains, pitch on a scale,
periodic timing, and click onsets. Each file's first onset eases over 2 ms (the lock 4 ms, so it measures 1-3 ms
10-90%), every piece over 2 ms, and every file starts and ends at digital zero. Each file has at most one soft
saturation stage, at most 1 dB, and never on cracks, debris, glass or ice (section 2.7). Section 4's material
rules still hold: stone stays stone, and so on. Section 6's lengths and rooms are level 0's. Each level's own
are in the table above. "Toy-like" in section 5 means boings, squeaks, xylophone knocks and jingles; none of
these appear at any level. L3's small-block character is the closest the ladder comes, and Guy's ear decides
whether it is too close.

**Loudness.** Each file is levelled to its game target (LUFS-M max, a 400 ms window) with one limiter pass of at
most 2 dB (L3, the compressed level: 4 dB). A level much shorter than 400 ms holds less energy in that window at
the same peak, so it can stay under its target; the reel `.txt` lists which ones. The attack boost is not the knob
that buys this back (a boosted spike only lowers the reachable level); a denser body or a bigger limiter budget
is. In the reel, each level is turned down to the event's quietest, on the mean of its 400 ms and 100 ms
loudness (short impacts are heard over about 100-200 ms). One gain cannot match a long level and a short one on
both windows: matching on the larger cut left the short levels up to 2 dB hotter on 100 ms; the mean leaves the
same small difference either way, and the reel `.txt` lists both numbers per level.

**Footsteps** are judged as a walk: four different real takes (Kenney RPG footstep02, the pick, plus 00, 05
and 01), each built with the pick's recipe, spaced 512, 491 and 538 ms apart, with the feet at 0, -1.3, -0.4
and -1.6 dB. Steps are rhythmic by nature, so section 7.4's gap check does not apply to the walk.
