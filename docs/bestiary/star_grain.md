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
  and never a dark heart (those are telekinesis); cold blue-white (revision 1), steady orbital motion, no gusts (not air).
- **Colour rules:** the chapter1 model's violet orbits (10 from telekinesis) and orange sun (7 from fire) are replaced.

| role | colour | kind |
| --- | --- | --- |
| sun | `#bcd4ff` | body (the accent) |
| sun_core | `#dfe8ff` | body |
| sun_shell | `#8fa6d8` | body |
| moon | `#c8d2e8` | body |
| moon_iron | `#4a4a58` | body |
| mote | `#c9c4b8` | body (the pull's motes) |
| glint | `#dfe8ff` | body |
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

**The pull** (section 5) is a slingshot field: a = 64 / d^2 m/s2 toward the sun (16 at 2 m, clamped at 60), applied to the
whole velocity of spells and loose pieces within 3 m (11.5). **Never hollow:** the sun is dense star matter with a hotter core
that a crack shows. **Remains:** a cold grey star-iron pebble (a real piece), moon pebbles, or fading comets (arcane).

## 3. Animation set

It has no limbs: its animation is the orbits (physics), the glints and the sun's light, plus its bob and drift.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | loop | physics orbits + procedural bob (0.4 Hz, 5 cm) |  | the sun's glints rotate slowly; every 3-6 s (seeded) one moon brightens as it passes the front (a 'blink'); variation: the orbit planes precess 0.1 rad/s |
| **drift** | while moving | velocity seek at 2.1 m/s; the orbits lag behind the sun by 0.1 s (their trails stretch) |  | trails lengthen with speed |
| **turn** | 0.2 | it has no front; the orbit planes tilt 0.2 rad toward the heading |  | - |
| **alert** | 0.3 | orbits speed up x1.5 for 0.3 s and the glints flare |  | a rising shimmer |
| **sling_windup** | 0.45 | the chosen moon whirls up: orbit radius 0.43 -> 0.7 m, speed 3 -> 14 m/s, its plane turning to the target |  | its glint stretches into an arc; whirr rising |
| **sling** | 0.1 | physics: released on the tangent when its velocity points at the target; the sun recoils 2 m/s |  | a streak of pale motes |
| **sling_return** | 1.2 | physics: the central force pulls it back on a curved path (it can hit on the way back) |  | trail |
| **tug_windup** | 0.6 | the orbits contract to 60% radius and speed up x2 |  | rising hum; a faint dashed line of dust grows from the sun to the target's wand hand |
| **tug** | 1.2 | a 15 N force on the wand hand toward the sun |  | the dust line wavers |
| **collapse_windup** | 0.8 | position locked at the start; the orbits fall inward, everything brightens to full, a low hum |  | the light pulses 4 times |
| **collapse** | 0.2 | an implosion flash then a blast through the knockback model |  | pebble drops |
| **hurt** | 0.1 / 0.3 | physics impulse (2 kg: it flies by the tier); the orbits are left behind and catch up |  | spark spray from the pit; glints flicker |
| **stagger** | 0.4 | physics: knocked aside, orbits wobble |  | telegraph lost |
| **knockdown** | 1 | physics: lift off, it drops 0.8 m and tumbles, moons swing wide |  | dimmed |
| **getup** | 0.5 | lift back on, orbits re-settle |  | shimmer |
| **frozen** | 4 | the moons drop to the floor; the sun drops 0.8 m and hangs |  | frost glitter |
| **death** | 0.8 | physics |  | by cause: unbound (arcane: moons fly off tangentially as comets, the sun dims to a grey pebble), thrown (collapse at impact), shattered (blunt wear: the shell cracks, the core spills light and goes out), frozen and hit (the sun shatters to frosty sparks) |

**Hurt flinch:** a 2 kg body flies by the tier; the orbits are left behind and catch up (that is the flinch). **Knockdown**
turns the lift off: it drops 0.8 m and tumbles, moons swinging wide; **get-up** turns the lift back on (0.5 s). **Fly**: a
throw; into a surface at 6.5 m/s it collapses there.

## 4. Attacks

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | tiers |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **bend** | 0.3 s: always on: pale dust motes spiral in from the 3 m edge of the pull and a faint dust ring lies on the floor under it | 3 m; spells within 3 m (radius x 1.5) | active always, recover 0 s | none: a slingshot (11.5): flybys are bent round the sun and thrown out on a new line (what is aimed at something behind it misses); a missile aimed at the sun falls in and hits it | none | aim at the centre (hits the grain); kill the grain first (it is the escort); heavy matter (earth) bends less; point-blank Burst; telekinesis | 0 | changes where a released spell goes, never the glyph | all |
| **moon_sling** | 0.45 s: one moon whirls up (orbit 0.43 -> 0.7 m, 3 -> 14 m/s), its glint stretching into a bright arc; it lets go on the tangent and the sun recoils | 8 m; one moon (0.2 kg) at 14 m/s, then a curved return | active 0.1 s, recover 1.2 s | solid star-iron: blunt J 2.8 (a small crater, a rock push); it does not lodge (it returns) | rock | sidestep (straight out); watch the return arc; Ward; Wall; knock the moon out of orbit | 3 | a rock push does not cancel the glyph | all |
| **tug** | 0.6 s: the orbits contract and whirl, a dashed dust line grows from the sun to your wand hand | 6 m; the target's wand hand | active 1.2 s, recover 0.6 s | a 15 N pull on the wand hand toward the sun for 1.2 s (18 N s, a rock): the stroke drifts toward the grain (up to 0.03 screen height); no harm | rock | Ward (blocks the pull); step out beyond 6 m; do not draw while the line grows; levitation (its own pull wins) | 5 | the drawing disruption: the stroke bends; a short glyph finishes before the drift matters | all |
| **collapse** | 0.8 s + 0.2 off camera: when dying or thrown: it stops where it is, the orbits fall in, a ring of motes rushes in along the floor to 2.5 m, 4 pulses, a low hum | 2.5 m; a blast of radius 2.5 m from its centre | active 0.2 s, recover 0 s | a blast: 12 N s falling off to 2.5 m (1.13 m/s at 0.5 m: stagger; 0.57 at 1.5 m: rock); it dies; position locked at the windup start, a push still moves it, a stagger does not stop it | stagger | step away; throw it away from you first; Wall | 0 | a stagger cancels the glyph; you have 0.8 s to step | all |

## 5. Mechanic and school reactions

**What it disrupts:** aiming (the spell's path), and with the tug the stroke itself. **How to beat it:** the physics lesson:
a shot aimed at the centre falls in (a slingshot, 11.5); kill it first when it escorts; heavy matter bends less; a point-blank Burst hits fully; telekinesis
throws it into a wall (it collapses there, away from you); arcane unbinds it. Plain damage wears it down (the sun dies at 40%).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | flared | Starlight drinks heat: fire on it flares it (+20% pull for 4 s, brighter) but still takes cells (burn pit on the sun). A mistake unless it finishes it (flare_k 1.2, flare_s 4) | only by wear |
| **water** | - | A water Bolt is matter: it is bent by the pull like any missile; a hit splashes and steams off the hot sun (cells by blunt) | only by wear |
| **earth** | - | Stone is matter and is bent too, but heavy: an earth Bolt is bent 40% less (mass). A hit on the sun cracks it (blunt): the best wear. A hit on a moon knocks it out of orbit (heavy_bend_k 0.6) | yes: by wear (two medium earth Bolts on the sun) |
| **air** | - | Air has almost no mass: an air Bolt is bent the most (x1.5) and usually missed; an air Burst point blank tumbles it (knockdown: moons scatter wide) (bend_k 1.5) | no |
| **ice** | frozen | Frost stills the orbits: frozen 4 s, the moons stop and drop to the floor as pebbles (they come back up when it thaws if not taken), the pull falls to 30%, and the sun drops 0.8 m: an easy target (freeze_s 4, frozen_pull_k 0.3) | no (it sets it up) |
| **lightning** | - | Lightning is drawn to the sun (it bends hard toward it: a lightning Bolt aimed near it hits it) and pits it (bend_k 1) | only by wear |
| **telekinesis** | gripped | DESIGN: telekinesis throws it. A grip holds it (pull off, moons wobble); a throw sends it at the throw's speed: into a wall or floor at 6.5 m/s or more it COLLAPSES at the impact (the collapse blast happens there, away from you) (throw_collapse_mps 6) | yes: thrown into a surface |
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
| **bolt** | A missile passing within 3 m is slung: bent round the sun and thrown out on a new line (11.5); a Bolt aimed at the sun falls in and hits. Homing Bolts are bent twice as hard: aimed past it they are slung away and lost; aimed at it they hit it. |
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
| **dying** | under 50% sun: drift toward the nearest wizard and collapse; the position locks when the windup starts (normal and hard only; trials and easy just go out) |

- **Target:** the nearest wizard; screen another creature from a charged spell first; in deathmatch the nearest player.
- **Cover:** floats over low cover; hovers behind a column so spells passing the column's edge are bent into it.
- **Group:** pairs into binaries; escorts slower creatures (rune snakes, the waves' bosses) by staying between them and the wizards.

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.3 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.5 | 1.25 | 1 | 0.8 |
| damage_k | 0.6 | 0.7 | 1 | 1.25 |
| count_k | 1 | 0.75 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 1 | 0.8 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| moves | bend, sling | bend, sling, tug | all | all; dying collapse seeks a wizard |
| screen | no | no | yes | yes |

## 7. Where it appears

- **Trials, chapter 4:** the rune hall's dome: two grains alone, then two with a rune snake (they bend your counters), then
  the Open Tome. Lesson: aim at the centre, kill it first, telekinesis throws it (arcane only from chapter 7: waves and deathmatch).
- **Players vs bots:**

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 4 | 0 / 1 / 2 | first escort |
| 6 | 0 / 1 / 1 | escort of the rune snakes |
| 8 | 2 / 2 / 2 | binaries with mirror shards |
| 9 | 2 / 2 / 2 | screens |
| 10 | 0 / 2 / 2 | the boss's escort |

- **Deathmatch:** eligible (weight 0.8); falls from the sky as a streak.
- **Beasts school:** not a summon.

## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **idle** | CC0 fine sand trickling on paper, stylized, very quiet | a faint dry trickle that rises when spells bend near it |
| **bend** | the bent spell's own flight sound, doppler-bent | you hear your spell swerve |
| **sling** | CC0 sling whirr (a cord whirled) + whoosh | a whirr rising with the whirl, then a whoosh |
| **sling_hit** | CC0 pebble hit | a hard tick |
| **tug** | CC0 low wind drone (wind in a pipe), filtered | a low rising drone from the grain's direction |
| **collapse** | synth implosion (reversed noise swell) + CC0 low thump | a short suck then a deep thump (L1: short tail) |
| **hurt** | CC0 small metal ping + spark crackle | a ping by tier |
| **unbind** | CC0 three stick swishes | three comets flying off |
| **death** | CC0 pebble drop on stone | the pebble's click on the floor |

| cue | what it looks like |
| --- | --- |
| **motes** | pale dust motes spiral in from the 3 m edge and a faint dust ring lies on the floor (revision 1: replaces the night-blue trails and the lensing shimmer, invisible at night) |
| **bent_spell** | a bent spell's trail curves visibly: the player sees why he missed |
| **sling_glint** | the whirling moon's glint stretches into a bright arc |
| **tug_line** | a dashed line of dust motes from the sun to the wand hand |
| **collapse** | it stops; a ring of motes rushes in along the floor to 2.5 m; 4 pulses; a pale flash and a dust ring out |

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
| test_star_grain | `test_wear_kills` | two medium earth Bolts on the sun kill it by wear (the first throws it 4.5 m/s, under the 6.5 collapse; never immune) |
| test_star_grain | `test_determinism` | same seed, same orbits and drift path for 20 s |

| shot | what it must show |
| --- | --- |
| grain_bend | a fire Bolt passing beside it curving in; the same Bolt aimed at the centre hitting |
| grain_sling | a moon whirling up, tangent release, the sun recoiling, the return arc |
| grain_tk_throw | gripped, thrown into a pillar, collapse at the pillar |
| grain_unbind | arcane hit: three comets fly off, the pebble drops |
| grain_vs_tk_air | the grain beside a telekinesis lens and an air swirl, colour and greyscale: told apart by shape |
| grain_binary | two grains orbiting each other with a spell slung between them |

## 10. Build delta from beasts/chapter1

- Moons held by a central force (real orbits that can be broken) instead of free hinges on the sun.
- The pull is a slingshot on the whole velocity (a shot at the sun falls in); heavy matter bends less; beams 30%; homing x2.
- New attacks: moon sling (solid, returns), tug (draws the stroke toward it), collapse (blast through the knockback model).
  The 3 s "gravity status" on the wizard goes; the pull is a field round the grain.
- Never immune: wear kills (sun under 40%), plus telekinesis throw, arcane unbind.
- Palette: cold blue-white star with pale dust motes (revision 1; no violet, no orange, no closed rings, no dark heart).
- Slingshot pull, whirl-up sling, locked collapse (11.5); i18n: no new player-visible names.

## 11. Revision 1: answers to the critique of 20 Dec

The shared rules are in [ch1to4_shared.md](ch1to4_shared.md); this section applies them to this body and answers every
finding (11.7). Where this section and sections 1-10 differ, this section wins.

### 11.1 Knockback calibrated against real spell momentum (finding 1)

The grain is mostly light round a 1.4 kg core: with take_k 0.036 a small Bolt rocks it, a medium Bolt staggers or knocks it down, and no medium Bolt throws it at the 6.5 m/s that makes it collapse on a wall. So `test_wear_kills` holds: two medium earth Bolts on the sun wear it out (the first throws it 4.5 m/s, below the collapse speed). The throw stays telekinesis's lesson.

Body M = 2.0 kg, take_k = 0.036. dv = soft_cap(take_k x push_mult x 2.0 x J x school_k / M) (shared 1).

| Bolt | J (N s) | school_k | push_mult | dv (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | 1.15 | 1.0 | 0.52 | rock |
| medium fire bolt | 31.0 | 1.15 | 1.0 | 1.28 | stagger |
| great fire bolt | 138.0 | 1.15 | 1.0 | 5.57 | fly |
| small water bolt | 25.2 | 1.75 | 1.0 | 1.59 | stagger |
| medium water bolt | 62.1 | 1.75 | 1.0 | 3.91 | knockdown |
| great water bolt | 276.4 | 1.75 | 1.0 | 7.0 | fly |
| small earth bolt | 35.3 | 1.45 | 1.0 | 1.84 | stagger |
| medium earth bolt | 86.9 | 1.45 | 1.0 | 4.54 | knockdown |
| great earth bolt | 386.4 | 1.45 | 1.0 | 7.0 | fly |
| small air bolt | 10.1 | 2.5 | 1.0 | 0.91 | rock |
| medium air bolt | 24.8 | 2.5 | 1.0 | 2.23 | stagger |
| great air bolt | 110.4 | 2.5 | 1.0 | 7.0 | fly |
| small ice bolt | 20.2 | 1.15 | 1.0 | 0.84 | rock |
| medium ice bolt | 49.7 | 1.15 | 1.0 | 2.06 | stagger |
| great ice bolt | 221.2 | 1.15 | 1.0 | 6.78 | fly |

### 11.2 Every hit reads (Guy, 20 Dec)

Within 0.1 s: the tier's push, at least 6 cells lost at the point as real pieces, the matter flash, a hurt sound by
tier and the school's state. The smallest flinch that must read from 12 m: 0.05 m or 0.14 rad of the struck part.

| tier | what the player sees |
| --- | --- |
| rock | the sun jolts 5-10 cm, the moons lag and swing out, 6+ sparks of star matter spray from the pit, the glints flicker, a ping |
| stagger | knocked 0.3-0.6 m aside, the orbits wobble wide, the telegraph is lost (except the collapse) |
| knockdown | its lift cuts out: it drops 0.8 m and tumbles, moons swinging wide, dimmed; lift back on in 0.5 s |
| fly | only great Bolts or a telekinesis throw: it streaks away, moons trailing; into a surface at 6.5 m/s it collapses there |

### 11.3 Its blows on a wizard, from momentum (finding 13)

| attack | class | blow (moving mass x speed x share, or force x time) | J (N s) | dv on 59.3 kg (m/s) | tier |
| --- | --- | --- | --- | --- | --- |
| bend | area | no contact: a field on spells, never on the wizard | 0 | 0 | none |
| moon_sling | ranged | 0.2 kg x 14.0 m/s x 1.0: one star-iron moon | 2.8 | 0.09 | rock |
| tug | ranged | 15.0 N for 1.2 s: the pull on the wand hand | 18.0 | 0.61 | rock |
| collapse | area | blast 12.0 N s, r 2.5 m, at 0.5 m, 1.5 m, 2.4 m: the implosion and its blast | 12.0 | 1.13 / 0.57 / 0.06 | stagger / rock / rock |



### 11.4 Off-camera rule, disruption budget and the four VFX beats (findings 2, 3, 19)

| attack | from outside the frozen drawing camera | disrupts |
| --- | --- | --- |
| bend | passive (always on, no blow) | none (bends paths, not the stroke) |
| moon_sling | in view only: the AI starts it only from inside the target's view while he draws | none (a rock does not cancel the glyph) |
| tug | allowed: tell at the victim: a line of pale motes streams into his own wand hand (on his screen) from the grain's side 0.4 s before the pull; audio: a low wind drone from the grain's direction; telegraph +0.2 s | pull 0.03 |
| collapse | allowed: tell at the victim: the ring of motes rushes along the floor under his own feet and the 4 pulses light the floor round him; audio: a directional low hum rising with each pulse; telegraph +0.2 s | cancel (a stagger within 0.9 m cancels the stroke) |

| attack | anticipation | release | impact | dissipation | greyscale / colour-blind / 12 m |
| --- | --- | --- | --- | --- | --- |
| bend | always: pale motes (#c9c4b8) spiral in from 3 m and fade at the sun; a faint dust ring on the floor | a spell enters: its trail curves visibly; the motes near it swirl after it | exit or hit: the bent trail leaves on its new line (or falls into the sun with a ping) | 0.3 s: the motes settle back into the spiral | pale motes against the night: light values, never a dark lens / motion: an inward spiral / a 6 m wide spiral of motes and a floor ring |
| moon_sling | 0-0.45 s: the moon whirls up (r 0.43 -> 0.7 m, 3 -> 14 m/s), its glint stretching into a bright arc; whirr rising | 0.45 s: release on the tangent: a streak of pale motes toward him; the sun jolts back the other way | 0.5-1.0 s: a tick on the robe: a small crater, a puff of cloth fibre, the moon glances off | 0.5-1.7 s: it curves back on a wide arc into orbit, its streak fading | the whirling arc is the brightest thing / motion: the widening whirl / a 1.4 m whirl round a bright core |
| tug | 0-0.6 s: the orbits contract to 60% and whirl; a line of pale motes grows from the sun toward his wand hand | 0.6 s: the line tightens and brightens; the motes stream into the hand | 0.6-1.8 s: his stroke's light line bends visibly toward the grain; motes swirl round the wrist | 1.8-2.4 s: the line frays into drifting motes; the orbits relax | pale motes on dark / a line, not a colour / the mote line from the grain to the hand |
| collapse | 0-0.8 s: it stops; the orbits fall in; a ring of motes rushes inward along the floor marking 2.5 m; four pulses, brighter each time; hum | 0.8 s: an implosion: everything sucks in to a point for 0.05 s | 0.85 s: a pale flash, a ring of dust racing out to 2.5 m on the floor, debris and robes pushed | 0.85-2 s: the dust ring settles; the grey pebble drops and clicks; moon pebbles roll | the 4 pulses are the brightest values / the floor ring shows the area (shape) / a 5 m floor ring |

### 11.5 Changes

- **Calibration (finding 1):** 2 kg, take_k 0.036, tier_dv [1, 2.5, 5]; collapse on a surface only at 6.5 m/s (a telekinesis
  throw or a great Bolt). `test_wear_kills` is now reachable: a medium earth Bolt throws it 4.5 m/s.
- **The bend is a slingshot (finding 7):** a = 64 / d^2 (clamped 60) on the whole velocity within 3 m. A flyby is bent and
  thrown out; a missile aimed at the sun falls in. Worked table (sim, from 6 m in to 6 m out, sun radius 0.25 m):

| missile (from 6 m) | offset 0.3 m | 0.5 m | 1 m | 2 m |
| --- | --- | --- | --- | --- |
| slow Bolt 14 m/s | hits the sun | 19.9 deg | 30.2 deg | 15.5 deg |
| fast Bolt 22 m/s | 7.7 deg | 10.5 deg | 13.7 deg | 5.9 deg |
| homing Bolt 15.4 m/s (bend x2) | hits the sun | 17.6 deg | 28.6 deg | 27.6 deg |
| earth Bolt 22 m/s (bend x0.6) | 7.4 deg | 9.7 deg | 8.8 deg | 3.5 deg |
| air Bolt 22 m/s (bend x1.5) | 7.8 deg | 11.0 deg | 15.8 deg | 9.0 deg |
| Beam (bend x0.3) | 1.0 deg | 1.1 deg | 0.6 deg | 0.2 deg |

  So the answers are: aim at the centre to hit the grain, and kill the grain first to beat its escort role. Homing Bolts
  aimed past it are slung away and lost; aimed at it they hit it.
- **Pale motes, not night-blue trails (finding 7):** the always-on tell is a spiral of pale dust motes `#c9c4b8` in from 3 m
  and a faint dust ring on the floor; the trail colours are gone.
- **The sling is a sling (finding 17):** the moon whirls up (radius 0.43 -> 0.7 m, 3 -> 14 m/s), releases on the tangent and
  the sun recoils (2 m/s).
- **Collapse (finding 17):** the position locks at the windup start; a push still moves it (push it away); a stagger does not
  stop it. A floor ring of motes shows the 2.5 m area. Off camera: motes, 4 pulses and a directional hum, +0.2 s.
- **Tug (findings 2, 3, 13):** 15 N for 1.2 s = 18 N s (a rock; 40 N would have been 48 N s, a stagger). It is the one pull
  (shared 4). Off camera: the mote line enters his own hand on screen, a directional drone, +0.2 s.
- **Trial (finding 4):** chapter 4 lesson uses telekinesis and earth; arcane unbinds only in waves and deathmatch (chapter 7).
- **Accent (finding 16):** a cold blue-white star `#bcd4ff` (sun core `#dfe8ff`, shell `#8fa6d8`, moons `#c8d2e8`), no longer
  the group's pale gold.
- **Sound (finding 18):** the idle comb sweep becomes a CC0 sand trickle; the tug a CC0 wind drone; the unbind CC0 swishes.
- **Tiers (LOW):** trials telegraph_k 1.3, cooldown_k 1.5, aggression 0.4; hard telegraph_k 0.9.

### 11.6 Where it appears (finding 3)

The section 7 wave table is the revised one (the group's share of the arena cap, shared 5).

### 11.7 Findings answered

| finding | answer |
| --- | --- |
| 1 light bodies | 2 kg, take_k 0.036, collapse only at 6.5 m/s; test_wear_kills reachable |
| 2 off camera | tug and collapse: a tell at the victim, directional audio, +0.2 s |
| 3 waves and disruptions | w4 hard 2, w6 hard 1, w8/w9 2, w10 hard 2; the tug is the one pull |
| 4 trial schools | telekinesis and earth; arcane only in waves and deathmatch |
| 7 bend | slingshot model, worked flyby table, answers: aim at the centre, kill the grain first; pale motes tell |
| 13 push tiers | tug 18 N s rock; sling 2.8 rock; collapse blast by distance |
| 16 sameness | cold blue-white accent; area attacks marked by a floor ring (shared 6) |
| 17 anticipation | sling whirl-up, tangent release, sun recoil; collapse locked, stagger defined |
| 18 sound | CC0 sand trickle instead of the comb sweep |
| 19 VFX | four beats per attack (11.4) |
| LOW | "active always s" fixed; trials differ from easy |
