# The Open Tome (chapter 4 boss)

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he crosses. The book turns the half of the hall he stands on, and only the turning throws its red ribbon out, for a few seconds. Where the two differ, living_bosses.md holds.

Detailed, buildable design. Data: `data/creatures/bestiary/open_tome.json`. DESIGN.md: boss table row "הכרך הפתוח" ("a 6 m book that turns its own pages; each page changes the floor (bridge, lava, water) and launches the glyphs written on it; burn the bookmark so it sticks on one page, then hit the cover") and the Hebrew summary "הכרך הפתוח: התכנון המפורט". Disrupts: **where you stand and which school you answer with**.

**Shared terms (the same in the four boss designs of this group; they extend the chapter 1-4 terms).**

- **Knockback.** Every hit on a boss goes through the KnockbackModel (data/tuning.json `knockback.*`: gain_hit 2.0, gain_blast
  7.0, school push factor, blast falloff) with the boss's own mass; its `knock.tier_dv` = [stagger, knockdown, fly] picks the
  tier. A boss is big, so most hits only **rock** a part (a hinge flinch scaled by the part's share of the push); a stagger
  **interrupts the telegraph in progress** (the attack is lost, its cooldown restarts at half), at most once per 3 s (the
  poise rule below: four wizards cannot lock a boss). Each boss has its own **knockdown** (a reel,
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


**Shared rules added in round 2 (answers to the critique of 0ffb091; the same in all four designs; proposed for every boss
in `docs/bestiary/boss_rules.md`).**

- **Rig units.** Every joint is given in `creature_rig.gd`'s own units: `kp` is a velocity gain in 1/s (the motor's target speed is
  `kp x error - kd x rate`, clamped to `max_speed` rad/s) and the motor's impulse is capped by `accel` rad/s^2 x the link's inertia
  (data/creatures/joints.json `tuning`: global kp 42, kd 0.18, max_speed 36, accel 2800). A boss overrides them per joint (a
  build delta: joints.json gains per-joint `kp`, `kd`, `max_speed`, `accel`). Parts of 100 kg or more are capped at 3 rad/s
  and 40 rad/s^2 so they read heavy; every attack's anticipation turns slower than its strike (section 2, rig table).
- **Contact rule (boss to wizard).** A boss body that strikes a wizard is a blunt (or cut / stab) `HitEvent` through
  `Knockback.on_hit` like any blow. Its momentum is the shared effective-mass rule `J = (1 + e) mu v`, `mu = M x 59.3 / (M + 59.3)`,
  `M` the effective mass of the striking part at the contact point (`I / r^2` for a swinging part), `v` its speed there, `e` the
  restitution. A soft or yielding body (ink, paper, vapour) is **capped**: the file gives the cap and why (`effective_rule:
  capped`). A body that lands on a wizard (a slam, a flop, a breach) has two separate numbers: the **crush** `J` on the wizard
  directly under it (the contact) and the **blast** `J` of the shock round it. The knockback model's own caps (dv soft above 6 m/s,
  never above 8) apply on top, and the wizard is never interpenetrated: the solver pushes him out of the body.
- **Aim lock.** Every aimed attack says how it aims: `tracked` (the aim follows the target until `lock_s` before the release,
  then is frozen: the counter "sidestep" works after it), `committed` (the spot or line is fixed when the windup starts: the whole
  telegraph is the lock), `self_area` (round the boss's own body: no aim) or `none`. A lock is a fixed time, never scaled by tier,
  at least 0.3 s, and never longer than the hard tier's telegraph.
- **Holds.** While a wizard is held by the boss (rooted, snared, dragged), no windup of any attack that can reach him starts; the
  hold ends on its own timer or at the first windup that would reach him (he is released at that windup's first frame), and a
  further `hold_rule.grace_s` (0.6 s) passes before such a windup may start.
- **Enrage never shortens a telegraph.** Enrage changes cooldowns, counts and the attack set (`enrage_k.telegraph_k` = 1.0); a
  second cast is a visible echo of at least 0.3 s.
- **Poise.** Every hit pushes the boss through the knockback model with its real mass and levers (section 3, the poise lines).
  A stagger-tier hit interrupts the telegraph in progress **at most once per `interrupt_cooldown_s` (3 s)**; inside that time a
  stagger-tier hit still pushes, flinches, takes voxels and draws a cry but does not cancel the attack. A knockdown is at most once
  per `knockdown_cooldown_s`. Four wizards cannot lock a boss; one wizard can still break a single telegraph.
- **Creatures react to every spell (CLAUDE.md, 20 Dec).** Every spell that touches the boss goes through the wizard's own path
  (SpellHits / HitQueue / Knockback / HitChips / solid matter) and gets a visible answer at once: the push, voxels lost at the point
  in the element's way, solid matter lodged, a flinch of the struck part away from the hit, the boss's own cry, and the school's
  status on its own matter (section 3, reactions). A guarded part still reacts in full; only the puzzle progress is guarded.
- **Telegraph signatures.** Each floor tell has its own shape, matter, motion and sound, distinct from every other attack of the
  same boss and from the escorts in the same room (the root lurker's dust ridge with root hairs, the ink drops' blots).
- **Rich effects (CLAUDE.md "runes and spells look rich").** No telegraph ships as one flat shape, ring or blob: every cue is
  written as anticipation -> release -> impact -> dissipation with at least three layers of matter (section 8), gets an entry in
  `docs/style/spell_vfx_bible.md` (boss telegraphs) and is judged by the independent effect critics before it ships.
- **Boss camera.** While a boss is the duel target the Magister camera's default pitch becomes the boss's `camera.pitch_deg` (the
  mouse still rules): every telegraph anchor at the AI's spacing is inside the frame with a 3 degree margin, and the wizard's hips
  stay in frame. A tell at the target's own feet always has a part at least 1 m high or starts at least 2 m in front of him.
- **Pacing.** Every tier has a target fight length; a seeded bot simulation (`test_<id>_pacing`, 20 seeds) keeps the median
  inside it.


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
| page | `#c8ac80` | body |
| page_shade | `#b9ae94` | body |
| page_edge | `#c8b48c` | body |
| print | `#1a1d33` | body |
| ribbon | `#7a1830` | body |
| ribbon_light | `#b02a50` | body |
| char | `#2a2420` | body |
| ash | `#6d6658` | body |
| page_glyph | the glyph being written on the left page glows in the page school's colour (earth, fire or water): it means that school | magic (reserved meaning) |
| floor_strip | the floor sigil's carved lines glow in the page school's colour during its build-up and crescendo | magic (reserved meaning) |

## 2. Body plan and rig

640 kg: a brass-cored spine (the root body, gravity off, its centre at 5.6 m) with two hinged oak-and-leather covers carrying solid page blocks, a turning leaf on its own hinge, and the bookmark as a real six-link pendulum ribbon (so it swings, wraps and can be gripped).

**Geometry (round 2, critique 7).** The book hovers upright: the spine is vertical and the open spread faces the target, like an atlas
held up to be read. It is 6.0 m tall; its tail (lower) edge is 2.6 m above the floor while it reads, so the spine's centre is at 5.6 m.
The bookmark is sewn into the head band, runs down the gutter between the page blocks and hangs **2.0 m out of the tail edge**: a
six-link pendulum whose brass tip swings at 0.6 m, knee height, where any wizard can burn it or grip it. To protect it the book does
not turn: it **closes**; the closing page blocks pinch the ribbon in the gutter and reel it up until 0.3 m shows, at 2.3 m.

```
 FRONT (the target's view, reading)      SIDE (reading)               TOP (reading)
   8.6 +----head band-----+              8.6  |\                        cover_l   cover_r
       |  left   |  right |                   | \  cover open 1.35         \    |    /
   7.0 | +-----+ |        |                   |  |  each side              \ spine /
       | |glyph| | floor  |  5.6 spine        |  |                          \  |  /
   4.2 | +-----+ | page   |      centre       |  |                           \ | /
       |         |        |                   |  |                    target  v v v
   2.6 +----tail-+--------+              2.6  |_/  tail edge
                 |  ribbon (2.0 m)                 |  ribbon
   0.6           o  brass tip                0.6   o
   0.0 ===============floor==============    0.0 =====      (the spread faces the target)
```


| part | mass kg | joint | matter (to the core) | sever / break |
| --- | --- | --- | --- | --- |
| **spine** | 100 | the root body (gravity off; spine centre 5.6 m while it reads: section 2 geometry); angular X/Z free only in knockdown; rig: book.yaw, book.pitch | leather over the sewn signatures, a brass spine rod at the core, brass bands | the kill part (P2/P3): solving hits crack it; it never comes off before death; at death it bursts and the signatures fall out |
| **cover_left** | 120 | hinge to the spine: 0 (shut) to 2.7 rad (thrown back); rig: cover | oxblood leather over a solid oak board, brass corners and clasp | a solving-hit target in P2; it breaks off at the hinge in two stages only after death or by blades/earth wear (then no cover_clap) |
| **cover_right** | 120 | hinge to the spine: 0 to 2.7 rad; rig: cover | oxblood leather over a solid oak board, brass corners | as the left cover |
| **pages_left** | 120 | fixed to the left cover (a page block) | a solid block of paper leaves to the core (layered: every voxel layer is a page with printed lines) | craters by hit onto layered page edges; fire chars it layer by layer; never comes off (it is the book) |
| **pages_right** | 120 | fixed to the right cover | as the left block | as the left block |
| **turning_leaf** | 10 | hinge on the spine 0..3.1 rad; rig: leaf (it is the page turn) | a thick leaf (2 voxels) of paper, printed both sides | cut or burnt away in one stage (blades, fire 1 s): the tome cannot turn that leaf and must turn the next (+0.9 s) |
| **bookmark** | 3 | sewn into the head band, it runs down the gutter and hangs 2.0 m out of the tail edge as a chain of 6 pin joints (a real pendulum, no motor): its brass tip at 0.6 m while it reads | woven silk ribbon, crimson-rose, with a brass tip weight | the puzzle part: fire burns it in 1.2 s (step 1); a blade cuts it in one hit (it falls whole and the tome is jammed too); while the book protects only 0.3 m shows, which a fire Burst scorches (40% of a burn) but does not burn through; it regrows from the head band (see phases) |
| **clasps** | 47 | fixed to the covers and spine | solid brass | dent and ring; never come off |

**Never hollow:** never hollow: solid page blocks (every voxel layer a printed page), oak boards under the leather, sewn signatures and a brass rod in the spine; a hit opens onto layered page edges with lines of print, a cover crater onto pale oak

**Wounds:** torn pages flutter out as light paper pieces (capped, sleeping), leather scrapes show oak, fire curls and chars page edges black then grey ash; ink runs where it is wet

**Remains:** the binding bursts: covers fall as two heavy boards, the signatures spill into a drift of loose pages over the floor (light pieces), the ink fading line by line over 3 s; the brass spine rod (the core) lies in the drift; trial: the rod flies to the book

**Rig (creature_rig.gd units).** round 1 gave the covers kp 3000 / kd 260 (torque style: critique 3). In the rig's units a 240 kg cover-and-page block swings at most 3 rad/s, so the clap takes 0.95 s from wide to shut and reads as two oak boards, not paper; the leaf is light and quick.

| joint | part | axis | kp 1/s | kd | max_speed rad/s | accel rad/s^2 | note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **cover** | cover_left | hinge | 8 | 0.2 | 3 | 20 | each cover carries its 120 kg page block: 240 kg about the spine |
| **leaf** | turning_leaf | hinge | 20 | 0.15 | 6 | 60 | 10 kg |
| **book.yaw** | spine | root yaw | 4 | 0.3 | 1.2 | 2 | the hover drive's turn |
| **book.pitch** | spine | root tilt | 5 | 0.3 | 1.6 | 4 | the slam's tilt and the clap's tip |

Anticipation and strike speeds (the cock is always slower than the blow; `test_anticipation_speeds` measures them):

| attack | joint | cock rad | cock mean rad/s | strike rad | strike mean rad/s |
| --- | --- | --- | --- | --- | --- |
| **cover_clap** | cover | 1.25 | 1.8 | 2.6 | 2.75 |
| **leaf_cut** | leaf | 0.6 | 1.2 | 2.5 | 6 |

## 3. Animation set

Keyed poses on the cover, leaf and spine hinges, with procedural secondary motion (page riffle, ribbon pendulum, a slow roll in flight, covers held still). Writing replays the real glyph stroke at human speed on the page. Its knockdown snaps it shut and it tumbles; its getup is falling open in the air.

| state | duration s | driven by | keys (time: pose) | secondary motion and variation |
| --- | --- | --- | --- | --- |
| **idle** | 3 / 6 | keyed open + hover bob (0.15 m, 0.2 Hz) + page riffle noise on the top leaves | 0 s open; 2.5 s reading | the bookmark swings as a real pendulum; loose leaf corners lift in a draught; variation: 1 in 3 idles it flicks a few pages back and forth as if checking a line; 1 in 4 a puff of paper dust from the gutter |
| **glide** | while moving | velocity seek at lift (0.85 m/s): the covers are held still at open, the book drifts with a slow 0.1 rad roll and leans 0.1 into the travel; no wing-beats (round 1's 0.4 Hz cover beats looked like its foldling-crane escorts) | 0 s open | the ribbon trails behind; pages riffle at the edges in the draught |
| **turn** | 0.6 | yaw at 1.2 rad/s, the spine leading; the covers lag 0.1 s | 0 s open; 0.6 s open | the ribbon swings out wide (the turn's tell) |
| **intro** | 3 | keyed: the closed atlas on its lectern lifts, falls open with a thud of dust, riffles to its first page, the ribbon drops out | 0 s shut; 0.8 s shut; 1.4 s clap_wide; 2.2 s leaf_over; 3 s open | the floor-runes in the hall flicker once under it |
| **alert** | 0.4 | keyed reading toward a wizard who draws | 0 s open; 0.4 s reading | a page lifts toward him |
| **write_glyph** | 0.9 | keyed reading; an unseen pen writes the page's glyph on the left page at human drawing speed (the glyph's real stroke, replayed at 1.0x, never faster) | 0 s open; 0.3 s reading; 0.9 s reading | the ink line glows in the school colour as it is written; paper scratch sound |
| **cast** | 0.15 | a real Bolt cast through the spell executor from the page's centre | 0 s reading; 0.15 s open | the written glyph flashes and fades to print; the page kicks back 0.1 rad |
| **floor_page** | 0.8 | keyed: light pours from the right page down to the floor strip, which fills in its school's colour | 0 s open; 0.8 s reading | for earth the bridge rises with the light; for fire the strip glows; for water ripples run along it |
| **turn_page** | 0.92 | keyed: the leaf lifts at the corner (0.5 s, its edge glinting), then sweeps over (0.4 s); its collider cuts what it meets | 0 s open; 0.5 s leaf_lift; 0.92 s leaf_over | a loud riffle; the new page's edge colour shows first |
| **clap_windup** | 0.7 | keyed clap_wide: the covers swing back past open (an exaggerated anticipation), the book sinks 1.2 m and tips toward the target | 0 s open; 0.7 s clap_wide | paper dust breathes out; the shadow of the covers falls on the target |
| **clap** | 0.95 | physics: both cover targets jump to shut; the rig (3 rad/s cap) brings 240 kg per side round in 0.95 s; their colliders meet what is between them | 0 s clap_wide; 0.95 s shut | a thunderous clap; a gust out of the closing gap; follow-through: the covers rebound 0.3 rad open and settle in 0.4 s |
| **page_storm_windup** | 0.6 | a page block riffles loudly and a fan of pages lifts off its edge toward the target | 0 s open; 0.6 s leaf_lift | pages rattle |
| **page_storm** | 0.4 | 8 pages released as real light bodies spinning edge-first | 0 s leaf_lift; 0.4 s open | a flurry |
| **slam_windup** | 0.9 | keyed slam_raise: it rises and tilts until the spine is horizontal 3.2 m over the target, pages up; its spine-line shadow sharpens on the floor | 0 s open; 0.9 s slam_raise | the ribbon hangs straight down over the target |
| **slam** | 0.3 | physics: gravity on, a downward drive: it drops 3 m spine-first (7 m/s at the floor) and splays | 0 s slam_raise; 0.3 s slam_splay | the floor cracks; the page blocks crush 0.3 m under the spine; it lies splayed open 1.5 s (recover from slam_splay) |
| **recover** | 0.6 | keyed back to open | 0 s any (slam_splay after a slam); 0.6 s open | covers settle with a soft overshoot |
| **hurt** | 0.15 / 0.4 | physics impulse at the point through the knockback model (spine dv by the poise lines) + the struck cover's flinch (0.3 rad per m/s of its share) |  | by strength: paper flecks (rock), a cover snapped half shut and pages spilling (stagger), torn pages flying (bigger); by direction: pages fly out away from the hit |
| **stagger** | 0.5 | physics: the covers snap toward shut and spring back; the book sways |  | the glyph being written smears and is lost (the telegraph is lost) |
| **knockdown** | 1.4 | physics: snapped shut and tumbling - gravity on, angular lock released; it drops 1 m turning | 0 s shut | the ribbon whips round it |
| **getup** | 1.2 | it falls open in the air, riffles to its page and rises back to lift | 0 s shut; 0.6 s clap_wide; 1.2 s open | a puff of dust |
| **bookmark_burn** | 1.2 | special: the ribbon burns from the hit point outward (a burn front on the ribbon's voxels), embers fall | 0 s open | the tome thrashes its covers once as the last of the ribbon goes |
| **jammed** | while jammed | special: the leaf tries to turn and catches (turning_leaf 0 -> 0.4 -> 0 at 3 Hz), the spine strains, the covers tremble | 0 s strain | the stuck page's glyph pulses; the leather creaks; the spine's bands show (the target); it writes the stuck glyph at human speed, only the interval shortens |
| **regrow_ribbon** | 1 | special: it tears the burnt stub out and a new ribbon unrolls from the spine's head | 0 s strain; 1 s open | a rip and a silky slither |
| **phase_change** | 1.6 | keyed: unbinding (P2 to P3) - the spine cracks, a whole signature drops out and hangs by threads, the book shudders | 0 s shut; 0.6 s clap_wide; 1.6 s strain | pages pour out and then circle it |
| **death** | 2.5 | physics: hinges go limp; by cause |  | by cause: spine broken (the binding bursts and pages drift down, the ink fading line by line), burned (pages curl and char, ash falls, the covers drop smoking), soaked (it sinks heavily, ink running), cut (covers fall away separately and the page blocks fan open) |
| **protect** | 0.6 | keyed protect_shut: the covers close to 0.35 rad (rig: cover); the closing page blocks pinch the ribbon in the gutter and reel it up until 0.3 m shows | 0 s open; 0.6 s protect_shut | the ribbon is drawn up into the gutter; shut, it cannot write or lay a floor |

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
| **slam_splay** | 2.7 | 2.7 | 0 | 1.57 | 0 |
| **protect_shut** | 0.35 | 0.35 | 0 | 0 | 0 |

**Poise (pushes on it).** a medium bolt rocks it (a cover flinches, pages flutter); a great charged earth bolt staggers it (the glyph smears and is lost); two together, or a great earth bolt while it is heavy, knock it down (snapped shut, tumbling).

| spell | J N s | school k | lever coef | dv m/s | tier | how |
| --- | --- | --- | --- | --- | --- | --- |
| medium fire bolt | 31 | 1.15 | 0.003125 | 0.111 | rock | rock: the cover flinches, page edges char |
| medium earth bolt | 86.9 | 1.45 | 0.003125 | 0.394 | rock | rock: a cover snaps half shut and springs back, pages spill |
| great charged air bolt | 110.4 | 2.5 | 0.003125 | 0.863 | stagger | stagger: it is shoved 1 m and the glyph smears |
| great charged earth bolt | 386.4 | 1.45 | 0.003125 | 1.751 | stagger | stagger: the glyph being written is lost (once per 3 s) |
| two great charged earth bolts in one step | 772.8 | 1.45 | 0.003125 | 3.502 | knockdown | knockdown: snapped shut, it tumbles 1 m |
| large charged Burst 1 m under it | 106.7 | 1.15 | 0.008469 | 1.039 | stagger | stagger: it is thrown up and its pages riffle |

- **Interrupts:** at most one per 3 s (poise recharge); a knockdown at most once per 8 s. a Wall jamming the clap is a stun by its own rule (1 s) and does not count against the 3 s.

**Reaction to every spell (CLAUDE.md "creatures react to every spell").**

- **push:** every spell pushes it on its hover drive by the poise lines (it drifts and settles back) and swings the struck cover; the ribbon swings from every push
- **voxels:** torn pages flutter out as light paper pieces; leather scrapes show pale oak; fire curls and chars page edges black then grey ash; water makes the ink run in streaks; frost stiffens pages white; lightning scorches along the brass bands
- **lodge:** stones, ice shards, metal shards and blades lodge between the pages and in the oak boards and ride with the cover; water soaks in and drips from the tail
- **sever:** the ribbon and the turning leaf come off as section 2 says; covers only at death or by wear
- **flinch:** the struck cover snaps toward shut and springs back (0.3 rad per m/s of its share), pages riffle out away from the hit, the book yaws a little off the hit
- **cry:** a leather creak and a dry paper rattle scaled by the hit, a crack of the spine on heavy hits (CC0 book foley, L1 crisp); never a voice
- **status:** burning: page edges curl and glow, embers fall; soaked: pages bloat and darken, ink streaks; frozen: the turning leaf stiffens white with frost; stunned: sparks crawl the brass; gripped: the ribbon held taut; confused: it riffles to the wrong page; blinded: shadow pools in the gutter; dazzled: the pages flare white; heavy: it sags low
- **interrupt:** by the poise rule: a stagger-tier hit loses the glyph being written once per 3 s; inside that time the hit still pushes, chars, tears pages and draws the creak

## 4. Attacks

Six moves. Its casts are real Bolts through the spell executor; its floors are real ground changes (a raised bridge, lava, a flood); its clap, slam and leaf are real colliders.

| attack | telegraph (what the player reads) | range and area | timing | damage | push tier | counters | cooldown s | draw-then-aim | phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **page_cast** | 0.9 s: an unseen pen writes the page's glyph on the left page (4.2-7.0 m high) at human drawing speed, glowing in the page's school colour (earth, fire or water) | 0-12 m; a medium Bolt of the page's school from the page's centre at the target | active 0.15 s, recover 0.5 s | a real Bolt of the page school through the spell executor at power 0.8 (its own damage, voxel loss and push) | as_spell (a medium Bolt of earth, fire or water at power 0.8) | the counter symbol within the deflect window (air for earth, water for fire, ice for water); Ward; Wall; cover; sidestep | 4.6 | it writes no faster than a human draws, so you can read the glyph and draw its counter while it writes; it cannot turn away while writing (the bookmark's opening) | reading, jammed, unbound |
| **floor_page** | 0.8 s: light pours from the right page to the floor; under the target the page's own glyph carves itself into the floor inside a 6.8 x 2.4 m page-frame whose border writes itself in micro-script first (0.8 s build-up), then the crescendo: earth raises the frame as a bridge while stone spikes heave around it, fire wells lava up through the carved lines, water floods out of them | 0-12 m; a strip 6.8 m long, 2.4 m wide along the lane under the target (earth: the spike field OUTSIDE the bridge, within 8 m of the target only) | active 2.1 s, recover 0.5 s | earth: outside the raised bridge and within 8 m of the target, stone spikes thrust 0.6 m up out of the floor (blunt J 7 from below, at most once per 0.5 s per wizard): a floor effect, so a wizard levitating above 2.1 m is untouched and nothing falls from above; fire: lava - burning ticks every 0.25 s (robe and boots first); water: ankle-deep flood - slowed 60%, soaked 6 s (fire resisted, lightning conducted) | rock (J 7 N s point: dv 0.24 m/s) | levitate above 2.1 m (no page reaches); earth: stand on the bridge, or be more than 8 m from the target; fire: step off the strip; water: wade out (1.35 s); a Wall laid flat over lava is a footbridge | 4.6 | the strip is laid where you stand: drawing while standing still is how you end up in lava; the bridge is also cover | reading, jammed, unbound |
| **leaf_cut** | 0.5 s: the turning leaf lifts at its corner and its edge glints (a line of light along the edge) before it sweeps over | 0-3.5 m; the leaf's edge sweeps a 160 degree arc in front of the book at 1.0-3.0 m height | active 0.45 s, recover 0.4 s | the paper edge at 14 m/s: cut J 9 (capped: paper bends) - it slits cloth first (sleeves, hat), then a shallow cut | rock (J 9 N s point: dv 0.30 m/s) | step back out of 3.5 m; Ward; a fire or blades hit on the lifting leaf tears it (no cut, and the turn is delayed 0.9 s) | 4.6 | a cut on the wand forearm jerks the line (tremor 0.03 for 0.3 s) | reading, unbound |
| **cover_clap** | 0.7 s: the covers swing back past open, the book sinks 1.2 m and tips toward you, paper dust breathes out and the covers' shadow falls on you | 0-3 m; the space between the covers in front of and under the book (3 m, from 0.5 to 4 m height) | active 0.95 s, recover 0.7 s | both covers meet on whoever is between: blunt J 80 (capped, see the contact table), and a gust out of the closing gap (a blast J 14, radius 3.5 m) | knockdown (J 80 N s point: dv 2.70 m/s) | step sideways out of the covers' plane; a Wall between the covers jams them: the Wall breaks and the tome is stunned 1 s (covers open); Ward (half) | 6 | a knockdown cancels any stroke; a wizard standing under it to hit the ribbon is its target | reading, jammed, unbound |
| **page_storm** | 0.6 s: a page block riffles loudly and a fan of pages lifts off its edge toward you | 2-11 m; 8 spinning pages in a 30 degree fan | active 0.4 s, recover 0.6 s | pages are light bodies (0.02 kg at 11 m/s): each slits cloth; a page that hits the wand arm wraps it and the line trembles (0.02 screen) for 2 s | rock (J 2 N s point: dv 0.06 m/s) | sidestep the fan; Wall; fire burns the fan in flight; air scatters it | 5 | the wrapped arm trembles: short glyphs until it falls off | jammed, unbound |
| **spine_slam** | 0.9 s: it rises and tilts until its spine is horizontal 3.2 m above you, pages up; its spine-line shadow sharpens on the floor and the ribbon hangs straight down over your head | 0-4 m; a 2.5 m circle under the spine | active 0.3 s, recover 1.5 s | 640 kg of book lands spine-first: a blast (J 46, radius 2.5 m) and a crater; a wizard directly under the spine takes the crush (blunt J 150, capped); it lies splayed 1.5 s after (covers and spine open to hits) | fly (J 46 N s at the centre, falling off to 0 at 2.5 m: dv 5.43 m/s) | leave the shadow; Ward (half) | 10 | a fly-tier throw cancels the stroke and the charged orb | unbound |

**Aim and lock** (`tracked` locks `lock_s` before release; `committed` fixes the spot at the windup's start):

| attack | aim | lock s | how |
| --- | --- | --- | --- |
| **page_cast** | tracked | 0.35 | the cast's aim follows the target until 0.35 s before the release |
| **floor_page** | committed | 0.8 | the frame is laid where the target stood when the light began to pour |
| **leaf_cut** | self_area | - | an arc in front of the book |
| **cover_clap** | self_area | - | the space between its own covers |
| **page_storm** | tracked | 0.35 | the fan's axis freezes 0.35 s before the pages fly |
| **spine_slam** | committed | 0.9 | the spot is fixed when it begins to tilt; it never targets a wizard on the bridge while the earth page is up |

**Body contacts (the contact rule):**

| attack | rule | M kg | v m/s | e | J N s | tier on the wizard | why |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **leaf_cut** | capped | 10 | 14.4 | - | 9 | rock | the leaf's edge sweeps at 6 rad/s, 2.4 m out (14.4 m/s) Cap: paper bends on contact: the edge slits cloth and skin but cannot deliver a rigid body's momentum, so the push is capped at 9 N s; the cut comes from the edge's speed |
| **cover_clap** | capped | 240 | 3.3 | - | 80 | knockdown | each cover and its page block (240 kg) closes at a mean 2.75 rad/s; the faces meet the wizard 1.2 m from the spine Cap: the page faces are paper and give (restitution 0, a 0.15 s squeeze), and the two covers press from opposite sides so their side pushes cancel: the net push is the book's forward tip, capped at 80 N s; each side's blunt damage is 80 |
| **spine_slam** | capped | 640 | 7 | - | 150 | fly | 640 kg drops 3 m spine-first (7.0 m/s at the floor) Cap: the spine is padded by the page blocks folding under it (they crush 0.3 m), so the crush on a wizard caught directly under it is capped at 150 N s (fly; the model's 8 m/s cap on top); the 46 N s blast is the shock round it |

**Telegraph signatures** (each floor tell distinct; critique 11):

| tell | attack | shape | matter and colour | motion | sound | differs from |
| --- | --- | --- | --- | --- | --- | --- |
| **page_sigil** | floor_page | the page's own glyph carved into the floor in voxel relief inside a 6.8 x 2.4 m page-frame with a micro-script border | earth: stone relief that rises as a bridge, spikes around; fire: lava in the carved lines; water: water brimming in them | 0.8 s build-up (border writes itself, then the glyph carves), crescendo, a scar after | a pen's scratch growing into stone grinding / lava hiss / rushing water | the players' rune sigils (round, per school) and the lecturer's chalk lines |
| **leaf_glint** | leaf_cut | a line of light running along the lifting leaf's edge | paper edge, light | the leaf's corner lifts 0.5 s | a dry paper hiss | the page storm's riffle |
| **clap_shadow** | cover_clap | the two covers' shadows sliding apart on the floor as they swing wide | shadow, paper dust breathed out | the book sinks and tips toward you | leather stretching | the slam's single spine-line shadow |
| **slam_line** | spine_slam | a spine-line shadow sharpening on the floor with the ribbon hanging straight down into it | shadow, the ribbon | it rises and tilts over you | a creak of the binding | the clap's two sliding shadows |
| **page_fan** | page_storm | a fan of pages lifting off a block's edge toward you | paper | a loud riffle, the fan rising | pages rattling | the leaf glint |

## 5. Mechanic, phases and school reactions

**What it disrupts:** where you stand and which school you answer with: each page rewrites the floor under you and casts its own school at you

**How the player beats it:** burn the bookmark (fire on the ribbon) to jam it on one page, then hit a cover or the spine with heavy hits while it struggles; between jams, levitate or move with the floor pages and deflect its page casts with their counters

**Phases.** Reading -> jammed (the ribbon burnt: the covers and spine open to solving hits; it keeps attacking with the stuck page, its interval shorter, its writing still human) -> back to reading with a new ribbon, faster; half the solving hits crack the spine and it becomes unbound.

| phase | enters when | attacks | cadence | what changes |
| --- | --- | --- | --- | --- |
| **reading** | the intro ends | page_cast, floor_page, leaf_cut, cover_clap | one page per interval (4.6 s): write and cast, lay the floor, turn (leaf_cut); clap pre-empts when a wizard is under it | the bookmark hangs and swings at knee height; it closes on it when it reads a fire orb (not while writing) |
| **jammed** | the bookmark burns (or is cut) | page_cast, floor_page, cover_clap, page_storm | the stuck page only, its interval x0.67 (writing time unchanged: the glyph's real duration) | covers and spine exposed while it strains (solving hits count); after jam_s it regrows the ribbon and returns to reading, faster |
| **unbound** | the spine is cracked by half the tier's solving hits (hard: at once from the second jam) | page_cast, floor_page, leaf_cut, cover_clap, page_storm, spine_slam | interval x0.8; three page frames at once side by side (earth: the bridge only), always two safe lanes; no slam on the bridge | a signature hangs out of the binding; pages circle it; it still jams when the ribbon burns |

- **Puzzle (Guy's decision, kept):** DESIGN: 'each page changes the floor (bridge, lava, water) and launches the glyphs written on it; burn the bookmark so it sticks on one page, then hit the cover'. Kept: page floors and page casts, fire on the bookmark jams it, a hit on a cover (or the spine) is the answer; new: jammed it does not stop attacking (today it turns away and stops), it regrows the ribbon
- **Guarded parts:** covers and spine are guarded while it reads (a wrong answer chips 30% of the blow, never below 75%); the bookmark is not guarded (it is the door)
- **Wear (players vs bots):** hits on the page blocks tear pages out; at 40% page cells lost on both blocks it can no longer turn (a permanent jam); a blades hit cuts the ribbon (a jam without fire)
- **solving_hits by tier (trials / easy / normal / hard):** 1 / 2 / 3 / 4
- **Guard (shared rule):** a wrong answer chips 0.3 of the blow, never below 0.75 of the part. covers and spine while it reads; the bookmark and the page blocks are never guarded
- **Wear threshold reachable under the guard:** page cells lost on both blocks (a permanent jam) at 0.4; the page blocks are never guarded, so tearing 40% of their cells meets no floor
- **Enrage:** after the second regrown ribbon (or 240 s): cooldowns x0.8 and each page glyph echoes (it stays lit and fires again 0.6 s later, its lines pulsing brighter: a visible telegraph); the leaf lift keeps its 0.5 s and the writing its human speed
- **End:** the tier's solving hits on covers or spine; never by page damage alone
- **Intro:** the closed atlas lifts off its lectern, falls open with a thud of dust, riffles to its first page, the ribbon drops out (3 s)
- **Defeat:** the last solving hit: the spine bursts, the covers fall as two heavy boards, the pages drift down over the hall and their ink fades line by line
- **Core it drops (proposal for DESIGN "ליבות מהבוסים"; the table there still lists Wrecksmith's mythic cores):** **Atlas Spine** (school: earth). Page floor: a Burst you cast at the floor leaves a 2.4 m wide strip of its school's ground for 2 s (earth: a raised step that is cover; fire: embers that burn; water: slick). The name enters i18n/creatures with the core system (design only here).

| school | state it leaves | what happens | can it kill? |
| --- | --- | --- | --- |
| **fire** | burning | The key: fire on the bookmark burns it in 1.2 s (step 1: the jam). On the pages fire chars edges and burns page by page (a page block burns 0.5% per 0.25 s held); a soaked book (its own water page, or your water) does not burn for 6 s - burn the ribbon before the water page | yes: jams it; a page block burnt to 40% is the wear jam |
| **water** | soaked | Soaks the struck block (no fire 6 s, ink runs: its next page cast is half power); water is the counter of its fire page casts | no |
| **earth** | - | The heavy answer: an earth Bolt on a cover or the spine counts twice as a solving hit while jammed; earth's stone thuds into oak. Air is earth's counter (its earth casts); an earth stone lodges between the pages | yes: the solving hits |
| **air** | - | Air is the counter of its earth page casts; a gust flips its loose pages (the leaf turns early: a turn without a cast) and swings the ribbon toward you (easier to hit) | no |
| **ice** | frozen | Frost stiffens the turning leaf 4 s (it cannot turn: a short jam without fire, but covers are not exposed); ice is the counter of its water casts; frozen lava strip becomes a walkable crust | no |
| **lightning** | stunned | Brass clasps and bands conduct: a lightning hit stuns it 0.8 s (the glyph being written is lost); a wet book 1.5 s | no |
| **telekinesis** | gripped | Grips the ribbon's tip: it holds the ribbon out of the gutter so the book cannot close on it (protect fails) for 1.5 s: fire it now; grips a turning leaf and holds it (no turn, no leaf_cut) | opens step 1 |
| **levitation** | floating | On yourself: above 2.1 m no floor page reaches you (chapter 4's lesson). On the book: lifted 2 m for 4 s (its clap cannot reach the floor) | no |
| **metal** | pulled | The brass spine rod and clasps: a metal spell pulls the book toward the caster 2 m (a lasso) or turns it | no |
| **psychic** | confused | A book of knowledge reads minds back: psychic confuses it 3 s - it writes the wrong page's glyph (the floor and the cast disagree: read the glyph, not the page); the psychic ripple riffles its pages outward from the struck point | no |
| **shadow** | blinded | Shadow pools in its gutter and blinds it 3 s: it cannot read your orbs (no protect: the ribbon hangs open) | opens step 1 |
| **necromancy** | - | Not alive: nothing to raise; a torn page block raised by a necromancer flaps at foes as a page swarm 6 s | no |
| **life** | - | Paper was wood once: life makes its page edges sprout (cosmetic) and heals 5% of a page block: a mistake | no |
| **blood** | - | A blood cut slits leather and pages like a blade, splashes red on the paper and soaks in; it does not bleed | only by wear |
| **arcane** | - | Raw force: full blunt; it counts as a solving hit by momentum like any hit | yes: the solving hits |
| **time** | slowed | A slow zone halves its writing and turning (telegraphs x2); a rewind on the bookmark un-burns it: a mistake | no |
| **gravity** | heavy | Heavy drags it down to 1.5 m for 4 s: covers and spine within reach of every wizard, but its clap reaches the floor | no |
| **space** | - | A portal under it swallows its page cast (it comes out of the exit); a portal's exit at knee height carries a fire spell to the ribbon from any side | opens step 1 |
| **alchemy** | transmuted | Turns a page block to stone (it cannot turn that side: a partial jam, the floor pages of that side stop) or the ribbon to paper (it burns in 0.4 s) | opens step 1 |
| **size** | resized | Shrink makes it a 3 m book for 6 s (strips half as long); grow is a mistake | no |
| **illusion** | - | A decoy wizard draws its next page cast and floor strip (it lays the strip under the decoy) | no |
| **sound** | rattled | A sound wave riffles all its pages (the leaf turns early: no cast this cycle) and shakes its clasps | no |
| **nature** | bound | Roots from the floor reach only the ribbon (they wrap its tip and hold it out of the gutter 1.5 s, like a telekinesis grip); the book's tail is at 2.6 m; nature on the lava strip grows a crust of moss over it (walkable 2 s) | no |
| **light** | dazzled | A flash on the pages dazzles it 1.5 s (the glyph being written is lost) | no |
| **animation** | - | An animated object is a foe: it claps and slams it | no |
| **beasts** | - | A beasts summon fights it (a foldling summon flies at the ribbon); a beasts spell has no grip on a book | no |
| **chaos** | - | A random school at 150%: that school's rule applies | via that school |
| **blades** | - | A blade cuts the ribbon in one hit (a jam without fire), cuts a turning leaf away, slits leather and pages | yes: jams it, and solving hits by momentum |

**Forms:**

| form | what happens |
| --- | --- |
| **bolt** | A fire Bolt on the ribbon burns it (step 1); an earth Bolt on a cover or the spine is the best solving hit; the counter Bolt deflects its page cast. |
| **burst** | A fire Burst under it catches the ribbon (its tip hangs at 0.6 m); while it protects only the 0.3 m tip shows at 2.3 m and a Burst scorches it (40%) without burning it; a Burst on the pages tears many pages out (wear). |
| **beam** | A fire Beam held on the ribbon burns it in 1.2 s even while it swings; it cannot close on a ribbon a Beam is holding lit (the fire keeps it from the gutter); a Beam on a page block burns it (wear). |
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
| **protect** | a charged fire orb read (after read_delay_s) aimed within 1.5 m of the ribbon: it closes on the ribbon (0.6 s) unless writing; shut, it skips the cycle |
| **jammed** | the ribbon is gone: it strains on the stuck page, its interval x0.67 (writing at human speed), adds page_storm; after jam_s it regrows the ribbon |
| **unbound** | the spine cracked: adds spine_slam (never on a wizard on the bridge while an earth page is up); three page frames at once, always two safe lanes |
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

**Boss camera.** the glyph it writes spans 4.2-7.0 m at 6-9 m, the ribbon's tip hangs at 0.6 m and the floor frames lie ahead: a +4 degree pitch keeps all of them and the wizard's hips in frame. Default pitch while it is the target: 4 degrees (duel default -6).

| telegraph anchor | height m | distance from the wizard m | angle from the view's centre (deg; frame +-31, margin 3) |
| --- | --- | --- | --- |
| glyph centre (5.6 m) at 6 m | 5.6 | 6 | 13.7 |
| glyph top (7.0 m) at 6 m | 7 | 6 | 21.1 |
| ribbon tip (0.6 m) at 6 m | 0.6 | 6 | -16.0 |
| tail edge and ribbon root (2.6 m) at 6 m | 2.6 | 6 | -4.0 |
| the floor frame's middle, 3 m ahead (0 m) | 0 | 3 | -26.1 |
| the clap's sunk tail (1.4 m) at 1.5 m | 1.4 | 1.5 | -17.8 |
| the slam's raised spine (3.2 m) at 1 m | 3.2 | 1 | 3.8 |

**Pacing.** normal: three jams (burn, three solving hits while jammed, 12 s regrow between) inside 140-220 s; enrage at 240 s lies past it. test_open_tome_pacing runs 20 seeded bot fights per tier. Target fight length (s): trials 60 / 120; easy 90 / 160; normal 140 / 220; hard 200 / 320.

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

| cue | anticipation | release | impact | dissipation | layers (matter) |
| --- | --- | --- | --- | --- | --- |
| **glyph_write** | an unseen pen writes the glyph on the left page in the school colour at human speed, ink glowing as it lands, 2.8 m tall (136 px at 12 m) | the written glyph flashes and the Bolt leaves the page's centre | the page kicks back 0.1 rad, a puff of paper dust | the glyph fades to print | glowing ink line; the page's printed lines under it; paper dust; school light |
| **page_sigil** | light pours from the right page to the floor; a page-frame border writes itself in micro-script around a 6.8 x 2.4 m strip, then the page's glyph carves itself into the floor in voxel relief (0.8 s, carved lines glowing in the school colour) | crescendo: earth - the frame rises 0.5 m as a bridge and stone spikes heave up around it in a ripple; fire - lava wells up through the carved lines and spreads; water - water floods out of the lines over the strip | spikes strike feet from below / lava ignites boots and robe hems / water slows and soaks | for 6 s the carved glyph stays as a scar: cooled stone, a crust of black lava, a wet stain drying from the edges | micro-script border; carved voxel relief; school matter (stone, lava, water); school light in the lines; a scar |
| **next_page** | on hard, the next page's edge colour peeks out 1 s before the turn | - | - | - | page edge; school colour; the riffle |
| **leaf_glint** | the leaf's corner lifts 0.5 s and a line of light runs along its edge | the leaf sweeps over | cloth slits, paper flecks | the leaf settles on the far block | paper leaf; edge light; paper flecks |
| **ribbon_burn** | - | fire catches the ribbon | a burn front runs along it, embers fall, smoke curls | a charred stub; ash on the floor | silk ribbon; burn front; embers; smoke |
| **protect** | it begins to close | the page blocks pinch the ribbon and reel it into the gutter | - | a 0.3 m tip shows at 2.3 m | covers; page blocks; the ribbon |
| **jammed** | the stuck leaf catches and trembles (3 Hz) | - | - | - | the stuck leaf; brass bands glinting (the target); straining leather |
| **slam** | its spine-line shadow sharpens as it tilts, the ribbon hanging into it | it drops spine-first | a crater, a burst of loose pages, real rubble | it lies splayed, pages fluttering down | shadow; falling book; rubble; loose pages |
| **hit_reaction** | - | the struck cover snaps half shut and back | pages riffle out away from the hit, torn pages fly, leather scrapes to oak | torn pages drift down and sleep | leather and oak; page layers; torn pages |

## 9. Tests and shots

| suite | test | what it measures (pass condition) |
| --- | --- | --- |
| tests/data/test_bestiary_bosses_a.gd (pure) | `test_files_and_numbers` | parses, no bare numbers, 28 schools and 8 forms, telegraphs >= 0.3 s on all tiers, push tiers recomputed from J, parts add up to the mass, palette Delta E >= 10; round 2: aim lock on every aimed attack, enrage never shortens a telegraph, rig kp in rig units, contact caps, wear reachable under the guard, poise lines by the tier, glow entries >= 20, framing, signatures unique |
| test_open_tome (gate, to build) | `test_page_cycle_and_strip` | normal: pages come earth, fire, water; each frame is 6.8 x 2.4 m under the target and lasts 2.1 s; the earth spike field reaches 8 m from the target; a wizard above 2.1 m is untouched |
| test_open_tome | `test_glyph_written_at_human_speed` | the page glyph's writing takes >= the glyph's drawn duration at 1.0x and the cast is a CastEvent of the page school; also jammed and enraged (only the interval and the echo change) |
| test_open_tome | `test_ribbon_burn_jams` | a fire Bolt on the ribbon burns it in 1.2 s +-0.1 and the next 12 s cast only the stuck page; it keeps attacking (at least 3 attacks while jammed) |
| test_open_tome | `test_protect_fold` | a charged fire orb aimed at the ribbon makes it close after read_delay_s + 0.6 s: the ribbon's tip rises to 2.3 m; while writing it does not close; a telekinesis grip on the ribbon stops the fold |
| test_open_tome | `test_clap_wall_stun` | the covers' colliders meet a wizard between them (knockdown tier); with a Wall between them the Wall breaks and the tome is stunned 1 s |
| test_open_tome | `test_solving_hits` | normal: three hits of J >= 20 on a cover or the spine while jammed end the fight (earth counts twice); the same hits while reading only chip (guarded) |
| test_open_tome | `test_deterministic` | two runs with the same seed give the same page order (hard), strips and targets |
| test_open_tome | `test_enrage_echo` | enraged, the leaf lift is still 0.5 s (0.45 on hard) and a second cast of the glyph follows the first by 0.6 s with its lines pulsing |
| test_open_tome | `test_unbound_safe_lanes` | in unbound at least two lanes stay free of damage (the bridge and the open floor) and spine_slam never targets a wizard on the bridge while an earth page is up |
| test_open_tome | `test_anticipation_speeds` | the covers' cock turns slower than their clap and never past 3 rad/s; the clap takes 0.9-1.0 s |
| test_open_tome | `test_poise` | a medium bolt never interrupts the writing; a great charged earth bolt does; a second within 3 s does not |
| test_open_tome | `test_reacts_to_every_school` | each of the 28 schools' Bolts on a cover produces within 0.1 s a push, voxel loss, a cover flinch, a creak and its status visual |
| test_open_tome | `test_framing` | every camera anchor of section 6 projects inside the frame (3 degree margin) at the listed distances |
| test_open_tome | `test_open_tome_pacing` | 20 seeded bot fights per tier: the median length is inside pacing.target_s |
| test_open_tome | `test_lookdev_de_rendered` | on a rendered frame (bloom on) the pages keep Delta E >= 20 from the Ward |

| shot | what it must show |
| --- | --- |
| tome_intro_12m | from 12 m: the atlas falls open, riffles, the ribbon drops |
| tome_write_cast | the glyph written on the page at human speed in fire's colour, then the fire Bolt, then a water deflect |
| tome_floor_pages | the three floor sigils from 12 m and top-down: the border writing itself, the glyph carving, the crescendo (the bridge and spikes, lava welling through the lines, water flooding out), the scar; a levitating wizard above |
| tome_ribbon_burn | a fire orb read: the book closing on the ribbon; telekinesis holding the ribbon out; a fire Bolt, the burn front, the jam |
| tome_clap_wall | a Wall between the covers: the clap breaks it and the book is stunned |
| tome_death | the last earth Bolt on the spine: the binding bursts and the pages drift down, ink fading |
| tome_telegraphs_12m | every attack's telegraph from the real 12 m duel camera at the AI's spacing, in colour, greyscale and the three colour-blind modes |
| tome_hit_reactions | fire, water, earth, ice and lightning Bolts on a cover: the push, the cover's flinch, torn pages, lodged stone, status |

## 10. Build delta from beasts/chapter1

- Today (boss_ai.gd 473-545, 108-109, 163-164): writes the page glyph and fires the page school; floor strips 6.8 x 2.4 m for 2.1 s (earth: standing outside costs a strike; fire: inside costs a strike; water: slow); fire on the bookmark turns it away and it **stops attacking**; then one hit on a cover or the spine kills.
- Kept: the page schools and floor numbers, the bookmark-then-cover answer.
- New: jammed it keeps attacking (faster, the stuck page) and regrows the ribbon; solving hits by tier; the protect turn (it reads fire orbs like a human, cannot turn while writing); leaf_cut, cover_clap (Wall jam), page_storm, spine_slam; the earth page's stone rain is real stones; the ribbon is a physical pendulum; knockdown tumble.
- Mass 200 -> 640 kg. Palette off the Ward, blood, fire, alchemy and time.
- Round 2: geometry per state (tail edge 2.6 m, ribbon tip 0.6 m), protect by closing on the ribbon, earth page as a floor spike field within 8 m, two safe lanes in unbound, enrage echo instead of skipping the lift, writing at the glyph's real speed, rig-unit covers (0.95 s clap), contact caps, slam_splay, poise, reactions, camera, pacing, carved floor sigils.

## 11. Round 2: answers to the critique of 0ffb091

Each finding of the adversarial critique that touches this boss, and what changed (or why not).

| # | finding | answer |
| --- | --- | --- |
| 3 | cover kp 3000 / kd 260 in a velocity rig | rig units: covers kp 8, max 3 rad/s, accel 20 (the clap takes 0.95 s), leaf 6 rad/s; anticipation speeds listed and tested |
| 4 | page_storm has no lock | every aimed attack has an aim kind; page_storm and page_cast lock 0.35 s; floor_page and spine_slam are committed |
| 5 | spine slam contact; no splayed pose | crush (150, capped: the page blocks give) separate from the 46 N s blast; the clap and leaf contacts are capped with reasons; slam_splay pose added and the slam ends on it |
| 6 | enrage skips the leaf lift; jammed writes faster; write time fixed; double cast untelegraphed | enrage shortens cooldowns only; jammed changes the interval only; writing = max(0.9 s, the glyph's real drawn duration); the second cast is a 0.6 s pulsing echo |
| 7 | geometry undefined; 'turn away' cannot hide a pendulum; earth page stones vs levitators; unbound funnels everyone onto the bridge | a geometry table and front/side/top diagram per state; protect = the book closes on the ribbon (pinched into the gutter); the earth page is a floor effect (spikes from below, 8 m reach); unbound leaves two safe lanes and the slam never targets the bridge |
| 9 | the atlas's floor pages must be the showcase | the floor page is a carved, layered page sigil: micro-script border, the glyph in voxel relief, a 0.8 s build-up, a crescendo per school and a scar |
| 10 | the glyph at about 6 m may be above the frame | boss camera pitch +4; the glyph's top at 7.0 m from 6 m is 21 degrees up, inside the frame |
| 13 | page 13.9 from the Ward | page #c8ac80 (25.5); pages are in the glow list (>= 20) and tested on a rendered frame |
| 14 | no poise | poise lines (tiers now [0.8, 2.0, 4.0] with the school factor counted): medium bolt rock, great earth bolt stagger; 3 s interrupt cooldown |
| 19 | every spell is physical | school texts say what each does to leather and paper (psychic riffles the pages, blood splashes and soaks, earth lodges between pages) |
| 20 | no pacing | target lengths per tier (normal 140-220 s, enrage at 240 s after it) and a seeded bot test |
| L | glide wing-beats like its crane escorts; the clap has no rebound; i18n | the glide holds the covers still and rolls; the clap rebounds 0.3 rad; 'Atlas Spine' ships with its 16 translations in the core system's change |
