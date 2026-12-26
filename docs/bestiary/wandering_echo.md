# Wandering Echo (`wandering_echo`): detailed design

**The story's fight (25 Dec, [living_fights.md](living_fights.md)):** after the first right answer the fight goes on: broken, it runs the way he has just gone.

DESIGN: "הבסטיארי הקסום" (table row and "הד תועה: העיצוב המפורט"). Data: `data/creatures/bestiary/wandering_echo.json` (every number). Trial chapter 7. Disrupts: **the release (whatever is cast near it comes back)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

Sometimes a spell is begun and never ended: the wizard is hit, cancels, or runs. Its trace should fade grey and vanish. In the academy's oldest halls some did not: they hardened into glassy ribbons that loop through the air looking for an ending. A Wandering Echo repeats what it hears: any spell cast near it is drawn again inside it and cast back at its caster a second later. A deliberate cancel near it gives it the ending it lacks, and it unravels.

## 1. Concept, silhouette, matter, readability, colour

It speaks the wand trace's own language, greyed: a square ribbon with a bright core, looping like an unfinished glyph. That keeps it far from air (open, dusty, gusting) and telekinesis (closed violet rings). When it holds a spell it takes that spell's colour, and the glyph it re-draws is presented at the read size a foe uses, so the player sees what is coming back.

- **Silhouette:** a looping scribble of square-section ribbon hanging in the air at head height, like a glyph drawn by a hand that never lifted; a brighter core strand runs inside the ribbon; a slow pulse travels along it
- **Original:** not a ghost or a spirit: it is a wand trace that never ended. It speaks the wand line's own visual language (constant square ribbon with a bright core, greyed like a cancelled trace), so it is never mistaken for air (open dusty gusts) or telekinesis (closed violet rings)
- **Size:** 1.534 x 1.248 x 1.118 m (voxel 0.026 m). From the foe camera at 12 m: 74.6 x 60.7 x 54.3 px (minimum 10 px).
- **Accent:** `core`, `motes` cover at least 0.1 of the silhouette at L* >= 82. Accent family: cold cyan-white, used by no other creature.

| key | colour | role |
| --- | --- | --- |
| ribbon | `#a4a0a8` | trace-glass, the greyed line (shaded, slightly translucent) |
| ribbon_dark | `#5c6878` | the far loops and the inner faces |
| ribbon_edge | `#c8c0b0` | lit edges of the ribbon |
| core | `#c8eeff` | the bright core strand (accent) |
| motes | `#c4e8fb` | the drifting motes round it (accent; was #ccddee, 10.7 from metal) |

## 2. Body plan and rig

**Inside:** never hollow: trace-glass all the way through, a brittle faintly luminous solid ribbon 3 to 7 cells thick with a brighter core strand through its whole length; a cut or a crater opens onto the bright core, a shatter breaks it into ribbon pieces

Trace-glass is solid: earth breaks it best, fire washes over it, and a frozen echo shatters. Three hinged groups (the arc, the afterimage loop, the curl) give it loops that can be broken off; the core arc is the life.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| arc (root: arc, undertow, spell_line) | 1.7 | trace-glass, core strand | root | the root: when it has lost 60% it shatters (dead) |
| afterimage (with rebound) | 0.8 | trace-glass | hinge on `arc`, axis z, limit 1.3 rad, kp 16 / kd 1 | snaps off at the hinge at 2 strikes (glass breaks in one blow if it is frozen) |
| curl (with edge) | 0.5 | trace-glass | hinge on `arc`, axis z, limit 1.3 rad, kp 24 / kd 1 | snaps off at 2 strikes; without its curl it has no lash |

- **Total mass:** 3 kg. **Wear rule:** dies when the arc has lost 60% of its cells or when it unravels (a cancel within 7 m) or is shattered by sound; trace-glass takes x0.6 from most hits (it is light, hardened) and x1.5 from blunt matter
- **Poise (pushes on it):** 3 kg floating: a small bolt (12.6 N s, dv 8.4) throws it; it drifts back to its orbit at 1.2 m/s and keeps echoing from wherever it is

| how it died | what it leaves |
| --- | --- |
| unravelled (cancel) | the ribbon untangles into a straight line, greys and fades over 0.8 s like a cancelled trace, then falls as fine glass flakes |
| shattered | ribbon pieces fall and tinkle (real pieces, sleeping 10 s); the core fades |
| silenced by sound | the loops stop pulsing, crack along the core and fall apart |
| frozen | frosted pieces |
| in the trials | the core strand flies to the book |

## 3. Animation set

Most of its life is procedural: a pulse running along the ribbon, loops lagging as it turns. The re-draw is the readable state: the copied glyph drawn stroke by stroke inside the spiral over 0.6 s.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| drift | 1.2 | 10.5 | no gravity; orbits its target at 3.8 m (creature_ai.json circling) with a 0.36 m bob; the pulse along its ribbon travels 1.5 m/s |
| reposition | 2 | 1 | when the caster is behind cover it slides to see him before it fires |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 2 / 4 | 0.3 | procedural (ribbon pulse) + keyed | variants: loop (a pulse runs along the ribbon), mutter (it re-draws the last cancelled glyph near it in grey, harmless, every 4 s), settle (loops slowly close and open) |
| locomotion | 0 / 5.25 / 10.5 | 0.3 | procedural | the whole spiral turns slowly as it drifts; loops lag behind like ribbon |
| turn | 0 / 0.4 | 0.2 | procedural | the core loop faces the caster; the outer loops swing round after it |
| alert | 0 / 0.4 | 0.1 | keyed | listen: a spell released within 10 m: the loops draw tight and quiver toward the caster for 0.4 s |
| attack_anticipation | 0 / 0.3 / 0.6 | 0.05 | keyed + the glyph's own stroke | echo: inside its spiral the heard glyph is drawn again in its school colour, over 0.6 s, at the size a foe reads at 12 m |
| attack_active | 0 / 0.1 | 0 | keyed | the drawn glyph snaps into the core and the copy leaves along the caster's line |
| attack_recovery | 0 / 0.5 | 0.1 | keyed | the ribbon dims and loosens; the colour drains back to grey |
| unravel | 0 / 0.8 | 0 | keyed | a cancel within 7 m: the knot pulls straight into one line, greys and fades |
| silenced | 0 / 6 | 0.1 | keyed | the pulse stops, the loops hang still and grey for 6 s |
| hurt_flinch | 0 / 0.1 / 0.3 | 0 | physics + springs | the struck loop jerks away and rings, cracks spread from the crater |
| stagger | 0 / 0.5 | 0 | physics | thrown, the loops whip and settle |
| knockdown_getup | 0 / 0.4 / 1.2 / 1.6 | 0 | physics + keyed re-draw | knocked to the floor it clatters and falls apart into loose loops; then it re-forms loop by loop from the floor, each loop redrawn like a trace (a bright head running along it), and lifts back to 1.62 m over 1.2 s (critique L6: not the eater's rise) |
| death | 0 / 0.3 / 0.8 | 0 | physics + keyed by cause | unravelled, shattered, silenced or frozen as in the remains table |

### Attack pose tracks (critique C2)

Every attack has its own track in `attacks.<id>.anim` (data). Joint targets are radians on the rig channels below (a slider is in metres), root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the telegraph; active and recovery keys are seconds from the end of the anticipation. **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose telegraph is longer or shorter, the hold grows or shrinks by the difference and every key after it moves with it. The gate test checks that the last anticipation key equals the telegraph and that the hold survives on every tier.

Rig channels (limit, rad): `afterimage` 1.3, `curl` 1.3. the ribbon pulse and loop lag are procedural on top.

**Echo (re-cast)** (telegraph 0.6 s; hold 0.1-0.5 s; strike frame +0 s, contact frame +0 s; follow-through 0.3 rad overshoot, settles in 0.25 s). Tier telegraphs (`redraw_s`): trials 0.6, easy 0.9, normal 0.6, hard 0.45 s. the loops draw tight toward the caster, the glyph is re-drawn stroke by stroke inside the spiral (the hold: the replay is time-stretched to the tier's redraw time, 0.45-0.9 s), the copy snaps out with a recoil of the whole spiral

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | afterimage 0.6, curl 0.8 | [0, 0, 0.05] |
| anticipation | 0.1 | afterimage 0.6, curl 0.8 | [0, 0, 0.05] |
| anticipation | 0.5 | afterimage 0.65, curl 0.9 | [0, 0, 0.05] |
| anticipation | 0.6 | afterimage 0.7, curl 1 | [0, 0, 0.06] |
| active | 0 | afterimage -0.3, curl -0.5 | [0, 0, -0.08] |
| active | 0.1 | afterimage -0.2, curl -0.3 | [0, 0, -0.05] |
| recovery | 0 | afterimage 0.1, curl 0.1 | - |
| recovery | 0.5 | all 0 (rest) | - |

**Unravel lash** (telegraph 0.45 s; hold 0.15-0.35 s; strike frame +0 s, contact frame +0.06 s; follow-through 0.35 rad overshoot, settles in 0.2 s). the curl's end pulls back and brightens (the hold), whips through 2.4 rad and the glass edge lands at 0.06 s; it rings and settles

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.15 | curl -0.9 | - |
| anticipation | 0.35 | curl -0.9 | - |
| anticipation | 0.45 | afterimage 0.1, curl -1.2 | - |
| active | 0 | afterimage 0.1, curl -1.2 | - |
| active | 0.06 | afterimage -0.1, curl 1.2 | - |
| active | 0.12 | afterimage -0.1, curl 1.25 | - |
| recovery | 0 | curl 0.6 | - |
| recovery | 0.4 | all 0 (rest) | - |

**Resonance (a hit makes the echo louder)** (telegraph 0.6 s; hold 0.1-0.5 s; strike frame +0 s, contact frame +0 s; follow-through 0.3 rad overshoot, settles in 0.25 s). Tier telegraphs (`redraw_s`): trials 0.6, easy 0.9, normal 0.6, hard 0.45 s. the loops draw tight toward the caster, the glyph is re-drawn stroke by stroke inside the spiral (the hold: the replay is time-stretched to the tier's redraw time, 0.45-0.9 s), the copy snaps out with a recoil of the whole spiral

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | afterimage 0.2, curl 0.3 | [0, 0, 0.05] |
| anticipation | 0.1 | afterimage 0.6, curl 0.8 | [0, 0, 0.05] |
| anticipation | 0.5 | afterimage 0.65, curl 0.9 | [0, 0, 0.05] |
| anticipation | 0.6 | afterimage 0.7, curl 1 | [0, 0, 0.06] |
| active | 0 | afterimage -0.3, curl -0.5 | [0, 0, -0.08] |
| active | 0.1 | afterimage -0.2, curl -0.3 | [0, 0, -0.05] |
| recovery | 0 | afterimage 0.1, curl 0.1 | - |
| recovery | 0.5 | all 0 (rest) | - |

### Hit reactions and interrupts (the chapter 1-4 convention, critique C3)

- **Knock tiers** (`knock.tier_dv`, dv of its centre of mass): stagger from 1.5 m/s, knockdown from 4, fly from 8; below the first it rocks. [stagger, knockdown, fly] for a 3 kg floater.
- **Interrupts:** a stagger or more interrupts the lash; the echo and the resonance are copies already in flight: a push does not cancel them (the re-draw goes on from wherever it is thrown); only a time hit (erases the pending copy), arcane (silenced 3 s) or a cancel within 7 m (it unravels) stops one.
- **Hurt flinch:** the struck part bends away by 0.12 rad per m/s of dv (capped at its joint limit), the parts beyond it follow as a lag chain (0.05 s each), and it sheds by tier (rock / stagger / knockdown / fly: 1 / 3 / 6 / 10; real pieces, capped).
- **Per attack:** Echo (re-cast): not cancelled by a push (the re-draw continues from wherever it is thrown); a time hit erases the pending copy, arcane silences it 3 s (copy lost), a cancel within 7 m unravels it; Unravel lash: a stagger or more during the pull-back cancels it; Resonance (a hit makes the echo louder): not cancelled by a push (the re-draw continues from wherever it is thrown); a time hit erases the pending copy, arcane silences it 3 s (copy lost), a cancel within 7 m unravels it.

## 4. Attacks

It has no attack of its own but the lash: everything else is the player's own spell, delayed and turned around. That makes it the trials' best teacher of the counter glyph.

### A1. Echo (re-cast)

- **Telegraph:** 0.6 s. the loops draw tight toward the caster (0.4 s), then the heard glyph is drawn again inside its spiral in the spell's school colour (0.6 s): the player reads exactly what is coming back
- **Range / area:** 0 / 10 m; any spell released by a wizard within 10 m; the copy goes at that wizard
- **Timing:** active 0.1 s, recovery 0.5 s, cooldown 2.8 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as the copied spell
- **Effect:** a copy of the spell (same school, form, size, mix and charge, power x0.8) cast from the echo at its caster: Bolt and Beam fly at him, a Burst fires from the echo toward him (only if he is in the cone's range), a Wall rises between them, a Nova goes off round the echo; a Rune copy is placed where the caster stood when the re-draw began: the spot is locked at the re-draw's start, shown on the floor in the school colour through the re-draw, and the rune arms after the standard rune arm time once the copy fires (critique M2: it can be stepped off and countered like any rune); summons, Echo-channel casts, other creatures' casts, sound and time are never echoed (no loops)
- **Counter / dodge:** it is a normal spell: sidestep, Ward, or draw the counter glyph within 0.7 s before it lands (DESIGN's counter: it deflects); a deflected copy that hits the echo shatters it
- **Draw-then-aim:** it hears the release, never the drawing; a charged orb is heard when it is fired, not when it is charged

### A2. Unravel lash

- **Telegraph:** 0.45 s. the curl's loose end pulls back and brightens
- **Range / area:** 0 / 2 m; a 2 m whip arc toward the nearest wizard
- **Timing:** active 0.12 s, recovery 0.4 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `cut`, 0.5 kg at 8 m/s, a glass edge; can_sever false.
- **Push:** 4 N s -> dv 0.13 m/s: **rock**.
- **Voxels:** a slit in the robe, then a shallow cut line in the skin (1-2 cm), never to bone
- **Effect:** a sting that keeps wizards from casting at it point blank
- **Counter / dodge:** keep 2 m off; the Ward; break the curl off (it has no lash after)
- **Draw-then-aim:** none special

### A3. Resonance (a hit makes the echo louder)

- **Telegraph:** 0.6 s. a spell that strikes it makes the whole spiral ring and flash the spell's colour before the re-draw
- **Range / area:** 0 / 10 m; the spell that hit it
- **Timing:** active 0.1 s, recovery 0.5 s, cooldown 2.8 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as the copied spell
- **Effect:** the spell that hit the echo first acts on it as matter or energy: it chips trace-glass at the point of impact and pushes it (dv = 2 J / 3), solid matter lodges in or shatters the ribbon; only then is it copied, and the copy comes back at full power (x1.0): blasting it with the wrong school is punished
- **Counter / dodge:** as A1; better, cancel a spell near it, or answer with arcane (silenced 3 s) or time (the pending copy erased)
- **Draw-then-aim:** as A1

## 5. Mechanic and the 28 schools

**It disrupts the release:** whatever you cast within 10 m comes back at you. **How the player beats it** (with chapter 7's own tools, critique M1): cancel a spell near it (DESIGN: the cancel channel; it costs focus and refunds 30%), hit it with arcane (x2, silenced 3 s), erase its pending copy with time, deflect the copy back into it with the counter glyph; later (chapter 8 and PvP) sound silences it too; cast and move, deflect the copy with the counter glyph, or wear it down with earth while casting nothing it can use against you (a stone bolt echoed is a stone bolt you must dodge; an illusion echoed is nothing).

| school | what happens to it |
| --- | --- |
| fire | fire washes over trace-glass: x0.5 damage; it glows and softens: its next echo comes 0.5 s later |
| water | blunt splash, x0.8; no special |
| earth | stone breaks the ribbon where it hits (blunt x1.5) and falls; the best plain damage |
| air | throws it (x2.5 push on 3 kg), x0.5 damage |
| ice | frozen 4 s: no echoes; a blunt hit then shatters the frozen loops (x2) |
| lightning | runs along the ribbon and comes straight back: the lightning echo uses the minimum 0.3 s tell (dangerous to cast at it) |
| telekinesis | gripped it cannot turn: its echo goes the way it faces, so a telekinetic can aim it at another wizard; squeezing cracks it (x1.5) |
| levitation | nothing |
| metal | blunt x1.5 as earth |
| psychic | confused 6 s: it echoes at a seeded random wizard instead of the caster |
| shadow | it cannot see glyphs in shadow: no echoes for 4 s (a counter) |
| necromancy | nothing |
| life | nothing |
| blood | echoed like any spell (the echo pays no blood) |
| arcane | x2 damage and silenced 3 s (it is a magic construct) |
| time | never echoed; a time hit erases its pending copy |
| gravity | pulled to the floor: its copies leave at floor height for 4 s |
| space | its copies use portals like any spell |
| alchemy | trace-glass to stone: a statue (dead) at medium size or more; to lead: it falls |
| size | shrunk: copies at 0.5 size; grown: copies x1.3 (dangerous) |
| illusion | an illusory cast fools it: it echoes nothing and wastes 2.8 s |
| sound | the answer: never echoed; any sound hit silences it 6 s; a sound Nova or a charged sound bolt shatters it (x3, glass resonance) |
| nature | nothing special |
| light | x0.5 (light passes through trace-glass); echoed like any spell |
| animation | nothing special |
| beasts | a summon is not echoed |
| chaos | a chaos cast is echoed as a new roll from the seeded generator |
| blades | cuts the ribbon (x1), severs loops at their hinges |

Plain matter (debris, thrown props, falls, a thrown wizard): debris shatters trace-glass x1.5 where it hits; a thrown wizard crashing through it breaks loops.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | echoed as a Bolt back at the caster |
| burst | echoed only if the caster stands in the cone's reach from the echo |
| beam | echoed as a 1.0 s Beam |
| wall | echoed as a Wall between it and the caster (it builds itself cover) |
| nova | echoed round the echo itself |
| rune | echoed as a Rune carved under the caster's feet at the moment of the copy |
| raise | echoed at the echo's position |
| imbue | echoed on itself: its next lash carries the school |

## 6. AI

It listens; it does not hunt. It orbits the nearest wizard, turns to whoever cast, and in a group the echoes split to opposite sides.

| state | enter when | leave when |
| --- | --- | --- |
| drift | spawned or recovered | a release heard within 10 m |
| listen | a release within 10 m, not on cooldown | 0.4 s |
| echo | listen done | the copy fired |
| cooldown | fired | 2.8 s |
| lash | a wizard within 2 m and the curl intact | after recovery |
| silenced | sound, shadow, arcane | its timer |
| frozen | ice | 4 s or shattered |
| unravel | a deliberate cancel within 7 m | 0.8 s (dead) |
| dead | the wear rule, unravel, shatter | - |

- **Target choice:** the caster of the heard spell (the copy returns to its owner); if two wizards release in the same tick, the nearer
- **Spacing:** orbits at 3.8 m, 1.62 m high, keeps 6-8 m from wizards when nothing is cast
- **Cover and breakables:** it slides (2 m/s) to see the caster during the listen; if he is still behind cover the copy hits the cover (and cover breaks)
- **In a group:** two echoes take opposite sides of the player; each hears only the nearest release; echoes never echo each other's copies

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 2 | 1 / 1 | 1 / 2 | 2 / 2 |
| delay_s | 1 | 1.3 | 1 | 0.8 |
| power_k | 0.8 | 0.6 | 0.8 | 1 |
| redraw_s | 0.6 | 0.9 | 0.6 | 0.45 |

## 7. Where it appears

In deathmatch and waves it changes the whole fight: big spells near it are dangerous to their own casters.

- **Trials:** chapter 7 (arcane, blood, time): a lecture hall where a spell was left unfinished on the air. Lesson (critique M1: the chapter's own tools, since sound is a chapter 8 school): cancel a spell close to it; arcane silences it (x2 damage, 3 s), time erases its pending copy, and the counter glyph deflects the copy back into it. Sound becomes a later answer (chapter 8 and PvP). New lesson line for the build: "Cancel a spell close to it, or answer it with arcane or time." (it replaces encounters.json's "Silence the echo with sound or cancel a spell close to it.", 16 languages in the same change). It is also the trials' best teacher of the counter glyph: it throws your own spell back, so you know what to counter.
- **Waves:** from wave 5, one or two per wave; it makes every wizard's big spells risky
- **Deathmatch:** a 60 s creature: it drifts to the busiest spot and throws everyone's spells back at them
- **Summon:** not summonable.

## 8. Sound and VFX cues

It sounds like the wand line backwards, and its copy has an audible slapback: the player hears that it is an echo.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| idle | a soft looping shimmer: the wand line's hum played backwards and filtered (our synthesis) |
| listen | the hum drawn in, rising |
| redraw | the original school's drawing sound, pitched down and slowed slightly (a free shift, never quantised to a scale) |
| fire | the school's release with a short slapback (120 ms): an echo you can hear |
| lash | a glass whip (tsing) |
| unravel | the cancel fizzle stretched, then fine glass tinkle |
| shatter | glass breaking, short and dry (CC0 glass recordings) |

| VFX cue | what it is |
| --- | --- |
| redraw | the heard glyph drawn inside its spiral in the school colour, at the 15% read size |
| listen | the loops tighten and point at the caster |
| colour | the core takes the school colour while it holds the copy, then drains to grey |
| unravel | the knot pulls straight, greys and fades like a cancelled trace |
| silence | the pulse stops; a crack line runs along the core |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_echo_recast (gate)`:
  - a fire bolt released 6 m away comes back as a fire bolt at its caster 1.0 +- 0.05 s after the release, power x0.8
  - the copy keeps school, form, size, mix and charge
  - an Echo-channel cast, a summon, a sound or a time spell is never echoed; two echoes never echo each other
  - a Rune copy's spot is the caster's position at the re-draw's start; a caster who steps 1 m off during the re-draw is not caught; it arms after the rune arm time
  - a stone bolt that hits it chips cells and pushes it (dv = 2 J / 3) before the copy is made
- `test_echo_telegraph (gate)`:
  - the re-drawn glyph shows >= 0.3 s before the copy leaves on every difficulty
  - the copy can be deflected by the counter glyph within 0.7 s
  - the pose track: the last anticipation key equals redraw_s on every tier; only the hold stretches
- `test_echo_unravel (gate)`:
  - a deliberate cancel within 7 m kills it; a forced interruption does not; a cancel at 8 m does not
- `test_echo_damage (gate)`:
  - earth x1.5, fire x0.5; it dies by plain damage when the arc loses 60%
  - a sound hit silences it 6 s; a sound Nova shatters it
  - arcane x2 and silenced 3 s; a time hit erases the pending copy (the chapter 7 lesson works without sound)
- `test_echo_determinism (gate)`:
  - a chaos cast echoed twice with one seed gives the same roll

**Text (i18n):** the page name is in i18n/creatures; the new chapter 7 lesson line ships with its 16 translations in the build change (it replaces the sound line).

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the re-drawn glyph inside the spiral at 12 m (fire colour)
- the copy flying back at its caster
- an unravel after a cancel
- a sound Nova shattering it into ribbon pieces
- side by side with an air spell and a telekinesis spell: told apart in greyscale
- the knockdown get-up: loops redrawn one by one from the floor
- an echoed Rune: its locked spot shown on the floor during the re-draw

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:426-433, 346-353): orbit, re-casts the player's last spell 1.0 s later as an exact CastEvent replay, dies to sound or a deliberate cancel within 7 m, otherwise immune. Changes: the copy is power x0.8 (x1.0 if it hit the echo), the re-draw becomes the visible telegraph in the school colour, loops can be broken, plain damage wears it down (x0.6, earth x1.5), the lash and the never-echoed list are new, and it hears any wizard (not only the player). With the critique: an echoed Rune locks its spot at the re-draw's start; a spell that hits it acts on it (chips, pushes) before it is copied; its get-up re-forms loop by loop; the chapter 7 lesson line changes (sound becomes a later answer).

## 11. Answers to the critique of 80f0414

The adversarial review of this group (hand group, 80f0414) and what changed. Every number is in the data file.

| finding | answer |
| --- | --- |
| C2 animation is times only | section 3 "Attack pose tracks": the echo and the resonance stretch the re-draw replay with redraw_s (0.45-0.9 s), the lash has its own whip track; strike and contact frames, follow-through, recovery |
| C3 knock tiers; echo interrupt unspecified | `knock.tier_dv` [1.5, 4.0, 8.0]; the lash is interrupted by a stagger; the echo and the resonance are said to be uninterruptible by a push (only time, arcane or a cancel stop the copy) |
| C3 / M6 colours | core #c8eeff, motes #c4e8fb (cold cyan-white, its own family): >= 12 from every school, >= 21 from the Ward |
| H5 a hit spell vanishes into the copy | the spell that hits it first acts as matter or energy (chips trace-glass, pushes it dv = 2 J / 3, solid matter lodges or shatters it), then it is copied |
| M1 the lesson needs sound (chapter 8) | the chapter 7 lesson uses cancel, arcane (x2, silenced 3 s), time (erases the pending copy) and the counter glyph; new line "Cancel a spell close to it, or answer it with arcane or time." (16 languages in the build change); sound is a later answer |
| M2 an echoed Rune cannot be dodged | the rune's spot is locked at the re-draw's start, shown on the floor through the re-draw, and arms after the standard rune arm time |
| L6 the same rise as the eater | its get-up re-forms loop by loop from the floor like a trace being redrawn (the eater now scuttles and rolls over) |
| L7 i18n | section 9 names the new lesson line and its 16 translations |

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/wandering_echo.json` as `{value, doc, impl}`; this file is rendered from the same source.
- **Push tiers** follow the wizard knockback model (`origin/combat/knockback`, docs/tech/knockback.md 2): a point hit gives
  `P = gain_hit (2.0) x J`, a blast `P = gain_blast (7.0) x J x (1 - d/r)`; `dv = P / 59.3 kg`; **rock** < 1.0 m/s <=
  **stagger** < 2.5 <= **knockdown** < 5.0 <= **fly**. The Ward lets half through (`defense.ward_push`). Every creature
  attack is a real `HitEvent` (kind, mass, velocity, radius) from a real collider or emitter, so the wizard's voxel loss,
  clothes, severing rules and knockback all apply with no creature-specific code.
- **Pushes on the creature** use the same model on the creature's own mass (`dv = 2 J / M`), so small creatures fly and
  big ones barely rock. Creature tier reactions are in the animation section.
- **Animation drive:** one state machine per creature (CreatureAnim) picks a keyed pose set per state; poses are hinge
  targets for the PD rig (creature_rig.gd) plus root offsets; states crossfade over `blend_in_s`; procedural layers
  (breathing, wobble, follow-through springs, IK) add on top. Hit reactions are physics first: the rig goes slack
  (`slack_kp`) for the reaction time and the impulse moves the bodies; the pose only steers the recovery. The root's
  angular X/Z lock (creature.gd:243-244) is released during knockdown and death so bodies can tip; a righting torque
  (`righting_nm`) does the get-up.
- **Telegraph:** every attack shows a tell of at least 0.3 s, readable from the 12 m duel camera (48.6 px per metre at
  900p). No creature reads the shape of a glyph faster than a human foe (it may react to a stroke's *duration*, light or
  position, never to the recognizer's answer before release).
- **Determinism:** every choice is seeded (`seed = hash(room_seed, creature serial, tick)`); no `randf()` in gameplay.
- **Damage to the creature:** every hit takes voxels at the point of impact by the hit's kind (chip() in creature.gd);
  no creature is immune. A creature's *puzzle* answer kills or opens it fast; plain damage wears it down by the wear rule
  in its body section (needed for waves and deathmatch).
- **Colours (one rule for the whole bestiary, critique C3/M6):** school colours and the Ward's #f3ead2 are reserved. Every colour keeps
  CIE76 >= 10 from every school colour and the Ward (`reserved_min_de76`, the chapter 1-4 rule); matter keeps chroma C* <= the file's
  `matter_chroma_max`; bright accents reach L* >= `accent_lstar_min`, sit at least 10 (CIEDE2000, `reserved_de_min`) from every school
  colour and the Ward and at least 15 from the Ward (`ward_de_min`), and each creature has its own accent hue family (at least 10 from
  every other creature's accents in this group). Only magic is saturated.
- **Contact momentum (critique M3/H2):** a creature blow is a real HitEvent from a real collider. For a light striking body (under 6 kg)
  `J = m v`. A heavier body uses the shared effective-mass rule `J = (1 + e) mu v`, `mu = M x 59.3 / (M + 59.3)`, `e` the restitution of
  the pair (0.1 flesh, 0.2 bronze): a 480 kg bell cannot pass on more momentum than a 59 kg wizard can take. A crush that would pass the
  knockback model is capped and the file says why (`effective_rule: capped`). Pulls are forces over time, never a hit's J.
- **Pose tracks and deformation (critique C2/M4):** every attack has a pose track (section 3); difficulty stretches only the hold, never
  the strike or the physics. Deformation is never a free scale on a rigid voxel part: it is a sub-body on a slider or hinge, a splay of
  existing hinged parts, voxel removal, or a visual-only mesh scale with the collider unchanged (each use says which).
- **Network (critique M5):** One rule for every creature effect on a stroke (the moth's bite, the bell's erase, the leech's tremor): it is judged on the shared simulation clock against the stroke's own tick-stamped samples (StrokeSample.tick), never against local frame time. The drawing client predicts it with the same seeded sim; the server's result is final. On a mismatch the client shows the server's truth within 0.1 s: a stroke the server cut snaps back to the cut point and the trimmed tail fades grey (the same fade as a cancel); a cut the client predicted but the server did not re-lights the tail. Test: the same input recording and seed on host and client give the same tick for the bite or the erase.
- **Text (critique L7):** every line a player reads (the bestiary page name, lesson lines, page text) ships with its 16 translations
  in the same change (i18n/creatures); section 9 of each file says which lines are new.
