# Star Grain (chapter 4)

Detailed, buildable design. Data: `data/creatures/bestiary/star_grain.json`. DESIGN.md: table row "גרגר כוכבים" ("small
gravity points that circle in orbit; they bend spells off their path, mostly homing spells; telekinesis throws them, arcane
breaks them apart") and the Hebrew summary "גרגר כוכבים: התכנון המפורט".


**Shared terms (the same in all six chapter 1-4 designs).**

- **Knockback on creatures.** A creature is a Fighter, so a hit pushes it through the same KnockbackModel as a wizard
  (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast 7.0, school push factor, blast falloff), with the creature's own
  mass. The push's speed of its centre of mass `dv` picks the tier from the creature's `knock.tier_dv` = [stagger, knockdown,
  fly] (m/s). Below the first it **rocks** (flinch only). A stagger or more **interrupts any telegraph** (the attack is
  lost, its cooldown restarts at half). Knockdown and fly release the root's angular X/Z lock (creature.gd:243-244) so the
  body really topples, tumbles and hits things; get-up is a PD righting torque on the root plus the creature's own get-up
  pose. A thrown creature that meets a wall, a prop or a wizard at `knockback.impact_min_mps` or more strikes it as a body
  (`knockback.impact_J_k` x mass x speed): everything breaks.
- **Push tiers of attacks** are the tier the blow gives a 59 kg wizard at normal difficulty (rock, stagger, knockdown,
  fly, or none); `as_spell` means the creature casts or reflects a real spell, which pushes by that spell's own momentum.
- **Damage to a wizard** is never a bare number: every creature blow is a physical contact or a solid/liquid missile with a
  kind (cut, stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss,
  cloth damage, wounds and push. `J` here is at normal difficulty (x `damage_k` by tier).
- **Poses.** Keyed poses are hinge targets (rad) for the rig's PD motors (creature_rig.gd), blended by the state machine
  (cross-fade 0.08 s unless given); procedural secondary motion is added on top. Times are in seconds at 120 Hz physics,
  previews at 30 fps.
- **Reading the player.** A creature sees what a human foe sees: that a wizard is drawing (the light line is in the world)
  at once; the glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the
  wand tip (its school colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It
  never reads the grammar's result, mana or the player's input directly.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Numbers in this doc are at `normal` unless marked.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour
  (data/schools.json) and from the Ward #f3ead2; only `magic_palette` entries may use a school's colour, and only to mean
  that school.


## 1. Concept, silhouette and readability

A pinch of the night sky that fell into the observatory's great astrolabe and kept its orbit: a tiny dense sun with three
moons. It is the only creature of the group that is mostly light.

- **Size:** 0.94 x 0.64 x 0.85 m (voxel 1.4 cm), 46 px at 12 m; the bright core is what reads.
- **Shape language (Guy's air/telekinesis order):** points and partial dashed arcs with a bright core. Never a closed ring
  and never a dark heart (those are telekinesis); warm gold-white, steady orbital motion, no gusts (not air).
- **Colour rules:** the chapter1 model's violet orbits (10 from telekinesis) and orange sun (7 from fire) are replaced.

| role | colour | kind |
| --- | --- | --- |
| sun | `#ffe2a4` | body |
| sun_core | `#ffe9b8` | body |
| sun_shell | `#e3c98a` | body |
| moon | `#f1dfa6` | body |
| moon_iron | `#4a4a58` | body |
| trail_bright | `#55689c` | body |
| trail | `#3e4f80` | body |
| trail_dim | `#2a3558` | body |
| glint | `#ffe9b8` | body |
| dead_pebble | `#4a4a58` | body |

## 2. Body plan and rig

2 kg: a sun of 1.4 kg that hovers by its own lift (height PD) and three 0.2 kg star-iron moons **held in orbit by a central
force** (a radius PD plus a tangential speed controller), not by hinges: so a hit really knocks a moon out of orbit (dv over
3 m/s escapes) and the moons lag, swing wide and catch up as real bodies.

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **sun** | 1.4 | root; hovers by its own lift (gravity 0), height PD | dense star matter: a white-gold hot core (#ffe9b8) in a deeper gold shell; a cut glows brighter inside | cracks; at 40% cells it dies (goes out) |
| **moon_0** | 0.2 | no joint: held in orbit by a central force (radius PD + tangential speed), r 0.43 m | star-iron pebble (#4a4a58) in a glow shell | knocked out of orbit when a hit gives it dv over 3 m/s (escape): it drops as a pebble |
| **moon_1** | 0.2 | central force, r 0.36 m | as moon_0 | as moon_0 |
| **moon_2** | 0.2 | central force, r 0.27 m | as moon_0 | as moon_0 |

**The pull** (section 5) is a field: a = 16 m/s2 x (2 m / d)^2 toward the sun (clamped at 60), applied to spells and loose
pieces within 3 m, on their **tangential** motion only. **Never hollow:** the sun is dense star matter with a hotter core
that a crack shows. **Remains:** a cold grey star-iron pebble (a real piece), moon pebbles, or fading comets (arcane).

## 3. Animation set

It has no limbs: its animation is the orbits (physics), the glints and the sun's light, plus its bob and drift.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | loop | physics orbits + procedural bob (0.4 Hz, 5 cm) |  | the sun's glints rotate slowly; every 3-6 s (seeded) one moon brightens as it passes the front (a 'blink'); variation: the orbit planes precess 0.1 rad/s |
| **drift** | while moving | velocity seek at 2.1 m/s; the orbits lag behind the sun by 0.1 s (their trails stretch) |  | trails lengthen with speed |
| **turn** | 0.2 | it has no front; the orbit planes tilt 0.2 rad toward the heading |  | - |
| **alert** | 0.3 | orbits speed up x1.5 for 0.3 s and the glints flare |  | a rising shimmer |
| **sling_windup** | 0.45 | the chosen moon stops opposite the target (its central force holds it still); its glint grows from 0.05 to 0.2 m |  | the other moons speed up |
| **sling** | 0.1 | physics: the moon's central force is released with 14 m/s toward the target |  | a comet trail |
| **sling_return** | 1.2 | physics: the central force pulls it back on a curved path (it can hit on the way back) |  | trail |
| **tug_windup** | 0.6 | the orbits contract to 60% radius and speed up x2 |  | rising hum; a faint dashed line of dust grows from the sun to the target's wand hand |
| **tug** | 1.2 | a 40 N force on the wand hand toward the sun |  | the dust line wavers |
| **collapse_windup** | 0.8 | the orbits fall inward, everything brightens to full, a low hum |  | the light pulses 4 times |
| **collapse** | 0.2 | an implosion flash then a blast through the knockback model |  | pebble drops |
| **hurt** | 0.1 / 0.3 | physics impulse (2 kg: it flies by the tier); the orbits are left behind and catch up |  | spark spray from the pit; glints flicker |
| **stagger** | 0.4 | physics: knocked aside, orbits wobble |  | telegraph lost |
| **knockdown** | 1 | physics: lift off, it drops 0.8 m and tumbles, moons swing wide |  | dimmed |
| **getup** | 0.5 | lift back on, orbits re-settle |  | shimmer |
| **frozen** | 4 | the moons drop to the floor; the sun drops 0.8 m and hangs |  | frost glitter |
| **death** | 0.8 | physics |  | by cause: unbound (arcane: moons fly off tangentially as comets, the sun dims to a grey pebble), thrown (collapse at impact), shattered (blunt wear: the shell cracks, the core spills light and goes out), frozen and hit (the sun shatters to frosty sparks) |

**Hurt flinch:** a 2 kg body flies by the tier; the orbits are left behind and catch up (that is the flinch). **Knockdown**
turns the lift off: it drops 0.8 m and tumbles, moons swinging wide; **get-up** turns the lift back on (0.5 s). **Fly**: a
throw; into a surface at 6 m/s it collapses there.

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **bend** | 0.3 s: always on: the moons' trails and a faint lensing shimmer show the pull's radius (2 m, readable as the orbits' reach) | 3 m; spells within 3 m (radius x 1.5) | active always s, recover 0 s | none: it deflects spells (tangential motion only) toward the sun; spells it bends into another creature or wizard hit them | none | aim at the centre (radial shots are not bent); heavy matter (earth) bends less; point-blank Burst; telekinesis | 0 | changes where a released spell goes, never the glyph | all |
| **moon_sling** | 0.45 s: one moon stops still opposite you and its glint grows big | 8 m; one moon (0.2 kg) at 14 m/s, then a curved return | active 0.1 s, recover 1.2 s | solid star-iron: blunt J 2.8 (a small crater, a rock push); it does not lodge (it returns) | rock | sidestep (straight out); watch the return arc; Ward; Wall; knock the moon out of orbit | 3 | a rock push does not cancel the glyph | all |
| **tug** | 0.6 s: the orbits contract and whirl, a dashed dust line grows from the sun to your wand hand | 6 m; the target's wand hand | active 1.2 s, recover 0.6 s | a 40 N pull on the wand hand toward the sun for 1.2 s: the stroke being drawn drifts toward the grain (up to 0.03 screen height); no harm | none | Ward (blocks the pull); step out beyond 6 m; do not draw while the line grows; levitation (its own pull wins) | 5 | the drawing disruption: the stroke bends; a short glyph finishes before the drift matters | all |
| **collapse** | 0.8 s: when it is dying (sun under 50%) or thrown into a surface: the orbits fall in, it pulses bright 4 times, a low hum | 2.5 m; a blast of radius 2.5 m from its centre | active 0.2 s, recover 0 s | a blast through the knockback model: 12 N s of blast power at the centre (x gain_blast 7 = 1.4 m/s on a 59 kg wizard: a stagger) falling off to the edge (blast falloff); blunt to everything in it; it dies | stagger near the centre (rock at the edge) | step away; throw it away from you first; Wall | 0 | a stagger cancels the glyph; you have 0.8 s to step | all |

## 5. Mechanic and school reactions

**What it disrupts:** aiming (the spell's path), and with the tug the stroke itself. **How to beat it:** the physics lesson:
a shot aimed at the centre is radial and is not bent; heavy matter bends less; a point-blank Burst hits fully; telekinesis
throws it into a wall (it collapses there, away from you); arcane unbinds it. Plain damage wears it down (the sun dies at 40%).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | flared | Starlight drinks heat: fire on it flares it (+20% pull for 4 s, brighter) but still takes cells (burn pit on the sun). A mistake unless it finishes it (flare_k 1.2, flare_s 4) | only by wear |
| **water** | - | A water Bolt is matter: it is bent by the pull like any missile; a hit splashes and steams off the hot sun (cells by blunt) | only by wear |
| **earth** | - | Stone is matter and is bent too, but heavy: an earth Bolt is bent 40% less (mass). A hit on the sun cracks it (blunt): the best wear. A hit on a moon knocks it out of orbit (heavy_bend_k 0.6) | yes: by wear (two medium earth Bolts on the sun) |
| **air** | - | Air has almost no mass: an air Bolt is bent the most (x1.5) and usually missed; an air Burst point blank tumbles it (knockdown: moons scatter wide) (bend_k 1.5) | no |
| **ice** | frozen | Frost stills the orbits: frozen 4 s, the moons stop and drop to the floor as pebbles (they come back up when it thaws if not taken), the pull falls to 30%, and the sun drops 0.8 m: an easy target (freeze_s 4, frozen_pull_k 0.3) | no (it sets it up) |
| **lightning** | - | Lightning is drawn to the sun (it bends hard toward it: a lightning Bolt aimed near it hits it) and pits it (bend_k 1) | only by wear |
| **telekinesis** | gripped | DESIGN: telekinesis throws it. A grip holds it (pull off, moons wobble); a throw sends it at the throw's speed: into a wall or floor at 6 m/s or more it COLLAPSES at the impact (the collapse blast happens there, away from you) (throw_collapse_mps 6) | yes: thrown into a surface |
| **levitation** | - | It already floats; levitation lifts it higher (it drifts up 2 m and its pull on the floor-level wizards falls off) | no |
| **metal** | - | The moons are star-iron: a metal pull rips one moon out of orbit toward the caster (a moon lost), a push flings it away | no (moons lost) |
| **psychic** | - | No mind: confusion and control find nothing to hold; it keeps orbiting | no |
| **shadow** | dimmed | Shadow dims it 4 s: the moons' trails vanish (harder to read for the player too) and its pull is unchanged: a mistake (dim_s 4) | no |
| **necromancy** | - | Not a body: nothing to raise, and its dead pebble cannot be raised either | no |
| **life** | - | Not alive: healing and growth do nothing; a life vine cannot reach a thing floating at 1.65 m | no |
| **blood** | - | A blood cut pits the sun like a blade (small) | only by wear |
| **arcane** | unbound | DESIGN: arcane breaks it. An arcane hit unbinds the orbits: the three moons fly off tangentially as fading comets and the sun goes out (dies). Arcane is bent by the pull like anything else, so aim at the centre | yes: one arcane hit |
| **time** | slowed | A slow zone slows the orbits (and the pull's sling) x0.5; rewind does nothing to it (slow_k 0.5) | no |
| **gravity** | merged | Gravity is its own kind: a gravity well pulls it in (it falls into the well and is held 3 s, its own pull adding to the well's). Levitation is gravity's counter, not the grain's (held_s 3) | no |
| **space** | - | A portal near it bends too (the portal's exit is unaffected): spells that go through a portal arrive outside its pull | no |
| **alchemy** | transmuted | Turns the struck moon to lead (it falls out of orbit) or the sun to glass (brittle: the next blunt hit shatters it: death) (transmute_s 6) | yes: sun to glass then hit |
| **size** | resized | Shrink: pull radius x0.5. Grow: pull radius x1.5 (a mistake) (shrink_k 0.5, grow_k 1.5) | no |
| **illusion** | - | No eyes: decoys mean nothing to it; it pulls what has mass | no |
| **sound** | - | A sound wave shakes the moons: each moon has a 50% (seeded) chance to slip out of orbit within 3 m (slip_chance 0.5, reach_m 3) | no (moons lost) |
| **nature** | - | Vines cannot reach a floating thing above 1.5 m; a vine-whip on it at reach knocks a moon | no |
| **light** | flared | Light is starlight: it feeds it like fire (+20% pull) without damage. A mistake (flare_k 1.2) | no |
| **animation** | - | An animated object is matter: the grain bends and pulls it | no |
| **beasts** | - | Summoned creatures are pulled by it (a foldling crane is dragged off course) | no |
| **chaos** | - | As the random school at 150%: arcane chaos unbinds it | as that school |
| **blades** | - | A blade has little mass: bent like air (x1.3); on the sun it only pits it (bend_k 1.3) | only by wear |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | A missile passing within the pull radius is bent toward the sun (tangential deflection; a Bolt aimed dead at the centre falls straight in and hits). Homing missiles (Bolts that follow) are bent most: they orbit it once and are lost. |
| **burst** | A Burst's chunks and sparks are bent too; point blank (inside 1 m) a Burst hits it fully: the close answer. |
| **beam** | Beams are energy and bent only 30% (they curve visibly round it): aim a Beam at the sun's edge on the side the curve brings in. |
| **wall** | It floats over Walls; a Wall stops its moon sling. |
| **nova** | A Nova from the caster pushes it away (2 kg: flies) and knocks moons out of orbit. |
| **rune** | It never touches the floor: runes miss it unless the frost drops it (frozen, the sun lies on the floor). |
| **raise** | Nothing to raise. |
| **imbue** | An arcane-imbued wand touch unbinds it. |

## 6. AI

| state | behaviour and conditions |
| --- | --- |
| **drift** | orbit the target at 4-6 m, hovering 1.65 m |
| **screen** | when it reads a charged spell aimed near another creature, move between them (it shields its allies by bending) |
| **strafe** | when it reads a charged spell aimed at itself (read_delay_s), strafe perpendicular to the aim line at 3 m/s |
| **attack** | moon sling at the target if a moon is ready; tug when the target starts a glyph within 6 m |
| **binary** | with another grain within 3 m: orbit each other (period 3 s); spells between them are slung |
| **dying** | under 50% sun: drift toward the nearest wizard and collapse (normal and hard only; trials and easy just go out) |

- **Target:** the nearest wizard; screen another creature from a charged spell first; in deathmatch the nearest player.
- **Cover:** floats over low cover; hovers behind a column so spells passing the column's edge are bent into it.
- **Group:** pairs into binaries; escorts slower creatures (rune snakes, the waves' bosses) by staying between them and the wizards.

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.2 | 1.15 | 1 | 0.85 |
| cooldown_k | 1.3 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.5 | 0.5 | 0.75 | 1 |
| moves | bend, sling | bend, sling, tug | all | all; dying collapse seeks a wizard |
| screen | no | no | yes | yes |

## 7. Where it appears

- **Trials, chapter 4:** the rune hall's dome: two grains alone, then two with a rune snake (they bend your counters), then
  the Open Tome. Lesson: telekinesis throws it, arcane unbinds it, aim at the centre.
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 4 | 0 / 1 / 2 | first escort |
| 6 | 1 / 2 / 2 | escort of the rune snakes |
| 8 | 2 / 2 / 3 | binaries with mirror shards |
| 9 | 2 / 3 / 3 | screens |
| 10 | 0 / 2 / 4 | the boss's escort (hard: four) |

- **Deathmatch:** eligible (weight 0.8); falls from the sky as a streak.
- **Beasts school:** not a summon.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **idle** | synth: a soft airy shimmer, noise through a slow comb sweep (not pitched to a scale), very quiet | a faint shimmer that rises when spells bend near it |
| **bend** | the bent spell's own flight sound, doppler-bent | you hear your spell swerve |
| **sling** | CC0 sling whoosh + small stone whirr | a whirr then a whoosh |
| **sling_hit** | CC0 pebble hit | a hard tick |
| **tug** | synth: low hum rising, filtered noise | a low rising hum under the windup |
| **collapse** | synth implosion (reversed noise swell) + CC0 low thump | a short suck then a deep thump (L1: short tail) |
| **hurt** | CC0 small metal ping + spark crackle | a ping by tier |
| **unbind** | synth: three short falling whooshes | three comets flying off |
| **death** | CC0 pebble drop on stone | the pebble's click on the floor |

| cue | what it looks like |
| --- | --- |
| **trails** | dashed partial arcs behind each moon (never a closed ring), night-blue fading to nothing |
| **lensing** | a faint shimmer of the background within the pull radius (subtle, no dark core) |
| **bent_spell** | a bent spell's trail curves visibly: the player sees why he missed |
| **sling_glint** | the stopped moon's four-point glint grows big |
| **tug_line** | a dashed line of dust motes from the sun to the wand hand |
| **collapse** | orbits fall in, 4 pulses, a white-gold flash and a ring of dust on the floor |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_ch1to4.gd (pure) | `test_data_shape` | parses, no bare numbers, 28 schools, telegraphs >= 0.3 s on all tiers, palette Delta E >= 10 (the old violet and orange are gone) |
| test_star_grain (gate, to build) | `test_radial_not_bent` | a Bolt aimed at the sun's centre from 6 m hits it; one aimed 0.5 m off passes within the radius and is deflected by more than 10 degrees |
| test_star_grain | `test_heavy_bends_less` | an earth Bolt is deflected 40% less than a fire Bolt on the same path; an air Bolt 50% more |
| test_star_grain | `test_orbits_physical` | the moons keep their radius within 5% for 10 s; a hit giving a moon dv 3.5 m/s sends it out of orbit as a pebble |
| test_star_grain | `test_tk_throw_collapse` | a telekinetic throw into a wall at 7 m/s collapses it there (blast centred at the wall within 0.2 m) |
| test_star_grain | `test_arcane_unbinds` | one arcane Bolt that hits kills it; the moons leave tangentially |
| test_star_grain | `test_tug_drift` | a stroke drawn during the tug drifts toward the grain by at most 0.03 screen height; under a Ward by 0 |
| test_star_grain | `test_wear_kills` | two medium earth Bolts on the sun kill it (never immune) |
| test_star_grain | `test_determinism` | same seed, same orbits and drift path for 20 s |

| shot | what it must show |
| --- | --- |
| grain_bend | a fire Bolt passing beside it curving in; the same Bolt aimed at the centre hitting |
| grain_sling | a moon stopping, glint growing, sling and return arc |
| grain_tk_throw | gripped, thrown into a pillar, collapse at the pillar |
| grain_unbind | arcane hit: three comets fly off, the pebble drops |
| grain_vs_tk_air | the grain beside a telekinesis lens and an air swirl, colour and greyscale: told apart by shape |
| grain_binary | two grains orbiting each other with a spell slung between them |

## 10. Build delta from beasts/chapter1

- Moons held by a central force (real orbits that can be broken) instead of free hinges on the sun.
- The pull bends tangential motion only (radial shots go straight in); heavy matter bends less; beams 30%; homing x2.
- New attacks: moon sling (solid, returns), tug (draws the stroke toward it), collapse (blast through the knockback model).
  The 3 s "gravity status" on the wizard goes; the pull is a field round the grain.
- Never immune: wear kills (sun under 40%), plus telekinesis throw, arcane unbind.
- Palette: warm gold-white stars on night-blue dashed trails (no violet, no orange, no closed rings, no dark heart).
