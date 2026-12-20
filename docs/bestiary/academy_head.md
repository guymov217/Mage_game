# Academy Rector (`academy_head`): the duel that ends the trials

DESIGN: "הבסטיארי הקסום" ("ראש האקדמיה: דו-קרב הסיום"). Data: `data/creatures/bestiary/academy_head.json` (every number). Trial chapter 8, the last room. She is a **wizard, not a creature**: this file is the encounter design only. The body, the spells and their numbers are the wizard's and the spell system's.

Every trial ends at the Rector's door. She is the academy's head, an old duellist, and she does not set puzzles. She fights a fair duel under the PvP rules, with the same body, the same spells and the same limits as the player. Her three rounds are an exam of the chapters behind him: first the basics, then the counter, then everything. She is the bridge from the trials to PvP. Beat her and the academy's seal is yours, and the duel hall is open.

## 1. Concept, silhouette, matter, readability, colour

- **Body:** the wizard body (Physique "human": FineBody / FineHead / FineSmooth at half-size voxels), slender and upright, an original older face with a strong nose and short grey hair under a tall hat; a loose robe to the shins with wide sleeves, a sash with the academy's knot, boots; never blocky, never a gladiator
- **Silhouette mark:** a tall hat with a broad, slightly bent brim and a long sash end that streams behind her: one read from 12 m that no student's wizard has
- **Colour rule:** no accent of her own: like every wizard, the only saturated colour on her is her magic (the wand's light thread, glyphs and spells in school colours); she separates from the hall by value (the pale collar and cuffs against the dark robe)

| key | colour | role |
| --- | --- | --- |
| robe | `#34343e` | charcoal-indigo robe |
| trim | `#8a7a5a` | old gold thread at hems and cuffs |
| collar | `#c0b8a8` | a pale linen collar and cuffs (value contrast at her head and hands) |
| hat | `#2a2830` | the tall hat |
| sash | `#4a4250` | the sash with the academy's knot |
| boots | `#5a5048` | worn leather boots |

## 2. Body

The standard wizard body with Wrecksmith's full inside (flesh, bones that crack and break, organs); every PvP body rule applies to her unchanged: voxel loss at every hit, clothes break first, knockback by spell power and blasts, two-stage severing of any part from any angle, the body cut in two; a severed head or a killing blow ends the round, as in PvP. Mass 59.3 kg (the measured wizard). Between rounds she and the player are made whole, as between PvP rounds.

## 3. Animation set

The wizard's full set, unchanged: idle, walk and run with IK feet, turn, the conducting wand arm while drawing, hold and aim, release, the Ward, dodge step, hurt flinch by direction and strength, stagger, knockdown and get-up through the ragdoll and the knockback model, death; all physics as for any wizard. Her own:

| state | keys (s) | what the player sees |
| --- | --- | --- |
| intro_bow | 0 / 1 / 2 / 3 | she walks to her mark, plants her wand point-down, bows from the waist, then lifts the wand to her brow in the academy's salute and steps into her stance |
| round_theme | 0 / 0.6 / 1.2 | between rounds she raises one, two or three fingers: the theme of the next round |
| round_won | 0 / 0.8 | she lowers her wand and inclines her head to the player |
| round_lost | 0 / 1 / 1.8 | she rises from where the round left her, straightens her hat, and nods: well struck |
| yield | 0 / 1.2 / 2.5 / 4 | when the player wins the duel she lowers to one knee, lays her wand flat on her palms and offers the salute; the hall's banners lift and the academy's seal appears above the player |
| feint | 0 / 0.5 / 0.7 | she begins a glyph with a full arm and cancels it with a flick (the cancel's grey fade), watching for the player's counter (round 3 only, on normal and hard) |

## 4. The duel and her moves

- **Where:** the academy's great hall, cleared for the exam: a 12 m duel lane between two rows of pillars (breakable masonry), banners, a gallery above (breakable wooden floor), the academy's ward as the bound
- **Format:** a duel under the PvP rules, best of three rounds (duel.rounds_to_win 2), 90 s rounds (duel.round_s); between rounds she announces the next round's theme with a gesture (no speech): one raised finger, two, three; at most 2 summons, 6 creatures per wizard; her glyphs are shown at 0.15 of the screen height at 12 m; offline: the trial keeps hitstop (Guy, 18 Dec: only networked duels drop it).

| round | theme | what she does | the lesson |
| --- | --- | --- | --- |
| 1. foundations | the first chapters: fire, earth, water, air, ice, lightning, telekinesis and levitation; Bolt, Burst, Wall, Beam, Rune and Raise; single glyphs, no chains | keeps 8-10 m, opens with a slow Bolt the player can read and counter, raises a Wall when the player charges an orb, and lets the player strike first | read her glyph, counter it, punish her recovery |
| 2. counters | the counter glyph and the middle chapters: everything above plus necromancy, life, psychic, shadow and Imbue; chains of two | reads the player's glyph as he draws it, as a human does, and answers the ones she can reach with their counter (a deflect: slow Bolts on every tier, medium ones on normal and hard, any held orb), lays runes on the paths between pillars, imbues her wand with the counter of the player's most-used school | vary your spells (the Mirror Double's lesson), feint, chain |
| 3. everything | every school the trials taught (arcane, blood, time and the advanced schools of chapter 8 too), draw-then-aim with held orbs, summons | holds charged orbs and fires on the player's openings, chains three glyphs, summons a glyph-moth swarm (one beasts cast, three moths, as glyph_moth.md 7; within the caps) and later a foldling, uses the gallery and breaks pillars onto the lane, and cancels a glyph on purpose to bait a counter (a feint) | all of it, under pressure |

She has no moves of her own beyond a wizard's: every spell is drawn by her bot as strokes through the recognizer (the bot rule), at a human drawing speed, shown to the player at the read size; its numbers (mana, power, push tier, voxel loss) are the spell system's, so her spells hit exactly as the player's do. Her tell is her drawing: no spell leaves her wand less than the tier's minimum drawing time after its first stroke.

| move | tell (s) | what it is |
| --- | --- | --- |
| reading_bolt | 0.8 | a single-glyph Bolt, drawn in full view; on the first round she draws slowly so the player can read and counter it |
| counter_deflect | 0.55 | she reads the player's glyph as it is drawn, as a human does (only after its distinguishing stroke and her reaction time), draws the counter symbol in full view and finishes it inside the 0.7 s window before his spell arrives (DESIGN's counter rule); she can reach slow Bolts on every tier, medium ones on normal and hard, and any held orb |
| rune_line | 1 | a Rune laid on a path between pillars; waiting runes are visible at every range (faint past 8 m) |
| held_orb | 0.9 | draw-then-aim: she draws, holds the charged orb at her wand tip (visible) and fires on an opening, before the 1.5 s auto-fire |
| chain | 1.4 | a chain of two (round 2) or three (round 3) glyphs with comma pauses the player can see |
| summon | 1 | the beasts school: one glyph-moth swarm (one cast, three moths, as glyph_moth.md 7), then a foldling, within duel.max_summons and the 6-creature cap; they read only the player's strokes and vanish if she falls |
| structure_break | 0.8 | an earth or telekinesis spell at a pillar's cracked drum: the pillar falls across the lane (everything breaks) |
| feint | 0.5 | a deliberate cancel to bait a counter (round 3 only, on normal and hard) |

## 5. What she tests

She tests the whole loop of a duel: read the foe's glyph at the read size, counter it, draw-then-aim, chain, use cover and break it. Her bot is held to human limits: a reaction floor of 0.25 s, a minimum drawing time, and no knowledge of a glyph beyond what its drawn shape shows: she may commit to a counter only after the stroke that tells the glyph apart, plus her reaction time, and never from the recognizer's answer. Every spell she casts is drawn as strokes through the recognizer, so she can fail a glyph as a person can (her accuracy per tier).

## 6. AI

A duel bot, not a creature AI. It plans a spell for the round's theme and the range, draws it, holds or releases it, and answers the player's released spells with counters, the Ward or a step. It moves to keep a line and to deny the player's cover.

| state | enter when | leave when |
| --- | --- | --- |
| intro | the duel starts | 3.0 s |
| spacing | nothing to answer | a plan is chosen (draw) or a threat is seen (defend) |
| draw | a plan: the spell for the current round and range | the glyph is finished (hold or release) or she is interrupted (a hit cuts her stroke as it would the player's) |
| hold | a charged orb is waiting | an opening (the player recovering, drawing, or out of cover), or the auto-fire |
| release | hold done or a quick cast | the spell leaves |
| counter | the player's stroke has passed its distinguishing stroke and her reaction time has passed (a held orb counts: she has seen it drawn) | the counter is finished inside the 0.7 s window before impact (a deflect), or the spell lands first (too late) |
| ward | a spell she cannot counter will hit and she has focus | the Ward is spent |
| dodge | a spell will hit and the Ward is not worth it | the step |
| reposition | the player has cover she cannot hit around, or she is under the gallery's edge | a new line |
| summon | round 3, fewer than 2 summons, the player at range | the cast |
| between_rounds | a round ends | the theme gesture |
| yield | the player wins two rounds | - |

- **Target:** the player only (single player); summons read only the player's strokes
- **Spacing:** round 1: 8-10 m; round 2: 6-9 m, closing behind runes; round 3: any range, closing when the player holds an orb behind cover
- **Cover:** she uses pillars and her own Walls and Raises as cover, breaks the player's cover with earth and telekinesis, and drops pillars across the lane
- **Fairness:** she sees what a human foe sees and reads it as a human does: the player's drawn glyph at the read size as it is drawn, his held orb, his position. She may commit to a counter only after his stroke has passed the glyph's distinguishing stroke (the point after which its drawn shape can no longer be another symbol of the round's pool) plus her reaction time; she never uses the recognizer's answer, before or after the release, and every reaction waits at least the tier's reaction time after the event it reacts to
- **Floors:** reaction never under 0.25 s; no glyph finished in under 0.5 s.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| draw_speed_k | 0.85 | 0.7 | 0.95 | 1.15 |
| accuracy | 0.85 | 0.8 | 0.88 | 0.93 |
| reaction_s | 0.45 | 0.6 | 0.38 | 0.28 |
| counter_chance | 0.5 | 0.25 | 0.6 | 0.8 |
| min_draw_s | 0.8 | 1 | 0.7 | 0.55 |
| feints | False | False | True | True |
| counter_draw_s | 0.55 | 0.6 | 0.5 | 0.5 |

**Reward.** The academy's seal (the trials are complete; the book's last page) and the Rector as a rematch in the hub's duel hall. Core: none: she is a wizard, not a creature (cores come from bosses).

## 7. Where she appears

- **Trials:** the end of chapter 8 and of the trials: after the Forgotten Lecturer, the great hall
- **Waves:** not in the waves (creatures only); her bot profile is the template for wizard bots in duels against bots
- **Deathmatch:** not in deathmatch
- **Summon:** not summonable (a wizard)
- **Hub:** after the trials, a rematch at easy, normal or hard in the hub's duel hall (the academy is the menu)

## 8. Sound and VFX cues

| cue | what it is |
| --- | --- |
| voice | her breaths, efforts, pain and the quiet wordless mumble are built from real CC0 human recordings of a woman, as for every wizard: never AI, never text-to-speech; she never speaks words. Source: Warfork's female player voices (CC0, already used and credited for Medusa in art/CREDITS.md) for efforts, pain and death, pitched to her age with the formants kept; the wordless mumble needs a woman's CC0 mumble set that the voice work has not sourced yet (a dependency of this encounter) |
| spells | her spells sound exactly as the player's (the same cues) |
| steps | boots on the hall's stone |
| bell | the academy bell once at the start of each round (CC0 bell, L1) |
| ward | the academy ward's chime when a round ends |
| hall | the hall's ambience: banners, a draught, the gallery's creak |

Her VFX are the player's: her light thread, glyphs, spells, wounds and Ward are the standard ones. Only the academy's seal at the end (a ring of the 27 school symbols in their colours, rising above the player) is hers.

## 9. Tests and shots

- `test_head_draws (gate)`:
  - every spell she casts comes from strokes through the recognizer (no SpellSpec built directly)
  - each glyph is presented at >= 15% of the player's screen height at 12 m
- `test_head_fair (gate)`:
  - she never commits to a counter before the player's stroke passes its distinguishing stroke plus reaction_s (>= 0.25 s on every tier), and never from the recognizer's result
  - no cast of hers leaves the wand < min_draw_s after its first stroke; no counter symbol is finished in < counter_draw_s
  - with the recorded-stroke corpus: per tier, the speed classes she can counter match ai.counter.result
- `test_head_rounds (gate)`:
  - best of three, 90 s rounds; round 1 uses only the first chapters' schools and no chains; round 3 summons within duel.max_summons (one moth swarm cast, one foldling cast) and the 6-creature cap; feints only in round 3 on normal and hard
- `test_head_rules (gate)`:
  - voxel loss, clothes, knockback and two-stage severing apply to her exactly as to the player (the PvP suites run with her as the foe)
- `test_head_determinism (gate)`:
  - the same seed and the same player input give the same duel, tick for tick

**Shots the renders must show:**

- the intro bow and salute in the great hall
- her glyph mid-draw from the player's camera at 12 m (read size)
- a counter deflect of the player's Bolt
- a pillar dropped across the lane
- her glyph-moth swarm (three moths) in round 3
- the yield and the academy's seal

## 10. Today on beasts/chapter1

Today nothing exists: the trials end at the Forgotten Lecturer (creature_director.gd), and docs/CREATURE_TRIALS.md:112 lists the Rector's duel as a separate system. To build: the duel bot (strokes through the recognizer at the tier's drawing speed and accuracy), the great hall exam room, the three round themes, her look in the wizard maker's tech, and her name in i18n with its 16 translations.

## 11. Answers to the critique of 80f0414 (late group)

### 11.1 Her counter can happen (finding 1)

The old rule (react only after the release, then a 0.6 s counter) put her counter about 1.05 s after the release, while a Bolt crosses the 12 m lane in 0.40-0.86 s (`spell.bolt_speed_mps` 14 / 22 / 30 by stroke speed): the counter could never land and round 2 could not work. Now she reads the glyph the way a human foe does:

- She watches the drawn trace (at the read size) and may commit to a counter only after the player's stroke has passed the glyph's **distinguishing stroke** (the point after which its drawn shape can no longer be another symbol of the round's pool; precomputed per template) **plus her reaction time**. She never uses the recognizer's answer, before or after the release.
- She draws a **bare counter symbol** (no form, no ending) in full view in `counter_draw_s` (0.55 trials, 0.6 easy, 0.5 normal and hard; never under the 0.5 s floor). `min_draw_s` stays the floor for her casts (glyph and ending), so the counter's tell no longer sits below it.
- DESIGN's window ("a counter stroke that ends within 0.7 s before the foe's spell hits deflects it"): she draws the counter to its last stroke and finishes it once his spell is inside the window, before impact. (The critique read the window as "at least 0.7 s before impact"; DESIGN 939 says within the last 0.7 s. Either way the counter must be finished before impact, which is what the check below tests.)

The check (`ai.counter`): ready = glyph_s x tell_frac + reaction_s + counter_draw_s, against impact = glyph_s + 12 m / speed, with 0.05 s to spare. Assumed glyph_s 1.0 s (a median single glyph with its ending) and tell_frac 0.6 until the recorded-stroke corpus exists; the build re-runs it on recorded human strokes.

| tier | reaction s | counter draw s | ready s | slow / medium / fast (impact - margin, can she?) |
| --- | --- | --- | --- | --- |
| trials | 0.45 | 0.55 | 1.60 | slow 1.81 yes / medium 1.50 no / fast 1.35 no |
| easy | 0.6 | 0.6 | 1.80 | slow 1.81 yes / medium 1.50 no / fast 1.35 no |
| normal | 0.38 | 0.5 | 1.48 | slow 1.81 yes / medium 1.50 yes / fast 1.35 no |
| hard | 0.28 | 0.5 | 1.38 | slow 1.81 yes / medium 1.50 yes / fast 1.35 no |

So round 2 teaches what a human counter-player teaches: a slow stroke makes a slow Bolt she can read and answer, a held orb gives her time to read it; draw fast, release at once, or feint. `counter_chance` is now a real number on every tier.

### 11.2 Findings answered

| finding | answer |
| --- | --- |
| 1 her counter can never happen | 11.1: she reads the drawn shape after the distinguishing stroke plus reaction, draws a bare counter symbol, and the arithmetic fits on every tier for slow Bolts and on normal and hard for medium ones; `test_rector_counter_fits` |
| 1 "sees the glyph at read size yet must ignore it" | she uses it, as a human does; the recognizer's answer is what she never uses |
| 1 counter tell below min_draw_s | the counter is a bare symbol with its own `counter_draw_s` (>= the 0.5 s floor); `min_draw_s` is for casts |
| 15 summons | one beasts cast makes the three-moth swarm, the second cast the foldling: two casts, within `duel.max_summons` 2 |
| 15 feints | round 3 only, on normal and hard (the table and the move now say the same) |
| 15 her voice | a woman's voice: Warfork's female player voices (CC0, already credited for Medusa) for efforts, pain and death; a woman's CC0 wordless-mumble set is a sourcing dependency still open (`sounds.voice_dependency`) |
| 5 four glyph-read fights in a row | the Mirror Double's first verb is now habit and the mirror law (mirror_double.md 11.2), so the Echo, the Double, the Lecturer and the Rector ask four different things |

