# Getting up like a person: the plan (second version, after the animator's refusal)

Picture: `out/getup/drawing.png`. Row 1 is the game as it is, one run, untouched. Rows 2 to 4 are our own wizard in the real
engine and the real greenhouse, his parts set by hand by a throwaway probe. **They are poses, not physics. Nothing of this has moved
yet.** What is measured in them is where things touch and how far they must travel, not that the motors can do it.

## What was refused, and what it is now

| refused | now |
|---|---|
| hands hover 9 cm, the arms were asked for 0.72 m and give 0.63 | every hand, elbow, knee and foot is solved to its point by the real bone lengths: 0.00 m off in all 18 poses. The wrist itself was set 5 cm too high before; the palm now lies on the tiles |
| planted boot cut off from the leg | a boot shaft and a trouser shin are DRAWN under the hem, as the bare forearm is under the sleeve (new, see "Drawing") |
| planted foot slides 24 and 30 cm | one fixed point on the floor: face 0.30 to 0.87 s, back 0.24 to 0.87 s, broken leg 0.22 to 0.66 s (it only rocks on its heel there: 3 cm at the ankle). The hips travel over it |
| broken leg held out behind and kicked out in front, which no motor does | it hangs and drags behind him all the way. No motor is asked for it |
| broken leg carries at 1.3 s, hand misses the thigh | good sole alone; the hand lies on the bad thigh |
| knees in the floor | the kneeling knee joint is 8 cm over the floor (flesh and cloth under it), and no knee is lower in any pose |

## What is there now (measured, greenhouse, one push of 340 from behind, healthy man)

| | |
|---|---|
| lies before he begins | 1.46 s after the push |
| rise alone, nobody helps (`rise_t` over 1.5 s) | 1.50 s until "stand" |
| rise after a throw (`help_t`: PartyRise, PartySmash, map_things: twice as fast) | 0.87 s until "stand" |
| hands on the floor during the rise | never: 0.17 to 0.23 m over it at 0 s, 0.39 to 0.41 m at 0.25 s, 0.6 m at 0.5 s |
| soles | 0.35 m up at 0 s, on the floor only from 0.54 s (far one 0.62 s) |
| knees | up to 8 cm INSIDE the floor from 0.1 to 0.35 s: they carry nothing, the spring under the trunk does |
| trunk | still level at 0.33 s (up 0.13) while its middle is already 0.43 m high: this is the floating |

Why: `_ground_ride` lifts the trunk by a spring from the first step (its height starts at 0.55 of standing), the turn of the trunk
(`rise_q0` to upright, `e1`) comes after it, the legs are held folded at a fixed 0.75 / 1.6 rad whatever the floor is, and the
arms are in the wand guard. Height first, limbs never.

## The idea in one line

The limbs are placed first and stay where they were placed; the trunk follows them: in every moment his hips and shoulders are only
as high as the limb on the floor reaches.

## The poses (seconds for the 0.87 s rise after a throw; the lone 1.5 s rise uses the same shares of `rise_t`)

The upright time is not changed: `rise_t` stays the one clock, the piece only reads it. L and R: his free hand is the left one,
the wand is in the right.

### From his face
| s | what he does | what carries him |
|---|---|---|
| 0.12 | left palm and the wand fist come under the chest, elbows back, head up, chest off the floor; the left knee is already drawn out to the side | left palm, right fist, belly and right thigh |
| 0.30 | arms straight, right knee under the hip, **left foot set down in its final place** behind the hands | palm, fist, right knee, left sole |
| 0.48 | trunk comes up; the left palm goes onto the left knee, arm nearly straight, shoulder over it | right knee, left sole |
| 0.67 | he pushes on that knee, hips rise, the back heel lifts | left sole, right toes |
| 0.87 | the right foot lands one step too far ahead and to the side, flat; trunk leans after it, arms out. **He can act from here** | both soles |
| to 1.3 | the left fingers take the brim and set the hat straight. HatGesture does this already; it is only asked for, any input ends it | both soles |

### From his back (fewer poses than before: roll, all fours with the foot planted, hand on knee)
| s | what he does | what carries him |
|---|---|---|
| 0.0 | lies, toes up | back |
| 0.24 | rolls over his left elbow, forearm flat along the floor, **right foot set down in its final place** | left elbow and forearm, left knee, right sole |
| 0.46 | straightens the left arm (its palm has not moved), wand fist down, left knee under him | palm, fist, left knee, right sole |
| 0.66 | fist on the right knee, pushes, hips rise | right sole, left toes |
| 0.87 | upright, turned half back to his own view over the same right foot, left foot lands beside it, arms out. **He can act from here** | both soles |
| to 1.2 | free hand on the small of his back, leaning back over it (only without a hat and while he presses nothing) | both soles |

With the wand in the hand he leans on his fist, not on a palm: the fingers stay round the wand, which lies along the floor.

Side of the roll: away from a wall or a thing if there is one within 0.6 m, else the side he already leans to, else a hash of his
seat and the number of his falls (never a random number: host and guest must agree, a replay too).

### A broken leg (left broken, right good)
| s | what he does | what carries him |
|---|---|---|
| 0.0 | on his face; from the back he rolls toward the GOOD leg first | belly |
| 0.22 | both hands down, good foot under him, the seat is the highest thing; the bad leg hangs from the hip and drags its toe | palm, fist, good sole |
| 0.42 | he climbs his own good leg with his hands: one on the knee, one on the thigh | good sole |
| 0.66 | too much push: past upright and over backward (28 degrees), on his heel, one arm flung ahead, one behind. The bad leg still hangs and drags | good heel (his weight is 15 cm behind it: he is falling) |
| 0.87 | one hop back, 0.27 m, lands on his toes under himself, leaning to the good side. **He can act from here**, the limp (BrokenLeg) takes over | good toes |
| to 1.3 | the heel comes down, hand on the bad thigh, wand arm out for balance | good sole alone |

The hop is the one moment in which nothing touches the floor: at most 0.08 s between 0.66 and 0.87. If that is not wanted, he turns on
the heel instead; the poses stay.

**The bad leg gets nothing.** `leg_broken` keeps its motor at 0.03 as today, and no pose here needs more: the pictures show it
where it would hang or drag. What it really does (swing at the hop, catch on a board) is physics and comes as it comes.

A wizard with a leg OFF does not get up at all today (`legs_drop` in `can_stand`). That stays: no pose for it. The brief asks for
one; it would be a change of the rules, so it is the lead's or Guy's to decide.

### Others (not drawn)
* **Sitting against a thing** (trunk more than 45 degrees up, something solid within 0.45 m behind or beside him): the near hand
  goes flat on that thing at hip to chest height, the other on the floor, both feet drawn in, he slides up along it. Carried by
  seat, then soles and the hand. If the thing moves or breaks under the hand: the floor way from there.
* **One arm gone or broken:** the other palm goes under the breastbone, not under its own shoulder, and the head is the third foot
  for a moment (forehead on the floor at 0.2 s, seat up); then the good hand on the good side's knee. With no arms: forehead,
  knees, then sits back on his heels and stands with a rock forward.
* **A limb that is broken or missing is never asked**: each one is asked by function (`arm_broken`, `leg_broken`, severed, hanging,
  stone), at every step, so that an arm lost in the middle changes the way at once.
* **Kneeling** (`kneeling`, KNEEL_AT 0.64): keeps its own way, not touched.

## How fast that is

Straight-line averages from pose to pose, out of `poses.json`. With a soft start and end the peak is about 1.5 to 1.9 times as high,
and a path round the body is longer. These are demands, not results.

| | trunk, degrees/s | fastest foot, m/s | fastest hand, m/s |
|---|---|---|---|
| face | 43, 246, 61, 214 | 4.2 (0.12 to 0.30), 4.3 (the last step) | 5.0 (arm thrown out at 0.87) |
| back | 378, 373, 185, 380 | 3.6 (foot set down), 4.8 (the last step) | 4.5 in the roll; 6.8 (wand arm thrown up at 0.87) |
| broken leg | 68, 199, 401, 244 | 4.5 (good foot drawn under) | 5.1 (arm flung behind at 0.66) |

Before, they were up to 540 degrees/s and 6.8 m/s for a foot on which he then had to stand. The arms thrown out at the end carry nothing: they may come late.
Still hard: the turn of the trunk in the back way, and the turn from bent to backward on one leg. Against it stands that the legs begin a rise at 0.12 of their
strength today (`0.12 + 0.88 * e1`); the piece must give the leg it asks full strength from the first step.

**Who yields when a limb is late: the trunk waits, the time does not.** The old plan promised both, which cannot be.
1. A hand or foot more than 4 cm from its point: the trunk stays at the height the limbs that ARE down can carry.
2. It may wait 0.08 s in all in one rise. The time lost is taken from the poses after it, never added to the rise.
3. Used up: the late limb is dropped (the other hand or the knee has the weight), the next pose begins. He may look clumsy, he does not take longer.
4. Never skipped, however late it is: the foot set down before the hips rise. If that foot is not down at 0.55 of the rise, he goes by the knee (both knees, then up).

## Which joint does what, and where it goes

New file `scripts/fighter/get_up.gd` (RefCounted, one per wizard, beside `air`), numbers in `data/tuning.json` "air.get_up".
Only for who has an AirBody (wizards: players, bots, rivals). Creatures, beasts and the old gladiator modes have `air == null` and
keep the old rise to the last digit; the academy's people are asked the same question, not by name.

| question | answered by | line in fighter.gd today |
|---|---|---|
| start | `begin()`: reads which way he lies, what limbs work, what is beside him, casts a ray for each planned hand, knee and foot, **keeps those points until the limb leaves them** | where `state = "rising"` is set (4931) |
| trunk turn | `trunk(r)`: pose to pose, in place of `rise_q0` slerp | 5381 |
| hips' height | `hips(r)`: solved from the limbs that are down (wrist to shoulder 0.63 m, knee to hip 0.44, ankle to knee 0.365), as `desired` | `_ground_ride` 4340 AND `_ground_ride_native` |
| legs | `leg(side)`: [thigh, bend, strength], same shape as `AirBody.leg`, two-bone aim to the kept point; the kneeling leg aims at its KNEE | 5500 (strength), 5513 and the fixed fold at 5590 |
| arms | `drive_arm(side)`: same shape as `AirBody.drive_arm`, same motors, `_bones` shared | 5628 |
| head | looks at the floor before the hands, then up at the rival | 5419 |
| after standing | 0.3 s stagger as a lean only (`trunk`), no push, ends at the first input | 5380 |

That is eight calls, about 14 lines in `fighter.gd`. The C++ ride gets the height as a number it already takes (`_ride_k`), so no
new build of the library; `test_native` must stay equal for everybody who is not a wizard getting up.

## Drawing (host and guest alike), in `wizard_look.gd`
* **NEW: what is under the hem.** The body's own voxels of boot shaft and shin are not drawn where the robe covers them, so a hem drawn
  up opens onto nothing. As `sleeves_back` makes the bare forearm, `hem_up` makes a boot shaft (ankle to 10 cm over it) and a trouser shin up to
  the knee: two tapered capsules per leg, his boot's and his trousers' colour, seen only while the hem is up. Hidden for a shin that is
  severed, missing, broken or opened by a wound: there the real flesh is drawn. In the drawing this is what stands between boot and hem.
* NEW the hem slides up the shin by the same shader numbers as the sleeve (`joint_at` under 0 on the shin; share 0.35, and 0.62 on the
  planted leg). It shares `joint_at` with AirBody's wind: one of them at a time.
* the hand lies flat: bent at the wrist to the floor, as `palm_down` does on his head. The wrist is 2 cm over the floor, the fist 4.5;
* the sleeve slides up a leaning arm (`sleeves_back`; today it can do one arm at a time: it must do both). No empty mouths: a hand before each;
* the foot is turned at the ankle while he kneels (toes tucked) and lies (toes back): `foot_at` / `foot_turn` exist.

A guest gets the parts and the state, not the plan: hand, hem and foot are worked out from where the part is (near the floor,
leaning), so nothing new goes over the wire except the second sleeve.

## Who else has a say, and must give way in order
1. `PartyRise._creep` holds `rise_t` under 0.25 while he is under a bench: he crawls on his elbows (pose 0.12), good.
2. `PartyRise._straighten`, `PartySmash.up`, `map_things._in_time/_right`, `BrokenLeg.steady`, `AirBody.work_loose` all turn the
   trunk upright by force near the end. They would tear the hands off. Rule: they act only after 0.75 of the rise, or when the time is up.
3. `AirBody._landing "hands"` already ends on hands and knees (`_kneel`): get_up starts from there, at pose 0.30, without a jump back.
4. `AirBody._rise` lets his arms pass his own body: stays. His hands must still meet the floor: arms keep LAYER_WORLD.

## Nobody in "rising" for more than 1.5 s (given to this piece by the lead at 03:00)
Seen by others: 3, 13 and 26 s, and 8.78 s without control. **NOT traced.** Everything below is a guess from reading until these are played:
greenhouse, 4 seats, rank 4, seed 8208, seat 0; cactus seed 771177 throw 10; ice room of 4. Suspects:
* `RISE_STALL * 3` then `fall(0.4)` and all anew: 1.5 + 3.0 + 0.4 s a round, for as long as the thing lies on him;
* `injury` stretches the rise: at injury 1 it is 3.0 s, not 1.5 (no limit anywhere);
* only PartyRise, PartySmash and map_things know a time limit; who falls by himself, by a creature or a plain push has none.

What is fixed already: he must not pop up THROUGH a bench. So the mend is to get out first: the piece keeps its own clock since `begin()`; at 0.9 s over and
not up it looks for a free place a step away and goes there on hands and knees (as `_creep` does today for thrown men). Loose things on him are pushed
off or pass him; fixed ones never do. Only a place where he fits upright lets him stand. If there is none within reach he stays on hands and
knees and may crawl, which is control, not "rising". **Open question:** a badly hurt man rises slower than 1.5 s today on purpose. I would keep that
and cut only what is stuck.

## What may break, and how it is measured
* **Shots at a rising man.** The middle of his trunk, now (one run from the face) against the drawn face row: 0.28 against 0.33 m at 0.12 s, 0.40 against 0.57 at
  0.30 s, 0.55 against 0.78 at 0.48 s, 0.84 against 0.88 at 0.67 s. So he is up to 0.23 m HIGHER in the middle of the rise, and his legs are under
  him, not behind. A shot at chest height meets him a little sooner, one along the floor meets a hand or a shin. (Poses only, not played.)
  Measure: 200 rises, rays from 6 directions at chest height and aimed at his middle, share that hit, old against new, at ten
  moments. Hits within 5 points, the time until he can act within one step. Ranked uses the same rise: no exception by mode,
  but the numbers go to the lead before the join.
* **The time.** Lone rise 1.50 s, helped rise 0.87 s: the same to within 0.05 s; 35 throws on seven maps, longest time without
  control not over 3.4 s.
* **Strength of the arms.** An arm that truly carries half of him needs more than the guard gives it. The spring under the trunk
  stays as the muscle; the hands are held to their points by the motors.
* **Balance.** In the face way at 0.67 s his weight is about 10 cm beside the line between his feet: he is falling into the last step. That is wanted, and it needs that step to land.
* **Steps and wreckage:** hands on uneven ground get their own ray; no floor within reach means the knee or the other hand takes it.
* **Pushed while rising:** `fall()` ends the piece in the same step; points and exceptions are dropped; test from every pose.
* **Giants and dwarfs** (growing wizard): every length times `S`; the shares stay. That branch changes lines near 4340, 4415, 5089,
  5507 and 5577 of fighter.gd: the join will touch both, small.
* **Same duel, same result:** choices by seat and count, no frame time, no random numbers; the existing host and guest suites.
* **Cost:** at most 6 rays once per rise, nothing per step beyond what the legs and arms cost today; four small meshes per wizard, hidden when he stands.

## Seen while drawing, not mended
* `BrokenLeg.rip` tears the robe over BOTH legs (`break_robe.wide` 1.7), so one cannot tell which is broken. In the drawing it is torn on the bad side only (1.3) and a little higher. One number and one line.
* The bone end is the brightest spot in any picture. In the drawing it is as dark as old blood. In the game: the same for `bone_out` of a shin.
* Bent deep at the hips, the robe's skirt breaks away from the trunk at the belt: the belt is cut off behind, and the skirt stands like a board over his seat (face 0.30 s,
  back 0.46 s). It is so today in every crouch; here it is seen. Not solved in the drawing; worth a look at the cloth between trunk and thigh, after the motion works.

## Order of building
1. The stuck cases played and named, before anything else.
2. **The back way and the broken-leg way at 0.87 s with the real motors, rough and ugly**, because they are the tightest: the lag of each hand and foot at
   each pose written down (cm and s). If a hand or foot that carries is later than 0.08 s, poses are taken out of the way, not time added. Only then the rest.
3. From his face. Film of all three, looked at on mute.
4. Under the hem, hands flat, sleeves. 5. Arm missing, sitting against a thing. 6. The numbers above, and one film of twelve rises.

## Where the drawing came from
For the builder, in `getup_tmp/` beside `out/`: `poses.py` (the poses and their fixed points), `body.py` (bone lengths and the solver: it puts
every contact in its place and says when one cannot be reached), `poses.json`, `getup_draw.gd` (the probe), `run2.sh`. Nothing of it is in the repository.
The probe draws the hem up, the shafts and shins, the sleeves back, the hands flat, the one-sided tear and the dark bone: the game does none of these
yet while a man gets up. His weight is a rough sum (trunk 55 %, head 8 %, legs 30 %, arms 7 %).
