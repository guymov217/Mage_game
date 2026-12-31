# Ordan music brief: the main theme and the battle music of every map

The binding reference for Ordan's music. The composers (ours and the ElevenLabs prompts) work from it, and the
music critic judges against it. It sits next to docs/style/sound_style.md (the sound effects) and follows
docs/DESIGN.md (Hebrew, the source of truth): the duel round of 90 s, "the final test" at 60 s ("the Ward goes
out and everything is exposed"), and "music that changes at the final test" (DESIGN, build step 15).

**Guy's request (2026-12-17):** make the main theme and the battle music of every map twice: once with
ElevenLabs Music, and once composed by ourselves (a score written in code, rendered with CC0 instrument samples
and our own synthesis, no other AI). Guy listens to both and chooses, piece by piece.

**Production order now:** (1) the main theme, (2) the Duel Courtyard battle music, (3) the Great Library battle
music (the two maps being built). The other eight maps are written here (prompt, plan and score sketch) and are
produced only after Guy picks a direction.

**ElevenLabs status (checked 2026-12-17): BLOCKED.** A first small call (POST /v1/music/plan) answered
`HTTP 402 {"detail":{"type":"payment_required","code":"paid_plan_required","message":"Music API is not available
for free users. Please upgrade to a paid plan to use the API.","status":"limited_access"}}`. The key also lacks
the `user_read` permission (GET /v1/user/subscription answered 401), so the tier cannot be read. The Music API
needs a paid plan, and CLAUDE.md allows ElevenLabs music only under a paid plan anyway. Nothing was generated and
no credits were spent. The ElevenLabs half starts when Guy upgrades the plan and says so. Our own half does not wait.

Contents: 1 identity, 2 palette and what to avoid, 3 the motif, 4 the main theme, 5 how battle music works in a
round, 6 the ten maps, 7 ElevenLabs requests, 8 our own production, 9 technical targets and the critic, 10 delivery.

---

## 1. The musical identity of Ordan

Ordan is a night academy of duelling wizards, built of voxels: stone courts, wood and paper, small lights in a
big dark. A duel is a formal, skilled, readable exchange that starts with a bow. The music is the academy's own
voice: crafted, characterful and a little old, never a generic epic trailer.

Five ideas make it Ordan:

1. **Music made of pieces.** The world is built of cubes and the sound effects of countable grains
   (sound_style.md, "discrete beats continuous"). The music follows the same rule: its textures are built of
   articulated notes (plucked, struck, spiccato, staccato ostinati) rather than washes and pads. Sustained sounds
   are few and placed low (a drone, a pedal) or used as an event (one horn call), never a wall filling the middle.
2. **A chamber band, not a symphony.** About 8-14 players' worth of sound: plucked strings (dulcimer, psaltery,
   harp), bowed folk strings, low strings, woody low winds, a hand frame drum, a few low brass. Forte means
   intense and close, not big and far.
3. **Modal, on the game's key.** The effects are tuned to one key, D minor pentatonic (D F G A C, A4 = 440 Hz;
   sound_style.md section 2.5). Every piece of music is in a mode whose notes CONTAIN those five, so a spell
   tone, a chunk of breaking stone and the music never clash (section 2.3).
4. **One motif, everywhere.** The main theme's motif (section 3) is the academy's signature. Every map's battle
   music is built on it, transformed by that map's character (fugato in the library, inversion in the
   upside-down hall, gears in the clock room).
5. **The duel is a conversation.** Battle music is rhythmic, poised and leaves gaps (the "parry rests"), so the
   players hear each other's glyph sounds, mumbles and impacts. The music frames the fight; the spells are the
   melody of the fight.

## 2. Palette, harmony, tempo, and what to avoid

### 2.1 Palette (the ideal ensemble; section 8.2 maps it to CC0 samples)

| Family | Instruments | Role | World material |
|---|---|---|---|
| Plucked strings | hammered dulcimer, plucked psaltery, folk and concert harp, strumstick | ostinati, the "pieces" | the academy's craft |
| Bowed folk strings | nyckelharpa (or bowed psaltery), solo violin low register | the theme's voice | old, handmade |
| Low strings | cello section, contrabass (pizzicato, spiccato, sul tasto, tremolo) | pulse, drone, the motif low | stone |
| Low winds | bassoon, bass clarinet, bass recorder, alto flute, clarinet | counter-lines, the motif in canon | wood, breath |
| Brass (low, sparing) | horns (often muted or soft), tenor and bass trombone, tuba | calls; the final test | weight |
| Percussion | hand frame drum, timpani (short strokes only), low marimba or balafon | the 3+3+2 step | membranes, wood |
| Colour (rare) | tuned stone chimes (lithophone), kalimba, bowed glass (lake only), harpsichord low (clock only) | one map's twist | stone, glass, metal |

### 2.2 Harmonic language

- **Modes, not major/minor.** Dorian is home (its bright sixth over a minor tonic is "Ordan's colour").
  Aeolian, phrygian, lydian, mixolydian and locrian give each map its own light.
- **Pedals and drones.** Harmony moves over a held tonic or fifth more often than it moves the bass.
- **Open sonorities.** Fifths, fourths, sus chords and quintal stacks; the "Ordan chord" is D-A-E-B (stacked
  fifths, dorian). Thirds are allowed but not always present.
- **Contrapuntal rather than chordal.** Two or three lines that answer each other (the duel) rather than block
  chords.
- **The final-test rule:** when the Ward goes out, ONE note of the mode falls a semitone, always B to Bb or E to
  Eb (the two notes outside the effects' pentatonic). Same tonic, same tempo, darker light. The effects stay
  consonant in every layer.

### 2.3 The key rule (pitch sets)

Every mode used must contain D, F, G, A and C. That leaves four pitch collections: the white notes (C major), one
flat (F major), two flats (Bb major) and C melodic minor (C D Eb F G A B). The maps' modes (section 6) all come from
these. Forbidden as a sustained or structural note: C#, F#, G#/Ab (they clash with the effects' D F G A C). A
chromatic passing note shorter than an eighth note is allowed.

### 2.4 Tempo

- Main theme: 75 BPM (bar 3.2 s).
- Battle: 60-128 BPM, chosen per map so that (a) 60 s from the round start is a bar line (the final test lands
  on a downbeat), and (b) a bar is a whole number of samples at 48 kHz (no drift across loops). Section 5.1.
- Felt tempo can be half-time in layer A and full-time in B: the same grid, different density.

### 2.5 What to avoid (the critic rejects on sight)

- **Trailer clichés:** braams, risers, hybrid "booms", taiko ensembles, constant big drums, cymbal crashes and
  swells, orchestral hits, the i-bVI-bIII-bVII "epic loop", choir "aahs" on power chords.
- **Wizard-school clichés:** celesta, music box, glockenspiel twinkle, the triple-time "magical" waltz, chromatic
  fairy-tale melodies, sleigh bells, "sparkle" harp glissandi, whole-tone "magic" scales. No melody, harmony or
  instrumentation that recalls any famous wizard-school film or game theme. The motif is original (section 3.4).
- **Voices of any kind.** No vocals, lyrics, choir, humming or spoken word in either version. (A wordless hum was
  considered: from ElevenLabs it would be an AI human voice, which Ordan never ships, and the CC0 libraries we use
  have no choir. So none.)
- **Genre slips:** chiptune or 8-bit (voxel does not mean retro), cartoon or comedy, Celtic jig or tavern band,
  medieval-fair pastiche, new age, lo-fi, EDM, synth leads, electric guitar, drum kit.
- **Masking the fight:** sustained lead melody in the 700 Hz-3.5 kHz "spell window" during layers A and B; hiss,
  air and shimmer above 8 kHz; continuous low rumble below 60 Hz (section 9.2).
- **Imitating the effects:** in battle layers, no fast tuned knocks of stone, wood or ice (the breaking sounds);
  no drone with stepped amplitude on D3+A3+D4 (the Ward hum); no bell on D5 or A5 (the perfect-cast bell); no
  rising stepped pentatonic on one note per step (the charge sound); no dyad clicks (the lock-on). Rule of thumb:
  the effects own the inharmonic struck world (matter) and the stepped tones (magic cues); the music is the
  harmonic, bowed, blown and plucked world.

## 3. The Ordan motif

### 3.1 The cells

| Cell | Notes (in D dorian) | Meaning | Use |
|---|---|---|---|
| **Flick** | A3 C4 → D4 (two quick notes into a downbeat) | the wand's flick before a stroke | pickups, stings, the bow cue |
| **Stroke** | D4 A4 B4 A4 (up a fifth, lean on the dorian sixth, fall back) | a glyph drawn in one line | the head of every quote |
| **Return** | E4 G4 F4 (falls to the second, lifts to the fourth, stops on the third, unresolved) | the question | answers, endings |

### 3.2 The full motif (8 bars, ABC notation)

```
X:1
T:Ordan (main motif)
M:4/4
L:1/8
Q:1/4=75
K:Ddor
D3 A B3 A | E2 G2 F3 A,/C/ | D3 A B3 c | d3 c A4 |
d2 A2 G2 F E | F2 D2 E3 A,/C/ | D3 A B2 d A | F2 E2 D4 |]
```

As note names (durations in eighths): D4(3) A4(1) B4(3) A4(1) | E4(2) G4(2) F4(3) A3(½) C4(½) | D4(3) A4(1)
B4(3) C5(1) | D5(3) C5(1) A4(4) | D5(2) A4(2) G4(2) F4(1) E4(1) | F4(2) D4(2) E4(3) A3(½) C4(½) | D4(3) A4(1)
B4(2) D5(1) A4(1) | F4(2) E4(2) D4(4).

Revised in the first fix round (critic, originality): the first draft's return was G4 E4 F4 and bar 7 was
D A B A G | F E D, so the line read 1-5-6-5-4-3-2-1 once the repeated notes are taken out: the contour of a famous
nursery tune (+7 +2 -2 -2 -2). The return now goes down to the second and lifts (E G F), and bar 7 leaps to the
octave (D A B d A). No five consecutive intervals of that tune remain anywhere in the scores.

Shape: stroke and return (ends open on F); the stroke again, higher, to the octave; the stroke turned upside
down (falling fifth from D5) to a half-close on E; the stroke once more and the first resolution to D. Success
lands on the tonic, as in the effects (sound_style.md, principle 12).

### 3.3 Harmony under the motif

| Bar | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Chord | Dm (6th on top) | C to Csus4 (the return hangs on F) | Dm | F | G (the dorian IV) | Dm to Am | G | C to Dm |
| Final-test version (B to Bb) | Dm | C | Dm | F | Gm | Dm to Am | Gm | Bb to Dm |

### 3.4 Transformations (how each map quotes it)

- **By scale degree, not by transposition:** the stroke is degrees 1-5-6-5 of the map's mode. In D dorian D A B A
  (a bright major sixth); in A aeolian A E F E (a dark minor sixth); in F lydian F C D C, with B (the raised
  fourth) in the return. The motif's colour changes with the map, its shape does not.
- **Augmentation** (twice as slow, low brass in final tests), **diminution** (the flick and stroke as a fast
  ostinato), **inversion** (falling fifth; the upside-down hall), **canon and fugato** (the library), **stretto**
  (the library's final test), **fragmentation** (stroke alone as a call; graveyard, lake).
- **Originality check** (the critic does it, section 9.3): the first 8 notes' interval sequence (+7 +2 -2 -5 +3
  -2) and the 4/4 dotted rhythm must not match five or more consecutive intervals of any widely known film, TV or
  game theme, folk song or hymn. It is not in triple time and has no chromatic notes, unlike the best-known
  wizard-school theme.

## 4. The main theme (title, menu, the academy hub)

- **Use:** the title screen and the academy walk (the academy is the menu, DESIGN "האקדמיה כתפריט"). It plays
  once from the top, then loops its tail (bars 38-53) for as long as the player walks the halls.
- **Key, tempo, length:** D dorian, 75 BPM, 4/4, 53 bars = 2:49.6. Bar = 3.2 s = 153600 samples. Loop offset =
  bar 38 = 118.4 s; the loop is 16 bars = 51.2 s (two 8-bar variants, so a long stay in the hub does not hear the
  same 25.6 s every half minute). (Bar 37 is the tail's first bar with the academy section's ring-out still
  sounding in the hall; bars 38-53 are the tail loop starting from its second bar, so A3 never has to be cut off.)
- **Emotional arc:** night and mystery, then a welcome, then the tension of the duel, then pride in the academy,
  then the night again (calm, inviting, loopable).

| Section | Bars | Time | Music | Orchestration (ideal) |
|---|---|---|---|---|
| Intro: night court | 1-4 | 0:00 | single stone chime notes D4, A4 far apart; the flick once; a drone (D2+A2) fades in | lithophone, bowed drone (hurdy-gurdy-like or low strings) |
| A1 | 5-12 | 0:12.8 | the full motif (3.2), solo | nyckelharpa (bowed folk fiddle) over a plucked 3+3+2 dulcimer ostinato (D3 A3 D4 / D3 A3 E4 / D3 A3), pizz basses |
| A2 | 13-20 | 0:38.4 | the motif answered: alto flute takes it, a bass clarinet counter-line in contrary motion, frame drum enters (3+3+2: hits on eighths 1, 4, 7) | alto flute, bass clarinet, bassoon bass, dulcimer, frame drum |
| B: the duel | 21-28 | 1:04 | D aeolian (B to Bb): the stroke alone, tossed between two muted horns a bar apart like two duellists; col legno low strings drive 3+3+2; harmony Dm-Bb-Gm-Am | muted horns, low strings col legno, bassoons, frame drum, timpani (short D2/A2 strokes, no rolls) |
| A3: the academy | 29-36 | 1:29.6 | back to dorian: the motif in full, the violins and the first horn at pitch (D4-D5), a second horn and the cellos in unison an octave below (D3-D4, the tenor unison), played forte (ours, fifth round: both horns on the University of Iowa horn, which has every semitone; the first horn leaves the two flicks to the others and plays its breaths mf, ff, ff, mf); dulcimer runs eighths; violas fill the harmony 3.3 (bar 36: Csus4 under the motif's 4-3); contrabass arco on the roots; peak level | violins, horns, cellos, violas, contrabass, dulcimer, harp, bassoon, frame drum, timpani |
| Tail (loop) | 37-53 | 1:55.2 | the night court again: drone, chimes, fragments (stroke, return, the stroke inverted and falling A4 D4 C4 D4) on the fiddle, in two 8-bar variants (Dm / C / Dm / G, then Dm / G / C / Am over the D pedal; the fragments in another order, the stones on other pitches). Bar 37 carries A3's ring-out; the loop is bars 38-53 (the tail from its 2nd bar; bar 53 = its 1st bar again, so it leads back into bar 38) | fiddle, lithophone, drone, harp, cello |

The tail must loop seamlessly at a constant level: no fade, no final cadence; bar 52's last beat is the
pickup (the flick) into bar 37 (and bar 44's into bar 45). Gates on the mix: no bar more than about 4 LU from the
next, no event more than 4 dB over the second before it.

## 5. Battle music: how it works in a round

### 5.1 The round, in bars

- **Clock zero = fight start** (after the bow). The music's bar 1 and the round timer start together. The
  bow itself (up to 3 s, it ends when both have bowed) gets an optional free-time "bow cue" (the flick and
  stroke on one solo instrument over the A drone); it is not on the grid.
- **Layer A: opening and probing.** Players read each other, take cover. Thin, often half-time, mostly low.
- **Layer B: the exchange.** Starts on the next bar line after the first "exchange" event (the first spell hits a
  wizard, or the first cover breaks), or at the map's fixed latest bar (section 6), whichever comes first, and
  never before bar 5. Fuller, full-time, the motif present, still leaving the spell window clear.
- **Pre-final bar.** The bar that ends at 60.0 s is a "breath": a one-bar clip per map that thins the B texture
  to the pulse and leaves its last beat empty.
- **Final test (60.0 s).** The Ward goes out: the effects play the Ward power-down (D5 A4 F4 D4, 70 ms per
  step; sound_style.md section 4). The final-test layer starts on that downbeat with a low hit under 200 Hz (the
  floor drops in as the Ward steps down) and its full drive from beat 2. Darker mode (one note falls, 2.2),
  denser rhythm, a lower bass, the motif in slow low brass. More intense, not much louder (+1 LU over B). No
  "parry rests" any more: everything is exposed.
- **Round end.** On a knockout or the arms rule, the loop fades over 250 ms starting at the deciding hit, and the
  sting starts 300 ms after the hit (after the hitstop and the impact). On time-out (90.0 s, a bar line on every
  map) the final layer ends on its downbeat and the sting starts there. Stings are not on the grid.
- **Stings:** win and lose, 3-6 s, each player hears his own. Win: the flick and stroke landing on the map's
  open chord: 1-5-9 of the mode, plus 13 where the mode's sixth is major (D dorian: D-A-E-B, the "Ordan chord";
  in A phrygian, whose second is flat, 1-5-11: A-E-D). Bright and open. Lose: the stroke turned downward, ending
  on a low dark chord of 1-5 and the final test's lowered note (D-A-Bb in the courtyard). The tail rings to
  silence within 2.5 s.
- **Between rounds (6 s, live):** no new file. The sting is heard whole: the next round is built after it. The engine plays layer A's first 4 bars through a 1.2 kHz
  low-pass at -6 dB, or silence (a choice for the integration and Guy).
- **Next round:** back to layer A, bar 1.

### 5.2 Rules for every battle set

- **Same tempo, same tonic, same bar grid** in A, B, pre-final, final test. Loop points are bar lines.
- **Loops are exact:** a file is exactly N bars long (N x bar samples), with the reverb tail folded onto its head
  ("wrapped") so the seam is invisible. Switching is horizontal (a new layer starts at its bar 1 on the next bar
  line). Our own version also delivers stems (low, pulse, motif, colour) so the integration can add vertical
  layering later.
- **The spell window:** in A and B, no sustained lead line with fundamentals between 700 Hz and 3.5 kHz; the
  motif lives in the tenor and bass registers (cello, bassoon, bass clarinet, horn, trombone) or in short plucked
  notes. Ostinati in the window are damped and quiet. Above 8 kHz almost nothing. Measured targets in 9.2.
- **No masking percussion:** frame drum and timpani strokes are short and sparse; no cymbals at all in battle;
  no rolls; nothing on every sixteenth below 150 Hz.
- **Parry rests:** in A (and on most maps in B) the texture stops for one beat at least every 4 bars, so the
  players hear the room and each other.
- **Map hazards sync** (observatory storm, upside-down hall flips, clock-room gears): the hazard clocks must
  start at fight start, like the music. That is a request to the map builders, listed in section 6.

### 5.3 Godot integration (for the integration task, not this brief's builder)

Godot 4.7 has AudioStreamInteractive (clips with bar-synced transitions) and AudioStreamOggVorbis carries `bpm`,
`beat_count` and `bar_beats`. Each layer is one OGG with those three values set from data/music.json (proposed,
impl: true per CLAUDE.md "no magic numbers"); transitions are "next bar" except the round-end fade. Lab (6/8):
`bpm` 72, `bar_beats` 2. Clock room (5/4): `bpm` 60, `bar_beats` 5.

- **A dedicated Music bus without reverb.** Our files already carry their room (omusic/space.py); a reverb on the
  Music bus would reverberate them twice and smear the spell band. (The current prototype's music.gd puts an
  AudioEffectReverb on its Music bus: remove it for these files.)
- **The duck under spells (required, the long-term fix for masking):** the Music bus is lowered about 4 dB while
  the SFX bus plays a spell or impact, 10 ms attack, 250 ms release: an AudioEffectCompressor on the Music bus with
  `sidechain` = the SFX bus (threshold about -40 dB on the SFX level, ratio high enough to reach 4 dB, attack
  10 ms, release 250 ms), or the same as a scripted volume ramp on each spell event. In the final test the duck
  is 8 dB (its texture is the densest; data/music.json depth_by_layer). Best as a frequency-selective duck: a
  1-4 kHz band of an AudioEffectEQ on the Music bus ramped down on each spell event (with a short look-ahead or a
  near-0 ms attack), so the bass and the air of the music stay. check.spell_masking(duck=...) measures the music
  under this duck against the SFX reel (the gate), check.spell_masking_aligned what it does while each effect
  sounds (9.2); the files are judged both ways.
- **The bar-synced switch fade** (data/music.json `switch_fade_ms` 4): AudioStreamInteractive fades in beats:
  `fade_beats` = 0.0085 at 128 BPM, 0.0067 at 96 BPM, or FADE_DISABLED plus a 4 ms gain ramp.
- **Stems are an alternative set, never mixed with the full files:** they are rendered from the same performance
  but leave the master's filters, compression and limiter out, so a stem sum is not sample-aligned with the full
  mix (a few samples' lag, different lows). Use either the full layer files or all the stems of a layer.

## 6. The ten maps

All layers per map share tempo, tonic and the bar grid. "A, B to final" gives the mode and the falling note.
"Bars to 60 s" is the bar line where the final test lands. Loop = the layer loop length.

| Map | Tempo, meter | Bar (s / samples) | Bars to 60 s | Loop | Mode (A, B to final) | B at the latest |
|---|---|---|---|---|---|---|
| Duel Courtyard | 128, 4/4 (A half-time) | 1.875 / 90000 | 32 | 8 bars = 15 s (ours: B 16 bars, B + B') | D dorian to D aeolian (B to Bb) | bar 9 (15 s) |
| Great Library | 96, 4/4 | 2.5 / 120000 | 24 | 8 bars = 20 s (ours: B 16 bars, B + B') | G dorian to G aeolian (E to Eb) | bar 9 (20 s) |
| Frozen Lake | 64, 4/4 (16ths alive) | 3.75 / 180000 | 16 | 4 bars = 15 s | A aeolian to A phrygian (B to Bb) | bar 5 (15 s) |
| Alchemy Lab | 6/8, dotted quarter 72 | 1.667 / 80000 | 36 | 12 bars = 20 s | C mixolydian to C dorian (E to Eb) | bar 13 (20 s) |
| Greenhouse | 120, 4/4 | 2.0 / 96000 | 30 | 10 bars = 20 s | F lydian to F ionian (B to Bb) | bar 11 (20 s) |
| Founders' Graveyard | 80, 4/4 | 3.0 / 144000 | 20 | 8 bars = 24 s | D aeolian to D phrygian (E to Eb) | bar 7 (18 s) |
| Observatory Roof | 120, 4/4 | 2.0 / 96000 | 30 | 10 bars = 20 s | Bb lydian to Bb ionian (E to Eb) | bar 11 (20 s), fixed |
| Upside-down Hall | 128, 4/4 | 1.875 / 90000 | 32 | 8 bars = 15 s | D dorian to D aeolian (B to Bb) | bar 9 (15 s) |
| Clock Room | 60, 5/4 | 5.0 / 240000 | 12 | 6 bars = 30 s | G mixolydian to G dorian (B to Bb) | bar 5 (20 s) |
| Abyss Bridge | 96, 4/4 (half-time) | 2.5 / 120000 | 24 | 8 bars = 20 s | A phrygian to A locrian (E to Eb) | bar 9 (20 s) |

ABC sketches below use L:1/8 and the map's key; C = C4, `C,` = C3, `c` = C5.

### 6.1 Duel Courtyard (priority 2) - "the fencers"

Moonlit marble courtyard, fountain, columns and arches; the basic fair map. Character: poised, ceremonial,
tense; two fencers circling. Twist: the fencer's step (3+3+2) and the parry rest (the ostinato stops on beat 3 of
every 4th bar). Link: the motif complete, in home key.

- **Layer A (half-time feel, 8 bars):** pizzicato cellos and contrabass on the step `D,,3 D,,3 A,,2`; a damped
  plucked ostinato `D,A,D D,A,E D,A,` (dulcimer or psaltery, quiet); the stroke in augmentation on bassoon and
  bass recorder (one motif bar over two bars): bars 5-8 `D4 A4 | B6 A2`. Harmony: D pedal; bars 5-6 C over D, bar
  7 G over D, bar 8 Dm. Parry rest bars 4 and 8 (beat 3-4 empty except the pizz on beat 1).
- **Layer B (full-time, 8 bars):** frame drum on the step (eighths 1, 4, 7; a soft ghost on 8); cellos
  spiccato eighths on D3-A3; the full motif (3.2) one octave down in the cellos (D3 register), bassoon
  counter-line in contrary motion; a soft horn A2 to D3 in bars 4 and 8. Harmony 3.3. Parry rest bar 8 only.
  Our version (first fix round): B is 16 bars, B + B' (B': the voices exchange, the motif in the bassoon and the
  counter-line in the cellos, the horn calls turned round), so the 45 s of B in a round never repeat verbatim; the
  parry rests (bars 8 and 16) keep a pp low D and the room under them instead of blacking out.
- **Pre-final (1 bar):** pizz D2 on beat 1, the plucked ostinato's first 4 eighths, beats 3-4 silent (ours: a pp
  sul tasto low D holds the breath under it).
- **Final test (D aeolian, 8 bars):** violas and cellos spiccato sixteenths `D,A,D,A, D,A,_B,A,` (B-flat now);
  tenor and bass trombones play the stroke in augmentation `D4 A4 | _B6 A2` (D3 register); timpani D2/A2 short
  strokes on the step; contrabass an octave lower than in B. Harmony Dm | Bb | Gm | Am | Dm | Bb | C | Dm. No rests.
  Our version (first fix round, more intense but not more masking): the cellos' sixteenths in an uneven 3+3+2
  grouping with rests, the violas only marking the step in eighths, both dark (low-passed, presence cut); the
  trombones' stroke covered (cup-mute colour by EQ); frame drum two strokes a bar; timpani on beat 4 every other
  bar. About 4 dB less energy at 1-4 kHz than the first pass. The floor-drop hit is the file's entry bar: the file
  is 9 bars (bar 1 = the layer's bar 1 played fresh plus the hit; bars 2-9 = the loop), loop_offset = bar 2.
  Second fix round (critic: the E/Bb colour bordered on horror; keep it dark but heroic): harmony
  Dm | Bb | C | F | Dm | Bb | C | Dm, so the trombones' return (E G | F) lies on chord tones (no G minor sixth, no
  F rubbing on an E); the cellos' neighbour note is the chord's third (`D,A,D,A, D,A,F,A,`), not the minor sixth
  (the low A-Bb semitone shudder is gone); timpani on chord tones (F2-D3). The lowered Bb stays in the Bb bars and
  the trombones' stroke.
  Third fix round (composition critic: Dm | Bb | C | F was the stock epic minor loop, every chord in root position,
  the bass moving roots each bar): the harmony moves over the tonic, Dm | Bb/D | C/E | Dm/F | Dm | Bb/D | C | Dm,
  the contrabass and the War Tuba's held pedal on D2 D2 E2 F2 D2 D2 C2 D2 (no bIII, no root-position loop); the
  trombones' line is unchanged (Bb-A over Bb/D, E-G over C/E, F over Dm/F, the F-E suspension over C) and now plays
  on the louder trombone layers with a horn in unison under it (no EQ colouring); the spiccato step is the cello
  and viola sections together in D3-C4 (no sixteenths below 150 Hz), hard accents on the 3+3+2 group starts
  against soft short plain strokes (ring 0.08 s, under a sixteenth). The spell window comes from the game's duck
  (5.3) and the arrangement, not from carving the mix.
- **Stings:** win = `A,/C/ D A B` on harp, cello and dulcimer to D-A-E-B held 2 s; lose = `A,/C/ D A _B G F E` to
  D-A-Bb low (cello, bassoon, trombone pp).

### 6.2 Great Library (priority 3) - "the copyist's canon"

Wooden shelves, paper that burns fast, balconies and ladders, animated books. Character: hushed scholarly
suspense, nervous; then fire. Twist: a fugato on the motif (scholars copying each other), ladder figures that
climb one step per bar, a brushed frame drum like turning pages. Link: the motif as a fugue subject.

- **Subject** (K:Gdor, so every B is B-flat; bassoon, 2 bars): `G,3 D E3 D | A,2 C2 B,3 D,/F,/` (degrees
  1-5-6-5 | 2-4-3, then the flick into the next entry). **Answer** (tonal, at the fifth, staying in the mode; bass
  recorder): `D3 A B3 A | E2 G2 F3 A,/C/` (degrees 5-2-3-2 | 6-1-7: D A Bb A | E G F).
- **Layer A (8 bars):** subject (bars 1-2), answer (bars 3-4) over a staccato low harp/pizz pedal `G,,2 z2 D,,2
  z2`; brushed frame drum on 2 and 4, very soft; bars 5-8 free counterpoint of the two voices; parry rests bars 4
  and 8.
- **Layer B (8 bars):** a third voice (cellos) enters with the subject at bar 1; the ladder: pizzicato
  contrabass and cello climb `G, A, _B, C D E F G` one note per bar, one octave below the subject; a plucked low
  harp (C2-C3 range) ticks dotted eighths (ours: not marimba, whose tuned wood knocks sat too close to this map's
  wood-hit and bookshelf effects). Ours is 16 bars, B + B' (the scribes swap desks: the bassoon copies the
  cellos' lines and the cellos the bassoon's; the ladder climbs back down). Harmony implied by the voices: Gm | F | Gm | C | Dm | Gm | C | Gm (C major
  is G dorian's bright chord, as G major is D dorian's).
- **Pre-final:** the ladder's last note alone, then silence (ours: a pp tasto G under it and the bassoon's flick
  D F into the final test's downbeat, pp since the third fix round so the last beat stays a breath). The final
  test file starts with a fresh bar 1 (plus, since the third fix round, the floor giving way: War Tuba and
  contrabass G1 with timpani G2 on the downbeat, once) and loops from bar 2.
- **Final test (G aeolian, E to Eb; the library burns):** stretto: the subject enters every bar (bassoon,
  cellos, bass recorder, trombone in turn), tremolo cellos and contrabass on G2/D3, trombone pedal G1-D2, timpani
  G2/D2 short strokes on 1 and the "and" of 3. Harmony Gm | Eb | Cm | D-minor (Dm, never D major) | Gm | Eb | F | Gm.
  Our version (second fix round, rewritten for drive; the first pass was sustained and sparse, its tremolo and long
  pedals murky): a spiccato cello ostinato in sixteenths with the copyist's dotted-eighth accents (D3-C4, nothing on
  every sixteenth below 150 Hz), contrabass spiccato quarters, a short War Tuba stroke on each downbeat, short
  timpani strokes G2 / D3 on 1 and the "and" of 3, the brushed frame drum; the stretto entries (bassoon, cellos, old
  trombone, horn; the answer over D minor and F) detached, closing in to every half bar in bars 7-8. No tremolo, no
  held pedal. The final file starts with a fresh bar 1 and loops from bar 2.
  Third fix round (composition critic: a 2-bar subject entering every bar on the same degree put each tail a
  second against the next head; the tail's A sounded an unprepared tritone over Eb; timpani on G whatever the
  chord): the harmony is the lament tetrachord Gm | F | Eb | Dm | Gm | F | Eb | Dm (each subject tail A C Bb lands on
  F or D minor, each answer tail Eb G F on Eb or G minor); subject and answer alternate every bar (violas S G3,
  horn A D3, old trombone S G2, cellos A D3, twice), each entry a fifth away in register from the last, and in
  bars 7-8 two-note heads (violas) close in on the half bars; timpani tuned to each chord's root and fifth; the
  ostinato (cello and viola spiccato as one line, each note on the section that has it recorded nearest) rings
  0.09 s, under a sixteenth, its accents on the loud layer. No bassoon in the final (written when the VSCO set had
  nothing between C3 and G3; the Iowa bassoon has, but the final's four entry voices were not re-scored).
- **Stings:** win = the subject's head in octaves ending on G-D-A-E (the open chord in G dorian; ours: G doubled in
  the mid register by cellos G3, a horn G3 + D4 and the harp, after the critic found the G weak there); lose = the
  subject inverted, ending on G-D-Eb low.

### 6.3 Frozen Lake - "what holds, then breaks"

Ice that melts to water and refreezes; who falls in gets wet. Character: cold, wide, still; then cracking, then
flowing. Twist: held notes that break into repeated notes (the ice cracks) and become flowing sixteenths (water).
No glassy or bell shimmer: the ice effects live at 2.5-5.5 kHz and must read. Link: the stroke on bowed psaltery
A E F E (minor sixth), fragments only.

- A: contrabass harmonic pedal A2-E3, low harp sixteenths `A,,E,A,B, CB,A,E,` pp, bowed psaltery holds the stroke.
- B: the pedals crack: repeated eighths, then triplets (the "crack"), low clarinet answers the psaltery.
- Final (A phrygian, Bb): flowing low harp and pizzicato sixteenths, horns and trombones swell the stroke in
  augmentation (A2 E3 F3 E3), the flat second Bb in the bass.
- Stings: win = A-E-B (1-5-9); lose = A-E-Bb (the lowered note).

### 6.4 Alchemy Lab - "the reaction"

Oil and acid jets, explosive bottles. Character: bubbling, mischievous, careful; then it boils over. Twist: 6/8
bubbling arpeggios with a 3/4 hemiola, rare kalimba "drops". Link: the stroke in diminution as the bubbling
figure `C,G,A, G,E,G,` (degrees 1-5-6-5-3-5).

- A: staccato bassoon and pizzicato cellos on the bubbling figure, low clarinet sustains, a kalimba figure once
  every 4 bars (short, pp).
- B: hemiola (3/4 against 6/8) in contrabass, frame drum, the motif in clarinet low register.
- Final (C dorian, Eb): driving 6/8, off-beat low trombone stabs, the bubbling figure doubled two octaves down.
- No flamenco, no "mad scientist" comedy, no glass bottle clinks (the effects' bottles).

### 6.5 Greenhouse - "growth"

Plants that grow from water, a glass roof that a sound spell shatters. Character: organic, warm, humid, then
overgrown. Twist: an additive ostinato that grows one note per bar (F; F G; F G A; F G A C; ...) on low marimba
and folk harp, 10-bar phrases. No glass or bell sounds at all (the roof must be heard). Link: the stroke in F
lydian F C D C with the raised fourth B in the return.

- A: the growing ostinato, clarinet states the motif.
- B: strumstick and cellos join, the ostinato doubles its rate.
- Final (F ionian, Bb): driving plucked sixteenths, horns state the stroke.

### 6.6 Founders' Graveyard - "the heartbeat in the fog"

Fog that hides trails beyond 15 m, graves that raise skeletons. Character: dread, slow, low, close. Twist: a
soft heartbeat on low timpani (D2 dotted: "lub-dub"), slow low cello clusters (D3-E3-F3). No xylophone "bones"
(the bone effects), no organ, no horror stingers. Link: the stroke alone, far away, on bass recorder.

- A: heartbeat, contrabass sul tasto, clusters, distant stroke fragments.
- B: pizzicato eighths creep in, the heartbeat quickens (dotted eighths), low bassoons.
- Final (D phrygian, Eb): the heartbeat swings between D and Eb, trombones on the stroke in augmentation.

### 6.7 Observatory Roof - "the open sky" (free play)

A round roof without railing; a lightning storm every 40 s. Character: vertigo, open sky, gathering storm.
Twist: layer A has no bass (it floats, like the edge); the storm sync: bars 20 and 40 (40 s and 80 s) end with
two silent beats so the lightning lands in a hole; B starts at bar 11 exactly (20 s) so the storm bars fall on
loop boundaries. Map builders: the storm timer starts at fight start. Link: the stroke in horns in open fifths
(Bb F G F).

- A: horns in fifths, low harp figures, no bass.
- B: the bass enters, low strings 3+3+2, frame drum.
- Final (Bb ionian, Eb): driving low strings, the stroke in trombones.

### 6.8 Upside-down Hall - "the mirror" (free play)

Gravity flips every 30 s (16 bars at 128 BPM), with a countdown in the ceiling. Character: disorienting,
playful-dangerous. Twist: mirror counterpoint. D dorian is its own mirror (inverted around D it stays D dorian), so
the motif and its exact inversion (D A B A / D G F G) play together in contrary motion. Two variants of each layer,
"up" and "down": at each flip the voices swap registers (bassoon above, cellos below, then the reverse). The
last bar before a flip has a reversed swell (a reversed harp or piano note) that peaks on the flip. Map builders:
the gravity clock starts at fight start; the integration picks the variant by gravity state. Final test (D
aeolian): the mirror axis moves from D to G (the F-major collection is symmetric around G), sixteenth contrary
motion, low trombones.

### 6.9 Clock Room - "the gears" (free play)

Turning gears that crush, a giant pendulum. Character: mechanical, precise, interlocking. Twist: 60 BPM in 5/4,
one beat per second, like a clock; three plucked ostinati of 3, 4 and 5 eighths (gear ratios) that realign every
60 eighths = 30 s = 6 bars (one loop); a pendulum bass G1-D2 alternating each half bar. Map builders: a pendulum
period of 5 s (one bar) would lock it to the music (a suggestion; tuning value with impl: true). No woodblock
ticks or cuckoos (UI and effects territory); the escapement is a low harpsichord (G2-G3). Link: the stroke as
the 4-note gear (G D E D).

- Final (G dorian, Bb): the gears at double speed (sixteenths), trombones on the downbeats.

### 6.10 Abyss Bridge - "the portals" (free play)

A wooden bridge that breaks over an abyss; fixed portals on both sides. Character: vast depth, vertigo,
displacement. Twist: an echo canon: every harp or psaltery figure returns 3 eighths later on the other side of
the stereo field and an octave away (it went through a portal). A deep pedal (tuba and contrabass, A1, very
soft). Link: the stroke on a solo violin in its low register (A3 E4 F4 E4).

- Final (A locrian, E to Eb): the fifth falls, the floor drops; driving low strings, trombones.

## 7. ElevenLabs requests (the ElevenLabs version)

### 7.1 The request

- **Endpoint:** POST https://api.elevenlabs.io/v1/music (the audio) or /v1/music/detailed (audio plus metadata);
  the session's proxy adds the key (`xi-api-key`); never print or store it.
- **Query:** `output_format=mp3_48000_320` (the highest 48 kHz MP3 the API lists; check for a lossless option
  first) and `enable_logging=false` if the plan allows it.
- **Body:** `{"composition_plan": <plan>, "model_id": <the current music model that accepts chunk plans>}`.
  Composition plans with `chunks` (text, duration_ms, positive_styles, negative_styles, context_adherence) are the
  current API shape (OpenAPI read 2026-12-17); section durations are enforced by those models. The older
  sections-and-lines plan belongs to a deprecated model; do not use it. The plan endpoint (/v1/music/plan) can
  turn a prompt into a plan if a plan misbehaves.
- **Fallback body:** `{"prompt": <prompt>, "music_length_ms": <ms>, "force_instrumental": true}` (only if the plan
  form fails; prompt and plan cannot be mixed).
- **Exact bodies:** tools/music/elevenlabs/<piece>.json, generated by tools/music/el_plans.py from one definition.
  Each file holds the plan, the fallback prompt, the total length and the bar grid for cutting loops. Change the
  .py, rerun it, commit both.
- **Conditioning (optional, for coherence of the set):** the battle pieces may condition their first chunk on
  the ElevenLabs theme (`conditioning_ref: {song_id: <theme's song-id header>, range: bars 5-12 of the theme}`,
  `condition_strength: "low"`) to carry the palette. Try without it first; use it only on the one allowed retry
  if a piece drifts generic.
- **Cost discipline:** generate only the listed pieces, once each; at most one retry per piece for a broken
  result (vocals, wrong tempo by more than 3%, cymbals, a fade-out, a broken section). Priority set: theme
  (140.8 s), courtyard (97.5 s), library (95 s), win and lose stings (6 s each) = about 5.8 minutes of music.
  All maps: about 19 minutes (`python3 tools/music/el_plans.py` prints the totals).
- **Stings:** the ElevenLabs set has two global stings (win, lose) in D, shared by all maps; our own version has
  per-map stings.
- **Credits:** every file's entry in art/CREDITS.md records: ElevenLabs Music, the endpoint, the model id sent,
  the exact plan (path of the JSON and its git commit), seed if any, the song-id, the date, and the plan tier.
  Shipping requires a PAID ElevenLabs plan (commercial use, no attribution); Guy has not confirmed one, and the API
  said the account is on the free tier (402 above). Until he does, ElevenLabs files are previews only.

### 7.2 The prompts and plans (summary; the JSON is exact)

Every plan's chunks exclude (negative styles): vocals, lyrics, singing, choir, humming, spoken word, voice, epic
trailer, braams, hybrid trailer percussion, taiko ensemble, cymbal crashes, cymbal swells, risers, orchestral
hits, drum kit, rock drums, EDM, dubstep, synth lead, electric guitar, chiptune, 8-bit, cartoon, comedic,
celesta, music box, glockenspiel, sleigh bells, whimsical waltz, fairy tale, Christmas, Celtic jig, tavern,
bagpipes, new age, lo-fi; battle pieces also: busy high strings, bright shimmering pads, constant snare, fade out.
The first chunk of each piece carries the palette: instrumental, modal chamber folk orchestra, handcrafted,
nocturnal, dry intimate stone hall, great production quality.

**Main theme** (6 chunks, 140.8 s; bar 3.2 s): Intro: night court (4 bars: stone chimes, drone) / Theme A1 (8 bars:
bowed nyckelharpa melody that leaps a fifth and leans on the sixth, dulcimer 3+3+2) / Theme A2 (8: alto flute
melody, bass clarinet counter-line, frame drum) / Theme B: the duel (8: D minor, col legno, muted horn calls
answering like duellists) / Theme A3: the academy (8: horns and cellos in unison, dulcimer runs, noble but
intimate) / Tail: loopable night (8: drone, chimes, melody fragments, seamless, no fade). Prompt: see
theme.json (1246 characters, written as the same arc).

**Battle pieces** (4 chunks each: Layer A: probing / Layer B: exchange / Final Test: the ward goes out /
Ending; tempo and key named in every chunk; each section 30-40 s so an exact loop can be cut from its middle):

| Piece | BPM, key (A to final) | Section | First-chunk styles (after the palette) | Final-test styles |
|---|---|---|---|---|
| courtyard | 128, D dorian to D minor | 16 bars, 30 s | fencing duel, half-time feel, plucked hammered dulcimer ostinato in 3+3+2, pizzicato cellos and basses, low bassoon, tense, poised | darker, relentless, sixteenth-note low string ostinato, low trombones, short timpani strokes, no pauses |
| library | 96, G dorian to G minor | 12 bars, 30 s | scholarly suspense, two-voice fugato, bassoon and bass recorder, staccato low piano, pizzicato strings, brushed frame drum like turning pages | the library burns, stretto entries, tremolo low strings, low trombone pedal |
| frozen_lake | 64, A minor to A phrygian | 8 bars, 30 s | cold, wide, static frozen pedal tones, harp low sixteenth arpeggios, bowed psaltery, contrabass harmonics | melting into flowing water, flowing low harp and pizzicato sixteenths, low brass swells |
| alchemy_lab | 6/8 at 72, C mixolydian to C dorian | 18 bars, 30 s | 6/8 bubbling, staccato bassoon arpeggios, pizzicato cellos, plucked kalimba accents, mischievous danger, hemiola | boiling over, off-beat low trombone stabs, driving 6/8, acrid |
| greenhouse | 120, F lydian to F major | 15 bars, 30 s | organic growth, additive ostinato growing one note per bar, low marimba, folk harp, clarinet melody | overgrown, driving sixteenth plucks, horn calls |
| graveyard | 80, D minor to D phrygian | 12 bars, 36 s | fog, dread, low heartbeat timpani, contrabass sul tasto, slow low cello clusters, distant bass recorder | the flat second, low trombones, insistent pulse |
| observatory | 120, Bb lydian to Bb major | 15 bars, 30 s | open night sky, vertigo, horns in open fifths, floating without bass, low harp | storm, driving low strings, low trombones |
| upside_hall | 128, D dorian to D minor | 16 bars, 30 s | disorienting, mirror counterpoint, melody and its upside-down inversion together, contrary motion, reversed swells | relentless, contrary-motion sixteenths, low trombones |
| clock_room | 60 in 5/4, G mixolydian to G dorian | 8 bars, 40 s | 5/4, interlocking mechanical ostinati, gears of 3, 4 and 5 notes, low harpsichord, plucked psaltery, pendulum bass | gears at double speed, low trombones on downbeats |
| abyss_bridge | 96, A phrygian to A locrian | 12 bars, 30 s | vast depth, vertigo, deep tuba and contrabass pedal, echo canon between left and right, harp and psaltery | the floor drops, driving low strings, low trombones |
| sting_win_<map> / sting_lose_<map> | each map's own tempo and key (its A key / its final-test key) | 6 s | quick rising flourish to an open luminous chord / the flourish turned downward to a dark unresolved low chord | - |

The ElevenLabs model takes words, not notes: its pieces will have their own melodies, described to match the
motif's shape (a leap of a fifth leaning on the sixth). That is the honest difference between the two versions,
and part of what Guy chooses between.

### 7.3 After generation

1. Measure tempo (beat tracking) and key (chroma). Tempo within 1% of the target: keep. 1-3%: time-stretch to
   the exact tempo (Rubber Band, formant-free, high quality). Over 3%, or the key wrong: the one retry.
2. Find the downbeats; cut each layer's loop (section 6 loop length) from the middle of its section where the
   bar before the loop start best matches the loop's last bar (lowest spectral distance), wrap 1 beat of tail
   onto the head, check the seam (9.4). The ending chunk is the source of the time-out cadence only.
3. Make the pre-final bar from B's last bar with the top bands faded (a 1-bar clip, last beat silent).
4. Check for voices (any formant or word-like content: reject), cymbals (energy above 8 kHz), fades.

## 8. Our own version (code, CC0 samples, our own synthesis)

### 8.1 The pipeline

- **Score as code:** tools/music/score/<piece>.py writes the notes (pitch, start in bars and beats, length,
  velocity, articulation, instrument, pan) from the sketches in sections 3-6. The motif is one shared module, so
  every piece quotes the same notes. Deterministic (seeded humanize shaped like players: each section's habitual
  lag, a drift over a few notes rather than per-note dice; the theme's phrases breathe into their cadences while
  every section start stays on the grid; never on the grid-critical low hits).
- **Renderer (engine 2, tools/music/omusic/render.py):** our own numpy sampler. No note further than 2 semitones from
  a recorded sample (a build error: the score is re-voiced instead); every sample is calibrated (level, speaking
  time, attack end, recorded release), so velocity is a dynamic in dB that picks the layer by its measured level
  (section strings crossfade two layers; long swells crossfade layers with the swell); one source and layer per
  slurred phrase with a continuous expression line; velocity chooses the timbre (the softest layer that needs at
  most 2.5 dB of lift; louder dynamics play a louder layer pulled down, never a soft layer turned up); a round-robin
  pool per note (its takes, its other layers, a second section's takes of the same note) from which the file this
  part has not played on this pitch in the last 2 s plays, else the one heard longest ago (a take rotation, never
  the file just heard); a pitch-shifted neighbouring recording stands in only for a note with a single file
  (fourth fix round: before, fast ostinati were mostly shifted neighbours); drum strokes rotate every take of the
  articulation within 6 dB, ±1 dB and ±10 cents; onsets aligned by each sample's speaking time; legato joins at the attack end with an
  equal-power crossfade and occasional portamento; natural releases from the file's own release; a seating plan
  (pan, width, row) for every section; parts keep their own top end (a gentle high shelf, Part.eq 'hs', where an
  instrument is too present, never a low-pass at 2.5-3 kHz on an attack); parry rests are lifted off, not gated
  (held notes release naturally over 0.3 s, plucks ring 0.2 s into the rest, and the notes before the rest send
  5 dB more to the room, Note.send_db). Optional: write MIDI with mido for checking in a notation viewer.
- **Our own synthesis** where no CC0 sample fits: the lithophone (modal synthesis, the slab undercut like a tuned
  bar so its overtones sit at 3x and 6x, in key on every note, with a 0.2 s trace of the stone's own 2.756x mode;
  the theme only; each stone set to its dynamic whatever its partials), drones (additive, slow bow-noise, gentle
  formant), the reversed swells (reversed samples), and Karplus-Strong for a dulcimer if the psaltery samples do
  not serve.
- **Room:** our own simulated room per piece (omusic/space.py: image-source early reflections for six stage seats
  from the room's geometry, per-row pre-delay and clarity, a statistical late tail), RT60 0.7-0.9 s for the theme
  and most maps, 1.2 s for the graveyard and the abyss, about 0.5 s for the library; plus a quiet longer bloom
  (theme 1.9 s, battle 1.2-1.3 s, about 10 dB under the room: a proposal past this RT rule, for Guy's ear;
  ORDAN_BLOOM=0 turns it off). No third-party IR unless it is CC0 and credited (none is reachable).
- **Stem buses:** 30 Hz high-pass, low-mid clean-up, in battle a wide gentle dip at 2.2 kHz on the motif / pulse /
  colour stems (-2 to -3 dB; the spell band, instead of low-passing the instruments), mono below 120 Hz, glue
  compression (1.5:1, at most 1.5 dB). No deeper carving: the finals' extra -5 dB window at 1.3 and 3 kHz was
  removed (it left them about 20 dB under an orchestral balance at 2-8 kHz, a muffled, notched sound); the room
  for the spells comes from the arrangement and from the game's duck (5.3).
- **Mastering:** high-pass 35 Hz, mono below 120 Hz, gentle bus compression (2:1, 1-2 dB), loudness to target (pyloudnorm),
  true-peak limiter at -1 dBTP (4x oversampled check), 48 kHz.

### 8.2 CC0 sources (both CC0 1.0, verified 2026-12-17)

- **VSCO 2 Community Edition** (github.com/sgossner/VSCO-2-CE, HEAD 440300901dfe): cello section (sustain,
  spiccato, pizzicato, tremolo), solo contrabass (pizz, spiccato, sustain, tremolo), viola and violin sections,
  solo violin, harp, F horn, trumpet, tenor trombone and an older trombone set, tuba, flute, piccolo, oboe,
  clarinet, bassoon, timpani, marimba, xylophone, glockenspiel, upright pianos, organ, and VSCO 1 wood and metal
  percussion. There is no bass clarinet, contrabassoon, alto flute or solo cello.
- **Versilian Community Sample Library, VCSL** (github.com/sgossner/VCSL, HEAD c1ea7bcc3c73): bowed and plucked
  psaltery, dan tranh zither, folk and concert harp, strumstick, harpsichords, upright and grand pianos, baroque
  recorders (soprano to bass), ocarina, kalimbas and mbiras, balafon, marimba, vibraphone, hand chimes, tubular
  bells, wine glasses (friction), frame drum, darbuka, slit drum, timpani, bass drums, gongs.
- **More sets (fifth round, LIBRARIES.md):** the University of Iowa Musical Instrument Samples (French horn and
  bassoon, every semitone at pp / mf / ff; an unrestricted-use statement, not CC0, quoted in LIBRARIES.md 2.1 and
  art/CREDITS.md) and Karoryfer's D. Smolken Double Bass (CC0; its pizzicato takes join the contrabass pizz's
  round-robin pool). The Iowa horn plays the theme's climax at pitch; the Iowa bassoon is every bassoon line (VSCO's
  staccato bassoon stays), so the lines re-voiced around VSCO's missing E3 are back in their written octaves.
- **Ideal to CC0 mapping:**

| Ideal | Our version |
|---|---|
| hammered dulcimer | plucked psaltery (VCSL), damped; or our Karplus-Strong dulcimer |
| nyckelharpa | bowed psaltery (VCSL) for the theme; solo violin low register (VSCO) if the psaltery's range fails |
| hurdy-gurdy drone | cello section and contrabass sustains plus our additive drone |
| bass clarinet, alto flute | bass recorder and tenor recorder (VCSL), clarinet low register (VSCO) |
| low brass | F horn, tenor trombone, tuba (VSCO) |
| frame drum | VCSL frame drum |
| lithophone | our modal synthesis (theme only) |

Download the two repositories into their own empty folder (untrusted data; read with python -I), use only the
files a piece needs, and credit every instrument folder used in art/CREDITS.md (library, commit, folder, CC0).
The samples are not committed: only the rendered music is.

## 9. Technical targets and the music critic

### 9.1 Loudness and format

| Item | Target |
|---|---|
| Main theme | -16 LUFS-I (whole file), true peak -1 dBTP or lower |
| Battle layers | B = -18 LUFS-I; A = -19 (±0.5); final test = -17 (±0.5); pre-final bar -21; per map the layers average -18 |
| Stings | -18 LUFS-I over the sting, true peak -1 dBTP |
| Format | 48 kHz, stereo. Game: OGG Vorbis q5 (art/music/*.ogg). Previews: MP3 320 kbps |

### 9.2 The spell window and the band rules (battle layers; measured with the same tools as sound_style.md section 7)

- Energy share 700 Hz-3.5 kHz: -8 dB or lower in A and B, -6 dB or lower in the final test. (A first target;
  calibrate once on the first renders against the courtyard's effects, then fix it in this table.)
- Energy above 8 kHz: -24 dB share or lower. Below 40 Hz: -30 dB or lower.
- No event above 8 kHz louder than -30 dBFS (no cymbals).
- Parry rests: at least one beat every 4 bars where the music's short-term loudness falls 10 LU or more (A; and
  B except the final test). Nothing is played into a rest (no pad under it): the rest is the room's own decay.
- Spell masking (the critic's measure, check.spell_masking against the SFX reel): under 15 % of spell events hidden
  and a median gap over 8 dB in every battle layer, measured both with and without the game's duck (5.3). This is
  the gate. Beside it, check.spell_masking_aligned (fourth fix round, from the game-fit critic): the same events,
  each one's onset placed where the effect's 1-4 kHz envelope reaches 10 dB under its peak, the effect against the
  (ducked) music over the 80 ms after it. The gate's windows start before the effect sounds, where no duck can act,
  so a deeper duck barely moves the gate; the aligned column shows what the duck does while the effect sounds. The
  gate's metric was not changed. The duck is per layer: 4 dB in A, B and the pre-final, 8 dB in the final test
  (data/music.json integration.duck_under_sfx.depth_by_layer), best as a frequency-selective 1-4 kHz duck.
  Status: measured in each build (screens/audio/music_ours_report.json: spell_masking, spell_masking_ducked,
  spell_masking_aligned, spell_masking_aligned_ducked) and in the round's report to Guy. The finals do not pass
  the gate: under 15 % there needs the music's 1-4 kHz band about 4-5 dB lower again, i.e. darker music, which the
  production critic heard as muffled; their room comes from per-part dips (about 3 dB on the brass and strings
  carrying the stretto / stroke, the contrabass bow noise) and the deeper duck. Guy decides by ear.

### 9.3 The independent music critic

An agent that never built the piece judges each delivery (spectrograms, waveforms, the measurements above, and
the notes from the score) and answers:

1. Is it Ordan (section 1)? Chamber, crafted, modal, made of pieces; would it fit a night academy of stone and
   wood? Is any palette slip present (2.5)?
2. Originality: the motif check (3.4); no recognisable quote of a famous theme; no wizard-school clichés.
3. No voices of any kind; no words.
4. The key rule (2.3) and the final-test rule (2.2); tempo and bar grid exact.
5. The spell window and band rules (9.2); no masking percussion; nothing imitating the effects (2.5).
6. Loops: seams (9.4), layers in sync (A, B and final test switched at any bar line sound continuous).
7. Arc: does the final test lift? Do the stings read as win and lose in under 1 s?

Findings go back to the builder until it passes; what cannot pass is reported to Guy honestly.

### 9.4 Loop seam test

Concatenate each loop 3 times; at both seams: no sample discontinuity above 0.01 (no click); RMS step between
the 100 ms before and after the seam 1 dB or less; spectral flux at the seam no more than 1.5 x the median flux of
the other bar lines; and look at the waveform and the spectrogram around the seams (images in
screens/audio/). Also switch A to B to pre-final to final at bar lines and check the joins the same way.

## 10. Delivery

### 10.1 Files

| Path | What |
|---|---|
| art/music/theme_own.ogg, theme_el.ogg | main theme, plays once, loops its tail (ours: from bar 38, 118.4 s) |
| (our first pass) | our files live in art/music/ours/ (theme_own.ogg, <map>_<layer>_own.ogg, stems/); built by tools/music/build_ours.py |
| art/music/<map>_a_own.ogg, _b_, _prefinal_, _final_, _win_, _lose_ | our battle set per map |
| art/music/<map>_a_el.ogg, _b_, _prefinal_, _final_ | the ElevenLabs battle set per map |
| art/music/sting_win_<map>_el.ogg, sting_lose_<map>_el.ogg | the ElevenLabs stings, one pair per map in its key and tempo |
| data/music.json (proposed) | per file: bpm, bar_beats, beat_count, loop offset, mode, LUFS, source |
| tools/music/ | el_plans.py and elevenlabs/*.json (done), score/, render.py, master.py, check.py |
| screens/audio/ | MP3 previews, spectrograms and seam images, and a choice page for Guy |
| art/CREDITS.md | every file's source (8.2 or 7.1) |

Map ids: courtyard, library, frozen_lake, alchemy_lab, greenhouse, graveyard, observatory, upside_hall,
clock_room, abyss_bridge.

### 10.2 What Guy chooses

For each piece (theme, courtyard, library), Guy hears the two versions side by side: the theme in full, and for a
battle set a 90 s "round" render (A until 15-20 s, B, pre-final, final test from 60 s, a win sting), the same
round for both. He may choose per piece (for example our theme and ElevenLabs battle music). His choice sets the
direction for the other eight maps.
