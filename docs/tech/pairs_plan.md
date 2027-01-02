# The plan for every pair

Guy, 25 December 2026: build all of them. There are 756 ordered pairs of two different schools (the 28 doubles are apart). Each one has a
designed idea in `data/interactions.json` (`matrix`). "Built" means a mechanic of its own that passes the bar in `docs/tech/unique_pairs.md` (written on
the branch `game/unique-spells-2026-12-24`). A pair that is not built can still be cast: it has a name and does what the physics of its two schools does.

Every pair is meant at the full level: its own matter, motion, effect on the body and look, in all eight forms. Guy asked on 25 December whether all of them
can be; the lead said yes, at the cost of time. There is no lighter level unless he says otherwise. What cannot be made different is written down openly
(see "Pairs that will not come apart"), never filled up.

## Order

| Step | What | Pairs |
| --- | --- | --- |
| done | Eight pairs in all eight ordinary forms (fire + nature: five), and 24 older ones, most of them in one form | 32 |
| 0 | The built pairs leave the School Lab: duels against the bot, then the campaign, then network play. Later waves are built for every mode from the start | |
| 1 | Both schools are among the seven of an ordinary duel | 42 |
| 2 | The twenty chosen for what they change in a fight | 20 |
| 3 | One of the seven with another school of the first seventeen | 129 |
| 4 | Two schools of the first seventeen, neither among the seven | 86 |
| 5 | One of the seven with an academy school | 134 |
| 6 | All the rest | 313 |

Counted from the data on 25 December. The older 24 also need their other forms: do each with the wave that builds its neighbours.

## How to build many without making them alike

1. **Batches of five to seven that share a building block**, one branch a batch. The block is built once and made better in one place.
2. **The row is the brief.** Its `hook` says the one thing nobody else does. If two pairs of a batch look the same on stills at 12 m with the colour taken away, one is wrong.
3. **Both seats and every mode from the first commit**: the rival casts it at the player in a test, and no code asks for seat 0.
4. **Stills first, one film for a batch**: a close shot and the player's view of every pair in it. The six points of the bar apply to each pair.
5. **A batch is merged when its suites and the full gate pass**, then its branch is deleted.
6. **Balance before the next wave**: bots fight with and against the new pairs (`duel_bot_batch`). A pair that decides a fight alone is corrected first.

7. **Measure.** After each batch its time per pair goes in the table below. What makes the next batch faster is shared: blocks, one test harness, one film script.

| Batch | Pairs | Time per pair | Remarks |
| --- | --- | --- | --- |
| A | 6 | about 35 minutes (the lead's measure) | includes the shared forms, floor, steam and lodged blocks, the common matrix of forms and the film script |
| B | 6 | about 40 minutes of work, and as much again of runs (tests, bots, film) | the ice floor, rime and snow blocks are new; the harness and the film script of batch A were used as they stood. The slowest part is one engine at a time |
| G | 7 | about 4 minutes per pair for final integration and checks, excluding parallel preparation | roughly 29 minutes from joining the seven contributions through tests and the second recording. Includes the 42-pair visual review. The full gate remains open. |
| H | 7 | about 5 minutes per pair from integration through filming, excluding parallel preparation | Includes investigating first-release errors, replaying three conditional outcomes and checking creature state. The combined gate remains open. |
| K | 6 | roughly 5 minutes per pair during integration and verification | Six lightning orders, separate preproduction in parallel. Full combined gate pending. |
| L | 7 | about two minutes per pair through initial checks and filming | Excludes parallel preparation and pending full roster sweeps. |
| P | 6 | about two minutes per pair to focused checks | Ice, hands and cutting edges around iron. Three paid misses left to diagnose. |
| O | 7 | about two minutes per pair to focused checks | Two blade spins and five iron reactions. Five input misses need follow-up. |
| N | 6 | about two minutes per pair to focused checks | Includes geometry and motion debugging. Initial Nova error logged for a separate branch. |
| M | 6 | about two minutes per pair to the first complete scoped rerun | Excludes parallel preparation, the end of filming and full roster sweeps. |
| Q | 6 | About eleven minutes per order for the follow-up session alone | Includes P and Q recognition work, three bot samples and testing actual creature replies. Earlier preparation, filming and initial validation are separate. |
| R | 8 | About eight minutes per order from joining through the last bot run | Includes retests, drawing regression, two camera angles, eight extra duels and packaging. Parallel preparation excluded. |
| S | 6 | Roughly eight minutes per order | Includes the first smoke recording, visual revision, extra Smolder duels and repeat input on eight older orders. |
| T | 6 | About twenty minutes per order in the follow-up session | Includes input reconstruction, two rounds of filming and three repeated duel samples after correcting the light path. |
| U | 6 | About 13 minutes per order | Summoned bodies, paid-contact probes, close ring and hook corrections |
| V | 6 | About 11 minutes per order | Physical throws, retrieval and 64 bot matches |
| W | 6 | About 10 minutes per order | Optical paths, iron, moving quartz and four wrong releases |
| X | 6 | About 16 minutes per order | Light, two counters, hook replays and creature contacts |
| Y | 6 | About 17 elapsed minutes per order | Includes a separate skeleton and shard pass, duel batches and the live dash comparison |
| Z | 6 | About 12 minutes per order | Includes a second branch for boss guidance, live hook replay, movement comparisons and twelve extra duels |
| AA | 6 | About 8 minutes per order | Includes mistaken Rune replay, two-player wound tests and bot batches |
| AB | 6 | About 10 minutes per order | Includes the replay corrections, 20 extra duels and fresh wound comparisons |
| AC | 6 | About 10 minutes per order | Includes the crossed-loop replay, the extra duels and a second shoot with per-cast checks |
| AD | 6 | About 9 minutes per order | Includes the closed-sign replay, two wind origins, 36 bot duels and a stone cover control |
| AE | 6 | About 8 minutes per order | Includes the dry robe replay, wet wood, separated armour, 36 bot duels and reshooting the close camera |
| AF | 8 | About eight minutes per order including repairs and a second camera pass | 192 perturbed releases, 136 focused checks, 519 logic checks, 36 duels and 24 takes |
| AG | 6 | Three releases per form and order, 144 first casts paid. The six orders share 78 primary, 31 supplement and 520 logic passes. All 36 bouts ended. Verified six paid close contacts in 18 takes. Full-book selection and player balance open. |
| AH | 6 | Six orders, eight forms and 144 exact first releases. 80 primary, 41 additional, 520 logic. All 36 bouts ended. 18 recorded takes with 6 attributed contacts. Check selection and overhead warnings with players. |
| AI | 6 | Six orders, eight forms and 144 paid first releases. 80 primary, 61 additional, 520 logic checks. 36 duels ended. 18 filmed takes with six attributed hits. Full-book use was sparse. |
| AJ | 6 | Six orders, eight forms, 144 paid first releases. 83 primary, 47 additional, 520 logic checks. 36 duels ended. 18 filmed takes with six attributed contacts. Three orders still lack hits in natural bot matches. |
| AK | 6 | 144 paid first releases across eight forms. 88 focused, 71 related and 520 logic checks. 36 seeded duels and 18 filmed takes including six paid contacts. |
| AL | 6 | 144 first releases across eight forms. 149 distinct combat and related checks, 522 logic checks, 36 seeded duels and 18 filmed takes. |
| AM | 6 | 144 paid first drawings across eight forms, 166 focused and related checks, 522 logic checks and 36 seeded duels in 22 min 4 s of queued work. Six orders averaged 3 min 41 s each in that queue. Import, compilation and filming were separate. |
| AN | 6 | 144 paid first drawings across eight forms, 211 focused and related checks, 525 logic checks and 36 seeded duels in 13 min 16 s of queued work, averaging 2 min 13 s per order. This excludes the first failed pass, fixes, import, sustained Ray probes and filming. |
| AO | 6 | 144 paid first attempts, 214 focused and related checks, 528 logic checks and 36 seeded duels in 24 min 51 s of queued work. This averages 4 min 9 s per order. It excludes earlier failing runs, fixes, import, the extra bot replay, sound and sustained Ray checks, and recording. |

### What to check in every batch (each of these was found late once)

- A drawing the reader is not sure of crumbles, in play too: the test kit draws it again (`quality`), it does not loosen the check.
- A breath, a cone or a wave looks for the SKIN of a great beast (`meets_at`, `brushes`), never for the middle of its body.
- Two walls of one colour from the player's place: side by side, before the film. Earth + water got its watchmen that way.
- New pairs reshuffle every seeded bot match. Compare whole samples (12 or 20 seeds with the pairs, without, and with the last batch only), not one seed.

## The test that they differ

A promise is not enough. After the 42 pairs of wave 1, and again after every wave, a critic who built none of them sees short films **without names** and says
which pair each one is and what is special about it.

- `tools/pair_reel.py --blind --shuffle <seed> --out blind.mp4 --work DIR <pairs>`: every pair in the same yard, at the same distance, for the same length, a Bolt and
  its Wall. No caption, no drawing, only a number. The key goes to `DIR/key.txt` and is not shown to the critic.
- The critic gets the list of names and the one-line ideas, not the order. For each film: the pair, what is special, and how sure.
- A pair passes when it is named, or when only its mirror is named and the special thing is described rightly. A pair that is taken for another, or of which nothing special is
  said, goes back to work. The score of each wave is written here.
- **The hard cases** go in every round, side by side, because nature makes them alike: water + ice with ice + water; ice + air with air + ice; steam with spindrift (fire + water,
  water + fire, air + water, water + air); fire + ice with ice + fire (both end as hot water); air + fire with fire + air; air + earth with air + blades; earth + blades with earth + air;
  blades + ice with ice + blades; and the two of each mirrored pair of batch A.
- What a film cannot show (a slow pen, a planted foot) is measured by the pair's own suite.

### Pairs that will not come apart

None so far. Whoever finds two that cannot be made to differ in a way one sees or feels names them here.

## Wave 1, in batches

### A. Heat, water and earth on the floor (built, `game/pairs-wave1a-2026-12-25`)

Blocks: zone, steam, stuck on.

| Pair | Name | The one thing |
| --- | --- | --- |
| fire + water | Steam | Fire meets water at the ball: a rising white scalding cloud that blinds and never ignites (the only blind that clears from the floor up). |
| water + fire | Steam | The only cloud laid as a LINE: a scalding steam corridor that climbs along the whole jet path, and the jet arrives dry. |
| fire + earth | Magma | Heat melts the stone floor into a lasting magma pool with a black crust: the only melted-floor zone. |
| earth + fire | Magma | A molten rock that ROLLS: magma splashes the body it strikes, then the pool forms where the rock stops, with a lane of burning drips between. |
| water + earth | Mud | The only zone that holds the feet once and then only drags, and that plasters the body with mud; fire bakes it into a crust that breaks. |
| earth + water | Mud | Mud as a CAST: the hit limb is plastered and weighted (a heavy wand arm draws slower, a mud-caked leg drags), and the floor patch is only the splash. |

### B. Frozen ground and frozen joints (built, `game/pairs-wave1b-2026-12-25`)

Blocks: slide, frozen limb, snow, grip.

| Pair | Name | The one thing |
| --- | --- | --- |
| water + ice | Freezing | Wet then frozen: every joint the water covered locks and the puddle becomes a slide; the freeze is stage 1 for any part but the trunk, the neck included, and a frozen neck breaks only to a large blow. |
| ice + water | Freezing | Freezing from a point: a star of ice spikes from the stab locks the struck part and its neighbour, and reaches the feet only if he stands in water. |
| ice + earth | Hailstone | A STONE-CORED SHARD: a stab that cracks the bone under it and knocks back hard, and leaves its broken core as stone chips for the next throw. |
| earth + ice | Permafrost | Freezes the FEET TO THE FLOOR, not a joint: the foe is planted (he can turn, cast and Ward but not step), and the frost-heaved patch cracks into a pothole when he tears free. |
| air + ice | Blizzard | Snow driven sideways by the wind: one hard slow per body, thinned sight and a slick frozen floor left behind. |
| ice + air | Blizzard | A blizzard that stands where the shard lands: a turning snow column with one hard slow, no view out, a circular shove and a slick floor inside. |

### C. Wind that carries matter (`game/pairs-wave1c-repair-2026-12-26`)

The repair branch includes the newer Hailstone tuning from B. `test_pairs_wave1c` checks contact with a wizard and a beast, as well as grip, cover and the directions of the two blasts. A charged Shrapnel block now also breaks when pressed. Firestorm's leading Ray crest places heat on the hit accepted by the queue. Balance samples and the full gate remain separate.

Written otherwise than the rows below say: water + air is a bubble and not a ring of spray (a ring read as Steam cloud without its colour); air + fire is a
breaker that rolls and not a cone (three cones in one batch look alike). Its flare on other fires stayed.

Blocks: a cone of real particles, blast ring.

| Pair | Name | The one thing |
| --- | --- | --- |
| air + fire | Firestorm | A rolling flame front carries the target along and feeds on burning material. A headwind turns the front. |
| fire + air | Blastfire | The fire ball itself explodes outward: a fire mushroom and a blast ring that throws everything from the burst centre. |
| air + water | Spindrift | Spindrift from the wand: a cone of driven spray that soaks the whole fan, douses its fires and rains its clouds out of the air, leaving the lane clear. |
| water + air | Bubble | A floating bubble traps a shot or carries someone off the ground. A blow bursts it and drops the captive. |
| air + earth | Grit | A low sand cone that blinds only those who face it and sands every coating off the bodies in it. |
| earth + air | Shrapnel | The rock EXPLODES INTO ITS OWN GRAVEL: a spherical burst of blunt fragments that pockmarks every body and pane in range with many small voxel bites; it never blinds. |

### D. The hand uses the room (local implementation on `game/pairs-wave1d-2026-12-26`)

Each new entry advertises Bolt, Burst, Beam, Wall, Nova, Rune, Raise and Imbue. See `test_pairs_wave1d` for the shared sweeps and each pair's interaction checks. The caster can still swap hands, turn around or melt the grip of Cold Twist. Throughshot fragments can return from close stone. A dry cast of Lift Water only has a handful of water. Quarry reuses a fallen block before chipping more cover.

For films use `-- --probe film_pairs` with `PAIR=telekinesis+ice` (or another D key) and `SECOND=wall`. Use a private save path. In the close shot of Cold Twist the other wizard draws and releases a normal Fire Bolt, and the runner checks both tip position and direction. Both pens run on physics frames. Check every take for a clean spell and a real response.

Blocks: hand, prop drive.

| Pair | Name | The one thing |
| --- | --- | --- |
| telekinesis + fire | Torch | A real burning missile chosen from the arena's fuel, which stays lit where it lands and can be thrown again by either side. |
| telekinesis + water | Lift Water | The hand MOVES A PUDDLE: the nearest puddle (anyone's, live or slick) is peeled off the floor and laid under the foe, drying the ground it left. |
| telekinesis + earth | Quarry | The hand QUARRIES the arena: the block is torn out of a wall, pillar or floor, so the hole it leaves in cover is part of the attack. |
| telekinesis + air | Throughshot | Through and beyond: the burst at contact throws the foe back and blows the thrown object apart, its pieces flying on down the throw line into whoever stands behind him. |
| telekinesis + ice | Cold Twist | The hand POSES the limb before the frost locks it: the wand arm frozen behind the back, so he must turn round or change hands to aim. |
| telekinesis + blades | Talons | Three parallel cuts while the hand holds him still: a pin and a rake, never a pull. |

### E. The hand after the hit (`game/pairs-wave1e-2026-12-26`)

Blocks: hand, grip, haul.

Each of the six forms of contact has eight endings. A hand on a robe pulls gently enough for a dry hem to tear before the grip breaks. A wet hem stays whole. Undertow runs thin inward streams over real cells of floor. Ricochet locks in the old position, Whiplash counters a gust with a grip, Rivet responds to a subsequent blow, and Hook checks the injury before cutting. Rescue cancels the grip without removing the barb.

On 26 December, 48 wizard form cases and 36 moving toad cases passed. The creature sweep skips Bolt and Imbue. The six wizard Bolt pairs also passed three noisy paid first attempts apiece. General sweeps allow redrawing. All 15 wall comparisons used the same projection at twelve metres, with a maximum overlap of 0.7563 for Rivet and Ricochet. Include those two in the blind review. On this courtyard fixture, spawn settling moved fighters from 2.6 m to 3.78 m apart before release. The close sweep starts the six new pairs nearer so the test actually exercises a close spell. No spell range was increased.

| Pair | Name | The one thing |
| --- | --- | --- |
| fire + telekinesis | Fire Grasp | The hand grabs the burning CLOTH, not the body: the drag lasts until the fire eats through and the hem tears off. |
| water + telekinesis | Undertow | The only grab that works only on wet ground: the ankles are taken, the foe slides on his back along the jet's lane to the caster, and the grip dies where the floor is dry. |
| earth + telekinesis | Hurled Stone | RICOCHET VOLLEY: the debris the rock knocks loose is caught by the hand and thrown again at the same foe from the impact point, a spray of chunks from a new angle. |
| air + telekinesis | Whiplash | Opposite forces on one body: the gust shoves the whole body while a hand holds one limb back, so he spins and face-plants where he stood, with a cracked joint. |
| ice + telekinesis | Rivet | A RIVET OF ICE: the hand drives the lodged shard in and snaps it off flush, a cold plug that stops the bleeding until the next blunt blow bursts it inside the wound. |
| blades + telekinesis | Hook | A barb and a yank: an intact limb is dragged to the caster; a large barb in a part already at stage 1 tears it off and it flies to him. |

### F. Edges that carry an element (`game/pairs-wave1f-2026-12-26`)

Built on the corrected Bolt and Ray cue branch. The five combinations have independent artwork and contact rules. Searing leaves a hot split, Wet Line leaves a reversible conductor, Cleaver separates the second blow from the cut, Scythe checks a flat moving plane and Frostbite freezes the cut and one joint. Their walls use rising coals, a travelling crest, reciprocating stone blades, a broad horizontal sweep and branching ice respectively.

Run the five focused suites `test_pairs_wave1f,test_pairs_wet_line,test_pairs_cleaver,test_pairs_scythe,test_frostbite`. The first includes three noisy first attempts per pair and projects the actual wall voxels from twelve metres without colour. This projection is a regression check. Still review the moving effects in game. Check the same five pairs in `test_pair_bot` and `test_pair_duel` and leave the full gate and bot balance samples open until run.

For multiple clips in one session use `PAIR=blades+fire,blades+water,blades+earth,blades+air,blades+ice`, an isolated save path, `--fixed-fps 30 --write-movie fight.avi -- --probe film_pairs` and save stdout plus stderr to run.log. Each new pair opens a fresh duel. The tool checks the two clean Bolt takes and one Wall for each pair before cutting the video.
```
python tools/pair_reel.py --recording fight.avi --session-log run.log --out edges.mp4 blades+fire blades+water blades+earth blades+air blades+ice
```


Blocks: carrier, cut.

| Pair | Name | The one thing |
| --- | --- | --- |
| blades + fire | Searing | A cauterised cut: it never bleeds, its char delays heals, and the fire runs outward along the slit cloth line. |
| blades + water | Wet Line | A wet blade that paints a wet streak on the floor along its whole flight: a fuse line from caster to foe that conducts and freezes, both ways. |
| blades + earth | Cleaver | The cleaver: cut plus a blunt crack in the same place, and its stone back drops at his feet as a throwable chunk. |
| blades + air | Scythe | One wide flat crescent that mows a horizontal lane at one height: every rope, banner and limb in its plane is cut. |
| blades + ice | Frostbite | A frozen cut: no bleeding while frozen, the nearest joint locks, and the part is stage 1 for a blunt shatter. |

### G. Matter with an edge, and the two thaws (`game/pairs-wave1g-2026-12-26`)

Each row has eight forms. A paid sweep exercised 56 wizard cases, plus 42 moving toad cases for the six forms in the creature sweep. For all 50 mixed registry entries, including the five-form Fire then Nature, there were 100 Bolt casts from both seats, 50 single chest Bolt survival checks and 200 Bolt encounters across a toad, a living bell, the Pot Heart and the Moth Mother. These runs use the normal recognition path with redraws allowed. The separate first-attempt check got 21 of 21 paid Bolts for G with the three fixed noise and tilt samples in `test_edge_pairs`. This gives no guarantee for other drawings or endings.

The first thaw Walls looked too close in projection. Splash now throws arcing spray above the hot jets. Runoff leaves gaps between the spillways. Colourless projected overlap at twelve metres fell from 0.748 to 0.445 between them. The largest of 21 comparisons in G was 0.676. The runoff suite also checks flight art and actual firing lanes.

#### Review of the 42 ordinary pairs

A separate agent received a numbered, shuffled set without captions, spell gestures or sound and the list of ideas. It reviewed sampled frames of each launch, close impact and Wall in the same courtyard. This used 15 frames per clip from the recorded takes. Durations differed. The key was held separately. It named 42/42, with 35 high and seven medium confidence. The two small blue shots Jetcut and Glass Cut were especially hard to separate at the wrist. The other uncertain reads were Quarry, Hailstone, Water then Fire, Ice then Telekinesis and Blades then Ice. A continuous groove in stone and a snap on an already frozen limb require separate setups. A human review at combat speed is still due.

The same 12 seeds (1 through 12) ran with tier 5 in the first seat against tier 4. Use `--probe duel_bot_batch 5 1 --count=12` with `--skip-pairs=all`, `--skip-pairs=<G>`, `--only-pairs=<G>` and `--only-pairs=all`. Substitute `fire+blades,water+blades,earth+blades,air+blades,ice+blades,fire+ice,ice+fire` for <G>. All 48 fights finished. The higher tier won 12, 9, 11 and 7 respectively. The first two samples predate the surface-cut correction. All precede the restricted-book ending fix. All ordinary bot tactics already use allowed duel endings. The log counts first emitted pair events and tagged hits. A missed cast may emit no event. Shear had no event in those samples. A focused test checks that the planner picks Shear against a running caster with either a Bolt-only or a Burst-only book. Repeat with swapped seats and check natural close play before drawing balance conclusions.

Blocks: carrier, cut, crystal.

| Pair | Name | The one thing |
| --- | --- | --- |
| fire + blades | Cinder | The ball breaks into a forward fan of burning blade shards: many shallow seared cuts in a cone behind the hit. |
| water + blades | Jetcut | Pressurised water with an edge: a thin wet cut with a shove, and as a beam the only pair that truly scores stone. |
| earth + blades | Flint | A LOW RING OF FLINT CHIPS that cut shallow and STRIKE SPARKS on metal, lighting the cloth of whoever wears it. |
| air + blades | Shear | A gust full of small blades: many shallow cuts on the facing side of everyone in the cone, cloth shredded, balance lost. |
| ice + blades | Glass Cut | A glass-cutter: a thin cut that bleeds normally on warm flesh; a large shard scores any frozen part and it snaps off whole. |
| fire + ice | Thaw Splash | The ice load melts in the ball into scalding water: a wet, scalded, unburnt target, and every ice near it unlocks. |
| ice + fire | Thaw Runoff | Thaw from inside the stab: the shard melts in the wound and its scalding runoff soaks and unfreezes only the body below the impact point. |

## Wave 2 (20)

### H. Seven in play (`game/pairs-wave2h-2026-12-26`)

Pulse (Lightning then Water), Grove (Nature then Water), Hoarfrost (Nature then Ice), Burning Glass (Light then Fire), Nightglass (Shadow then Ice), Icicle (Size then Ice) and Leech (Life then Blood). Each has its eight deliveries, a pair handler, art, defences, bot logic and tests. The active book now uses 57 entries including the five-form partial pair.

- Check for a wall and intact cloth before Icicle recoil can floor the wearer. Test release, fire and tear-off. Pulse should leave the wearer able to step out. Its wet spokes reach inward with the same tile budget, preserving a dry eye. A moving toad uncovered the gap. Story impacts now transfer late wet and charge values to the part that was hit. Test actual matter on living parts. Look for fibre lost on a burn even when there is no immediate HP change.
- H focused suites passed 11 + 46 + 22 tests in Godot. The shared four-species sweep passed 6 tests. After addressing the Pulse entry contact, rechecked 114 casts from both seats and the seven-pair seat group. The largest projected wall overlap at twelve metres was Grove / Hoarfrost (0.603). Compare in motion too. The three clean conditional takes in `tests/film_pairs.gd` use PAIR_SCENE=examples in the order Lightning + Water, Size + Ice, Life + Blood. Verify wet_step, pinned and drank in the log.
- Same twelve seeds at tiers 5 vs 4 gave seat zero 10 wins with the previous book, 11 with H alone and 4 with the combined book. Two prior runs went to time. Hoarfrost never got chosen in these samples. Treat that as a planner and balance question. The bots sample Bolt and Wall. These runs do not validate Nova.
- Independent first-draw probe with three increasingly imperfect traces per delivery recorded 166/168 launches as intended. Both misreads were paid. See CONTINUE for the exact replays. No combined gate sign-off.

### I. Tracks, a blind side and a passage through bone (`game/pairs-wave2i-2026-12-26`)

Redwater (Blood then Water) prints a trail on real ground. Drizzle (Shadow then Water) follows under open sky, douses fire and invites lightning. Clot (Blood then Earth) splints one joint, sometimes saving the wearer from the next blow. Sunmote (Light then Levitation) steers by light. Blind Spot (Psychic then Shadow) hides only the caster, only from someone looking. Ossuary (Necromancy then Earth) raises bone guards and separate breakable bays. Open Grave (Necromancy then Space) fixes a visible exit on suitable remains, otherwise the fall is local.

- Blood beams collect their held cost in blood. Life only closes what remains of that cast's own wound. Keep earlier injuries, later cuts and the price already paid intact. Test secondary contact across pairs, free movement on falling under a brace, cover, raised weapons, the shared story summon budget and a real roof over a grave.
- Wall projection at twelve metres had its greatest overlap between Ossuary and Sunmote (0.604). Recheck in motion at the blind review. The film shows two Bolts and a Wall per pair. Open Grave has no remote remains in those takes.
- Tier 5 vs 4 over the same twelve seeds yielded 8 wins for seat zero with the previous book, 6 with I alone, 10 with the full 64. None went to time. All seven were planned in the I-only games. The old event counter registered no releases for Drizzle, Clot or Blind Spot in that sample. Future batches count the paid instance entering play even if it makes no contact. Recheck actual choices and balance on the combined book.

### J. Openings, objects and a second roll (`game/pairs-wave2j-2026-12-26`)

Freefall (Gravity then Space) carries downward speed between mouths. A single escape dash can break the loop. Snatch (Space then Telekinesis) leads with the arm, checks shoulders along the lane and checks the receiving space again before passage. Ward faces the aperture even if the arm swings. Shell Game (Illusion then Space) offers four pictures and one actual crossing. Firewood (Animation then Fire) leaves hot splinters. Keystone (Animation then Earth) can remove masonry and leave ammunition. Both need a real source. Reprise (Chaos then Time) rerolls at fixed coordinates. Its wall waits for the warning before striking.

- All 60 focused tests passed, including 48 wizard and 36 moving toad form rows. The latter exclude Bolt and Imbue. Some form tests redraw. Rebuilding the yard for each filmed angle preserves a real source for each animation cast. The recording checks both material removal and wall construction.
- Comparing the same twelve seeds per loadout at tiers 5 and 4, seat zero won 9 with the prior book, 8 with J alone and 6 with all entries. No timeouts. Every new pair launched with J alone. Snatch scored no bot contact in that sample, so revisit bot aim. These are small samples, not balance certification.
- The greatest projected wall overlap at twelve metres was Firewood versus Keystone (0.735). Their timber and stonework were distinguishable in the independent review.
- Wave 2 identification on 26 December used 20 shuffled silent clips without glyphs or titles. An independent agent given the roster and twelve chronological frames per clip matched 20 of 20 with distinct visual cues. Fifteen high, four medium, Nightglass low. Revisit ice material, Icicle growth, Sunmote ascent, the Leech transfer, Clot's heart motif and readability of the repeat hit. This does not measure human perception under pressure. A second independent critic reviewed the 22 difficult Wave 1 cases side by side on the existing anonymous sheets during this round. All 22 were named correctly, five with medium confidence. Those were Shrapnel, Glass Cut, Water then Ice, Water then Fire and Frostbite. No new recording of the older pairs.

| First school | Second school |
| --- | --- |
| lightning | water |
| psychic | shadow |
| shadow | water, ice |
| necromancy | earth, space |
| life | blood |
| blood | water, earth |
| gravity | space |
| space | telekinesis |
| size | ice |
| illusion | space |
| nature | water, ice |
| light | fire, levitation |
| animation | fire, earth |
| chaos | time |

## Wave 3 (129)

### K. Six orders around Lightning (`game/pairs-wave3k-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Fire + Lightning | The fireball dries the contact. One arc prefers a real flame over another conductor. | Douse the flame, block the approach or ground the jump. |
| Lightning + Fire | Entry and exit share one dose. Boots complete the path. The rune reverses it. | Jump to disconnect the return, or get wet to vent heat. |
| Earth + Lightning | The rock jolts on contact and a displaceable basalt post grounds arcs from either side. | Leave the wall as its sparks climb. Knock the post out of line. |
| Lightning + Earth | A crown of glass fuses to the floor under the strike. Running and landing matter. | Walk, break it with stone or cross timber. |
| Water + Lightning | An exposed wet caster can be caught in the same discharge. Charged water responds to new footfalls. | Stay dry or ground the pulse while it gathers. |
| Air + Lightning | Pressure narrows the live paths to bodies in the moving front. Even dry bodies can relay the arc. | Move to the side or breach a column with Earth. |

- The same physical ray, material and Ward checks apply to redirection. A ground stake intercepts existing Pulse, Lightning and Shadow Wire paths. The Fulgurite timber check puts the fixture in a clear lane and verifies the height of its top. The original ray hit LowWall2. The old second Fire Shock pool was behind cover. Both new pools are real and only the nearer one charges.
- KBatch26 passed 60 tests, including 48 wizard form cases and 36 moving creature deliveries. Bolt and Imbue also have separate creature checks. Some Imbue entries in the general kit take another drawing. That kit is for delivery, not first-attempt reliability. The 15 pairwise monochrome wall comparisons at twelve metres peaked at 0.578. The blind review of the wave is still ahead.
- KCore26 passed 42 checks for Field Notes, bot decisions, existing pulses, school bolts and the shadow wire. KSeats26 and KBeasts26 cover both seats and four creature bodies. KSeats26 passed all four checks with 152 seat launches and 76 single-Bolt survival cases. KBeasts26 passed six checks with 304 Bolt rows. The Bell Market recording StormSchool shows eighteen clean releases in three views per order. A release does not guarantee a hit.
- In twelve seeds per book, seat zero (tier 5 vs 4) won 5 with the prior book, 8 with just K and 9 with everything. Seeds 3 and 9 of the full book reached the clock. Fire + Lightning never came up in K-only. With only this order enabled and sides swapped on seeds 13 to 16, both bots launched it and one hit was credited. K-only saw no credited Fulgurite or Charged hits despite launches. Investigate leading a running target and count non-damaging water contacts separately. A small bot sample cannot settle balance.
- KNoisy26 launched 142 of 144 first attempts correctly. Two paid solo Orbits replaced Earth + Lightning Wall and Air + Lightning Wall. Keep the original failures. Replay the same inputs after a separate reader change. The gate for main has not run on the combined work.

### L. Seven more Lightning orders (`game/pairs-wave3l-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Lightning + Air | Each hop blows its target away from the last link. A puddle can send a gust too. | Spread out before the strike. Leave the water. |
| Ice + Lightning | A charge stays in the struck limb. A hit on the wand arm interferes with drawing. | Move the wand to the free arm. |
| Lightning + Ice | Current freezes its wet entry point. A frozen step can end the chain. | Stay dry. Fire can restore movement and conductivity. |
| Telekinesis + Lightning | The wand is primed to shock its owner on the next drawing motion. | Touch its tip to the ground before drawing. |
| Lightning + Telekinesis | A brief loss of muscle control lets the ankle swing round before a sideways throw. | Use a facing Ward or break the hold with Arcane. |
| Blades + Lightning | A moving edge can jump a small gap to a conductor. A nearer dry arm can still catch the blade. | Stay dry and out of reach. Deflect the edge with earth. |
| Lightning + Blades | Shallow cuts branch out in sequence from the point of contact. | Armour limits branching. Earth can stop the arc. |

The eight forms deliver each order's mechanic in different ways. A hit, a launch and a tactical choice are separate observations. The registry now has 82 ordered mixed pairs covering eight forms. Fire + Nature still has partial coverage. Of 756 orders, 674 still need one or more forms.

In the L tests, 56 wizard deliveries and 42 moving creature cases ran alongside specific checks on the other seat, Wards, bolts and coats. The greatest overlap among the 21 wall silhouette comparisons at twelve metres was 0.673. The input probe made 168 paid first releases of the intended form across three generated hands. The dry forearm and the offset path to the wet chest are separate regression cases. A successful input does not imply that the intended limb was struck.

### M. Six ways to lift a body or change its cover (`game/pairs-wave3m-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Fire + Levitation | The flames on the robe power the rise. A hotter fire lifts faster. | Douse the robe or turn the fireball with a stream. |
| Levitation + Fire | A separate drifting lantern drops hot coals. | Move out from under the light, blow it aside or quench the coals. |
| Water + Levitation | A screen of floating beads works in both directions. A shot spends one bead. | Freeze beads or fire through a gap. |
| Levitation + Water | One suspended globe stalls physical ammunition, snuffs fire and slows entrants. | Stand clear when it releases its contents. |
| Earth + Levitation | A slab carries riders up and exposes them above cover. | Jump off or use the height and ride it down. |
| Levitation + Earth | A hanging rock blocks shots. Contact makes the rock fall on whoever is beneath it. | Nudge it aside, or trigger it from safety. |

There are 88 mixed orders with all eight entries in the catalogue. Another 668 orders still need work, including Fire + Nature. A catalogue entry is not proof of balance, netplay or reliable player input.

The final scoped suites passed 53 checks including the bot tests. The harness logged 48 wizard form cases, 36 moving beast form cases, 18 first-release Bolts and 15 wall comparisons at 12 m with maximum overlap 0.499. The separate three-hand probe delivered 144 of 144 first casts to the intended pair. These are controlled strokes. The broader mouse replay on the parent found many mistakes and remains the more demanding input check.

### N. Lift with wind, ice or a spectral hand (`game/pairs-wave3n-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Air + Levitation | A curved gust rolls the victim by turning the torso and ankles. | Meet the front with earth or interrupt the ride with gravity. |
| Levitation + Air | A moving air pocket cuts sight lines through steam and a patch of sand. Its first body contact bursts it. | Earth softens the burst. Gravity drops the pocket. |
| Ice + Levitation | A shard lifts a robe to a real wall or overhead surface, fastening it by an intact stitch. | Tear cloth with a jump, melt it or pull it down. |
| Levitation + Ice | A slick shelf supports either fighter. Its side can lock a joint. The beam tows a narrower shelf through gaps. | Land on top, jump away or destroy the ice. |
| Telekinesis + Levitation | An upright hand carries a target to the lowest obstacle above either shoulder. The legs kick before the release. | Ward, interrupt the hold with Arcane or use gravity. |
| Levitation + Telekinesis | A hanging hand grabs a physical missile and throws that same piece back at a foe. | Fire an energy spell through it or drop the missile with gravity. |

94 orders have eight entries. 662 are incomplete. Scoped checks passed 64/64. The log includes 48 wizard form rows, 36 moving beast rows, separate Bolt and coat checks, 18 first Bolt attempts and 15 wall comparisons at 12 m (maximum mask overlap 0.309). The first controlled eight-form input pass logged 143/144 intended releases. One Telekinesis then Levitation Nova was read as two Telekinesis glyphs. Keep the failing stroke as a regression fixture. Network parity, player testing and the combined gate remain open.

### O. Swinging edges and metal bonds (`game/pairs-wave3o-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Levitation + Blades | A pivot sweeps the lane with a gold cutting edge. | Move through on the silver return or use Gravity to drop the pivot. |
| Blades + Levitation | The cut turns the body in a suspended arc, with beads hanging where the cut landed. | Back into a rail or restore weight with Gravity. The camera stays free. |
| Water + Metal | A skipping jet tugs sideways. A metal wand can slide out of a wet hand. | Oak stays in hand. Lightning interrupts the magnetic pull. |
| Metal + Water | A lodged slug leaves a wet trail that can carry lightning back. | Break the wet path, freeze the trail or protect the feet. |
| Earth + Metal | An iron-faced die buckles a plate into a joint. | Dash to tear free. Bare legs take the hit without binding. |
| Metal + Earth | An ore shell bursts and the iron weighs down the struck part. A full chest hit can knock down once. | Strip the shell with wind or deflect the core with lightning. |
| Fire + Metal | Heat links an intact plate to exposed metal or folds the gauntlet against the chest. | Quench the joint or dash to tear the tile away. |

101 of the 756 orders now have all eight forms in the registry. 655 are incomplete, including Fire + Nature. Focused runs cover 72 distinct tests (nine repeated Pendulum tests counted once), 56 wizard form rows, 42 moving-creature rows plus separate Bolt and Imbue checks. All 21 first Bolts and 21 wall mask comparisons at 12 m passed. Maximum overlap 0.529 for the two water/metal orders. The first automated eight-form drawing sample was 163/168. Four hooks became Runes and one Fire + Metal Nova became Fire + Air Burst. Do not call this complete recognition coverage. Live balance, network parity, player evaluation and the full combined gate remain open.

### P. How the metal is attached (`game/pairs-wave3p-2026-12-26`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Ice + Metal | A forked needle chills a specific tile or iron pin. A second blunt impact there sheds magnetic splinters. | Heat thaws. Lightning sends the splinters straight instead of following iron. |
| Metal + Ice | A heavy horseshoe freezes onto a limb. A boot cannot sprint or jump. Arm hits weigh down the swing. | Heat releases the cuff. Dodge still works. Deflect the flying iron before it freezes. |
| Telekinesis + Metal | A floating clasp leads the body by a plate, or the casting arm alone on a robe. Moving the aim steers it. | Break sight, shed the plate or interrupt the magnetic grip with lightning. |
| Metal + Telekinesis | A lodged handle becomes the pivot for one hammer throw. Late aim sets the release direction. | Break the hand with Arcane, knock the handle free with lightning or put cover in the way. |
| Blades + Metal | A conductive edge leaves iron in a cut. Nearby metal pulls on that point even through cloth. | A magnetic curtain can steal the blade in flight. Earth can deflect it. |
| Metal + Blades | A toothed disc lodges on plate, weighs down the limb, saws a narrow opening and splits into flying halves. | Lightning throws off the disc. Earth dulls the teeth but leaves the weight. |

107 full orders out of 756 are registered, with 649 incomplete including Fire + Nature. Its five forms are Bolt, Wall, Nova, Rune and Raise. The 28 same-school doubles do not count toward this total. PFrostB26, PHand26 and PTeeth26 passed 64 distinct tests. There were 48 wizard form cases, 36 moving-creature form cases plus separate Bolt and Imbue coverage, 18 first Bolts in the wide book and 15 distinct pairs of uncoloured wall masks at 12 m. Maximum overlap 0.688 for Iron Edge and Cold Short. The film probe accepts PAIR_SCENE=iron to give its target an actual breastplate and arm guards for Ice + Metal and Metal + Blades.

The separate 144-attempt input probe launched 141 requested casts. Telekinesis + Metal Nova at seed 36 became Telekinesis + Levitation Burst. Both orders of Telekinesis and Metal Imbue at seed 24 became Rune. All three spent mana. No retries or forced recognition. The full combined gate and human balance review are still outstanding.

### Q. Mind and matter (`game/pairs-wave3q-2026-12-26`)

Six orders use the eight ordinary forms. Fire into Psychic interrupts a stride while the enemy can see the flame. Psychic into Fire lights the hat and a dodge can throw it. Water into Psychic leaves a reflecting pool. Psychic into Water tracks the brow and blurs the victim's view. Earth into Psychic uses falling stones. Psychic into Earth leaves a late, swinging weight and echoing footsteps.

- All six have dedicated rival and creature checks. The first run found a held Orbit swallowing the second glyph of Fire then Psychic Wall. Keep the comma when a closed second shape continues sideways across its width and leaves the candidate ring open. A real charged ring still selects Orbit. The input control compares local reads and network packets.
- Godot ran 65 distinct focused cases including the corrected suites. The trial recorded all 48 casts against a wizard, 36 area and channel forms on a creature, 18 first Bolt attempts with noise and 15 distinct wall silhouettes at twelve metres. Highest overlap was 0.671 to three decimal places. The school and form matched on 18 recorded Bolt and Wall takes.
- The editor import and 499 logic tests passed. The separate noisy first-draw run launched 141 of 144 requested casts. The three paid errors all involved Earth then Psychic. Wall with seed 36 became Earth then Water Orbit. Imbue with seeds 12 and 24 became Rune. The errors recurred in the twelve-draw follow-up. Preserve those controls for the next reader pass.
- Q accounts for 113 complete registrations including the prior batches. The partial Fire then Nature and repeated schools are outside the count. These are development checks. Full-school balance, human reading and campaign-wide regression remain separate.

#### P and Q drawing follow-up

- The second sign can already be closed before a Wall crosses its start again. Check where the exit leaves the outline. For Imbue, compare the same sign on both sides of the acceleration into the hook and keep the Rune as a competing read. A fast departure onto the Nova ring can move the detected corner by one sample. Revisit the bend only if the stroke actually curls around the open sign. These decisions use the path, speed and existing recognition thresholds.
- Regression replays covered the raw and packed strokes, including all six original failures. In a comparison of 11,148 readings the change recovered 15 requested results and lost no previously correct school and ending. This includes two simulated hands on six endings across the 28 by 28 ordered grid. It does not test every possible gesture.
- Repeating the paid first draws in the game gave 288 of 288 intended releases across P and Q together, up from 282. Each of the twelve orders used eight endings and the same three pens (noise 0.16, 0.28 and 0.40 with tilt 0, -4 and +7 degrees). The editor import and all 503 logic cases passed. These figures describe generated input. Human testing is still needed.

#### Returning a blow in a creature room

The original Imbue check stopped once the coat was armed. A creature has no wizard seat. Some coats spent themselves on the incoming hit and found nobody, while others could answer the first creature in reach. Attacks with a known creature now keep the local instance ID through the hit queue. A return checks that same living attacker at resolution. It still needs the appropriate reach, line of sight and gaze. An unowned hazard can spend the coat without picking a bystander. This does not change the network hit contract. Some scripted boss hazards still carry no owner.

The six Q coats and Blind Spot now have direct hit tests in a moving toad room after a paid draw. Separate tests cover a moving shot retaining its owner and an anonymous falling rock. The four coat cases, 65 Q cases and 36 related regression cases all passed on the follow-up, along with 503 logic checks.

Before this creature follow-up, three bot runs used the same twelve seeds. All 36 duels ended. Median game time was 42.8 seconds excluding Q, 39.9 with Q as the only mixed options and 54.4 with all pairs. The first seat won 9, 11 and 7 respectively. With Q filtered in, both bots together made 44 plans, launched all six orders across 28 casts, and logged seven pair contacts. Hat Wick, Looking Glass and Starfall recorded no contact in that sample. Looking Glass made contact in the full book. The seat skew and sparse contacts warrant further playtesting. These samples cannot establish equal strength.

### R. A watched spell and a physical hit (`game/pairs-wave3r-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Air + Psychic | A travelling gust pushes the body. Watching it reverses the next sidestep while keeping forward movement. | Turn away to avoid confusion. Stand still or use Light to regain your bearings. |
| Psychic + Air | The lens takes your breath. Walking and drawing stay available while sprinting and jumping recover. | Break eye contact before the hit. Earth braces the shove. |
| Ice + Psychic | The rink changes the direction of skating as long as a foot is on the ice. | Jump to leave the surface. Light clears the trick, Fire melts the ice. |
| Psychic + Ice | A frozen collar limits body rotation and leaves the neck exposed to a second aimed hit. | Look away or use Light. Aim and Ward still turn freely. |
| Telekinesis + Psychic | A floating hand waves an actual coin in front of the viewer. It can follow a small turn. | Turn sharply or knock the coin out of the air with a Bolt. |
| Psychic + Telekinesis | A second gaze from the same wand can catch the viewer even after turning away. | Walk behind cover to break the line. |
| Blades + Psychic | A witnessed cut makes the opposite limb feel the wound. A mirrored limp costs no extra blood or tissue. | Avert your gaze or use Light to clear the phantom sensation. |
| Psychic + Blades | A visible lens warns of an edge running back towards the caster. The first limb crossing it takes the cut. | Break sight or blunt the edge during the warning. |

The rink originally spent its single reversal on a brush with the growing edge. A jump at that instant barely left the ground. Ice still reduces grip on first contact. The reversal now requires continuous contact while the front travels one cell. The original jump and steering test passed unchanged.

The first automated input pass spent mana on a Rune in place of Vertigo Imbue (seed 24). The first interval of the outgoing flick straddled the end of the sign. A straight three-sample leg must now pass the same speed threshold as a whole if that first interval is mixed. The fold still has to fit the hook geometry and improve the score for the same sign. A comparison of 14,308 reads recovered three correct results with no loss of a previously correct label. The run included 84 live stroke replays and packet round trips, six simulated single-sign hands per ending, and two simulated strokes per ending across all 28 by 28 orders for the eight ordinary forms. This measures the change from the previous reader. It does not imply perfect recognition over that grid.

The paid repeat in the game matched 192 of 192 requested identities and endings for this wave. The editor import, 504 logic checks and 87 focused cases passed on the revised build. These included 64 wizard form rows, 48 moving-creature rows plus dedicated Bolt and Imbue checks, real returns from seven reactive coats after a creature strike, 24 noisy first Bolts and 28 uncoloured wall comparisons at twelve metres (highest overlap 0.681). Coin Turn's coat deploys its own coins. The bot tests cover delayed sightings and restricted spellbooks.

With the same twelve seeds per run, all 36 bot fights ended. Excluding R, the median was 54.4 seconds. With only R as mixed options it was 35.3, and with the full registry 41.6. The higher tier won 7, 9 and 9 respectively. In the R-only group the bots launched 19 mixed spells, but none of the first three orders. An additional eight fights reversed the seats and offered those three orders. They all ended, with 8 Vertigo, 6 Winded and 10 Mirror Rink launches. All eight orders were thus cast in bot combat. The contact counters were sparse, especially for the two Air orders. Check the difference between indirect control and recorded hits before drawing balance conclusions.

The two Bolt views and one Wall view per order were checked in 24 takes. The delayed reactions are easiest to see in motion. The 121 complete registrations exclude self-pairs and partial entries. Human review, network parity and the full combined gate remain open.

### S. Shadow on cloth, stone and ice (`game/pairs-wave3s-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Fire + Shadow | Coals smoulder where they landed. The smoke hides sight and can relight a robe without repeating the opening hit. | Blow the bank away or flood it with Water. |
| Shadow + Fire | A dark wick burns cloth, skin or timber without lighting the room. An ordinary flame nearby still shines. | Bend the moving wisp with Light or douse the burn with Water. |
| Water + Shadow | A face stain travels on the victim. The ink pool stays where it fell and hides its maker's trace. | Wipe the face with a free hand or wash it. Light reveals the trace. |
| Earth + Shadow | Charcoal hits the wand and obscures the exact mana reserve. The low warning remains. | Flick the wand between drawings or clear the soot with Light. |
| Shadow + Earth | A ripple solidifies at contact. The gate spends a single stone on an incoming projectile. | Dodge, raise a Ward or cut the gate open with Light. |
| Ice + Shadow | A low bank conceals slippery ice and traps. Clearing either layer leaves the other active. | Light uncovers the floor. Fire restores grip. |

At twelve metres the first Dusk Stone wall overlapped Smolder by 0.829 without colour. A pair of basalt teeth now frame a glowing keystone. Two arched seams meet across the wisps. The first recording also showed near-solid blocks swallowing the hot edge of Smolder. After separating the coals, lifting sparks outside the bank and curling the rising smoke, the same comparison fell to 0.506. The highest overlap among all fifteen comparisons was 0.716. The bot test now waits for the real observation delay before asking what the rival saw.

The editor import, 504 logic tests and 69 distinct focused tests passed including retests. There were 48 wizard form rows, 36 moving creature rows plus separate Bolt and Imbue checks, six returns to the actual attacker after paid creature-room draws, and 18 first Bolts. All 144 simulated first strokes in a separate paid run selected the intended order and ending. The eight older orders with failures in J, K, N and O also matched all 192 requested casts when replayed with the same three pens. Harder and human strokes remain open.

All 36 duels ended across the same twelve seeds per group. The higher tier won 9 excluding S, 8 with only S as mixed options and 10 with all pairs. The median times were 41.6, 38.8 and 43.3 seconds. With S selected, the bots launched 25 pairs and recorded six contacts. Smolder was planned but never launched. Eight extra duels in reversed seats with Smolder as the sole mixed option ended with 26 launches and five contacts. Dusk Stone and Murk did not score a recorded pair contact in these bot samples. Floor control needs a separate human assessment.

The film has two Bolt views and one Wall per order. The final smoke drawing changed only the appearance after the logic and duel samples. The Smolder and wave suites and the recording were repeated after that change. The total is now 127 full registrations of the 756 mixed orders, excluding partial entries and self-pairs. The full combined gate, network parity and human testing remain open.

### T. Smoke, sleeves and the shape of a shadow (`game/pairs-wave3t-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Air + Shadow | A pressure wave rolls into a smoke bank. Reversing the wind can roll it back over its maker's eyes. | Step clear, blow across the bank or open a narrow sight line with Light. |
| Shadow + Air | Falling snuffers put out fires and darken nearby lamps. Either player can conceal a drawing inside the pocket. | Use cover, turn a Ward towards the wisp or move clear before the hoods drop. |
| Shadow + Telekinesis | A hand pulls a real hat over the eyes. Losing the hat breaks the grip. The enchanted lining can instead shield the wearer from a flash. | Leave a hand free to lift the brim or break the grip with Arcane. |
| Telekinesis + Shadow | A spike pins the projected shadow. You can circle it or approach. Moving away draws the tether tight. | Swing a light across the body, remove the light source or dispel the spike. |
| Shadow + Blades | A needle nicks the skin beneath intact cloth. The stain appears later without another wound. | Turn a Ward towards the needle or meet it with a rigid plate. |
| Blades + Shadow | A moving blade leaves a slit along its path. It hides one follow-up drawing across the cut. Shots still fly through. | Move to see around the slit, reveal it with Light or bend the blade with Earth. |

The first Stake threw standing test targets down before it could pin them. Its shove now takes the common impact gain into account. A moving light lengthens the shadow without renewing the hold. The original test aimed the long shadow across a parapet. The revised test checks the actual projected length and lamp along a clear lane. The hat survives its own opening jolt. Snuffer and Blind Hem show the moving wall before it can hit. Deflected slit segments now meet where the blade turned. The follow-up test waits for the pen to become idle after release.

The shared Razor coat now counts towards the zone limit and answers on the next step. It uses the attacking creature's identity and nearest skin, including when the centre of the part is beyond reach. The added checks cover six earlier blade orders, unowned impacts and distant attackers without adding anything to the new order count.

The first simulated drawing run cast 141 of 144 correctly. One continuous spiral fired a Bolt. Two surrounding rings swallowed the inner sign and cast Air as the second school. The reader now checks whether a short, weakly cued corner is still winding around the same centre. It can also recover a closed outline or hollow arch with an independently measured enclosing ring. No symbol, spell or seed is hard-coded. Of 14,380 comparisons against the old reader, only the three captures and their packet versions changed. All six were corrected. This measures changes, not the accuracy of the full synthetic set. An alternative that retried duplicate cuts also turned a previously correct Hourglass into a Z and was discarded.

The repeat matched all 144 paid first draws across the six orders, eight forms and three prescribed noise settings. Six raw examples are kept as regressions including a deliberate Bolt and held Beam. The editor import, 506 logic tests and 74 focused tests passed. Another 27 map and gallery tests passed. The sweeps include 48 wizard forms, 36 creature forms, separate Bolt and Imbue checks, 18 first Bolts and 15 uncoloured wall comparisons at twelve metres. The largest overlap was 0.609 between Hood Down and Rolling Smoke.

All 36 bot matches ended. Tier five won 10 without T, 11 with only T available for mixed spells and 8 with the complete book. The respective median durations were 43.3, 42.5 and 46 seconds. In the T group 41 decisions became 25 launches and nine landed hit events. The separate projectile counter recorded one contact. In the full book the only T decision never launched. Before the lighting correction, two additional sets of eight matches with reversed seats ended. With only Stake as the mixed option there were six launches and one landed hit. With only Blind Hem there were 29 and nine respectively. The full book sample is too sparse to establish balance.

The first Bell Market footage showed a puff where a floor pin was expected. A ray to the moon hit the transparent academy boundary. The market without scenery also lacked its moon. Only rays towards the sky now ignore this boundary. Actual cover still blocks the light. The four college maps use the same moon settings with or without scenery. A new simulation checks both kinds of market, the physical boundary, a paid pin and its release under a solid roof. Both Bolt views and the Wall in the second recording show the pin. Import, focused suites, logic, input and the three primary duel sets were repeated after the correction.

The total is 133 full registrations out of 756 mixed orders. The complete integration gate, human testing and network parity remain open, including the influence of decorative lamps near map edges.

### U. What the bones do when they get up

Six orders mix Necromancy with fire, water and air. Give Pyre a bone and its walking fuse throws hot fragments with separate trajectories and a shared impulse budget. Emberhold pins a running hem or reaches out for one burning embrace. The pile it leaves behind is passable. Water first makes its own wader and a short moving veil over the victim's face. A nearby ice impact turns the jet once without adding speed. Necromancy first needs a real bone for its dripping pursuer, downward grab and wet tracks. Backstop requires the victim to travel downwind into real arms. Bellows winds up and punches so hard it kicks itself backwards. A braced opponent still costs it a punch.

The first wizard and beast sweeps hid a wrong release. An outer ring around a star became an eye, so a different Nova could remove material before the intended one. U now starts counting material on the requested paid cast before it acts. It checks a single paid event and ties body contact to that cast. A beast needs both missing cells and the matching spell ID. The original beast case now records 1,594 cells and the gust rather than an empty contact log.

The recognizer keeps a second close ring cut when a weak first reading hides an independently closed outline. A slanted two-leg hook after a closed sign may fit even when its bounding diagonal overshoots the usual cap. Both legs must fit, turn back and pass the straightness check. Both cuts must agree on the sign and beat the competing Rune. Four new recorded strokes cover the bad ring, two hooks and the downstroke. Against T, 14 of 14,410 comparisons changed, all for the intended spell. All 93 recorded samples passed both locally and over the wire. The larger sample measures changes and does not imply perfect recognition.

Editor import and scan passed, along with 507 logic tests and 68 focused physics tests. All 144 first strokes launched the intended paid order and form at synthetic noise 0.16, 0.28 and 0.40. The wizard sweeps covered 48 combinations, the moving beast sweeps covered 36 with separate Bolt and coat tests. Bellows and Keelbone gave the highest of 15 uncoloured wall overlaps at twelve metres, 0.537.

All 36 primary bot duels ended. Tier five won 8 without U, 6 with only U as the mixed choices, and 9 with the full book. Median durations were 46, 39.4 and 51.1 seconds. The limited book gave 43 decisions, 25 launches, six projectile contacts and nine landed hit events. With the full book the one U decision never launched. Emberhold was absent from the primary series. With Emberhold as the only mixed choice, eight additional reversed duels produced one launch without a hit and twelve standard duels added five launches with two landed hits. These samples do not establish competitive balance.

The standard Bell Market film contains two Bolts and a Wall per order. An additional six takes with PAIR_SCENE=remains use a staged bone wherever the recipe needs one, or no bone at all for the water body. Each shot checks the paid drawing, summon ownership and its own contact with the rival, including a real fragment hit and recoil opposite the punch. Both recordings use only the courtyard score.

The running total is 139 of 756 mixed orders across eight forms. Full integration, human play and network parity remain open.

### V. Cold remains, thrown skeletons and wounded limbs (`game/pairs-wave3v-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Ice + Necromancy | A frozen copy skates in a straight line, then tips forward. | Step off its line or thaw the copy with fire. |
| Necromancy + Ice | A ribbed guard swings across a patch of fresh ice. | Dispel the guard with Life before the ribs break. Fire clears the spikes. |
| Telekinesis + Necromancy | Two hands lead a skeleton through the air. | Drop the flying skeleton with Arcane. Move away before it stands up. |
| Necromancy + Telekinesis | A skeleton wraps its arms around its prey and looks for cover. | Fight on open ground. Break the hold with Life or Arcane before the throw. |
| Necromancy + Blades | A hunter lines up a wounded limb and raises its blade. | Protect the existing injury or use Life during the wind-up. |
| Blades + Necromancy | A grey cut follows a joint. A floor trap can reach both legs. | Intercept the incoming edge with Earth. Life restores the joint. |

Ice first copies a fallen body or detached part into a gliding effigy. Necromancy first raises a guard whose swing lays down ice and whose shattered ribs leave caltrops. Both walls originally drew exactly the same row of posts while arming. The effigy now marks each danger point with a single ice lance and skids. The guard still shows the bars that will stand up there. The largest overlap among the 15 uncoloured wall comparisons at twelve metres fell from 1.000 to 0.502.

Telekinesis first hurls a real skeleton arms-first. It pins, releases and stands. Its empty Raise now projects toward the actual floor mark even when the wand is offset. Necromancy first catches and throws its victim into nearby cover. The extra collision needs a real surface and sufficient speed. We verified both the crash against a pillar and an unobstructed throw. At first the latter found a real market screen after spawn movement. Starting the two fighters one step back places the rival on clear paving. The thrown body now matches its projectile by identity, breaking a callback cycle that retained three projectile objects at shutdown.

Necromancy then Blades sends a hunter to a vulnerable limb. It must carry the same detached part away before it can become a crawler. The hunter backs away facing its prize, measuring actual travel while in reach. Blades first leaves a grey streak on the struck joint. A shove tests a numbed grip and two weakened shins recover without added bleeding.

The first noisy sweep launched 140 of 144 intended orders. Four hooks became Runes or Burst. A fifth wrong release appeared with the practised hand. The reader now considers a slanted return when the hand accelerates on both legs between two real turns. A different reading at the tip requires a strong prefix and twice the score margin. The downward stroke still competes. We checked seven additional real inputs, including a Rune and Burst, in the wider book. All 272 local and wire fixture readings passed. In 14,496 comparisons with U, all 36 changes recovered the intended spell. This measures relative change, not universal accuracy.

The editor import and scan, 508 logic tests, 63 focused tests, 48 wizard forms, 36 moving creature forms with separate Bolt and coat coverage, and all 144 paid attempts at noise 0.16, 0.28 and 0.40 passed.

All 36 primary duels ended. Tier five won 9 without V, 8 with only V for mixed orders and 8 with the whole book. Median durations were 51.1, 43.7 and 45.2 seconds. With only V enabled, 44 decisions produced 28 launches, three projectile contacts and five landed hit events. Each order launched at least once. The full book produced no V decisions in this sample. Eight extra reversed duels with Dead Cut gave 26 launches and six hits. With Caltrops, eight reversed duels gave one decision without a launch, and twelve standard duels produced three launches and three hits. These are observations of availability and occasional use. They give little evidence of balance in the full book.

The Bell Market film has two Bolts and a Wall per order. Six additional takes in the courtyard require contact by the intended spell. The ice effigy starts with a detached forearm, the hunter with an existing shin injury, and the wall throw with a visible wooden screen. The flying pin uses a wider lens to keep the full arc in frame. The recordings use only the courtyard score.

The cumulative count is 145 of 756 mixed orders. Full integration, human play and network parity remain open.

### W. A flame that gives you away and a stone that fights back (`game/pairs-wave3w-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Fire + Light | Flare follows a real burning sleeve or limb. The flame lights up a spell trace in hiding. | Turn away from the opening flash. Water puts out the beacon. |
| Water + Light | A prismatic curtain reveals whoever passes through it, even the caster. It leaves the ground clear. | Turn your back on the light or freeze the incoming carrier. |
| Light + Water | A warm puddle bends low light rays upwards. A thrown stone can still cross the shimmer. | Shoot over it, freeze the water or dry the floor. |
| Air + Metal | Scrapwind pulls real loose iron onto a surviving plate. The extra load slows its owner. | Unbuckle the plate or shake the iron off with Lightning. |
| Earth + Light | A quartz lamp exposes drawings. Its light travels with the stone. | Kick it out of position or smash it with a heavy object. |
| Light + Earth | A flash splits a plate off the stone it hits. The plate flies perpendicular to that face. | Leave the line of the stone face. A gust steers the plate away. |

The first focused run found two bad ranges. The quartz test was trying to Raise a lamp in a duel without Raise enabled. It now pays for Raise on the open desk. The returning flake struck a marble column instead of the test's chosen wall. A clear diagonal at the centre of the real wall collider now verifies damage to that same structure, release along its normal and deflection by wind.

The other two failures were paid Runes where the pen drew Imbue. A separate noisy sweep found a bare sign and another hook turning into Runes. If a brief pause occurs inside the second sign, compare the speed of the two final legs against writing speed. A fast turn can land between samples. A slow retrace along a bar can still complete a stronger whole glyph. The reader checks the prefix, the shape of the hook and its return towards the caster. A true downward flick still competes.

Six saved strokes including two real Runes ran in the small and broad books on both sides of the stroke codec. All 566 saved comparisons read the intended order and form. In a wider comparison including those replays, 30 of 14,790 readings changed from V, all to the requested result. This measures improvement over the previous reader on a sample.

The editor import and scan, 509 logic tests, 60 focused checks, 48 wizard forms, 36 moving creature forms plus direct Bolt and coat checks, and 144 paid first releases across three noise levels all passed. The closest two uncoloured Wall masks in the six orders overlapped by 0.503 at twelve metres.

In 36 completed bot matches, tier five won 8 without W, 10 with W as the only mixed orders and 10 with the complete book. Median lengths were 45.2, 44.7 and 48.6 seconds respectively. The restricted book produced 48 decisions, 31 launches, two projectile contacts and 13 landed hit events across the six orders. The quartz lamp did launch five times without a direct injury. In the full book only Scrapwind and Spall launched, once each. Neither this sample nor surface overlap establishes balance.

The Bell Market film shows two Bolts and a Wall for each order. The Spall target stands in the open, so look for the pinpoint impact. The separate courtyard test checks a flake coming off the wall. The cumulative count is 151 of 756 mixed orders. Network parity, wider balance and the combined gate remain open.

### X. Wind trails, a delayed flash and a needle of light (`game/pairs-wave3x-2026-12-27`)

| First, then second | What to watch | How to answer |
| --- | --- | --- |
| Air + Light | A golden wake follows real movement, including thrown objects. | Break the sight line or stop moving to let your trail fade. |
| Light + Air | The hot column lifts smoke, steam and a body that enters it. | Leave the column. A second overlapping core cannot keep you aloft. |
| Telekinesis + Light | A closed hand holds a flash in the air. A quick look with the controls free opens it. | Turn away or step behind stone. Shadow snuffs the light but leaves the physical strike. |
| Light + Telekinesis | A fixed pinch catches the lit wand. The hand can still draw. A narrow seam opens into the Wall. | Break the grip with Shadow or Arcane, switch hands or drop the wand. |
| Blades + Light | A low edge rakes shadows off the floor. A high cut can dazzle several viewers. | Turn your back on a high flash or intercept the blade. |
| Light + Blades | A thin cut deepens only on a continuous reading of the same patch. | Step sideways or put Earth in the way. |

An independent review found two missing counters before the first run. A darkened hand no longer lights up its victim, and Arcane breaks only a nearby wand tether. The first live sweep then exposed an early Wall hit. The projecting wand crossed the sensor while the wall was still unfolding. We now use the existing arm time with a visible opening seam. A stationary target and a moving creature both exercise this change. The wand protection check needs a room where Imbue is available. The ordinary duel deliberately leaves that ending out.

One Shutter Imbue was paid as Rune. Projection can place the hook tip one sample beyond the detected corner. Replacing the corner outright fixed that case but lost a different hook on a star. The final recognizer retains the original corner and admits the later Rune cut only when both readings name the same glyph. A stricter test in a creature room exposed another paid Rune. A small change to the projected caster direction shifted the start of the fold by one sample. A slow step before a genuine reversal now gets the same speed, aim and prefix tests as the ordinary cut. The 572 saved comparisons had no order or ending errors. The broader 14,796 comparison run changed eight readings including wire and wide book variants of the two failed strokes and lost no previously correct reading. The broad comparison is a differential test, not a perfect-hand claim.

The editor import and scan, 512 logic tests and 76 focused tests passed. The 48 wizard forms, 36 moving creature forms with separate Bolt and coat checks, and all 144 paid first releases at noise 0.16, 0.28 and 0.40 passed. Some hand-preparation routines rehearse a hook before submitting it. The separate first-release sweep scores the actual first attempt for every seed. The largest uncoloured Wall overlap across 15 comparisons at twelve metres was 0.305.

In a creature room, Glint, Shutter and Glitter Wake each produced a matched paid trial with a hit on the intended creature and a reduction in live material. We also tested Thermal lifting its wearer, Wand Pinch keeping the same wand through a blow and releasing it on retirement, and Surgical cutting a second living target in a short sweep. The latter fixture waits for the new body to enter physics space and the tip to be ready before the crossing. These use controlled positions and induced strikes through the normal hit queue.

All 36 primary fights ended. Tier five won 10 without X, 8 with X alone and 7 with the full registry. Median durations were 48.6, 46.0 and 44.4 seconds. X alone saw 39 plans, 23 launches, two projectile contacts and 16 hit events. Glitter Wake was never picked in these 12, and Shutter did not land. The full book showed just one launch each of Wand Pinch and Surgical. Before the last hook adjustment, 20 additional Glitter Wake fights produced five launches and five hits. Eight Shutter fights with swapped seats produced 27 launches and six hits. After the adjustment all 36 primary results matched the earlier records exactly. More varied full-book fights are needed to judge balance.

Two Bolts and a Wall per order were captured in the Bell Market. X brings the distinct mixed count to 157 of 756. The 50 since P are counted by ordered school pair. The forms, retests and alternative camera angles add no orders. No full integration, network parity or human acceptance is claimed.

### Y. Life in both orders with Fire, Water and Earth (`game/pairs-wave3y-2026-12-27`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Fire + Life | Cautery stops a dry runner on contact and can close fresh wounds on an ally. | It seals an enemy's bleeding too. A fresh flame frees the feet. |
| Life + Fire | Regrowth reserves a longer grip for whoever is on the ash when it sprouts. The first hit leaves the enemy's artery open. | Move off before the roots break through, soak the ash or cut the stalk. |
| Water + Life | Cleansing rinses one fresh layer, including the actual weight of wet mud. Its wet lane snags hostile boots. | It cannot shed baked mud. An ice contact bends the travelling jet. |
| Life + Water | Healing Spring sustains allies standing in one patch and slows invaders who stay in it. | Its care is shared and spaced out. Walk out, freeze the floor or burn the seed in flight. |
| Earth + Life | Ball Chain burdens a moving target and limits the dash. | Mass also resists an incoming shove. Cut the connection to restore the dash. |
| Life + Earth | Root Wedge lets a moving husk plant a seed at actual impact. A warned stone support can break. | Blow the husk aside, burn the seed before it grows or move off the patch. |

**Order check.** With the same arterial wound and the same lane, Fire first closes the enemy's wound and grips on contact. Life first leaves an interval to leave. A target returning to the ash gets a longer restraint. The test repositions the target to compare occupancy at sprout time. The hand, payment, hit, wound and restraint are live.

A sharp return starting at the seam of a closed second glyph could be read as a Rune at either the tip or the next sample. The recognizer now checks the two corners and the closed outline before accepting the return. A stopped stroke keeps the original decision path. The retained live stroke is replayed with two books and after network serialization.


The editor import, 513 logic tests and 73 distinct focused tests passed. The casts include 48 wizard forms, 36 forms on moving creatures plus separate Bolt and coat checks. All 144 noisy first releases were paid as drawn. The recognition comparison covered 574 fixture and network replays plus 14,224 synthesized hand movements. Four previously incorrect results recovered and no previously correct result was lost. At twelve metres the fifteen comparisons between Wall silhouettes had at most 54.5% overlap.

Five additional checks exercised a real attacking creature against the caster's coat. Regrowth left ash, Cleansing washed the attacker, Healing Spring hit the attacker, Ball Chain sent a husk back and Root Wedge left a seed.

Three batches of twelve bot fights all ended. Tier five won seven with these orders excluded, nine with only these orders available for pairs and eight with all orders enabled. Median times were 44.4, 44.1 and 41.5 seconds. This small sample checks playability and use. It cannot establish competitive balance.

With Y as their only pair choices, bots planned 41 combinations, launched 24 and recorded 10 hits. They launched each order at least once. Both Earth orders missed in this batch. With the full book they planned four Y casts, launched Cleansing and Root Wedge and landed one Root Wedge hit. Ball Chain had no recorded bot hits in either sample. In the dedicated paid duel the weight resisted a shove, blocked dashing and released the dash after the connection was cut. A paired test then fired the same paid Bolt down the same clear lane twice. Standing still led to a real bind. A lateral dash during flight moved the target clear with no bind or damage. Human sidestep accuracy remains unmeasured.

All eighteen recorded releases used clean, paid drawings. The comparison covers a Bolt from two camera angles and a Wall per order. In the last Wall take the roots formed without a contact event. The dedicated crossing test records its grip.

### Z. Life with Air, Ice and Blades in both orders (`game/pairs-wave3z-2026-12-27`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Air + Life | Spring Breeze pushes enemies away and closes the newest cut on a friend in the path of the gust. | Earth breaks up the front. The gust leaves no cover for the next shot. |
| Life + Air | Fan Leaf shoves the attacker once, then keeps deflecting light projectiles. | It leaves a friend's wound open. Block the wind with stone, burn the seed or cut the plant. |
| Ice + Life | Frost Cocoon binds both shins. A friend can take shelter from an incoming shot. | The opponent can still cast. Shelter costs the friend movement and casting. Blunt impact or heat opens the shell. |
| Life + Ice | Rime Hoop catches one ankle, pulls the runner off line and can seal a friendly stump. | A jump breaks the hoop. It also yields to a lighter knock than the cocoon. |
| Blades + Life | Wound Root fastens the first cut to the ground. Pulling away can tear the same wound deeper. A grab on a coated sleeve instead binds the holding arm to the cloth. | Stop, move across the line, heal the wound or burn the thread. A tear spends the entire bundle. |
| Life + Blades | Razorleaf cuts again along the same limb even if the opponent stays put. On a friend it instead cuts a grip. | Step towards the seed to slacken the coil. Fire, ice and stone can stop the saw. |

**Order checks.** On the same bleeding friend only the passing front closed the wound. Only the planted fan deflected the later shot. The same tap freed the single ankle but left the double bind in place. On the same stationary target only Razorleaf cut twice. The Rune's spring now keeps its planted direction even between the shins.

The first Wound Root build tore a stationary target's wound from its own recoil. With a smaller kick and more resistance to fast outward movement the rival can stay put or step sideways. Holding back while facing the caster tears the original wound. These comparisons use the opponent's movement controls and check the limb and the second hit. A strong external impulse can also tear it. No additional sever or push is awarded.

A live Blades then Life hook spent a Rune first. The recognizer now checks the fixed-length cut just past the tip of a sharp return as well as a straight-run cut. Both still have to spoil a clearly closed outline, with no stop cue. All 586 recorded-stroke comparisons passed, including narrow and wide books and serialized strokes. Eight readings changed from wrong to right. A separate set of 14,224 generated pair readings had no changes. That comparison measures regressions, not perfect recognition.

The editor import, 514 logic tests and 97 focused cases passed. The focused set includes 48 forms on wizards, six moving-creature forms per order, direct and defensive creature checks, a second seat, Ward, bot tactics and all 15 Wall outline comparisons at twelve metres. The largest overlap was 0.431. The three imperfect drawing samples for every form ranged from 0.16 to 0.40 synthetic noise. All 144 released the intended paid spell on the first attempt. The inputs were generated and replayed through the live pen.

All 36 bot duels ended. Tier five won eight of twelve with these combinations excluded, seven of twelve with just these combinations available for pairs and nine of twelve with the full book. Median times were 41.5, 33.0 and 46.6 seconds. The same three sets of seeds are a small playability sample, not a balance estimate.

With this group alone the bots planned 37 combinations, paid for 21 and landed eight credited hits. Four came from Fan Leaf, three from Spring Breeze and one from Wound Root. The full book yielded four plans, three releases and one credited Spring Breeze hit. The two cold bindings were cast without scoring a hit and Razorleaf was never selected in these sets.

The bot samples a matching tactic for each affordable pair from a delayed sighting, with a preference for options outside its recent history. Fan Leaf can match a distant target even when that target is standing still. Both blade orders need a close target, a runner or a nearby drawing hand. To separate availability from effects, twelve more duels restricted combination choices to the three missing from the hit ledger. All ended. Frost Cocoon, Rime Hoop and Razorleaf had four, five and six paid releases and two, one and three credited hits respectively. Only two registered as direct projectile contacts. Full-book frequency and competitive balance still need review.

All eighteen filmed drawings were clean. Two Bolt angles and a Wall per order produced 3,314 frames. Both blade Walls formed without a contact in these takes. Their separate crossing tests cover contact, and the Bolt shots show the root and coil on the body.

### AA. Blood with Fire, Air and Ice in both orders (`game/pairs-wave3aa-2026-12-27`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Fire + Blood | Blood Plume reveals a wound with a red vapour trail. The nearest existing bleed supplies the trail. | An intact robe may catch but offers no bleed beacon. Water can turn the seed aside. |
| Blood + Fire | Scald thaws a patch and keeps burning the skin through a roll. | It costs the casting arm blood and cannot spread to fuel. A wash clears it. |
| Air + Blood | Scab Wind strips one facing seal and reopens that cut without starting a second arterial bleed. | Turn the healed side away. An already open wound is left alone. |
| Blood + Air | Red Mist stains real bodies behind the first target and leaves the illusion clean. | The pigment washes off and cannot set up a wet target for another school. |
| Ice + Blood | Chilblain pauses old bleeding before a stronger thaw. It can buy a moment to stitch a wound. | A stitch during the freeze stays closed. New cuts never get the surge. |
| Blood + Ice | Red Crust leaves a slick that can cut a falling fighter. | Boots alone do not trigger the cut. Heat clears the ice and even the caster risks a fall. |

**Order checks.** A paid Rime Hoop on the first player covered a fresh stump while the opponent's paid Bolt was in flight. Scab Wind opened only the newer facing cut. A Chilblain hit on the same kind of stump kept both seals in place. A stitch held through both thaws without regrowing the detached limb. Both players use the practice room's two-seat payment path.

The recognizer could confuse a downward Rune with a return to the caster at the sharp point of a closed second glyph. It now retains the stab when only that corner gives a strong cue, both outlines agree and the preceding corner cannot be the start of a sharp hook. The live Ice then Blood sample is kept in the test suite. The private replay scored 598/598 including two corrected readings. None of the 14,224 additional generated comparisons changed.

The editor import, 515 logic tests and 89 focused cases passed. The focused set includes 48 wizard forms, 36 moving-creature checks, Ward, two players, bot tactics and all 15 Wall outline comparisons at twelve metres. The largest overlap was 0.673. All 144 imperfect releases through the live pen cast the intended spell on the first attempt. Three generated hands per form sampled 0.16 to 0.40 noise. The moving arena review included 18 takes, with a distant Bolt, its impact and a Wall for each order.

Across twelve seeds each, the earlier book, the six new orders alone and the full book produced median duel lengths of 46.6, 41.3 and 49.3 seconds. In the restricted sample the bots spent mana on all six orders. Red Mist showed no direct hit in that sample. Its pigment on real bodies and the clean illusion were checked separately. In the full book only Scald and Red Mist were paid for once each, with no recorded direct hit from either. This leaves open how often these tools will be used in mixed play and how strong they are in competition.

### AB. Borrowing, pressure, blades and tracking (`game/pairs-wave3ab-2026-12-27`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Telekinesis + Blood | Blood Bank diverts real losses from open wounds or collects a spill to pay for the next Blood cast. A charged sleeve splashes the actual attacker. | A clean body over dry ground offers no reserve. A shot through the vessel spills it and keeps going. |
| Blood + Telekinesis | Wring squeezes a bleeding limb to slow its owner. On a friend it instead clamps the worst leak while another wound can still bleed. | Costs the casting arm blood. Strike the gripping fingers or dispel them. A bandage buys time to heal, then lets go. |
| Blades + Blood | Ripsaw holds a jagged cut open. It can catch a leg or reopen the same lip once if another blade crosses it. | A parallel slash misses the old cut. Earth blunts the blade and Life closes the wound. |
| Blood + Blades | Crimson trades blood for a large, slow-clotting surface cut. It can keep the same wound open with a channel. | It cannot cut through intact protection or take bone. Ice or Earth can break the edge. |
| Water + Blood | Blood Scent washes a real wound, slowing clotting and drawing nearby hunters towards the injured target. | A clean target gets wet without drawing hunters. Cautery or healing closes the trail. |
| Earth + Blood | Bruise Bleed causes an internal loss with no pool that an opposing Blood Bank could use. A cut at the bruise can open it. | A cut elsewhere cannot open the bruise. Life can remove it before it develops. |

**Order checks.** A pool and a new withdrawal are separate. Only an accepted transfer from an existing wound identifies the donor. A partially funded cast draws only the remainder from the caster. A full payment still launches the same dart. The opposite order buys no credit. An unhealed artery resumes when its clamp expires.

The wave front now uses the same limb box for both edges of a Nova on a moving creature. With the old outer sphere the nearest skin could be behind the wave before it was ever in range. Wring has pairs of hands twisting upright ribbons. Blood Bank keeps its low bank of threads. The two Wall masks overlapped by 0.951 before the change and 0.333 afterwards at twelve metres.

The first draw sweep caught two enclosing rings read as spirals and a returning hook read as a teardrop with a downward stab. The recognizer now checks the last part of the inner arc against the independently detected ring. When a hook brushes its starting point, both legs have to accelerate before it can displace a different closed sign. The replay set passed 628/628 including ten corrected readings across books and packet copies. The separate 14,224 generated reads were unchanged.

**What was tested.** The editor import, 516 logic tests and 107 focused cases passed. These include 48 wizard forms, 36 moving creature checks, Ward, opposing seats, paid comparisons and all 15 Wall comparisons at twelve metres. The largest overlap was 0.581. Three simulated hands per form at 0.16, 0.28 and 0.40 noise gave 144 correct first releases through the live pen. These samples measure the tested shapes. A different human stroke may still be ambiguous.

Bruise Bleed reached a living Root Lurker in two matched cases. Healing before the pulse prevented the delayed loss. The original jar carrier could die on the initial Earth impact, which obscured that comparison. The close camera now prepares a real wound by drawing a blade before Blood Bank and Blood Scent. Both blade orders use a fresh duel for each angle. Reusing the body made the second slash pass through an existing cut, which failed the check for a new cut from that cast. All six close impacts were checked against the paid cast and the opposing body within a set of 18 arena takes.

The first visual review also found two similar-looking blade impacts. After the gameplay suites, a render-only pass added a short rack of moving gold teeth to Ripsaw and a descending red crescent with a pale rim to Crimson. Both traces read the age and position of the actual wound. The script scan and 18-take capture were repeated after the visual change.

**Bot sample.** All 56 rounds ended. On seeds 1 through 12, tier five won six with these pairs excluded, eight with the full book and twelve with only these six pairs enabled. Median durations were 49.3, 40.2 and 39.3 seconds. The full book produced just one paid Wring from the new group. With the six alone, bots paid for 19 casts and recorded five credited hits. Eight of those twelve fights had no credited hit from the group.

On fresh seeds 13 through 20 with the tiers swapped between seats and the six available, tier five won four of eight. Both bots together paid for 27 casts, with 15 credited hits. Blood Bank by itself on seeds 1 through 12 had three paid casts and two credited hits. A credited hit need not be a new cast, and support can work without an impact. The additional games establish use but change both seat and seed. The initial sweep remains a reason to test equal tiers and matched sides before making a balance claim.

### AC. Seals, pressure and anchors (`game/pairs-wave3ac-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Fire + Arcane | Sealed Flame keeps one patch of fire burning through a roll or gust. It can melt an ice cuff on the same joint. | The seal contains the fire. Water quenches it and Space leaves ordinary fire for its remaining life. |
| Arcane + Fire | Pressed Brand lands one hot stamp. Catch a greave to heat the plate and make the wearer choose whether to shed it. | A wet target takes less heat. The stamp cannot start a spreading fire and holding a beam there buys no second stamp. |
| Water + Arcane | Laminar drives a jet through the front opponent to reach one more in line. It carries its pressure over distance. | Step out of line, intercept the jet with Ice or take hard cover. Space collapses the tail. |
| Arcane + Water | Washdown sweeps the feet of a runner and shifts loose hazards such as caltrops along the ground. | Jump over the crest or dispel it. Swept traps keep their remaining life. |
| Ice + Arcane | Impale pins someone against nearby backing. Tearing free widens the wound once. | Leave the wall before impact. Wait out the pin, melt it or strip the binding to avoid tearing. |
| Arcane + Ice | Force Ice locks one joint against a blunt shatter attempt. On a friendly arm it instead guards the joint. | Strike another part, melt the cuff or remove its force. The cuff cannot stop damage to the rest of the body. |

The first stroke of a tight pair can use six templates per symbol when a clean reading is in doubt. This preserves the same symbol and polarity. The crossing-loop regression uses the same recorded hand path locally and after packet conversion.

On this branch the 99 focused methods include rival and creature cases, counters, receipt checks and 15 silhouette comparisons at twelve metres (highest overlap 0.586). All 144 first releases in the three-noise panel drew, paid and launched the requested order and form. A separate set of 517 logic tests passed. The 36 primary bot duels finished, but Impale had no releases in the twelve restricted games. The first 32 follow-ups saw six Impale releases and no attributed hits. The directed tests and filmed cast do land the pin. This still calls for an aim review before drawing balance conclusions.

Use `PAIR_SCENE=pressure` with the six orders and `--probe film_pairs` to record the additional examples. Each angle resets the field. The six close views verify an effect on the rival from the exact paid cast, including a second target behind the wizard for Laminar and a real wooden screen for Impale. These are staged examples. Keep the ordinary unlabelled takes for blind review.

### AD. Cover, stride and grip (`game/pairs-wave3ad-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Earth + Arcane | Through Blow carries an impact through a thin stone screen to strike a rival pressed against the far face. | Leave a gap behind cover or choose a thick obstruction. A ringing wall needs a second impact. |
| Arcane + Earth | Bound Boulder leaves real stone behind a blow. Use it to break sight lines in an exposed lane. | The stone needs room. Either side can reclaim the rubble or throw it. |
| Air + Arcane | Even Step sends him and the furniture beside him back to one ruled line. There only the feet stop: the crockery flies on, then the row goes over like dominoes, he last. Use the line to judge a ledge. | A brace or obstruction stops the step, a guard keeps its feet, and who leaves his place on the line before his turn stays up. Space breaks the binding. |
| Arcane + Air | Jetstream cuts a narrow lane through steam or smoke and pushes a body along its line. A held Beam can briefly pin against a pillar. | Break the line, anchor with Earth or cut the stream with Space. |
| Telekinesis + Arcane | Force Cube leaves a neutral block where there is clearance. A trap can lift a runner onto a real platform. | Either side can stand on the block or break it with a Bolt. Each orbiting guard catches one incoming Bolt that crosses it. |
| Arcane + Telekinesis | Pry opens the weapon hand and drops the actual wand at the opponent's feet. On a friend it can release a hostile grip. | Switch the wand to your other hand or use a fixed grip to keep it. A wand returns when the effect ends. A rescue leaves ice roots intact. |

The six orders have 102 focused checks and 518 logic checks on this branch. Each order was drawn with all eight forms at three distortion levels. All 144 first attempts spent resources and launched the intended form. The close join between a closed glyph and its Nova is checked on the recorded stroke and after packet conversion. The additional sample must preserve the closed glyph and independently satisfy the existing ring tests. The broader 14,900-reading comparison changed only the four readings of the affected stroke, with no lost correct label. It does not establish perfect recognition. In the separate synthetic all-ending matrix, seven of 35 Imbue attempts still read as Rune.

For a visual reproduction use `PAIR_SCENE=cover` and `--probe film_pairs` with the six orders in table order. The close takes must credit the rival's actual hit to the filmed release. The stone screen remains intact for Through Blow. In a separate run use `PAIR_SCENE=cover_gap`, `PAIR=earth+arcane` and `CAST=1`. The same slab rings but the gap denies the hit. This and the 15 wall silhouettes at twelve metres (maximum overlap 0.427) are staged comparisons.

The bot panel covers 12 starts each with these orders withheld, available as the only pairs, or with the full book. The restricted panel cast all six and recorded attributed blows for four. Through Blow and Pry have directed contacts, but neither registered a blow in the restricted panel. This leaves live aim and balance to review. No online multiplayer or human-play claim follows from the local tests.

### AE. Fastenings and echoes (`game/pairs-wave3ae-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Blades + Arcane | Pure Edge keeps the cut sharp when it crosses cloth or a plate. | Shield the hit or step behind cover. The edge gains no extra depth against bare skin. |
| Arcane + Blades | Unlace follows a seam and knocks loose equipment off the section it actually crosses. | Turn the fastening away or return to recover the surviving armour. |
| Fire + Time | Rekindle marks a scorched spot on the rival. A dry roll can put the fire out and still leave the ember to flare again. | Wet the mark or break the clock before the flare. |
| Time + Fire | Kiln slows movement in a hot pocket and heats dry wood that flies through. | Leave the rim or collapse the field with Chaos. |
| Water + Time | Time Crown hangs spray in the impact lane. It slows shots in both directions and can strike again at that spot. | Move away from the spray or shatter it with ice. |
| Time + Water | Salt Crust briefly slows a body and dries out icy ground. | Fresh water washes away the salt. The dry patch also denies the caster a slippery floor. |

The first flame used to leave a hole on the five-Hertz cloth clock. On a dry robe the first front now ends within one material tick, even at peak power. The test follows the same patch and two distinct hits on its owner within the shared impulse limit. Wetting, tearing away the marked cloth or using Chaos denies the return. The seven direct forms all reignited on the ordinary yard target. Imbue has its own response to an incoming attack. The kiln dries a slow wooden stake before it catches. A soaked stake can cross quickly without igniting. Only a directly struck fastening drops from the vertical seam, with the ankle rune spanning both boots. The released rigid plate stores surviving cells for its wearer to reclaim.

The yard, rival, creature, equipment, counter and bot suites passed 86 checks and the independent contact suite passed 18. The input panel launched all 144 first strokes for six orders, eight endings and three synthetic noise levels. Logic passed 518 checks. The largest of 15 silhouette overlaps at twelve metres was 0.562. The two time and fire outlines shared 0.206 after giving Kiln its own arched furnaces.

All 36 local bot rounds ended. Over twelve starts with only these pairs enabled, the bots planned all six, released five distinct orders and recorded damaging hits for those five. Pure Edge had two plans and no release there. In twelve full-book rounds no bot used one of the six. The twelve withheld controls had no new orders either. These results leave autonomous use and human balance open.

For a camera check use `PAIR_SCENE=echo` with the ordinary wide Bolt, close Bolt and Wall sequence. The close takes match the queued hit to its actual limb, release and cast. Aim above the wrist to see Pure Edge score a worn plate. All eighteen takes were recorded with the courtyard score and the closer camera on the southern walkway. During review we rejected an earlier angle where a column hid the target.

### AF. Borrowed time (`game/pairs-wave3af-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Earth + Time | Cross the gap left by a borrowed slab before it returns. | Watch the opening and stay clear of the return path. |
| Time + Earth | Hang stones in a firing lane. They block incoming shots before falling. | Move sideways while they hang. |
| Air + Time | Push away a closing rival and fray loose equipment. | The wind can also close small cuts. |
| Time + Air | Store passing gusts and missiles for a later discharge. | Leave the pocket before the release. |
| Ice + Time | Plant a crystal that grows out through the far side of the struck limb. | Thaw the seed before it breaks through. |
| Time + Ice | Freeze wet ground and embrittle a soaked robe when the clock snaps shut. | Find dry footing and shed water before the snap. |
| Telekinesis + Time | Throw a loose piece down a lane and borrow its return trip. | Sidestep the returning stone. A stationary victim need not be hit twice. |
| Time + Telekinesis | Catch a rival in a slow field where the hands can lift real debris. | Leave before the next throw or avoid ground with loose pieces. |

The same two effects can compete for a loose stone. Stone Hands must release each original piece back to physics, and a cast may never collect the same piece twice. The paired direction pays for an outward throw and a return, with both paths tested against cover. A plain Telekinesis cast can still grip a living rival. A hand from either of these pairs cannot.

A first-contact check follows the slab that was aimed at, even when a crosswind sends the stone into a different real prop. A separate screen takes the diverted shot without opening a gap. Supercool tests cover a moving toad already touching the tip, wet cloth, an actual pool on a floor seam and the ability to leave the bubble before it snaps. The early Wall warning shows rising hands for stone collection and outward wind vanes for the gust.

On the first pass 190 of 192 perturbed releases were exact. A spiral tip was read as a Bolt and a blended return as a Rune. Check the speed along the departing chord and allow one preceding sample on a fast fold when both legs accelerate. Two original misses, each in a narrow and wide book, both local and network, accounted for the eight corrected decisions in 14,972 comparison reads. No other decoded outcome changed in that sample. Four paid traces, including real Bolt and Rune controls, are in test_fast_fold.

On the final build all 192 first releases paid for the requested form. 92 primary methods, 44 additional methods and 519 logic checks passed. The largest overlap of the 28 projected Wall pairs at twelve metres was 0.502. All 36 tier-five versus tier-four duels ended. The focused set cast six of the eight orders and logged contacts for four. Neither Held Breath nor Supercool was selected there. The full-book bots chose none of the eight in those twelve seeds. The paid rival and creature checks are separate evidence. These samples leave natural choice frequency and player balance open.

The movie probe recorded two Bolts and a Wall for each order. The second Bolt uses an arranged scene with an observed, paid contact. This includes the returning piece of borrowed cover, a stone that actually fell onto a limb, a returned missile, wet cloth and a real water surface. A camera-only second take looks across the southern walkway so the courtyard column no longer covers the close shot. All 24 releases and the eight contact checks passed on that recording.

### AG. Second contact (`game/pairs-wave3ag-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Blades + Time | Cut across a narrow path. The return stroke can deepen the wound or catch a different limb. | It sweeps the old line. Step off it or put up cover. |
| Time + Blades | Catch a rushing foe in a slow pocket while the blade keeps moving. | Ice and stone stop the edge. Chaos ends the pocket. |
| Earth + Necromancy | Block a passage with a stone guard. Nearby bones let it grab a grounded rival by the ankle. | Clear the bones and keep clear of its shorter shoulder shove. |
| Metal + Air | Drive a rival along the floor. The pinned weight and the slide expose them to scrapes. | Earth stops the slide. Lightning can eject the metal. |
| Fire + Gravity | Draw a target back towards a burning spot on the ground. | Water can put out the shot before a well opens. |
| Gravity + Fire | Strike from above behind a frontal ward. The cooled lump becomes throwable. | The shadow warns the target where to step away. |

A straight return struck the original forearm. Shifting the target across the same cut put the torso in its path instead. A further sidestep avoided the replay. Those are controlled poses in the test arena. Check the struck part, the depth tier, the shared budget and the ban on severing again. The Cairn approach checks floor support, clearance and the actual reach of the rival's weapon. Spawning a hand through the stone had pushed the test target out of reach before the warning ended. All six casts check the owner of a summoned fighter. A delayed Gilt Echo must check again if that owner changes.

A quick hook after a rounded turn had changed Time + Blades Imbue into Rune. In the larger book the return stroke could also add a second bar and change the school. Test for a straight, accelerating launch and a sustained return. When the glyph changes, require the same clear prefix and doubled gain as the short return path. The original trace, its packet, and both larger-book reads were corrected. Bolt, Beam and Rune controls are in test_fast_fold.

In a comparison against AF the 796 saved readings were exact. Among 14,224 additional synthetic readings, 31 improved and 355 were still wrong. None of the 35 changes across both groups replaced a correct result. This is agreement with the requested glyphs and ending. Only the separate paid casts establish a particular effect in the arena.

In an isolated follow-up with the same 28 signs and six seeds each, all 38 intended Beams read as Bolts had been released before the ring closed. No sustained Beam became a Bolt and no Bolt became a Beam. A separate set following the cue had 159 of 168 exact sign and ending matches. Five missed the sign, three became Burst and one became Raise. All 504 reads agreed after a simulated packet round trip. These are simulated mouse releases, not measured player success.

In the final combined run the six ordered spells paid and launched on all 144 first attempts across eight forms, each at three perturbation levels. The 78 primary checks, 31 additional checks and 520 logic tests passed. The greatest overlap among 15 pairs of projected Wall silhouettes at twelve metres was 0.297. Separate actor checks cover moving creatures and the opposing seat. In the filmed duel the returning blade hit a defender charging back from a stone wall. In an open lane the original impact had knocked the rival out of reach. Neither the blade nor the stone guard gets a guaranteed second hit.

All 36 seeded bouts finished. Tier five won 10/12 with all options, 11/12 excluding these orders and 8/12 with the focused selection. In the focused run the six orders above were cast 4, 1, 5, 2, 8 and 7 times respectively. Their pair contact counters were 1, 0, 2, 1, 3 and 0. A generic hit marker is insufficient to infer a Blade Clock or Slag contact. The full book bots selected none of the six in these seeds. The paid opponent tests and recorded duel contacts are separate evidence. Natural selection frequency, counter readability in crowds and human balance remain open.

### AH. Changing the direction of a fall (`game/pairs-wave3ah-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Water + Gravity | Catch the edge of a group. Even a near miss can turn a rival on wet ground. | Run with the moving rim, leave the water or freeze it. |
| Gravity + Water | Drop water onto a stationary rival. The crest sweeps out towards other ankles and douses burning wood. | Leave the marked spot. Jump over the moving wave. |
| Earth + Gravity | Gather a moving rival and loose cover into the same heap. | Get out of the short pull. Levitation releases the reserved pieces. |
| Gravity + Earth | Strike behind a frontal Ward and leave recoverable stone where there was none. | Step off the shadow or get under a roof before impact. |
| Air + Gravity | Tip a grounded opponent towards a wall. A fast collision can land a second blow. | Move towards empty space. A fall in the open spends no wall hit. |
| Gravity + Air | Drive a rival down under an overhead pressure front. | Read the warning on the floor. A roof blocks the drop even if raised late. |

On an open strip the crest moved a standing defender about 0.88 m after contact. A jump avoided the shove and the fire went out on both passes. A column obstructed the earlier test line. The near-miss target is outside the impact core but on the rim of the actual pool. Measure the drift there, since a physical water mass can reach the floor before its centre reaches the aim point.

Cairn Burst and Maelstrom Nova draw farther than they directly hit. Separating the two wands and translating the existing stance with each body before drawing gave a settled release at about 1.94 m. Both forms then hit the intended fighter. No change to reach, power or post-release motion was needed. On the Academy exercise route the first seat still owns the native Bolt. Test both exercise tickets and ordinary duel casts. A reply must share the original receipt. An allied creature is protected even before a wave wets a leg.

On the combined build, all 144 first releases were exact and paid, with three different perturbations for each form. There were 80 primary passes, 41 supplementary passes and 520 logic passes. Meteor and Deluge had the closest Wall profiles at twelve metres, with 0.753 intersection over union against a limit of 0.80. Check their falling shapes and destinations under pressure.

All 36 bot duels ended. Tier five won 8 out of 12 in the full book, 10 excluding the six orders and 9 in the focused set. The focused bots cast the six orders 4, 5, 4, 1, 3 and 1 times in table order. In the full book they chose just one Meteor. The solid-projectile first-touch counter recorded zero for these six. That counter excludes fields, falling columns and later hits. The broader hit log included three Topple entries in the focused set and a Meteor in the full book. Use the controlled paid contacts for effect attribution. Bot timing and open-book selection still need work.

In 18 recorded takes the six close shots reproduced the marked body contacts. The water front broke into a wet strip, while the meteor wall left standing stone. The similar silhouettes at warning time merit another player readability check. The shot of Topple registered the same wall and part on the second impact. Cairn drew the staged ammo by more than one metre while it was reserved. Meteor added new, movable rubble.

### AI. A sliding floor or a falling blade (`game/pairs-wave3ai-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Ice + Gravity | Land just beside a runner. The ice carries their weight through the centre and back. | A column can stop the slide. Fire removes the slippery return but leaves an ordinary pull. |
| Gravity + Ice | Catch a stationary opponent from above and freeze one shoulder. | Leave the mark or take cover. Fire can release the frozen joint. |
| Telekinesis + Gravity | Sweep a lane, lifting loose material and drawing a grounded opponent along with the moving hand. | Cross the sweep sideways. A solid obstruction interrupts the sweep. |
| Gravity + Telekinesis | Catch the wand arm. The short pin interrupts drawing while the target can still move. | Move off the mark or switch hands before it lands. The drop does not follow a replacement wand hand. |
| Blades + Gravity | Slice through a narrow passage. Even a missed blade can draw feet and loose stone sideways towards the seam. | Sprint across or lift off. There is no second cut for crossing it. |
| Gravity + Blades | Drop a heavy edge on a standing opponent to put them on the ground. A large drop can finish an already injured limb on a low target. | A standing target cannot qualify from the same blow. Move, seek overhead cover or break the warning with earth or ice. |

One near miss sent the upper arm into the courtyard column at (3, 0, 3.5). Keep both the column test and an open run. Only the open lane requires the torso to cross the centre twice. In a delayed attack a rolling leg can leave the reticle before the blade falls. The positive fixture sights the floor just outside the exposed shin and checks the fixed marker, real hit part and prior fracture. It never guides the falling blade. Crease consults the live summoner's team for the cut and subsequent pull. The separate Academy Palm and Trawl exercises still use their own original Bolt and payment serial.

All 36 seeded bouts finished, including two full-book time decisions. In 12 restricted-book bouts the bots released these orders 2, 5, 2, 3, 1 and 4 times in table order. The landed-hit counter reported one Downspike and one Trawl hit. With the full book they chose only Downspike twice from this group. The first-projectile contact counter was zero. It excludes overhead and delayed field contacts. Use targeted trials for physical evidence. Natural selection, accuracy against moving players and relative strength still need play checks.

### AJ. Which side of the gate matters (`game/pairs-wave3aj-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Fire + Space | Pop an opponent up above hot ash. A boot burns when it lands on the patch. | Dodge sideways. A low ceiling or active control can refuse the trip. |
| Space + Fire | Get behind a forward Ward. The far opening spits fire at the exposed back. | The opening stays put through the warning. Turn the Ward or keep your back against a wall. |
| Water + Space | Wet a runner and drop them through the floor. The pool doubles as an entrance. | Freeze or dry the pool. A second puddle cannot repeat the trip. |
| Space + Water | Hold the centre of a lane with falling water. The jet pins a target and leaves a pool. | Sidestep the core or freeze the stream. The edges do not pin. |
| Earth + Space | Send a loose stone above an occupied spot. The original stone falls back into play. | Keep walking or deflect it with air. Closing the gate returns held material. |
| Space + Earth | Hit someone sideways next to a solid wall. They take the return blow from that wall and the slab remains usable. | Move into open space to avoid the second impact, or turn the slab with air. |

The return blow belongs to the original paid hit and waits for its acceptance. It checks the target, side and obstruction again before applying the opposing impulse. A blocked exit cannot invent a hit. The falling stone check holds the original aim while a stationary opponent stays under the stone or walks clear. Both feet start under the body in either trial. The moving demonstration instead has the opponent walk into the fall. The warning over a loose stone shows hanging fragments, distinct from the curling lip of falling water.

The two clean water hooks read correctly in the preview but became a downward Rune in the actual controller. A third rounded hook lost its stronger open corner when a shorter segment was considered. Keep the original aim cone. On an accelerated return measure the heading beyond the turn from the actual tip. When a same-sign corner beats both the shorter hook and the downward readings, leave the candidates to compete. Five fresh first-release trials exercise the three failures and two genuine Runes. Replay the latter with both forms enabled and nearby camera projections.

All 144 controlled first releases launched as paid spells. This is a narrower result than imperfect free drawing. In a separate level-one HumanHand replay (seed 20261226, one draw per form), the 231 complete orders here produced 1,373 correct reads and 1,232 matching outgoing events in 1,848 attempts. In 131 cases MIXTURE replaced an intended second glyph after a correct read. In 51 cases Beam was released as Bolt before a full hold. Across all 8,988 diagnostic strokes, no read or outgoing identity changed after the corner fix. This test stops at the event, before the hit. The resolution of ambiguous signs and broader control accuracy remain open.

All 36 seeded bouts finished, with two time decisions in the comparison book and one in the restricted book. In 12 restricted bouts the bots used these six orders 7, 4, 4, 5, 2 and 5 times in table order. The landed-hit counters were 3, 1, 3, 0, 0 and 0. With the full book they used Sinkdoor once out of 25 ordered casts and recorded no hits for this group. The aimed contact checks are separate. Revisit aim on the three lower rows against moving opponents before drawing balance conclusions.

The close camera recorded all six paid contacts. The overhead stone is small against the hat, and the water curtain briefly hides the target. Both need a readability check at play speed. The proof for Rubble Rain follows the original loose piece into a downward impact. A portal effect alone does not qualify.

### AK. Move a body or open a different line of attack (`game/pairs-wave3ak-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Air + Space | A gust pushes an advancing rival through a gate and drops them on the far side of cover. | The torso must cross the opening. Stop the first pressure with cover, deny the landing space or seal the gate. |
| Space + Air | Send a gust across a forward guard from an exposed flank. It can also carry existing smoke. | The warning commits the exit. Face it with the Ward, move away or close the side lane. A clear entrance supplies no smoke. |
| Ice + Space | Catch the waist and expose both shins at a second opening before a fall. A second attack can strike the exposed legs. | Melt the crystal or cancel the gate. The first impact has to land before the transfer. |
| Space + Ice | Keep the rival where they are but lock one bent knee with a low rear shard. A separate hit can break that exposed knee. | Block just the low approach or thaw the joint. The shard cannot trigger its own break. |
| Blades + Space | Cut an enemy behind a thin screen. The smaller edge passes through the same stationary piece and leaves it intact. | A thick wall or a second obstruction stops the edge. Passing through weakens the cut. |
| Space + Blades | Strike from behind a forward guard on the return path. | The whistle gives time to turn or put up cover. This cut cannot sever a limb, even on a wounded target. |

The rear shard starts just above a flagstone seam. A blocked low lane still fails. A real trapped kneel can receive a Winter Shell to prevent a follow-up break. A fallen body and ordinary recovery cannot. In the gate shot a loose hat intercepted the first stone, then the second shot reached the exposed shin. Both directions of Blades and Space were also tried against the same cover.

The 36 seeded bot matches all ended. In the twelve with only these new pairs enabled alongside the base schools, they made 21 pair releases. Air then Space and Ice then Space earned hit credit. Blades then Space went unused. The full book produced one Space then Ice attempt with no credited hit. The direct controls and close takes demonstrate what can happen on contact. Open play usefulness and human balance still need separate checks.

### AL. Turn one spot or an entire plate into another material (`game/pairs-wave3al-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Fire + Alchemy | Heat a patch of armour to keep burning the struck limb. Quench a stream to make hard cover. | Water cools the hot patch. A block needs free space. |
| Alchemy + Fire | Melt the whole plate and expose the limb to a second attack. Pour from a gutter across an approach. | Without a plate there is only loose bronze. Move out of the pour. |
| Water + Alchemy | Soften a spot to make it yield to the next blow or soften timber in the same lane. | The rest of the plate still works. Turn the weak spot away. |
| Alchemy + Water | Make a whole plate sag off under its own weight. In a wall, borrow loose stone to pack a low berm. | Move while the clay sets. The berm needs real rubble. |
| Earth + Alchemy | Make contact with stone bind a weighted boot to the floor. Brace your own feet before a burst. | A blunt blow can break the seam. A timber floor gives it nothing to grip. |
| Alchemy + Earth | Weigh down an entire piece of gear, roughen a slippery approach or harden timber into stone. | The plate is heavier but resists cuts. Move around the rough strip. |

The gauntlet uses less impact than a thrown rock, leaving room for the contact to bind. Queued replies stay with the original attacker. A later wound in the room cannot spend another impact's credit. For Nova, a tight reversal leaving two opposing bends now gets a second look before cutting the enclosing ring. The regular book and scoring rules still apply.

All 144 noisy first attempts launched the requested paid actor at three drawing speeds per ending. A separate 15,308-input comparison corrected 28 readings without losing an earlier correct one. It still had 349 mismatches outside the paid first-attempt check. The 149 distinct combat and related checks include a new case for a retired Petrify cast on ice. The two faulty lifetime checks surfaced during the restricted bot batch. The corrected Petrify and wave suites passed all 12 checks, then all 12 restricted duels were rerun cleanly. The saved full-book and previous-book runs preceded this last correction. Neither used any of these six reactions.

All three groups of 12 matches ended. In table order the restricted group produced 6, 6, 2, 3, 4 and 6 releases with 3, 3, 0, 2, 2 and 0 credited hits. There were 2, 3, 0, 0, 1 and 0 corresponding direct contacts. The full-book bots chose none of these orders. The duels provide no general balance verdict or evidence that the bots can exploit every reaction. Keep Clay and Petrify in particular on the tactical review list. Separate targeted encounters and 18 recorded takes check the paid actor, the actual struck part and a visible material change. These are local checks. Multiplayer testing remains separate.

In close views a clay spot stays on the armour while a clay plate falls away. The two bronze walls share a gutter silhouette, and the two stone floors read similarly at a distance. Their material response is easier to tell apart on the target than from the floor alone. Keep distant identification in visual playtesting.

### AM. Catch a gust, turn armour to glass or weigh down a limb (`game/pairs-wave3am-2026-12-28`)

| First, then second | When to choose it | Trade and escape |
| --- | --- | --- |
| Air + Alchemy | A gust pulls one facing cell off a plate or tears an opening in light cover. A second shot can pass through the opening. | A thick wall holds. A reversal can rescue the cell before it comes loose. The initial gust spends the blocked lane. The detached shell keeps the shape of the removed cell and collides only with the scenery. |
| Alchemy + Air | Turn the target's hem into a sail, then use a gust from the side to push the wearer out of cover. | The sail needs another impulse. Cut it away, burn it or reverse the mark. |
| Ice + Alchemy | Turn the point of impact into a brittle glass spot. Use the glass to see through a damaged panel. | The rest of the armour stays intact. Another wall still blocks sight and the glass can stop a shot. |
| Alchemy + Ice | Glaze a whole piece of armour and leave a slippery approach. Catch a runner who cannot stop at the edge. | Walk around the slick. Sound can shatter the glass and a reversal clears the slide. |
| Telekinesis + Alchemy | Throw a loose stone and bind its weight to the limb it hits immediately. | A guarded or intercepted throw loses its load. No nearby stone means no borrowed mass. |
| Alchemy + Telekinesis | Mark a limb near rubble so that a stone flies in for a second strike. | The hand needs a visible stone in reach. Arcane can interrupt the grab. Once airborne the stone can be intercepted or dodged. |

Resin aims once using the struck part's contact velocity. A fragment crossing that aim can screen the target. The clear route must deliver the original stone's mass, while a screen introduced in flight must take the collision without transferring the load. A separate exposed route requires evidence of the first collider if the shot fails. The glass break sound now ignores retired panels during room cleanup.

Sight Glass carries a diamond and a lens on each face. Glass Run has sloping ripples. Tests project the bright details onto each side after the wall arms. The two patterns overlap by 12.2% at three metres and 9.4% at twelve. Removing a pane also removes its details and leaves the next pane intact. For Birdlime the bot now checks whether a stationary or retreating rival can be reached by the disc. It can still try to catch a pursuer at the edge.

On the candidate build the six orders covered all eight endings against a wizard and a moving toad. Each of the 144 slightly altered first drawings matched its intended order and ending, spent mana and launched. This covers three chosen drawing presets for each ending. The combat checks exercise both seats, a blocked shot, a switch of allegiance and an intervening hit.

All 36 bot matches ended. Across 12 matches restricted to these orders the bots planned 43 casts, released 29 and registered seven tagged landing events. A single release can produce multiple events. Sight Glass, Birdlime and Resin Crust had zero tagged events in this sample. The counter misses terrain changes and it does not establish that a target changed. The filmed paid casts and focused body tests check those effects separately. With all pairs enabled, two of 31 pair releases used the new orders. Excluding these six, the bots released 24 pairs. This comparison does not establish competitive balance. An instrumented replay of an earlier build diverged after the first seed, so its events cannot explain individual outcomes in this run.

The capture covers 18 paid takes and 20 accepted events linked to the right owner, victim and limb. The additional contacts were the late stones. The alternate rehearsal covers 18 takes with 19 accepted events and one independent slide after stopping. In the recorded Glass Run shots the wizard coasted 0.91 and 0.87 metres. The close Plumage view includes a separately drawn Air spell. A fixed camera lets the viewer compare the target's position with the courtyard.

A second reviewer matched six shuffled, silent sets of clips to the six effects. The wall silhouettes are distinct. The small glass patch is harder to see at range. The reviewer could see flying chips and the gap in the plate but could not track the individual piece in flight. The mass change on the hand is easier to measure in the combat test than to judge from the pose.

### AN. Cut a limb or its armour, enlarge the victim or the projectile (`game/pairs-wave3an-2026-12-28`)

| First, then second | When to choose it | Escape or limit |
| --- | --- | --- |
| Blades + Alchemy | Land a cut on a free limb. A short steel seam weighs it down and conducts electricity. On a fresh wound it delays passive clotting. | A clean heal closes the wound. Pull the seam off with a free hand or blunt the edge before contact. |
| Alchemy + Blades | Give a piece of equipment a row of teeth before a wall slam. On cover the teeth cut a runner who collides with the face. | Move along the wall. Glancing contact is safe. Earth can blunt an existing rail. |
| Fire + Size | Make a target heavier and slower while the fire burns. On light wood, turn a burning obstacle into taller cover. | Water douses the flame. Reversing Size leaves a smaller, shorter burn. |
| Size + Fire | Hit a lane from far away. A travelling spark grows into a fire that can ignite a second object off the line of aim. | Close the gap before it grows. Stay outside the landing footprint or douse it. Nobody grows. |
| Water + Size | Catch a runner about to turn. A heavier body can slip on a fast change of direction. A smaller body wades through the same pool. | Keep a straight course, walk, or step onto dry ground. A pool cannot repeatedly trip the same victim on one cast. |
| Size + Water | Use the flight distance to wrap a rival's head and chest in water. Follow with ice while the globe is intact. | A short shot only splashes. A separate blow can pop the globe, and a blocked blow cannot freeze or break it. |

A blow rejected by immunity used to spend a robe and could trigger a counterattack. The shared robe listener now checks the actual hit result and the attacker's allegiance. A worn plate can still take a real blow. Checked the six new robes against late immunity and compared four older pairs with and without immunity. A separate glass armour control still responded. This is a sample of the older orders. It does not certify every older robe.

Catcher interception uses a school lab match with Raise enabled. In a restricted duel that ending is refused even with both symbols correctly recognized. The water slide test drives the target's movement controller. The distant fire test measures both sides of the actual impact radius. The ice follow-up uses a separate short, swept projectile after a paid globe.

Tests feed strokes through CasterInput. Each of the six orders paid for its intended ending on the first drawing in all eight forms with each of the three test hands (144/144). The hands use the harness's 0.16, 0.28 and 0.40 jitter settings. They do not model every possible drawing. A separate sustained Ray pass tested the same six orders and three hands against an exposed wizard, then against a raised Ward. A hit delivered its order-specific change in 18/18 open trials. Ward stopped 18/18 without applying it. The movement tests use a running turn on a wet lane and a straight or slow control. The creature scenarios cover all eight endings on a moving toad.

Each group of twelve bot fights used the same seeds. All 36 ended. With the new choices enabled on their own alongside ordinary spells, bots released the six orders 6, 6, 4, 5, 2 and 4 times in the table's order. The landed-event counts were 1, 2, 1, 1, 0 and 0. Those counts include possible refusals. With the full book the bots used Waterline once and with the earlier book they released none of these six. Direct cast tests supply the evidence for the two water effects. This bot sample is too small to establish comparative win rates. The full combined gate and live playtest remain open.

An independent reviewer saw shuffled, unlabelled frame sequences from the wide, close and Wall takes, with the six possible names and effects. All six identifications matched the hidden key. The two metal effects were the closest. One leaves a strip on a cut, the other puts raised teeth on existing equipment. The water enclosure can read as hoops in a still. A near wall partially obscures the timber in one view. The fifteen uncoloured wall comparisons at twelve metres had a maximum overlap of 0.575. This review covers this group. The historical cross-group blind review and human feedback are separate.

The separate Ray capture tracks the projected segment on every frame. In the first take the fire and water beams filled part of the control strips. A higher camera made that problem worse. For the two near shots a lower and wider view separated them from the controls. The long shots still needed their original angle. The game, input samples and detector stayed fixed. The gameplay tests, camera checks and release edit use separate measurements.

### AO. Move the load, widen a gust or change the next cut (`game/pairs-wave3ao-2026-12-28`)

| First, then second | When to choose it | Escape or limit |
| --- | --- | --- |
| Air + Size | Send a gust through loose cover. Flying pieces and the struck wizard grow heavier, obstructing the lane. | Find solid cover, face the gust with a Ward or cancel the change with Size. |
| Size + Air | Knock one attacker back up close or catch a group at range. A wider front divides the same push. | Get behind cover or another body. The gust has no lasting effect on weight. |
| Ice + Size | Catch a runner mid-turn. Heavy ice slows their turn. Reversed ice or a triggered Rune sends them skating. | Fire breaks the ice. A solid obstacle ends the slide. |
| Telekinesis + Size | Put a concentrated hit through a thin board. Reversing Size spreads the same force over a flatter wound. | A second board or a deep beam stops the shot. The victim stays the same size. |
| Size + Telekinesis | Up close, pluck a fastening or disturb a bare hand mid-stroke. At range, drop a loose prop over a fixed point. | Step out of the marker, clear the loose objects or break the grip with Arcane. A future stroke is safe. |
| Blades + Size | Prepare a thinner limb for the next blade. Reversing Size makes the limb thicker and more resistant to an edge. | Size undoes the fit. Earth can intercept the edge. Existing armour and limb protection still apply. |

The first release run misread an open Telekinesis arch and its larger ring as Air with Raise. Replaying the same 64 pen samples now preserves Size then Telekinesis Nova. The fix requires a hollow arch, an independent outer ring and a nearby speed rise. It still has to beat the competing readings. Real spirals with both endings are regression cases.

Palm Press used to continue the wand-to-board angle above a target in the crosshair. It now keeps the original sight through the same thin panel only on a straight, undeflected Bolt. A real contact behind one board receives 61% of the original force. Two panels, one deep beam and a sidestep all protected the other player. Turning after release did not steer the shot. Narrow and wide blows change the crater on a creature without adding a second charge. Giant Palm leaves the load falling vertically. Recoil follows the struck side of the landing, with the casting direction as the centre fallback.

All 144 first drawings paid and launched in the right order and form with three imperfect inputs per form. All 15 wall pairs cleared the twelve-metre silhouette check. The largest overlap was 0.455. The six orders had 20 releases and seven registered hits in the restricted pair pool. The wide book saw two releases of these new orders. These small samples are useful for exercising the bots and do not establish competitive balance.

For all six orders, a separate sound probe checked the two school cues in sequence, the delivery cue, the Ray loop and release, and the actual impact samples on a wizard, a trial toad and a raised Ward. The first fixture opened the raw creature room without the campaign's draw-then-aim option. Repeating with the same control setting as AcademyCourse passed 36 of 36. This checks routing and live voices. Listener preference still needs a player.

The held Ray probe exercised all six orders with 36 checks across 39 duels, including a close-range comparison and blocked shots. Replaying all twelve restricted duels reproduced the original results. One Rime Puck missed a dodging wizard, another caught the fountain rim, a Ward stopped its Ray and an automatically released Bolt missed before it reached an urn. None of these attempts earned an extra hit.

The first camera rehearsal put the victim outside the landing circle without proving movement. The close view now requires a paid dodge through the normal controller, displacement before impact and the end of dodge immunity. The standard rehearsal moved the victim sideways by 3.10 metres. An outer column hid the first Air then Size close shot despite a positive camera projection. The new views track inside the posts. Only the camera probe changed after the gameplay checks.

### Planned roster

| First school | Second school |
| --- | --- |
| fire | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time |
| water | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time |
| earth | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time |
| air | lightning, levitation, psychic, shadow, necromancy, life, blood, arcane, time |
| ice | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time |
| lightning | fire, earth, air, ice, telekinesis, blades |
| telekinesis | lightning, levitation, metal, psychic, shadow, necromancy, blood, arcane, time |
| levitation | fire, water, earth, air, ice, telekinesis, blades |
| metal | water, earth, ice, telekinesis, blades |
| psychic | fire, water, earth, air, ice, telekinesis, blades |
| shadow | fire, earth, air, telekinesis, blades |
| necromancy | fire, water, air, ice, telekinesis, blades |
| life | fire, water, earth, air, ice, blades |
| blood | fire, air, ice, telekinesis, blades |
| arcane | fire, water, earth, air, ice, telekinesis, blades |
| time | fire, water, earth, air, ice, telekinesis, blades |
| blades | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time |

## Wave 4 (86)

| First school | Second school |
| --- | --- |
| lightning | levitation, metal, psychic, necromancy, life, blood, arcane, time |
| levitation | lightning, metal, psychic, shadow, necromancy, life, blood, arcane, time |
| metal | lightning, levitation, psychic, shadow, necromancy, life, blood, arcane, time |
| psychic | lightning, levitation, metal, necromancy, life, blood, arcane, time |
| shadow | levitation, metal, psychic, necromancy, life, blood, arcane, time |
| necromancy | lightning, levitation, metal, psychic, shadow, life, blood, arcane, time |
| life | lightning, levitation, metal, psychic, shadow, necromancy, arcane, time |
| blood | lightning, levitation, metal, psychic, shadow, necromancy, life, arcane, time |
| arcane | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, time |
| time | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane |

## Wave 5 (134)

| First school | Second school |
| --- | --- |
| fire | gravity, space, alchemy, size, illusion, sound, light, animation, beasts, chaos |
| water | space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| earth | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| air | space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| ice | gravity, space, alchemy, size, illusion, sound, nature, animation, beasts, chaos |
| telekinesis | space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| blades | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| gravity | fire, earth, ice, blades |
| space | fire, water, earth, air, ice, blades |
| alchemy | fire, water, air, telekinesis, blades |
| size | fire, water, earth, air, telekinesis, blades |
| illusion | fire, water, earth, air, ice, telekinesis, blades |
| sound | fire, water, earth, air, telekinesis, blades |
| nature | earth, air, telekinesis, blades |
| light | water, earth, air, telekinesis, blades |
| animation | water, air, ice, telekinesis, blades |
| beasts | fire, water, earth, air, ice, telekinesis, blades |
| chaos | fire, water, earth, air, ice, telekinesis, blades |

## Wave 6 (313)

| First school | Second school |
| --- | --- |
| lightning | gravity, space, alchemy, size, illusion, nature, light, animation, beasts, chaos |
| levitation | space, size, illusion, sound, nature, light, animation, beasts, chaos |
| metal | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| psychic | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| shadow | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| necromancy | gravity, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| life | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| blood | gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| arcane | gravity, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| time | gravity, space, alchemy, size, illusion, nature, light, animation, beasts, chaos |
| gravity | lightning, metal, psychic, shadow, necromancy, life, blood, arcane, time, alchemy, size, illusion, sound, nature, light, animation, beasts, chaos |
| space | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, time, gravity, alchemy, size, illusion, sound, nature, light, animation, chaos |
| alchemy | lightning, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, space, size, illusion, sound, nature, light, animation, beasts, chaos |
| size | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, space, alchemy, illusion, sound, nature, light, animation, beasts, chaos |
| illusion | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, alchemy, size, sound, nature, light, animation, beasts, chaos |
| sound | levitation, metal, psychic, shadow, necromancy, life, blood, arcane, gravity, space, alchemy, size, illusion, nature, light, animation, beasts, chaos |
| nature | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, space, alchemy, size, illusion, sound, light, animation, beasts, chaos |
| light | lightning, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, space, alchemy, size, illusion, sound, nature, animation, beasts, chaos |
| animation | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, space, alchemy, size, illusion, sound, nature, light, beasts, chaos |
| beasts | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, time, gravity, alchemy, size, illusion, sound, nature, light, animation, chaos |
| chaos | lightning, levitation, metal, psychic, shadow, necromancy, life, blood, arcane, gravity, space, alchemy, size, illusion, sound, nature, light, animation, beasts |

## Older pairs, mostly one form (24)

| First school | Second school |
| --- | --- |
| water | gravity |
| air | metal, gravity |
| lightning | shadow, sound |
| telekinesis | gravity |
| levitation | gravity, alchemy |
| metal | air |
| shadow | lightning |
| arcane | space |
| time | sound |
| gravity | water, air, telekinesis, levitation |
| space | arcane, beasts |
| alchemy | earth, ice, levitation |
| sound | lightning, time |
| beasts | space |
