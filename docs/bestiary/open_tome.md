# The Open Tome (chapter 4 boss)

Detailed, buildable design. Data: `data/creatures/bestiary/open_tome.json`. DESIGN.md: boss table row "הכרך הפתוח" ("a 6 m book that turns its own pages; each page changes the floor (bridge, lava, water) and launches the glyphs written on it; burn the bookmark so it sticks on one page, then hit the cover") and the Hebrew summary "הכרך הפתוח: התכנון המפורט". Disrupts: **where you stand and which school you answer with**.

**Shared terms (the same in the four boss designs of this group; they extend the chapter 1-4 terms).**

- **Knockback.** Every hit on a boss goes through the KnockbackModel (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast
  7.0, school push factor, blast falloff) with the boss's own mass; its `knock.tier_dv` = [stagger, knockdown, fly] picks the
  tier. A boss is big, so most hits only **rock** a part (a hinge flinch scaled by the part's share of the push); a stagger
  **interrupts any telegraph** (the attack is lost, its cooldown restarts at half). Each boss has its own **knockdown** (a reel,
  a dispersal, a fall, a beaching): its body really gives way under physics (the root's angular X/Z lock is released), never a
  canned flinch.
- **Push tiers of attacks** are recomputed from the momentum `J` through the same model on a 59.3 kg wizard (point: dv = 2.0 J /
  59.3; blast: dv = 7.0 J / 59.3 at the centre, falling off to the radius): rock < 1.0 m/s, stagger < 2.5, knockdown < 5.0,
  fly above. `as_spell` = the boss casts a real spell through the game's spell executor, which pushes by its own momentum.
- **Damage to a wizard** is never a bare number: every blow is a physical contact or a solid or liquid missile with a kind (cut,
  stab, blunt, burn, splash) and a momentum `J` (N s); the wizard's own damage model turns it into voxel loss at the point of
  impact, cloth damage, wounds and push. Numbers are at `normal` (x `damage_k` by tier).
- **Poses** are hinge targets (rad) for the rig's PD motors, blended by the state machine (cross-fade 0.12 s for bosses unless
  given); procedural secondary motion is added on top. Times are seconds at 120 Hz physics; previews at 30 fps.
- **Reading the player.** A boss sees what a human foe sees: that a wizard is drawing (the light line is in the world) at
  once; a glyph's identity only `read_delay_s` after the live recognizer passes 0.6 confidence; a charged spell at the wand
  tip (its colour and size) `read_delay_s` after it appears; where the wand points (draw-then-aim) as a ray. It never reads
  the grammar's result, mana or input.
- **Puzzle and wear.** The puzzle (Guy's decision, DESIGN "בוסים") is the main way to win and is never skipped. Puzzle parts
  are guarded as on beasts/chapter1 (a wrong answer chips 30% of the blow, never below 75% of the part). In players vs bots a
  boss also has a **wear** path so four wizards who cannot solve it still progress, slower, and it is never immune.
- **Tiers.** `trials` (academy teaching), `easy`, `normal`, `hard` (players vs bots). Effective telegraph = max(0.3 s, base x
  telegraph_k). Hard adds a phase or a move; it never removes a telegraph.
- **Colours.** Body colours keep at least `look.reserved_min_de76` (CIE76 Delta E) from every school colour (data/schools.json),
  from blades #fff096 and from the Ward #f3ead2; only `magic_palette` entries use a school's colour, and only to mean that school.
- **Deterministic.** Every choice (target, pool, page, seed spot) is drawn from the director's seeded RNG (room seed, boss
  serial, beat), so replays, the kill camera and the network see the same fight.


## 1. Concept, silhouette and readability

The rune hall's lectern atlas, the six-metre book first-years copy their floor-runes from. Read aloud for two hundred years, it learned its own pages and now reads itself. No face: the pages and the ribbon are its expression.

- **Size:** 6.5 x 6.0 x 5.4 m (292 px at 12 m); the ribbon 117 px long.
- **Readability:** dark oxblood covers frame two bright cream page blocks (the brightest thing in the hall), so the glyph it writes on the left page, in its school's colour, is read at once; the crimson-rose ribbon hangs alone under it.
- **Colour rules:** pages moved off the Ward to the foldling's paper, the red covers and ribbon off blood and fire, the gold off alchemy and time. Only the written glyph and the floor strip's outline wear a school colour, and they mean that school.

| role | colour | kind |
| --- | --- | --- |
| leather | `#4a2a24` | body |
| leather_dark | `#2e1a18` | body |
| leather_light | `#6e4030` | body |
| spine_band | `#5a3a28` | body |
| headband | `#3a5a4a` | body |
| brass | `#a88450` | body |
| brass_light | `#d8b878` | body |
| page | `#d6c8a4` | body |
| page_shade | `#b9ae94` | body |
| page_edge | `#c8b48c` | body |
| print | `#1a1d33` | body |
| ribbon | `#7a1830` | body |
| ribbon_light | `#b02a50` | body |
| char | `#2a2420` | body |
| ash | `#6d6658` | body |
| page_glyph | the glyph being written on the left page glows in the page school's colour (earth, fire or water): it means that school | magic (reserved meaning) |
| floor_strip | the floor strip's outline fills in the page school's colour during its telegraph | magic (reserved meaning) |

## 2. Body plan and rig

640 kg: a brass-cored spine (the root body, gravity off at 3.5 m) with two hinged oak-and-leather covers carrying solid page blocks, a turning leaf on its own hinge, and the bookmark as a real six-link pendulum ribbon (so it swings, wraps and can be gripped).

| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **spine** | 100 | the root body (gravity off, lift 3.5 m); angular X/Z free only in knockdown | leather over the sewn signatures, a brass spine rod at the core, brass bands | the kill part (P2/P3): solving hits crack it; it never comes off before death; at death it bursts and the signatures fall out |
| **cover_left** | 120 | hinge to the spine: 0 (shut) to 2.7 rad (thrown back), kp 3000 / kd 260 | oxblood leather over a solid oak board, brass corners and clasp | a solving-hit target in P2; it breaks off at the hinge in two stages only after death or by blades/earth wear (then no cover_clap) |
| **cover_right** | 120 | hinge to the spine: 0 to 2.7 rad, kp 3000 / kd 260 | oxblood leather over a solid oak board, brass corners | as the left cover |
| **pages_left** | 120 | fixed to the left cover (a page block) | a solid block of paper leaves to the core (layered: every voxel layer is a page with printed lines) | craters by hit onto layered page edges; fire chars it layer by layer; never comes off (it is the book) |
| **pages_right** | 120 | fixed to the right cover | as the left block | as the left block |
| **turning_leaf** | 10 | hinge on the spine 0..3.1 rad, kp 400 (it is the page turn) | a thick leaf (2 voxels) of paper, printed both sides | cut or burnt away in one stage (blades, fire 1 s): the tome cannot turn that leaf and must turn the next (+0.9 s) |
| **bookmark** | 3 | a chain of 6 pin joints from the spine's head (a real pendulum ribbon) | woven silk ribbon, crimson-rose, with a brass tip weight | the puzzle part: fire burns it in 1.2 s (step 1); a blade cuts it in one hit (it falls whole and the tome is jammed too); it regrows from the spine (see phases) |
| **clasps** | 47 | fixed to the covers and spine | solid brass | dent and ring; never come off |

**Never hollow:** never hollow: solid page blocks (every voxel layer a printed page), oak boards under the leather, sewn signatures and a brass rod in the spine; a hit opens onto layered page edges with lines of print, a cover crater onto pale oak

**Wounds:** torn pages flutter out as light paper pieces (capped, sleeping), leather scrapes show oak, fire curls and chars page edges black then grey ash; ink runs where it is wet

**Remains:** the binding bursts: covers fall as two heavy boards, the signatures spill into a drift of loose pages over the floor (light pieces), the ink fading line by line over 3 s; the brass spine rod (the core) lies in the drift; trial: the rod flies to the book

## 3. Animation set

Keyed poses on the cover, leaf and spine hinges, with procedural secondary motion (page riffle, ribbon pendulum, slow cover beats in flight). Writing replays the real glyph stroke at human speed on the page. Its knockdown snaps it shut and it tumbles; its getup is falling open in the air.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 3 / 6 | keyed open + hover bob (0.15 m, 0.2 Hz) + page riffle noise on the top leaves | 0 s open; 2.5 s reading | the bookmark swings as a real pendulum; loose leaf corners lift in a draught; variation: 1 in 3 idles it flicks a few pages back and forth as if checking a line; 1 in 4 a puff of paper dust from the gutter |
| **glide** | while moving | velocity seek at lift (0.85 m/s) with the covers beating slowly (0.4 Hz, +-0.15 rad) like slow wings, the book leaning 0.1 into the travel | 0 s open | the ribbon trails behind; pages flutter at the edges |
| **turn** | 0.6 | yaw at 1.2 rad/s, the spine leading; the covers lag 0.1 s | 0 s open; 0.6 s open | the ribbon swings out wide (the turn's tell) |
| **intro** | 3 | keyed: the closed atlas on its lectern lifts, falls open with a thud of dust, riffles to its first page, the ribbon drops out | 0 s shut; 0.8 s shut; 1.4 s clap_wide; 2.2 s leaf_over; 3 s open | the floor-runes in the hall flicker once under it |
| **alert** | 0.4 | keyed reading toward a wizard who draws | 0 s open; 0.4 s reading | a page lifts toward him |
| **write_glyph** | 0.9 | keyed reading; an unseen pen writes the page's glyph on the left page at human drawing speed (the glyph's real stroke, replayed at 1.0x) | 0 s open; 0.3 s reading; 0.9 s reading | the ink line glows in the school colour as it is written; paper scratch sound |
| **cast** | 0.15 | a real Bolt cast through the spell executor from the page's centre | 0 s reading; 0.15 s open | the written glyph flashes and fades to print; the page kicks back 0.1 rad |
| **floor_page** | 0.8 | keyed: light pours from the right page down to the floor strip, which fills in its school's colour | 0 s open; 0.8 s reading | for earth the bridge rises with the light; for fire the strip glows; for water ripples run along it |
| **turn_page** | 0.9 | keyed: the leaf lifts at the corner (0.5 s, its edge glinting), then sweeps over (0.4 s); its collider cuts what it meets | 0 s open; 0.5 s leaf_lift; 0.9 s leaf_over | a loud riffle; the new page's edge colour shows first |
| **clap_windup** | 0.7 | keyed clap_wide: the covers swing back past open (an exaggerated anticipation) and the book tips toward the target | 0 s open; 0.7 s clap_wide | paper dust breathes out; the shadow of the covers falls on the target |
| **clap** | 0.2 | physics: both cover targets jump to shut; their colliders meet what is between them | 0 s clap_wide; 0.2 s shut | a thunderous clap; a gust of air out of the closing gap |
| **page_storm_windup** | 0.6 | a page block riffles loudly and a fan of pages lifts off its edge toward the target | 0 s open; 0.6 s leaf_lift | pages rattle |
| **page_storm** | 0.4 | 8 pages released as real light bodies spinning edge-first | 0 s leaf_lift; 0.4 s open | a flurry |
| **slam_windup** | 0.9 | keyed slam_raise: it rises 1.5 m and tilts spine-down over the target; its shadow grows on the floor | 0 s open; 0.9 s slam_raise | the ribbon hangs straight down over the target |
| **slam** | 0.3 | physics: gravity on, a downward drive; the spine strikes the floor | 0 s slam_raise; 0.3 s slam_raise | the floor cracks; it lies splayed 1.5 s (recover) |
| **recover** | 0.6 | keyed back to open | 0 s any; 0.6 s open | covers settle with a soft overshoot |
| **hurt** | 0.15 / 0.4 | physics impulse at the point + additive flinch of the struck cover (0.3 rad per m/s of its dv) |  | by strength: paper flecks (rock), a cover snapped half shut and pages spilling (stagger), torn pages flying (bigger); by direction: pages fly out away from the hit |
| **stagger** | 0.5 | physics: the covers snap toward shut and spring back; the book sways |  | the glyph being written smears and is lost (the telegraph is lost) |
| **knockdown** | 1.4 | physics: snapped shut and tumbling - gravity on, angular lock released; it drops 1 m turning | 0 s shut | the ribbon whips round it |
| **getup** | 1.2 | it falls open in the air, riffles to its page and rises back to lift | 0 s shut; 0.6 s clap_wide; 1.2 s open | a puff of dust |
| **bookmark_burn** | 1.2 | special: the ribbon burns from the hit point outward (a burn front on the ribbon's voxels), embers fall | 0 s open | the tome thrashes its covers once as the last of the ribbon goes |
| **jammed** | while jammed | special: the leaf tries to turn and catches (turning_leaf 0 -> 0.4 -> 0 at 3 Hz), the spine strains, the covers tremble | 0 s strain | the stuck page's glyph pulses; the leather creaks; the spine's bands show (the target) |
| **regrow_ribbon** | 1 | special: it tears the burnt stub out and a new ribbon unrolls from the spine's head | 0 s strain; 1 s open | a rip and a silky slither |
| **phase_change** | 1.6 | keyed: unbinding (P2 to P3) - the spine cracks, a whole signature drops out and hangs by threads, the book shudders | 0 s shut; 0.6 s clap_wide; 1.6 s strain | pages pour out and then circle it |
| **death** | 2.5 | physics: hinges go limp; by cause |  | by cause: spine broken (the binding bursts and pages drift down, the ink fading line by line), burned (pages curl and char, ash falls, the covers drop smoking), soaked (it sinks heavily, ink running), cut (covers fall away separately and the page blocks fan open) |

Key poses:

| pose (rad) | cover_left.open | cover_right.open | turning_leaf.turn | spine.tilt | book.pitch |
| --- | --- | --- | --- | --- | --- |
| **open** | 1.35 | 1.35 | 0 | 0 | 0 |
| **reading** | 1.4 | 1.4 | 0.1 | 0 | -0.15 |
| **leaf_lift** | 1.35 | 1.35 | 0.6 | 0 | 0 |
| **leaf_over** | 1.35 | 1.35 | 3.1 | 0 | 0 |
| **clap_wide** | 2.6 | 2.6 | 0 | 0 | 0.25 |
| **shut** | 0 | 0 | 0 | 0 | 0.1 |
| **slam_raise** | 0.9 | 0.9 | 0 | 1.4 | 0 |
| **strain** | 1.1 | 1.6 | 0.4 | 0.15 | 0 |

## 4. Attacks

Six moves. Its casts are real Bolts through the spell executor; its floors are real ground changes (a raised bridge, lava, a flood); its clap, slam and leaf are real colliders.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **page_cast** | 0.9 s: an unseen pen writes the page's glyph on the left page at human drawing speed, glowing in the page's school colour (earth, fire or water) | 0-12 m; a medium Bolt of the page's school from the page's centre at the target | active 0.15 s, recover 0.5 s | a real Bolt of the page school through the spell executor at power 0.8 (its own damage, voxel loss and push) | as_spell (a medium Bolt of earth, fire or water at power 0.8) | the counter symbol within the deflect window (air for earth, water for fire, ice for water); Ward; Wall; cover; sidestep | 4.6 | it writes no faster than a human draws, so you can read the glyph and draw its counter while it writes; it cannot turn away while writing (the bookmark's opening) | reading, jammed, unbound |
| **floor_page** | 0.8 s: light pours from the right page to the floor; a 6.8 x 2.4 m strip along the lane under the target fills in the page's colour (earth: the strip rises as a bridge) | 0-12 m; a strip 6.8 m long, 2.4 m wide along the lane (earth: everything OUTSIDE the strip) | active 2.1 s, recover 0.5 s | earth: stones rain from the page on everyone off the bridge (0.9 kg stones at 8 m/s, blunt J 7, 4 per second per wizard); fire: lava - burning ticks every 0.25 s (robe and boots first); water: ankle-deep flood - slowed 60%, soaked 6 s (fire resisted, lightning conducted) | rock (J 7 N s point: dv 0.24 m/s) | levitate above 2.1 m (no page reaches); earth: stand on the bridge; fire: step off the strip; water: wade out (1.35 s); a Wall laid flat over lava is a footbridge | 4.6 | the strip is laid where you stand: drawing while standing still is how you end up in lava; the bridge is also cover | reading, jammed, unbound |
| **leaf_cut** | 0.5 s: the turning leaf lifts at its corner and its edge glints (a line of light along the edge) before it sweeps over | 0-3.5 m; the leaf's edge sweeps a 160 degree arc in front of the book at 1.0-3.0 m height | active 0.4 s, recover 0.4 s | the paper edge at 9 m/s: cut J 9 - it slits cloth first (sleeves, hat), then a shallow cut | rock (J 9 N s point: dv 0.30 m/s) | step back out of 3.5 m; Ward; a fire or blades hit on the lifting leaf tears it (no cut, and the turn is delayed 0.9 s) | 4.6 | a cut on the wand forearm jerks the line (tremor 0.03 for 0.3 s) | reading, unbound |
| **cover_clap** | 0.7 s: the covers swing back past open, the book tips toward you, paper dust breathes out and the covers' shadow falls on you | 0-3 m; the space between the covers in front of and under the book (3 m, from 0.5 to 4 m height) | active 0.2 s, recover 0.7 s | both covers meet on whoever is between: blunt J 80 (two oak boards), and a gust out of the closing gap (a blast J 14, radius 3.5 m) | knockdown (J 80 N s point: dv 2.70 m/s) | step sideways out of the covers' plane; a Wall between the covers jams them: the Wall breaks and the tome is stunned 1 s (covers open); Ward (half) | 6 | a knockdown cancels any stroke; a wizard standing under it to hit the ribbon is its target | reading, jammed, unbound |
| **page_storm** | 0.6 s: a page block riffles loudly and a fan of pages lifts off its edge toward you | 2-11 m; 8 spinning pages in a 30 degree fan | active 0.4 s, recover 0.6 s | pages are light bodies (0.02 kg at 11 m/s): each slits cloth; a page that hits the wand arm wraps it and the line trembles (0.02 screen) for 2 s | rock (J 2 N s point: dv 0.06 m/s) | sidestep the fan; Wall; fire burns the fan in flight; air scatters it | 5 | the wrapped arm trembles: short glyphs until it falls off | jammed, unbound |
| **spine_slam** | 0.9 s: it rises 1.5 m higher and tilts spine-down over you; its shadow grows on the floor and the ribbon hangs straight down over your head | 0-4 m; a 2.5 m circle under the spine | active 0.3 s, recover 1.5 s | 640 kg of book lands spine-first: a blast (J 46, radius 2.5 m) and a crater; it lies splayed 1.5 s after (covers and spine open to hits) | fly (J 46 N s at the centre, falling off to 0 at 2.5 m: dv 5.43 m/s) | leave the shadow; Ward (half) | 10 | a fly-tier throw cancels the stroke and the charged orb | unbound |

## 5. Mechanic, phases and school reactions

**What it disrupts:** where you stand and which school you answer with: each page rewrites the floor under you and casts its own school at you

**How the player beats it:** burn the bookmark (fire on the ribbon) to jam it on one page, then hit a cover or the spine with heavy hits while it struggles; between jams, levitate or move with the floor pages and deflect its page casts with their counters

**Phases.** Reading -> jammed (the ribbon burnt: the covers and spine open to solving hits; it keeps attacking with the stuck page, faster) -> back to reading with a new ribbon, faster; half the solving hits crack the spine and it becomes unbound.

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **reading** | the intro ends | page_cast, floor_page, leaf_cut, cover_clap | one page per interval (4.6 s): write and cast, lay the floor, turn (leaf_cut); clap pre-empts when a wizard is under it | the bookmark hangs and swings; it protects it from fire orbs |
| **jammed** | the bookmark burns (or is cut) | page_cast, floor_page, cover_clap, page_storm | the stuck page only, 1.5 times as fast | covers and spine exposed while it strains (solving hits count); after jam_s it regrows the ribbon and returns to reading, faster |
| **unbound** | the spine is cracked by half the tier's solving hits (hard: at once from the second jam) | page_cast, floor_page, leaf_cut, cover_clap, page_storm, spine_slam | interval x0.8; floor pages of all three schools at once on three lanes (stand on the bridge) | a signature hangs out of the binding; pages circle it; it still jams when the ribbon burns |

- **Puzzle (Guy's decision, kept):** DESIGN: 'each page changes the floor (bridge, lava, water) and launches the glyphs written on it; burn the bookmark so it sticks on one page, then hit the cover'. Kept: page floors and page casts, fire on the bookmark jams it, a hit on a cover (or the spine) is the answer; new: jammed it does not stop attacking (today it turns away and stops), it regrows the ribbon
- **Guarded parts:** covers and spine are guarded while it reads (a wrong answer chips 30% of the blow, never below 75%); the bookmark is not guarded (it is the door)
- **Wear (players vs bots):** hits on the page blocks tear pages out; at 40% page cells lost on both blocks it can no longer turn (a permanent jam); a blades hit cuts the ribbon (a jam without fire)
- **solving_hits by tier (trials / easy / normal / hard):** 1 / 2 / 3 / 4
- **Enrage:** after the second regrown ribbon (or 240 s): it skips the leaf lift (turn 0.6 s) and casts the page glyph twice
- **End:** the tier's solving hits on covers or spine; never by page damage alone
- **Intro:** the closed atlas lifts off its lectern, falls open with a thud of dust, riffles to its first page, the ribbon drops out (3 s)
- **Defeat:** the last solving hit: the spine bursts, the covers fall as two heavy boards, the pages drift down over the hall and their ink fades line by line
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **Atlas Spine** (school: earth). Page floor: a Burst you cast at the floor leaves a 2.4 m wide strip of its school's ground for 2 s (earth: a raised step that is cover; fire: embers that burn; water: slick). The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | The key: fire on the bookmark burns it in 1.2 s (step 1: the jam). On the pages fire chars edges and burns page by page (a page block burns 0.5% per 0.25 s held); a soaked book (its own water page, or your water) does not burn for 6 s - burn the ribbon before the water page | yes: jams it; a page block burnt to 40% is the wear jam |
| **water** | soaked | Soaks the struck block (no fire 6 s, ink runs: its next page cast is half power); water is the counter of its fire page casts | no |
| **earth** | - | The heavy answer: an earth Bolt on a cover or the spine counts twice as a solving hit while jammed; earth's stone thuds into oak. Air is earth's counter (its earth casts) | yes: the solving hits |
| **air** | - | Air is the counter of its earth page casts; a gust flips its loose pages (the leaf turns early: a turn without a cast) and swings the ribbon toward you (easier to hit) | no |
| **ice** | frozen | Frost stiffens the turning leaf 4 s (it cannot turn: a short jam without fire, but covers are not exposed); ice is the counter of its water casts; frozen lava strip becomes a walkable crust | no |
| **lightning** | stunned | Brass clasps and bands conduct: a lightning hit stuns it 0.8 s (the glyph being written is lost); a wet book 1.5 s | no |
| **telekinesis** | gripped | Grips the ribbon: the book is pulled by its bookmark and turned toward you for 1.5 s (it cannot turn away: fire it now); grips a turning leaf and holds it (no turn, no leaf_cut) | opens step 1 |
| **levitation** | floating | On yourself: above 2.1 m no floor page reaches you (chapter 4's lesson). On the book: lifted 2 m for 4 s (its clap cannot reach the floor) | no |
| **metal** | pulled | The brass spine rod and clasps: a metal spell pulls the book toward the caster 2 m (a lasso) or turns it | no |
| **psychic** | confused | A book of knowledge reads minds back: psychic confuses it 3 s - it writes the wrong page's glyph (the floor and the cast disagree: read the glyph, not the page) | no |
| **shadow** | blinded | Shadow over its pages blinds it 3 s: it cannot read your orbs (no protect turn: the ribbon is open) | opens step 1 |
| **necromancy** | - | Not alive: nothing to raise; a torn page block raised by a necromancer flaps at foes as a page swarm 6 s | no |
| **life** | - | Paper was wood once: life makes its page edges sprout (cosmetic) and heals 5% of a page block: a mistake | no |
| **blood** | - | A blood cut slits leather and pages like a blade but does not bleed | only by wear |
| **arcane** | - | Raw force: full blunt; it counts as a solving hit by momentum like any hit | yes: the solving hits |
| **time** | slowed | A slow zone halves its writing and turning (telegraphs x2); a rewind on the bookmark un-burns it: a mistake | no |
| **gravity** | heavy | Heavy drags it down to 1.5 m for 4 s: covers and spine within reach of every wizard, but its clap reaches the floor | no |
| **space** | - | A portal under it swallows its page cast (it comes out of the exit); a portal can carry a fire spell to the ribbon behind the pages | opens step 1 |
| **alchemy** | transmuted | Turns a page block to stone (it cannot turn that side: a partial jam, the floor pages of that side stop) or the ribbon to paper (it burns in 0.4 s) | opens step 1 |
| **size** | resized | Shrink makes it a 3 m book for 6 s (strips half as long); grow is a mistake | no |
| **illusion** | - | A decoy wizard draws its next page cast and floor strip (it lays the strip under the decoy) | no |
| **sound** | rattled | A sound wave riffles all its pages (the leaf turns early: no cast this cycle) and shakes its clasps | no |
| **nature** | bound | Roots from the floor cannot reach 3.5 m; nature on the lava strip grows a crust of moss over it (walkable 2 s) | no |
| **light** | dazzled | A flash on the pages dazzles it 1.5 s (the glyph being written is lost) | no |
| **animation** | - | An animated object is a foe: it claps and slams it | no |
| **beasts** | - | A beasts summon fights it (a foldling summon flies at the ribbon); a beasts spell has no grip on a book | no |
| **chaos** | - | A random school at 150%: that school's rule applies | via that school |
| **blades** | - | A blade cuts the ribbon in one hit (a jam without fire), cuts a turning leaf away, slits leather and pages | yes: jams it, and solving hits by momentum |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | A fire Bolt on the ribbon burns it (step 1); an earth Bolt on a cover or the spine is the best solving hit; the counter Bolt deflects its page cast. |
| **burst** | A fire Burst under it catches the ribbon even when it turns away (the ribbon hangs low); a Burst on the pages tears many pages out (wear). |
| **beam** | A fire Beam held on the ribbon burns it in 1.2 s even while it swings; a Beam on a page block burns it (wear). |
| **wall** | A Wall between the covers jams the clap (stun 1 s); a Wall laid flat over lava is a footbridge; a Wall stops its page casts. |
| **nova** | A Nova under it riffles its pages (no cast this cycle) and swings the ribbon wide. |
| **rune** | A fire rune under the ribbon's swing burns it when the ribbon passes (the rune answer, chapter 4's Rune lesson); its floor pages do not trigger your runes. |
| **raise** | A beasts Raise summon (a foldling crane) flies at the ribbon; a necromancy Raise on torn pages makes a page swarm. |
| **imbue** | An imbued wand touch on the ribbon (when it hangs low in the slam's recover) counts as that school's hit: fire burns it. |

## 6. AI

A lecturer of floors: it keeps you at reading distance, lays its strips under your feet and guards its ribbon from fire.

| state | behaviour and conditions |
| --- | --- |
| **lectern** | closed on its lectern before the intro; -> intro when the trial starts or a wizard comes within 14 m |
| **read** | hover 6-9 m from the target, facing it; every interval: write and cast the page, lay the floor strip under the target, turn the page (leaf_cut); cover_clap if a wizard is within 3 m in front or under it |
| **protect** | a charged fire orb read (after read_delay_s) aimed within 1.5 m of the ribbon: turn the spine away (0.6 s) unless writing |
| **jammed** | the ribbon is gone: it strains on the stuck page, repeats that page 1.5x as fast, adds page_storm; after jam_s it regrows the ribbon |
| **unbound** | the spine cracked: adds spine_slam on a target under it; three floor strips at once |
| **tumble** | after a knockdown-tier push: down_s, then getup |

- **Target:** the wizard holding a charged fire orb (the threat to its ribbon), else the one on the ground nearest the strip's best lane, else the nearest; ties by the seeded RNG
- **Spacing:** 6 / 9 m. Close enough to clap a wizard who comes under it for the ribbon; far enough that its page casts have time to be read.
- **Cover and breakables:** it floats above cover but lays its strips across the lane where cover is; it slams onto cover a wizard hides behind (everything breaks); it keeps its spine away from wizards with fire
- **Group:** in waves it is escorted by foldlings (they fly at whoever is aiming at its ribbon) and ink drops (they stain the wand line); in co-op it lays the strip under the most wizards

|  | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| telegraph_k | 1.25 | 1.15 | 1 | 0.9 |
| cooldown_k | 1.4 | 1.25 | 1 | 0.8 |
| damage_k | 0.5 | 0.7 | 1 | 1.25 |
| count_k | 1 | 1 | 1 | 1.25 |
| read_delay_s | 0.45 | 0.45 | 0.35 | 0.3 |
| toughness_k | 0.8 | 0.9 | 1 | 1.2 |
| aggression | 0.4 | 0.5 | 0.75 | 1 |
| phases | 2 | 2 | 3 | 3 |
| moves | page_cast, floor_page, leaf_cut, cover_clap | page_cast, floor_page, leaf_cut, cover_clap, page_storm | all | all |

## 7. Where it appears

- **Trials, chapter 4:** the rune hall: after the rune snake and the star grains, the atlas lifts off the great lectern under the dome. Lesson: chapter 4 (telekinesis, levitation, Rune): levitate over the floor pages, grip the ribbon with telekinesis or lay a fire rune under it, burn it, then hit a cover with earth; read the glyph it writes and deflect it
- **Players vs bots** (a boss every 5th wave; its core is the prize):

| wave | count easy / normal / hard | role in the wave |
| --- | --- | --- |
| 5 | 1 / 1 / 1 | a boss wave on the library and rune-hall maps: escorted by 2 / 3 / 4 foldlings |
| 10 | 1 / 1 / 1 | the final wave on the library maps: reaches unbound on normal and hard; escorted by foldlings and ink drops |

- **Deathmatch:** not eligible: a boss is a wave prize; its floor pages would decide a free-for-all by themselves
- **Beasts school summon:** not a summon: bosses are never summoned (DESIGN 341)


## 8. Sound and VFX

| cue | source | what it sounds like (L1 game-crisp) |
| --- | --- | --- |
| **riffle** | CC0 book pages riffled / flipped | a quick dry riffle on idle flicks and page turns |
| **write** | CC0 quill / pencil scratching on paper, sped up a little | a scratching pen while it writes the glyph (the cast's tell) |
| **page_cast** | the page school's own casting cue (the game's), shortened | you hear the school before it fires |
| **thud** | CC0 heavy book dropped on a table | the intro's fall-open and the clap's body |
| **clap** | CC0 large book slammed shut + a short air burst | a thunderous leather clap and a whoomp of air |
| **leaf** | CC0 paper swish | a sharp swish as the leaf cuts |
| **floor** | earth: CC0 stone grinding; fire: CC0 lava bubbling / sizzle; water: CC0 water rushing over stone | the floor changing under you |
| **ribbon** | CC0 cloth burning crackle | a soft crackle as the ribbon burns |
| **strain** | CC0 leather creaking + book spine cracking | creaks while it is jammed |
| **slam** | CC0 heavy wooden chest dropped on stone | a crushing thud and a stone crack |
| **death** | CC0 book spine breaking + pages fluttering | a crack, then a long flutter of falling pages |

| cue | what it looks like |
| --- | --- |
| **glyph_write** | the glyph's line written on the left page in the school colour at human speed, readable at 12 m: the glyph fills the page, 2.8 m tall = 136 px at 12 m, the 15% of screen height CLAUDE.md asks of a foe's glyph |
| **page_light** | light pouring from the right page to the floor and the strip filling in its school colour |
| **next_page** | on hard, the next page's edge colour peeks out 1 s before the turn |
| **leaf_glint** | a line of light along the lifting leaf's edge (the cut's tell) |
| **ribbon_burn** | a burn front along the ribbon, embers and a curl of smoke |
| **jammed** | the stuck leaf catching and the spine's brass bands glinting (the target) |
| **pages** | torn pages fluttering as light pieces; in unbound, pages circling it |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10 |
| test_open_tome (gate, to build) | `test_page_cycle_and_strip` | normal: pages come earth, fire, water; each strip is 6.8 x 2.4 m under the target, lasts 2.1 s; a wizard above 2.1 m is untouched |
| test_open_tome | `test_glyph_written_at_human_speed` | the page glyph's writing takes >= the glyph's drawn duration at 1.0x and the cast is a CastEvent of the page school |
| test_open_tome | `test_ribbon_burn_jams` | a fire Bolt on the ribbon burns it in 1.2 s +-0.1 and the next 12 s cast only the stuck page; it keeps attacking (at least 3 attacks while jammed) |
| test_open_tome | `test_protect_turn` | a charged fire orb aimed at the ribbon makes it turn the spine away after read_delay_s + 0.6 s; while writing it does not turn |
| test_open_tome | `test_clap_wall_stun` | the covers' colliders meet a wizard between them (knockdown tier); with a Wall between them the Wall breaks and the tome is stunned 1 s |
| test_open_tome | `test_solving_hits` | normal: three hits of J >= 20 on a cover or the spine while jammed end the fight (earth counts twice); the same hits while reading only chip (guarded) |
| test_open_tome | `test_deterministic` | two runs with the same seed give the same page order (hard), strips and targets |

| shot | what it must show |
| --- | --- |
| tome_intro_12m | from 12 m: the atlas falls open, riffles, the ribbon drops |
| tome_write_cast | the glyph written on the page at human speed in fire's colour, then the fire Bolt, then a water deflect |
| tome_floor_pages | the three floors: the bridge with stones raining beside it, the lava strip, the flood; a levitating wizard above them |
| tome_ribbon_burn | telekinesis gripping the ribbon, a fire Bolt, the burn front, the jam (the leaf catching) |
| tome_clap_wall | a Wall between the covers: the clap breaks it and the book is stunned |
| tome_death | the last earth Bolt on the spine: the binding bursts and the pages drift down, ink fading |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 473-545, 108-109, 163-164): writes the page glyph and fires the page school; floor strips 6.8 x 2.4 m for 2.1 s (earth: standing outside costs a strike; fire: inside costs a strike; water: slow); fire on the bookmark turns it away and it **stops attacking**; then one hit on a cover or the spine kills.
- Kept: the page schools and floor numbers, the bookmark-then-cover answer.
- New: jammed it keeps attacking (faster, the stuck page) and regrows the ribbon; solving hits by tier; the protect turn (it reads fire orbs like a human, cannot turn while writing); leaf_cut, cover_clap (Wall jam), page_storm, spine_slam; the earth page's stone rain is real stones; the ribbon is a physical pendulum; knockdown tumble.
- Mass 200 -> 640 kg. Palette off the Ward, blood, fire, alchemy and time.
