# Knockback: every hit pushes, blasts throw

Guy's order (CLAUDE.md, "EVERY HIT KNOCKS THE VICTIM BACK"; his words: "פגיעות בשחקן אמורות לגרום להדף בנפגע. תלוי בעוצמת הקסם,
ובפיצוץ"). A spell that hits a wizard pushes his body physically: real impulses on the ragdoll parts of Wrecksmith's Fighter,
never a teleport, never a canned animation. This file is the model, the numbers (every one in data/tuning.json `knockback.*`,
`impl: true`, with its DESIGN section), the plan (sections 1-7, written before the build) and what was built and measured
(section 8: where the build differs from the plan, section 8 wins). Behaviour lives in scripts/spells/knockback.gd (the bodies)
and scripts/spells/knockback_model.gd (the numbers) with the smallest hooks in the hit path; nothing in Fighter.apply_hit.

DESIGN sources: the element table ("כל אלמנט הוא תכונה פיזיקלית": water "קהה חלש + הדף", air "הדף, ומעט חתך"), "הסדר קובע" (fire
then air = "כדור אש שמתפוצץ לגל הדף"), the movement parameters (size, speed, charge x1..x2.5, "Perfect cast"), "עמידה" ("Burst
מתחתיך מקפיץ אותך"), "הגנה והתחמקות" (Ward: "הדחיפה הפיזיקלית עוברת בחצי"; jump: "Bolt שפוגע בך באוויר מעיף אותך רחוק יותר"),
"סיכוני איזון" ("נעילת יריב": 2 s immunity to control), "החלטות על פיזיקה והרס" (everything breaks), "גוף מווקסלים" (fall and rise).

## 1. Today (main, measured)

Probe: `tests/knockback_audit.gd` (not in the gate): `$G --headless --fixed-fps 120 --path . -- --probe knockback_audit`
(`CASES=prefix,...` for a subset). One courtyard, one fresh wizard per case at spawn B, settled 1 s, one HitEvent built by hand
(as the P3-1 suites do) through the real path (HitQueue.push / push_area -> SpellHits.apply -> Fighter.apply_hit), followed 3 s at
120 Hz. Momenta are the grammar's (Grammar.compose: matter x v0 x power, a standing cast x1.15). The wizard weighs **59.3 kg**.
Hit from -x toward +x at chest height; d = horizontal travel of his trunk; feet = of the shins' midpoint; "dv(mom)" = momentum / mass,
what real momentum conservation alone would give.

| case | J (N s) | dv(mom) | trunk peak m/s (h / up) | d at 0.25 / 1 / 3 s (m) | feet (m) | turn | stagger | states |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small fire bolt (S, medium stroke) | 12.6 | 0.21 | 0.21 / 0 | 0 / 0 / 0 | 0 | 0 | 0.14 | stands |
| medium fire bolt (M, fast) | 31.0 | 0.52 | 0.51 / 0 | 0.01 / 0 / 0 | 0 | 0 | 0.35 | stands |
| great charged fire bolt (L, fast, x2.5) | 138.0 | 2.33 | 1.49 / 0.97 | 0.18 / 0.77 / 0.51 | 0.72 | 41 | 1.00 | down at 0.01 s, rising 1.52 s |
| great charged earth bolt | 386.4 | 6.52 | 1.45 / 1.06 | 0.18 / 0.68 / 0.57 | 0.64 | 40 | 1.00 | the same as fire |
| medium air bolt | 24.8 | 0.42 | 0.41 / 0 | 0 / 0 / 0 | 0 | 0 | 0.28 | stands |
| medium fire bolt on the right shoulder | 31.0 | 0.52 | 0.51 / 0 | 0 / 0 / 0 | 0.01 | 4 | 0.25 | stands, does not turn |
| medium fire bolt, in a jump | 31.0 | 0.52 | 1.17 / 3.26* | 0.25 / 0.59 / 0.60 | 0.51 | 3 | 0.35 | lands on his feet |
| great charged fire bolt, in a jump | 138.0 | 2.33 | 2.71 / 3.24* | 0.31 / 1.14 / 1.25 | 1.24 | 179 | 1.00 | down, rising 1.52 s |
| Burst M (24 N s, r 2.4 m) at 0.5 m | 24.0 | 0.40 | 0.62 / 0.44 | 0 / 0.02 / 0.01 | 0.01 | 4 | 1.00 | stands |
| Burst M at 1.5 m | 24.0 | 0.40 | 0.18 / 0.43 | 0 / 0 / 0 | 0 | 1 | 0.43 | stands |
| Burst M at 3.0 m (outside r) | 24.0 | - | 0 | 0 | 0 | 0 | 0 | untouched |
| Burst L charged (106.7 N s, r 4.43 m) at 0.5 m | 106.7 | 1.80 | 1.55 / 0.08 | 0.12 / 0.61 / 0.62 | 0.16 | 166 | 1.00 | down, dead at 0.91 s |
| Burst L charged at 1.5 m | 106.7 | 1.80 | 1.33 / 0.11 | 0.13 / 0.49 / 0.98 | 0.27 | 166 | 1.00 | down (stays: 350 hp of harm) |
| Burst L charged at 3.0 m | 106.7 | 1.80 | 0.50 / 0.59 | 0 / 0 / 0.01 | 0.01 | 5 | 1.00 | stands |
| Burst M at 0.5 m, in a jump | 24.0 | 0.40 | 0.91 / 3.27* | 0.20 / 0.46 / 0.47 | 0.42 | 2 | 1.00 | lands on his feet |

(* the jump's own 4.3 m/s.) Burst powers are the thunder pot's 24 N s (Throwables.blast's default) and that scaled by the large
size (3.2 / 1.8) and full charge (x2.5): the Burst executor (P3-2) is not on main and will set its own momentum.

What this says:
- **No spell pushes him except by accident.** The only push in the path is Wrecksmith's weapon-blow nudge in apply_hit
  (fighter.gd ~10119: once per 0.3 s, `min(32, 0.8 J') x MS x S` N s on the trunk, horizontal, J' = 0.8 J), held by his
  standing balance: a small or a medium bolt moves him 0 cm. A great bolt fells him only because its blow fills `stagger`
  past 0.95 (apply_hit's `fall(1.5)`), and he drops where he stood (0.5-0.8 m).
- **Momentum makes no difference above ~50 N s**: the great earth bolt (386 N s) and the great fire bolt (138) do the same,
  because the nudge is capped at 32 N s.
- **Blasts do not throw.** Each part gets its share as a blow, the nudge is per wizard per 0.3 s, so a Burst a step away moves
  him 1-2 cm; a large charged Burst fells him (stagger) and kills him at 0.5 m by blast shock and wounds, while he travels 0.6 m.
- **Air pushes less than fire** (it has less matter): the opposite of the element table.
- **A shoulder hit does not turn him** (4 degrees). **In the air** he goes further only because nothing holds him (0.6 m).
- **His standing balance eats horizontal impulses.** A sketch of the model on this body (the probe's `proto_*` cases: real
  impulses on every part by mass, Wrecksmith's push-kick way: feet let off the sand, daze) gave, standing: 0.6 / 1.0 / 1.5 /
  2.3 m/s of his centre of mass -> 0.00 / 0.06 / 0.07 / 0.11 m of travel. Felled first (Fighter.fall, forced) and pushed:
  2.5 m/s -> 1.55 m, up at 2.9 s; 3.5 -> 2.1 m, up at 2.9 s; 5.5 (lift 0.6) -> 3.7 m, rising at 2.0 s; 8.0 -> 3.75 m.
  So: the knockdown and the throw work with the body as it is; **the stagger step needs the body's own recovery step** (section 3);
  and the throw distance saturates near 3.7 m (friction of the lying body and the down-state control: to find in the build).

## 2. The model

### 2.1 How hard: from the spell's momentum

For a point hit (Bolt, Beam tick, Rune, wall touch, a falling piece a spell brought down):

    P = gain_hit x J x school x perfect x air x ward              (N s, whole body)
    J = the blow's N s (ev.momentum() = mass_kg x speed; HitQueue's merged J when blows merge)

For a blast (ev.radius_m > 0: Burst, Nova, an exploding payload, a mixture's blast wave, fire-then-air's "גל הדף"):

    P = gain_blast x ev.momentum() x school x perfect x air x ward x (1 - d / r)^blast_falloff_exp
    d = distance from ev.point (the centre) to his trunk; r = ev.radius_m; nothing past r

Then **dv = P / M** (M = the mass of his attached parts), soft-capped: above `dv_soft[0]` = 6 m/s only `dv_soft[1]` = 0.35 of the
rest counts, never past `dv_soft[2]` = 8 m/s. dv picks the tier.

Size, speed, charge and the channels already live in the momentum (grammar: mass from size and element, speed from the stroke and
the size, power from charge x2.5 max, standing x1.15, crescendo, all under the x2 channel cap), so a bigger, faster, charged
spell pushes more without a second rule. The perfect cast is the exception: `quality.perfect_power` is 1.0 (DESIGN gives only the
discount, and "בדירוג, דיוק מעל 0.9 נותן הנחה ולא עוצמה"), so the push adds `perfect_push` = x1.15 **outside ranked only**.
(Guy's rule says a perfect cast pushes more; DESIGN says ranked never gains power from accuracy. This keeps both; Guy decides.)

| number | value | DESIGN section | why |
| --- | --- | --- | --- |
| knockback.gain_hit | 2.0 | "מה נלקח כמו שהוא": momentum sets the blow | real momentum moves a 59 kg wizard 0.2-0.5 m/s (table above): a game push needs about twice it, so a small bolt rocks and a great one throws |
| knockback.gain_blast | 7.0 | "טעון = פיצוץ רחב", "גל הדף" | a blast's power lands on every part (Throwables.blast: ~15 shares of it), so per N s it pushes several times a missile |
| knockback.blast_falloff_exp | 1.0 | "פיצוץ" | the push falls off linearly; the crater keeps SpellHits.area's 1.5 (a pressure wave pushes wider than it craters) |
| knockback.school_push_k | 1.5 | element table "הדף" | school = 1 + 1.5 x abs(push) |
| knockback.perfect_push | 1.15 | "דיוק: Perfect cast" + the rule | outside ranked |
| knockback.air_k | 1.5 | "קפיצה" | in the air (Fighter.in_air) he flies further |
| defense.ward_push | 0.5 | "Ward ... הדחיפה הפיזיקלית עוברת בחצי" | exists; a frontal hit while the Ward is held |
| knockback.dv_soft | [6, 0.35, 8] | "בדיקת חורים" (caps) | nobody leaves the map; the arena ward stops him |

### 2.2 Which way, and where

- **Point hit:** along the spell's travel (SpellHits.dir_of: velocity, else into the surface), horizontal part kept, plus the
  tier's lift (`tier_lift` = 0.1 / 0.1 / 0.25 / 0.6 up per unit of push for rock / stagger / knockdown / fly).
- **Where it landed:** `point_share` = 25% of P lands **at the hit point on the struck part** (`apply_impulse` with the offset),
  the rest on the body by mass. The off-centre share turns him: a hit high on the right shoulder spins him to the left and
  tips him back; a hit on the head snaps it and rocks him more than a hit on the hip of the same J (the head's lever). The trunk's
  turn from it is capped at `turn_max_radps` = 6 rad/s (Wrecksmith holds a weapon blow's to STRUCK_W 4).
- **Blast:** every part is pushed by its mass, along the body's mean way out from the centre mixed `blast_spread` = 30% with the
  part's own way out (limbs splay; a push alone never tears anything: tearing is apply_hit's), plus `blast_lift` = 0.2 on top of
  the tier's lift and of the centre's own height (a Burst at his feet throws him up: "Burst מתחתיך מקפיץ אותך").

### 2.3 Per-school push

`school = 1 + school_push_k x abs(push)` with `push` = data/schools.json `element.push` of the HitEvent's school; when the executor
sets `HitEvent.push` (section 6: the subject's push + the payload's push, sign = polarity), that wins, so **an air payload pushes**
(fire then air: the fireball bursts into a blast wave and throws) and a **reversed air glyph pulls** (P < 0: toward the caster or
into the centre; "ספירלה הפוכה = ואקום שמושך").

| school | element.push | push factor | damage (hardness) | note |
| --- | --- | --- | --- | --- |
| air | 1.0 | x2.50 | 0.05 | "הדף": pushes far more than it hurts |
| water | 0.5 | x1.75 | 0.15 | "קהה חלש + הדף"; "זרם לחץ שמפיל" |
| earth | 0.3 | x1.45 | 0.7 | heavy: its momentum is already large |
| fire, ice | 0.1 | x1.15 | 0.3, 0.9 | hurt more than they push |
| telekinesis | 0.8 | x2.2, its own way (2.6) | 0.4 | grips and throws: not a gust |
| arcane, sound | 0.6 | x1.9 | - | academy schools, when they come |

### 2.4 Tiers

(Fix round 1 changed the tier rule, the caps, the lift and the down times: section 9 is current where it differs.)

dv of his centre of mass (`tier_dv` = [1.0, 2.5, 5.0] m/s):

| tier | dv (m/s) | what the body does (all physics) | target, standing, 59 kg wizard |
| --- | --- | --- | --- |
| rock | < 1.0 | impulses on the parts (struck part's share at the point); he stays planted; apply_hit's stagger/flinch as today | trunk sways 3-15 cm and back within 0.4 s, feet stay, no step |
| stagger | 1.0 - 2.5 | impulses on every part by mass; his feet let off the sand to step (Wrecksmith's push kick: `feet[side].swing`, `daze`, `jolt_t`) for `reel_s` = 0.6 s; his balance recovers with real steps | 1 step (up to 2 at the top): trunk 0.3-0.9 m back in 0.6 s, still standing, steady by 1.0 s |
| knockdown | 2.5 - 5.0 | `Fighter.fall(down_s[0] = 1.4 s, force)`, then impulses on every part by mass with lift 0.25; he lands, lies, rises on Wrecksmith's own rise | off his feet at once, lands 1.0-2.5 m away within 0.6 s, rising at ~1.4 s, standing by ~3 s (measured 2.9 s) |
| fly | >= 5.0 | the same with `down_s[1]` = 2.0 s and lift 0.6; `thrown_t` = `flight_s`, trunk continuous CD on; followed for what he hits | airborne 0.5-0.9 s, 3-7 m of travel (measured after the build, 8.3: 4.7 m for a great fire bolt, 8.4 m at the 8 m/s cap; the prototype's 3.7 m was the courtyard's wall, 8.2), down 2 s, up by ~4 s |

Telling the four apart is the point: a small bolt reads as a flinch, a medium one as a step back, a great one as a man taken off
his feet. The audit's numbers after the build must land in the target column (tests in section 7).

Guards:
- **No juggling** (DESIGN "נעילת יריב": 2 s immunity after a control, `defense.cc_immunity_s`): for 2 s after he rises from a
  knockdown or a throw, a push can still move him (impulses), but its tier is held to **stagger**. (apply_hit's own
  stagger-past-0.95 fall stays: that is Wrecksmith's accumulated rocking, not the push.)
- A push on a wizard already **down** moves the lying body (impulses by mass, no new fall timer past the current one); on one
  **already flying**, adds, and his trunk speed stays under the cap.
- apply_hit's own trunk nudge is **suppressed** for spell hits (Knockback sets `f.push_t` before apply_hit runs), so the total
  push is the model's, not the model's plus Wrecksmith's.

### 2.5 Predicted (59.3 kg, standing; momenta from the grammar)

(As built before fix round 1. The current table is 9.2.)

| spell | J or power (N s) | school | P (N s) | dv (m/s) | tier | in the air (x1.5) | through the Ward (x0.5) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | x1.15 | 29 | 0.49 | rock | 0.74 rock | 0.25 rock |
| medium fire bolt | 31.0 | x1.15 | 71 | 1.20 | stagger | 1.81 stagger | 0.60 rock |
| great charged fire bolt | 138.0 | x1.15 | 317 | 5.35 | fly | 6.71 fly | 2.68 knockdown |
| small air bolt | 10.1 | x2.50 | 51 | 0.85 | rock | 1.28 stagger | 0.43 rock |
| medium air bolt | 24.8 | x2.50 | 124 | 2.09 | stagger | 3.14 knockdown | 1.05 stagger |
| great charged air bolt | 110.4 | x2.50 | 552 | 7.16 | fly | 8.00 fly | 4.65 knockdown |
| medium ice bolt | 49.7 | x1.15 | 114 | 1.93 | stagger | 2.89 knockdown | 0.96 rock |
| medium water bolt | 62.1 | x1.75 | 217 | 3.67 | knockdown | 5.50 fly | 1.83 stagger |
| medium earth bolt | 86.9 | x1.45 | 252 | 4.25 | knockdown | 6.13 fly | 2.13 stagger |
| great charged earth bolt | 386.4 | x1.45 | 1121 | 8.00 (cap) | fly | 8.00 fly | 7.21 fly |
| Burst M (24, r 2.4) at 0.5 m | 24 | x1.15 | 153 | 2.58 | knockdown | 3.87 knockdown | (behind: no Ward) |
| Burst M at 1.5 m | 24 | x1.15 | 72 | 1.22 | stagger | 1.83 stagger | |
| Burst M at 3.0 m | 24 | - | 0 | 0 | none (outside r) | none | |
| Burst L charged (106.7, r 4.43) at 0.5 m | 106.7 | x1.15 | 762 | 8.00 (cap) | fly | fly | |
| Burst L charged at 1.5 m | 106.7 | x1.15 | 568 | 7.25 | fly | fly | |
| Burst L charged at 3.0 m | 106.7 | x1.15 | 277 | 4.68 | knockdown | 6.35 fly | |

(The Ward is a frontal plane: a blast reaches round it unless its centre is in front; DESIGN: "פיצוצי שטח עוברים מעליו או סביבו".
The Ward is not on main: Knockback asks `Knockback.ward_k(f, dir)`, 1.0 until the Ward task wires `defense.ward_push` into it.)

### 2.6 Telekinesis: its own terms

TK never looks or acts like air (CLAUDE.md air vs telekinesis). Air is a gust: an instant shove, limbs splay (blast_spread),
he tumbles, the dust scatters. A TK hit is a **grip, then a throw**:
1. **Grip** (`tk_grip_s` = 0.35 s): every live part is driven (forces each physics step, toward one common velocity) up at
   `tk_float_mps` = 0.8 m/s: he is lifted off his feet as one, held still, his spin damped. Fighter.fall(forced) at the grip's start.
2. **Throw:** every part gets the same velocity change along the spell's way: dv from the same formula with TK's push (0.8 ->
   x2.2 of its momentum's push), tier lift, no spread (the body goes as one piece, not flailing), then the flight rules.
3. A **slam** (a TK spell aimed down, polarity "sink") drives him into the floor instead: the landing blow is the hurt.
4. DESIGN "נעילת יריב": after a grip, 2 s immune to the next grip (defense.cc_immunity_s).
The precedent is Wrecksmith's "telekinesis glove" (Social.MIND_*: hang, hurl at 19 m/s, landing_blow): its rules, scaled to the
spell's momentum and capped as above (8 m/s, not 19-27).

### 2.7 Dead bodies, severed parts, loose things

- A **dead** wizard is pushed as a ragdoll: the same P, every part by mass, no tier logic (no fall timer, no rise).
- A **severed part** struck directly: its own impulse, P x mass share, capped at `part_dv_max` = 12 m/s.
- A **blast** pushes every severed part and loose rubble piece in its radius too (`loose_k` = x1.5 the dv a wizard there would
  get, capped 12 m/s), in a fixed order (by distance, then position): "גפיים כרותות וגופות הן משאב" (they fly, they are ammunition).

### 2.8 Thrown wizards hit things (everything breaks)

Knockback keeps a node (one per courtyard, like HitQueue) that follows every wizard knocked down or thrown for `flight_s` = 1.5 s:
- **Walls, columns, props, the wood screen** (any Breakable): when his trunk, moving faster than 3.5 m/s, meets one this step
  (a shape cast along his velocity), the prop takes `Breakable.struck(at, impact_J_k x M x v_into, dir)` = 0.12 x 59 kg x speed
  (6 m/s: 42 N s, past J_MIN 7, a wood screen's 140 hp in one, a stone wall chipped). The body's momentum is the physics' own.
- **Another wizard**: Wrecksmith's Social.flying_hits rule: within 0.7 m, a blunt blow of `body_hit` = min(40, 4 x speed) N s on
  his trunk, charged to the caster; the momentum exchange is the bodies' real contact.
- **Landing** (the floor, a wall: his speed falls under half its peak, peak >= `impact_min_mps` 6 m/s): Wrecksmith's
  `Social.landing_blow(drop)` = clamp(2.6 x drop, 8, 52) N s at `Social.landing_point` on the part that took it, through
  apply_hit (blunt, may not sever), charged to the caster. Falls from height stay Wrecksmith's own (`Fighter._land_hard`).
- **What the thing does to him** (Guy, 31 Dec: "who crashes through a thing is hurt where he hit it"; scripts/spells/crash_wounds.gd,
  `knockback.crash`): a wall slam, `_meet_furniture`, `_strike_props` and a map's special thing (MapThings._meet) all call the one `crash.crash`. The wounds are at the
  solver's own contacts of his flight (`feel`: part, spot, that spot's own speed into the face a step before), never at a
  guessed point; how much by that speed and by the matter (glass scratches, wood bruises and leaves slivers, stone and metal
  crater). The robe tears first, then voxels go through HitChips onto flesh and bone; nothing is severed, no limb's bone broken.
  The crash and the floor after it share one bill, what the plain landing of a man that fast takes (`floor_share`). A leg that
  already works badly (`legs_least`) loses nothing more, so throws alone never leave him unable to stand. Creatures the same
  (CreatureReact, `beast`). Off in ranked (`ranked: false`) until its balance is decided. Guests: the voxels come with the
  host's pose and open the robe over them (DuelPose, ClothLayer.open_over); the tear, the bits and the slivers by the "crash"
  cue of DuelWorld. Measured by tests/crash_probe.gd, tested by test_crash_wounds, filmed by tests/film_crash.gd.
- **His head is scraped, not dug into** (`HitChips.graze`, hit key `graze`; `party.smash toll.head_share`, 3 %): one layer of skin round
  the spot, never of his eyes, nose, mouth or beard (`HitChips.face`), nothing left standing alone, and no sliver sticks in a head. So
  for every wizard's head that CrashWounds gives a wound, thrown or only pushed, and for all else on a throw's bill.
- **Nothing of him stays up in the wall** (`Chunk._off_ledge`): a piece that has not moved for 0.3 s, with a wall close by on one side and
  0.45 m of air under it on another (the hole it broke, a cornice), lets go of what it lies on and slides out. Every mode, every machine.
- **Stars** (PartyThrow.Stars): a thrown man who meets masonry with his head, or with his chest or upper arms less than
  `party.stars_reach_m` from it, sees four small yellow five-pointed stars of voxels go round his head for 0.85 s. Any other part:
  nothing. The guest is told whose head (`["stars", slot]` of DuelWorld). Tested by test_party_slam_wire, filmed by tests/film_stars.gd.
- **The bell takes his face** (`party.smash.bell_head_mps`): thrown at a market bell, his head is given this much more toward it
  as he goes, so the face print comes often enough to be known. Counted by tests/bell_faces.gd.
- **The arena bound**: the academy's ward stops him (his trunk has continuous collision while he flies, so he never tunnels);
  the 8 m/s cap keeps any flight under ~7 m.

### 2.9 Determinism and the network

Deterministic: everything is computed in the physics step from the HitEvent and the victim's state (mass, in_air, Ward, cc
guard), in HitQueue's fixed order; no RNG (Wrecksmith's kick sweep `randf()` is not used); parts in `f.parts` order; loose things
sorted. The knockback is **gameplay**, so the host decides it (server-authoritative, DESIGN "מה עובר ברשת"). On the wire (when the
spell net layer lands; it is not on main beyond NetMsg.HIT): the host already sends `NetMsg.HIT` (HitEvent.to_dict()); guests may
replay it for an immediate local push, but the victim's state can differ on a guest, so the host adds one small message per pushed
wizard: `{"f": fighter id, "P": [x, y, z] N s snapped to 0.1, "at": hit point snapped to 0.01, "tier": 0..3, "t": host time}`
(about 40 bytes); the guest applies exactly that, and the body snapshots correct the rest. TK grips send their start and throw.
Proposed `NetMsg.KNOCK = "knock"` (a contract change for the net task, not this one).

### 2.10 Runes: each its own push (Guy: "שיהיה הדף תלוי בסוג הרונה")

A rune's burst is a hit from the glyph under the stepper (DESIGN "הרונות: כל רונה אחרת"; data/runes.json):

    P = gain_hit x rune.burst_J[size] x power x k x payload_k x (air_k in the air) x rune_ward_k

`rune.burst_J` = 20 / 40 / 80 N s at power 1 (small / medium / great); power is the grammar's (charge up to x2.5, standing x1.15,
blood x1.5, chaos x1.5 on the push and the damage only, never on a duration). `k` (`knock.k`) is the RUNE's own push factor, not the
school's: it is set from what the rune physically does (`knock.why`). With a payload, `payload_k` = 1 + knockback.school_push_k x
combo.payload_share x |payload element.push| (x knockback.perfect_push for a perfect cast outside ranked), so a water or air payload
pushes harder; a payload whose mass the subject destroys (water into fire: steam) adds nothing (`push_lost`). The tier is
`tier_of(soft_dv(P / M))` as for every hit; the table's tiers (a plain cast, standing foe, no Ward) are checked against this model at
power 1.0 and 1.15 by tests/data/test_runes_data.gd, and every great rune reaches at least knockdown.

**Strength.** With one k a rune can only have four tier profiles (a k between them would change tier between a plain and a standing
cast): rock / stagger / knockdown (k 0.93-1.29: 13 runes, the massless ones and the holds), stagger / stagger / knockdown (1.48-1.61: 6,
the pulls and shakes, blood's 1.00 x 1.5 among them), stagger / knockdown / fly (1.85-3.22: 7, the mass, force and throw runes),
knockdown / fly / fly (3.71 up: air, 3.80). None holds half the runes. A 15% gap between every pair of neighbours would need k from
0.93 to ~35, far past the 8 m/s cap, so the gap is required where it can be felt as "the same push": two runes whose pushes are alike
(the same vec, sign of lift and when) must land in different body zones (`vocab.zones`: feet, legs, trunk, head, hand, whole), differ in
k x school power by `rune.k_min_ratio` (1.15), and at some size land `rune.travel_gap_m` (0.15 m) apart in travel or rise, predicted
from the measured travel per dv (`knockback.travel_measured`, the [dv, m] points of 8.3) and rise = (dv x lift, capped)^2 / 2g. Three
classes are shared: straight up (fire at the hem, water at the soles, animation at the shoulders: 0.16-0.61 m apart), up and out
(earth at the soles, air on the whole body, size at the trunk, light at the head: 0.18-3.5 m), flat out (arcane at the knees, sound at
the chest: 0.73 m). (This replaces `rune.k_min_gap` = 0.02, a 2% difference nobody feels.)

Where the push goes is the rune's `knock.dir`, an impulse spec in runes.json `dirs` (never a mechanic's name; every rune its own):

| field | values | meaning |
| --- | --- | --- |
| vec | up, down, from_centre, to_centre, to_caster, from_caster, caster_aim, own_step, against_step, across_step, ring_tangent, to_conductor, hand_to_glyph | the unit direction in the floor plane, before lift; `fallback` where it can be undefined (on the centre, standing still, no conductor) |
| lift | -1 .. 1 | the sine of the push's elevation: vertical speed dv x lift, floor speed dv x sqrt(1 - lift^2); it replaces `knockback.tier_lift` for a rune (1 = all up, -1 = all down, 0 = flat) |
| at | soles, ankles, gripped_ankle (feet); shins, knees, hem (legs); hips, trunk, chest, shoulders (trunk); head; wand_hand; whole | where the impulse lands (`point_share` there, the rest on every part as for a point hit; `whole` = every part alike, as a blast) |
| share | 0 .. 1 (optional) | the part of the push that lands on the `at` zone's parts on top of their mass share (`rune.at_share` 0.35 when absent); the blades' shear puts all of it on the shins (1.0), so the ring turns the legs and never carries the man |
| when | burst, release, status, exit | at the burst; when the hold ends or is broken (ice, telekinesis); spread over the status (levitation's float, nature's drag); at the exit portal (space) |

`knock.push_s` > 0 spreads the push over that long (fire's pillar 0.6 s, water's jet 0.3, blood's thread 0.5, gravity 0.5, alchemy's skid
0.4, the serpent's thrash 0.6); 0 is one impulse. The dirs a player would confuse are opposite in physics: life's `trip` pushes against
his step at the ankles (the feet stop, the trunk pitches forward: face down) and alchemy's `skid` along his step at the soles (the feet
shoot ahead: on his back); necromancy's `down` buckles the knees where he stands, blades' `shear` carries the shins along the spinning
ring's tangent (he turns up to `twist_deg` 90 degrees and drops toward the cut leg); arcane's `ring_out` is flat at the knees (the legs go
out, he falls toward the glyph) and sound's `away` flat at the chest (the trunk goes, he falls away from it). Ice stores its burst and
applies it at release (`shatter_out`); an outside knockdown or fly tears him free first and lands one tier lower (its speed held under
that tier's top: `RuneTrap.tear_root`, called inside `_push` and `rune_push` before the push lands), and the crown's stored push is lost
(DESIGN "פגיעה ביריב שנעוץ בקרח"; fix round 5: rounds 2-4 let the outside push land whole and added the crown's, so being frozen made
the hit worse).

**Air's lift.** `knockback.vy_max` (4.5 m/s) caps every push's rise (about 1.03 m of trunk), so a straight-up rune could never be "the
one that throws you high". The air rune alone has its own cap, `rune.air_vy_max` = 6.5 m/s, and launches at lift 0.8 (53 degrees): small /
medium / great rise 0.21 / 0.86 / 1.83 m, a charged great 2.09 m and a charged medium 2.09 m (charge matters most below the soft cap). Trunk
~1 m + 2.2 m + the head's 0.6 m stays under the arena's 4 m walls. No other rune rises past 1.03 m (water's geyser at its cap); space's
drop is 1.0-1.5 m and telekinesis's hang 0.28 m.

**Telekinesis.** `hang_throw` lifts by the gripped ankle at `knockback.tk_float_mps` for `knockback.tk_grip_s` (the grip of 2.6): 0.8 x
0.35 = 0.28 m (`hang_m`), holds him still to the end of `hung` (0.8 s, the grip counted), then throws as one piece at release. A hit on him
during the hang ends it: the hand lets go, the throw is lost, and the hit pushes him as anyone in the air (x air_k): never both.

**Ledges.** A great, charged, chaos or payload rune reaches the 8 m/s cap (8.4 m measured, 8.3), plus a circle up to 3.08 m wide; no
clearance short of ~11.5 m would hold that. So every body a rune moves (its push and throw, a payload's blast wave, nature's drag,
animation's steering, space's exit portal) is followed for `knockback.flight_s` and stopped at a ledge (a drop deeper than
`rune.ledge_drop_m` = 1 m) by a lip of the academy's ward `rune.ledge_lip_m` = 0.3 m inside the edge, as the arena bound stops him (he
strikes it, a landing blow, and drops on the floor side; Knockback's flights already follow thrown wizards). `rune.ledge_clear_m` = 4 m
keeps the glyph back from a ledge so that no circle reaches over it. The test takes every rune's furthest throw (great, x2.5 charge, x1.15
standing, x1.15 perfect, x1.5 chaos, x1.5 in the air, an air payload) through `knockback.travel_measured` and requires the lip when it
passes the clearance (it does: 11.5 m for metal's wide circle).

**Statuses** are `control` (shares `defense.cc_immunity_s`, at most `rune.control_max_s` = 1.5 s with the whole helpless window counted,
at most one per rune, each taking a different set of capabilities, `takes`: step, stand, dodge, turn, draw, ward, wand, left_right,
cast_speed, spell_size, target, sight, presence; only ice holds him in place and lets him act) or `mark` (takes nothing). Lightning's
paralysis (0.3 s, everything, broken by any hit) is shorter than the fastest bolt's flight across duel range (12 m / 30 m/s = 0.4 s); metal's
wand flies back to his hand inside the 1.5 s (`wand_return_s` 0.2).

**The Ward against a rune** is judged by where the burst comes from (the glyph below), not by the way the push travels:
`Knockback.rune_ward_k(f, pitch)` = `defense.ward_push` when his Ward is raised and his view is pitched at least `rune.ward_pitch_deg` =
45 degrees down, else 1; then what the rune leaves lasts `rune.ward_status_k` = 0.5 as long. It is a separate hook from `ward_k(f, dir)`
(which since 381f09c judges a blast by the way it pushes), because the pulling runes (blood to the caster, shadow and gravity into the
centre, metal toward the glyph) push sideways or inward while the force rises from under him: judged by the push's way, a Ward raised
against the caster would stop a pull from a glyph behind him, and a Ward aimed at the glyph would not stop a push along the floor. A
pushing payload (|push| >= `rune.payload_blast_push` 0.5) also bursts: `blast_P` at combo.payload_share on every other body in the
circle. A caster has at most `rune.max_waiting` = 2 runes waiting. The 2 s control immunity and the no-juggling guard apply as for any
hit. Not built yet: this is the design the executor follows (section 5 lists its hooks; section 7 its body tests).

## 3. Known risk: the stagger step

Measured above: standing, his balance holds the trunk so hard that even 2.3 m/s moves him 11 cm, and at 2.5 m/s (felled) he goes
1.55 m: a cliff where the stagger tier should be. The build must give the stagger tier a **real recovery step**: the impulse on
every part plus the push-kick release (feet swing, daze) **and** the Fighter's own stepping told the push's way for `reel_s`
(the gait's step toward where his centre of mass is going: what a man does to not fall, done by the legs' physics). If that cannot
be had without touching Fighter, the smallest Fighter change is a `reel(dir, t)` that lets the ground ride follow the trunk
instead of holding it, for t seconds; it is outside apply_hit, so it does not meet the sever / voxel-loss branches.
The throw distance also saturates near 3.7 m in the prototype (5.5 and 8.0 m/s both): find what brakes the lying body (part
friction, the down-state control) before tuning the fly tier. (Resolved in 8.2: it was the courtyard's east wall, not the body.)

## 4. Today's harm, for the record

Not this task's, noticed by the audit: a medium Burst (24 N s) at 0.5 m does 170 hp of harm summed over parts, and a large charged
Burst kills at 0.5 m within a second (blast shock + wounds). For the Burst executor (P3-2) and the balance pass.

## 5. Files and hooks

| file | change |
| --- | --- |
| scripts/spells/knockback.gd (new, `class_name Knockback extends Node`) | the model (pure statics: `push_of(ev, J, state)`, `tier_of(dv)`, `school_k`, falloff, caps), the impulses (`on_hit(ev, f, part, J, at)`, `on_blast(ev, f)`, `blast_loose(ev, holder)`), TK grip/throw, `ward_k` hook, and the node: grips, flights, impacts, landings, cc guard, each physics step (priority after HitQueue) |
| scripts/spells/spell_hits.gd | `SpellHits.apply`: one call before `f.apply_hit` for a point hit: `Knockback.on_hit(ev, f, part, J, at)` (it also sets `f.push_t` so apply_hit's nudge stays off) |
| scripts/spells/hit_queue.gd | `push_area`: one call `Knockback.on_blast(ev, f)` (once per wizard per blast, all parts in the same step: the push is not spread over the queue's one-blow-a-step drain) |
| scripts/ordan/courtyard.gd | `build`: `knock = Knockback.attach(self)` next to `HitQueue.attach` |
| scripts/contracts/hit_event.gd | **contract change, needs the lead's OK**: one field `var push: float = NAN` (NAN: from the school's element.push) and `"push"` in to_dict, so the executor can pass the spell's push (subject + payload, polarity sign, perfect). Without it: the school's own push only (an air payload does not push more, no pull) |
| data/tuning.json | `knockback.*` (added with this doc) |
| scripts/fighter/fighter.gd | nothing (unless section 3 needs `reel`) |
| scripts/spells/knockback.gd (runes, with the rune executor) | `rune_ward_k(f, pitch)`: the Ward against a rune, judged by the glyph below and his view's pitch (2.10), not `ward_k(f, dir)`; `rune_push(f, rune, P, glyph, ctx)`: the dir spec (vec, lift as a sine, at, when) as impulses, `rune.air_vy_max` for air alone; the ledge lip (`rune.ledge_lip_m`) on every flight a rune starts |

Branch etiquette: body/sever-anything works in apply_hit's sever side, body/voxel-loss in SpellHits.hit_dict and apply_hit. The
hooks above are one line each, in SpellHits.apply (above apply_hit's call) and HitQueue.push_area: merge-friendly.

## 6. The executors' side (P3-2..)

A spell executor builds a HitEvent with `mass_kg` and `velocity` (momentum) as today, and sets `push` = `Knockback.push_scale(spec,
ctx)`: `(1 + school_push_k x abs(spec.push)) x sign(spec.push) x (perfect_push if spec.perfect and not ranked else 1)`. A Burst,
a Nova or an exploding payload sets `radius_m` and its centre in `point` and goes through `HitQueue.push_area` for every wizard in
reach, then `Knockback.blast_loose(ev, holder)` once.

## 7. Tests

- Pure logic (tests/data/test_knockback_math.gd, run_suites): the formula on numbers (small / medium / great = rock / stagger /
  fly for fire; air pushes x2.5 its momentum's; water x1.75), falloff monotone and 0 past r, soft cap and max, ward half, air
  x1.5, perfect only outside ranked, tier thresholds, TK goes through its own path (never the air path), pull for a negative push.
- Physics (tests/test_knockback.gd, in GATE.txt, run in chunks of at most 8 tests, one Godot at a time):
  1. a small bolt rocks him: trunk 0.03-0.15 m, feet < 0.05 m, never down;
  2. a medium bolt staggers him a step: 0.3-0.9 m, a foot moved >= 0.15 m, never down;
  3. a great charged bolt throws him: down within 0.1 s, airborne >= 0.4 s, 3-7 m, rises later;
  4. a Burst at 0.5 / 1.5 / 3 m: knockdown / stagger / nothing, each pushed away from the centre, lift > 0 close;
  5. air vs fire of the same momentum: air's travel >= 2x fire's, air's harm < fire's;
  6. in a jump he goes >= 1.4x further than standing for the same bolt;
  7. a shoulder hit turns him >= 20 degrees, a centre hit < 8;
  8. a thrown wizard breaks the wood screen and takes a landing blow; the dead are pushed as ragdolls; TK lifts before it throws;
     the Ward halves; the cc guard holds the second push to a stagger; the same run twice gives the same numbers (2 decimals).
  Plus the gate's existing suites in chunks (the hooks touch the hit path): test_inner_flesh, test_organs, test_brain,
  test_arm_cracks, test_torn_off, test_bleed_out, test_landing, test_downs, test_breakable, and the P3-1 hit suites
  (test_ordan_spell_hits, test_ordan_spell_never_hollow, test_verify_p3_1).
- Runes on the body (gate, with the rune executor; not built yet): trip pitches the trunk forward along his step (face down) and skid
  backward (on his back) for the same k; necromancy's down drops the trunk at least 0.3 m with under 0.2 m of travel; blades' shear turns
  the trunk at least 45 degrees with under 0.3 m of travel; arcane's ring_out and sound's away topple him opposite ways; a great air rune
  lifts the trunk >= 1.6 m and no other rune past 1.1 m; a rune throw at the cap toward a chasm stops at the lip; the hung foe struck
  mid-hang is not thrown afterwards.
- The audit probe re-run after the build: its table must land in section 2.4's targets; renders for Guy (one at a time):
  small / medium / great bolt side by side, a Burst at three distances, a bolt in a jump, TK beside air, a wizard thrown into the
  wood screen.

## 8. Built (branch combat/knockback) and measured

### 8.1 What changed

| file | change |
| --- | --- |
| scripts/spells/knockback_model.gd (new, `KnockbackModel`) | the numbers alone (school_k, push_scale, event_k, hit_P, blast_P, soft_dv, tier_of): the pure-logic suite runs it with no scene |
| scripts/spells/knockback.gd (new, `Knockback extends Node`) | on_hit / on_blast / blast_loose, the tiers, the point share and turn, TK grip and throw, the Ward hook (`Knockback.ward_check`), and the node (one per courtyard): grips, flights, props and wizards struck, landings, the no-juggling guard |
| scripts/spells/spell_hits.gd | one line in `apply`, before `f.apply_hit`: `Knockback.on_hit(ev, f, part, h.impulse, h.point)` |
| scripts/spells/hit_queue.gd | one line in `push_area`: `Knockback.on_blast(ev, f)` |
| scripts/ordan/courtyard.gd | `knock = Knockback.attach(self)` next to HitQueue |
| scripts/fighter/fighter.gd | **`reel(v, t, turn)`** (section 3's fallback, outside apply_hit): 4 vars, the function, 4 lines in `control` (his locomotion goes with the push for `t`, easing to nothing; the gait steps by his speed) and 2 in the upright balance (an off-centre push turns his trunk and he comes back). Inactive unless Knockback calls it |
| scripts/contracts/hit_event.gd | **contract change (the lead's OK needed)**: `var push: float = 0.0` and `"push"` in to_dict. 0 = the school's own push (not NAN as planned: JSON-safe on the wire); else the executor's `Knockback.push_scale(spec.push, spec.perfect, ranked)` (payload push, < 0 pulls, perfect outside ranked) |
| data/tuning.json | knockback.* (section 2) plus `rock_reel_s` 0.25, `turn_max_rad` 0.5, `loose_ref_kg` 60; `impact_J_k` 0.12 -> 0.15 |
| docs/DESIGN.md | the rule in "החלטות על פיזיקה והרס", the element table's push factors, the Ward and jump rows, fire-then-air's blast wave ("החלטה של גיא") |

### 8.2 How the build differs from the plan

- **The 3.7 m "saturation" was the courtyard's wall**, not the body: the audit pushed from spawn B (x = 6) toward +x, and the
  east wall is at x = 10. On open ground (the audit and the tests now use x = 6 along +z: 13 m clear) the throw goes 4.7 m for the
  great fire bolt and 8.4 m at the 8 m/s cap; the wall stops anything past it (tested: never outside the courtyard).
- **Stagger: `Fighter.reel`** (the cliff of section 3). Impulses alone are eaten by his standing balance; with reel his feet go
  with the push for reel_s (0.6 s), easing to nothing, and he steps back on his own legs: 1.20 m/s -> 0.41 m, 2.09 m/s -> 0.69 m,
  standing.
- **Rock: a short reel (rock_reel_s 0.25 s) with the feet planted**: impulses alone moved him 1 cm; with it the trunk sways 9 cm
  and he squares his feet under it (Wizard._square_feet moves them up to 8 cm).
- **Turn**: the point share goes into the trunk at the hit point (on a limb: the lever from the trunk's middle), and its yaw
  speed (from the trunk's own inverse inertia) x half reel_s, held to turn_max_rad, is given to his balance as a turn that comes
  back: a medium bolt on the right shoulder turns him 26 degrees, on the chest 4.
- **Lift cap** counts his own rise: the push may not take his trunk past vy_max (4.5 m/s) up, a jump's speed included (a great
  bolt in a jump threw him over the 4 m wall before this).
- **Not-spell hits are not pushed by Knockback**: a HitEvent with no school (a falling column, rubble, a map trap) is a body
  that pushes him by its real contact, as missiles do, and keeps Wrecksmith's own blow nudge in apply_hit (pushing again
  counted it twice, and moved test_verify_p3_1's column case off its mark). Blasts push whatever their school.
- **Wizard on wizard**: a sphere about the flying trunk (ahead by two steps) on the bodies' layer; the one met is struck
  (min(40, 4 x speed) N s, blunt, may not sever), taken off his feet (Wrecksmith's flying_hits) and pushed with half the flier's
  momentum through the same push.
- **impact_J_k 0.15** (0.12 planned): a body thrown at 5 m/s breaks the wood screen (140 hp), at 7.5 m/s a marble column (450).
- **Telekinesis** grips for every tier (lifted 0.8 m/s, held still), then throws the whole body as one piece; gripped again
  within its 2 s it only throws.

### 8.3 Measured (tests/knockback_audit.gd, the same cases as section 1, open ground)

| case | J (N s) | push dv (m/s) | tier | trunk peak (m) | d at 0.25 / 1 / 3 s (m) | feet (m) | in the air (s) | turn (deg) | states |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | 0.491 | rock | 0.09 | 0.08/0.08/0.09 | 0.08 | 0.00 | 0 | [] |
| medium fire bolt | 31.0 | 1.204 | stagger | 0.41 | 0.25/0.41/0.41 | 0.41 | 0.00 | 4 | [] |
| great charged fire bolt | 138.0 | 5.352 | fly | 4.68 | 1.34/4.62/4.21 | 4.60 | 0.61 | 180 | [down@0.01, rising@2.02] |
| great charged earth bolt | 386.4 | 8.0 | fly | 8.44 | 2.00/7.12/8.10 | 8.35 | 0.89 | 180 | [down@0.01, rising@2.02] |
| medium air bolt | 24.8 | 2.094 | stagger | 0.69 | 0.44/0.69/0.69 | 0.69 | 0.00 | 4 | [] |
| medium fire bolt, right shoulder | 31.0 | 1.204 | stagger | 0.41 | 0.25/0.41/0.40 | 0.40 | 0.00 | 26 | [] |
| great charged fire bolt, in a jump | 138.0 | 6.71 | fly | 8.47 | 1.85/6.62/8.47 | 8.88 | 1.14 | 168 | [down@0.01, rising@2.02] |
| medium fire bolt, in a jump | 31.0 | 1.806 | stagger | 1.54 | 0.61/1.53/1.50 | 1.41 | 0.63 | 6 | [] |
| Burst M at 0.5 m | 24.0 | 2.579 | knockdown | 1.75 | 0.65/1.75/1.20 | 1.33 | 0.00 | 66 | [rising@1.41, stand@2.91] |
| Burst M at 1.5 m | 24.0 | 1.222 | stagger | 0.41 | 0.25/0.41/0.41 | 0.40 | 0.00 | 4 | [] |
| Burst M at 3.0 m | 24.0 | 0 | none (outside r) | 0.00 | 0.00/0.00/0.00 | 0.00 | 0.00 | 0 | [] |
| Burst L charged at 0.5 m | 106.7 | 8.0 | fly | 6.43 | 2.04/6.42/6.43 | 5.54 | 0.48 | 180 | [dead@1.43] |
| Burst L charged at 1.5 m | 106.7 | 7.252 | fly | 6.16 | 1.87/6.10/6.16 | 5.33 | 0.51 | 175 | [] |
| Burst L charged at 3.0 m | 106.7 | 4.674 | knockdown | 3.29 | 1.18/3.29/2.74 | 2.89 | 0.00 | 179 | [rising@1.41, stand@2.91] |
| Burst M at 0.5 m, in a jump | 24.0 | 3.869 | knockdown | 5.21 | 1.08/3.96/4.70 | 4.46 | 1.05 | 179 | [rising@1.41, stand@2.91] |

Against section 2.4's targets: rock 9 cm (3-15) and he squares his feet under it; stagger 0.41 / 0.69 m (0.3-0.9) standing;
knockdown (Burst M at 0.5 m) 1.75 m, rising at 1.41 s, standing at 2.91 s (1.0-2.5 m, ~3 s); fly 4.7 m (great fire), 8.4 m at
the cap (great earth: the target said 3-7 m; the cap is 8 m/s, so the most is ~8.5 m of an 18 m courtyard, and the walls stop
him), 0.6-0.9 s in the air, rising at 2.02 s. In the air: a medium bolt 1.54 m against 0.41 standing (x3.7), a great one 8.5
against 4.7 (x1.8, the cap). Harm is unchanged by the push except where a landing or a wall adds Wrecksmith's own blows (the
Burst L kill at 0.5 m is the blast's shock and wounds, as on main: section 4).

### 8.4 Tests

- tests/data/test_knockback_math.gd (run_suites, 4 tests): the formula on numbers (small / medium / great fire = rock / stagger /
  fly at 0.49 / 1.20 / 5.35 m/s), size and charge raise it, school factors and "air and water push more than their damage",
  the executor's factor, pull, perfect only outside ranked, falloff monotone and 0 at and past r, soft cap, Ward half, air x1.5,
  the thresholds.
- tests/test_ordan_knockback.gd (gate, 7 tests): the three tiers on the body (rock 3-15 cm feet < 12 cm never down; stagger
  0.3-0.9 m, feet stepped, standing; fly down within 0.1 s, >= 0.4 s airborne, 3-9 m, rises; the push grows with momentum),
  airborne further (x1.4 at least; measured x3.7), a Burst at 0.5 / 1.5 / 3 m (knockdown 1.77 m / stagger 0.41 m / nothing,
  away from the centre), air / water / fire of the same momentum (air 1.24 m 16.4 hp, water 0.60 m 18.1 hp, fire 0.41 m 20.6
  hp), Ward half (dv x0.5, 0.10 m), shoulder turn (26 vs 4 degrees), thrown into the wood screen breaks it, the caps (8 m/s, up
  <= 4.5 + the jump's, inside the courtyard), the dead pushed as ragdolls, TK lifts before it throws, no juggling, the same push
  every run, a flier knocks over the wizard he meets.

### 8.5 On the wire (no net code: the spell net layer is not on main)

The host decides every push (Knockback runs where HitQueue runs). What a guest needs, per pushed wizard: the proposed
`NetMsg.KNOCK = "knock"` `{"f": fighter id, "P": [x, y, z] (the whole-body push, N s, 0.1), "at": hit point (0.01), "tier": 0..3,
"turn": rad (0.001), "t": host time}` (about 40 bytes), plus one `{"f", "grip": true, "t"}` at a TK grip's start; props a flier
breaks already go as the map's own messages (Breakable "mapb"), landing blows as hits. HitEvent.push rides in HitEvent.to_dict.

### 8.6 Checks and the film

- The Ward's hook gets the way the push travels for a blast too (`ward_k(f, a)`, `a` from the centre to him), the same as for a
  point hit (the spell's travel): a blast in front of a warded wizard is taken by his Ward and passes half.
- Pure-logic suites 94/94 (test_knockback_math 4); the physics gate in 10 chunks of at most 8 suites, one Godot at a time: 521 ok,
  0 failed (test_ordan_knockback 7/7; the hit-path suites inner_flesh, organs, brain, arm_cracks, torn_off, bleed_out, landing,
  downs, breakable and the P3-1 hit suites among them).
- tests/knockback_film.gd (not in the gate): six labelled segments (small bolt rocks, medium staggers, great charged bolt throws him
  through the wood screen, a Burst between two wizards throws both apart, the same medium bolt standing and in mid-air, the same
  great bolt with and without the Ward), one camera a run (CAM=0 duel camera, CAM=1 side camera; SEG=n one segment a run), put side
  by side with ffmpeg. The orb is a stand-in for the spell (the executors and their VFX are P3-2).
- The film's side camera goes up and wider for the two-wizard segments (mid-air, Ward) so the near wizard does not hide the far
  one. Deliverables: knockback.mp4 (22.8 s, duel camera | side camera, six labelled segments) and knockback_sheet.png (a strip
  of eight frames from -0.13 s to +2 s about the hit for each of rock, stagger, fly into the wood screen, Burst, mid-air, Ward).

## 9. Fix round 1 (the critics' findings)

### 9.1 What changed

- **Caps on the result, not on each push** (`Knockback._cap`). Each push asks how fast his centre of mass already goes: the
  parts' momenta, plus what earlier pushes added in the same physics frame (an impulse shows in `linear_velocity` only after the
  step integrates; the old `_lift_cap` read the stale value, so four Bursts in one step each added the full lift). The new push is
  held so that his speed across the ground stays at or under `dv_soft[2]` and his rise at or under `vy_max`. A second guard: what
  pushes have added lately is a sum that fades with `knockback.cap_window_s` (1 s time constant), and the next push gets only
  `dv_soft[2]` less that sum. Bolts every two steps on a man pinned to a wall no longer drive him through it or up it. A push on
  a wizard already thrown and in the air counts `knockback.flier_k` (0.5). Every part of a thrown wizard (not only the trunk) gets
  continuous collision while he flies. `dv_soft` is now [5.5, 0.35, 7.0] (was [6, 0.35, 8]): the great earth bolt's throw was
  8.4 m, above the 3-7 m target.
- **He folds at the hit** (`Knockback._weights`, `_spin`). The push is no longer the same velocity on every part. Across the
  ground, a part's share goes with its height, from `height_k[0]` (0.6) at his lowest part to `height_k[1]` (1.35) at his head,
  and the arms take `arm_k` (0.6) of their height's share, so they trail. The lift goes mostly to the hips and trunk
  (`lift_k` = [0.3, 1.0]). Each share is renormalised so that the parts' momenta still sum to M x v. The trunk is pitched back
  about the axis square to the push (`pitch_radps` = [4, 4, 6, 9.5] rad/s by tier). The fly's lift went from 0.6 to 0.45
  (`tier_lift`); the arc comes from the pitch and the trunk's lift.
- **Rock is an upper-body flinch**. The share at the hit point is `rock_point_share` (0.6) for a rock (0.25 above). The head
  takes `head_snap` (0.08) of a rock's or a stagger's push. Standing, `Fighter.reel` now also leans his trunk back by `tilt_deg`
  (24 deg rock, 26 deg stagger) about the same axis, reached in a fifth of `tilt_s` (0.45 s) and taken back by its end. The
  balance controller follows it about halfway: about 12 deg at the trunk.
- **Stagger reads from the caster's view**: the trunk leans back, the head snaps, the arms go slack
  (`Fighter.slack_arms`: `arm_slack` = 30% of their strength while he reels, then back to full over 0.3 s), and the forearms flare
  out sideways (`arm_flare_mps`, the two cancel). The feet slide with dust (bible 6.4): a puff at each foot every
  `dust_every_s` (0.2 s) while he reels, about 3 per foot. The dust is drawing only (`Fx.burst("dust")`, colour `dust_rgba`).
  Knockdown and fly slack the arms for 0.3 s, back over 0.3 s.
- **Fairness**. `KnockbackModel.tier_for` works out the tier the push would have had with fire's push (`tier_ref_k` = 1.15)
  while standing. The school's extra push and the jump's `air_k` still carry him further. They can lift that tier one step
  (rock to stagger, knockdown to fly), but never a stagger to a knockdown. A point hit knocks down only from `hit_down_dv`
  (3.5 m/s). A blast still knocks down from `tier_dv[1]` (2.5), since a blast sweeps all of him. A stagger's push is held to
  `stagger_dv_max` (2.6 m/s, x1.5 in the air): a step or two, never a slide. `down_s` is now [1.2, 1.4] (was [1.4, 2.0]).
  Result: no uncharged medium bolt of any school knocks him down through knockback, standing or in a jump.
- **Air against telekinesis**. An air bolt splays his limbs from the hit point (`air_splay` = 0.6 of a blast's spread): things
  scatter. Telekinesis is unchanged: a grip, a lift and a hold, then the whole body thrown as one piece.
- **Loose pieces** (his hat and plates, Wrecksmith's plate rule through `Chunk.spawn`): within 1.5 m of a thrown wizard they are
  held to `loose_cap` = [1.3 x his push across the ground, 3 m/s up], so they fall near him.
- **Sound**: each push plays Wrecksmith's body blow (`Sfx` "thump" for rock and stagger, "thud" for knockdown and fly), at a
  level by tier (`sound_gain`). Landings and bodies meeting play "thud". The Breakables keep their own break sounds.
- Thrown wizards strike props from the trunk and from the head (pitched back, his head and shoulders lead into what he meets).

### 9.2 Predicted (59.3 kg; KnockbackModel, docs numbers)

| spell | J (N s) | school | standing | in the air | through the Ward |
| --- | --- | --- | --- | --- | --- |
| small fire bolt | 12.6 | x1.15 | 0.49 rock | 0.73 rock | 0.24 rock |
| medium fire bolt | 31.0 | x1.15 | 1.20 stagger | 1.80 stagger | 0.60 rock |
| great charged fire bolt | 138.0 | x1.15 | 5.35 fly | 6.39 fly | 2.60 stagger |
| small air bolt | 10.1 | x2.50 | 0.85 rock | 1.28 stagger | 0.43 rock |
| medium air bolt | 24.8 | x2.50 | 2.09 stagger | 3.14 stagger | 1.05 stagger |
| great charged air bolt | 110.4 | x2.50 | 6.83 fly | 7.00 fly | 2.60 stagger |
| medium ice bolt | 49.7 | x1.15 | 1.93 stagger | 2.89 stagger | 0.96 rock |
| medium water bolt | 62.1 | x1.75 | 2.60 stagger | 3.90 stagger | 1.83 stagger |
| medium earth bolt | 86.9 | x1.45 | 2.60 stagger | 3.90 stagger | 2.12 stagger |
| great charged earth bolt | 386.4 | x1.45 | 7.00 fly (cap) | 7.00 fly | 6.88 fly |
| Burst M (24, r 2.4) at 0.5 / 1.5 m | | x1.15 | 2.58 knockdown / 1.22 stagger | 3.87 knockdown / 1.83 stagger | |
| Burst L charged (106.7, r 4.43) at 0.5 / 1.5 / 3 m | | x1.15 | 7.00 fly / 6.93 fly / 4.68 knockdown | 7.00 / 7.00 / 6.03 fly | |

(dv in m/s after the caps.)

**Not knockback's:** a medium earth bolt (87 N s) and the third of three medium water bolts in a row still put him down
through `Fighter.apply_hit`'s own rule. That rule is Wrecksmith's accumulated stagger: past 0.95, a blow of 22 N s or more
fells him (`fall(1.5)`). It comes from the blow's damage, not the push, and it is on main. The fairness of heavy
medium bolts on that side belongs to the balance pass and the earth executor.

### 9.3 Measured (tests/test_ordan_knockback.gd, open ground)

- **Rock** (small fire bolt): trunk 9 cm, feet 8 cm, head up to 25 cm, trunk lean 11.8 deg (the bar: head at least 10 cm and
  the trunk at least 8 deg, from the duel camera).
- **Stagger** (medium fire bolt): 0.38-0.41 m, trunk lean 16 deg, head 0.55 m, at least 4 dust puffs.
- **Great charged fire bolt**:
  - trunk lean 31 deg at 0.15 s; at 0.3 s his head has gone 2.1 m, his feet 1.0 m;
  - 0.6 s in the air, 3.1-3.7 m of travel;
  - standing again within 3 s (Wrecksmith's rise after `down_s[1]` = 1.4 s).
  - Thrown into the wood screen at 2.2 m, he breaks it (J 46 N s).
- **Caps** (each case below):

| case | trunk speed across the ground | outcome |
| --- | --- | --- |
| four Bursts in one step | at most 6.6 m/s | |
| two large charged Bursts in one step | 5.9 m/s | |
| three great bolts 0.15 s apart on a flier | 5.3, then 6.9, then 7.0 m/s | |
| a great earth bolt every two steps for 1 s at the east wall | 7.5 m/s | every part stays at x <= 9.93 and y <= 3.1 |

  In every case, every attached part stays inside the courtyard and below its 4 m wall.
- **Fairness**: three medium water bolts 1.5 s apart give three staggers (one fall, at the third, is apply_hit's own; see 9.2).
  A medium air bolt and a medium water bolt in a jump are staggers.
- **Unchanged**: the mid-air bolt (1.52 m against 0.41 m standing), the Burst at three distances, air and water against fire,
  the Ward halving, and the shoulder turn (27 deg against 4).

### 9.4 Hitstop, the camera kick and the victim's camera (the film)

FeelService (bible 6.1, 6.2) is on the VFX branch only, so it is not merged here. The film (`tests/knockback_film.gd`) loads it
when `res://scripts/ordan/vfx/feel_service.gd` is in the build. The deliverable was rendered on a copy of this branch with
`feel_service.gd`, `vfx_data.gd`, `vfx_seed.gd` and `data/vfx.json` from the VFX clone, in OFFLINE mode.

- The stop's class comes from the hit's momentum.
- The stop starts on `Knockback.pushed`, in the physics step that put the impulses on the parts, so the stop releases them at
  full speed.
- The duel camera gets the caster's release kick.
- The victim's own camera gets a kick away from the hit by tier: 0.5 deg for rock and stagger, 1.0 for knockdown, 1.5 for a
  throw, with FeelService's 2 deg clamp. It also gets trauma.

The victim's camera sits over his shoulder toward his foe. It follows his head with smoothing (time constant 1/6 s). Its way is
fixed per segment, it looks at a point, it never spins with him, and its roll stays 0 (only FeelService's shake rolls, at most
0.3 deg).

Online there is no hitstop (Guy's decision in the bible), so the push and the kick alone must sell the hit. That is what the
rock flinch and the stagger lean are for.

The film (`knockback.mp4`) is a 2x2 grid: the duel camera (the caster's), the side camera, the victim's own camera, and a
legend pane with each segment's pushes and impacts as the film logged them. The sound is from the duel run. There are ten
segments:

1. rock
2. stagger
3. the great charged bolt into the wood screen
4. a Burst between two wizards
5. mid-air: side by side across the side camera, square to the push, a chalk line at each start and ticks every 0.5 m, held
   on the end positions
6. the Ward
7. air beside telekinesis at the same momentum (110 N s)
8. the shoulder against the chest
9. a great earth bolt throwing him across into the low stone wall
10. a great bolt throwing him into another wizard

Deliverables (fix round 1): knockback.mp4, 37.9 s, 1920x1080 (the 2x2 grid, each pane 960x540, 30 fps), H.264 with AAC sound;
the three cameras are three runs of the same script, and their push, impact and landing logs are identical (the same
frames, the same numbers). knockback_sheet.png, 2560x3680: for each segment with a push, a duel row and a side row of eight
frames from -0.13 s to +2 s about its first push.

### 9.5 Checks

- Pure-logic suites: test_knockback_math 5/5 (`run_suites` 95/95).
- The physics gate in 11 chunks of at most 8 suites (each suite once: the runner's filter matches by substring, so suites
  whose names contain another's go in the same chunk), one Godot at a time: 513 ok, 0 failed. test_ordan_knockback is 9/9;
  GATE.min is now 513.
- Two pitfalls hit on the way, both outside the code:
  - An `override.cfg` left in the clone by an earlier film render set a 960x540 viewport. That moved the conducting probe's
    caster on screen by 600 px and failed test_ordan_conducting. The gate's own override.cfg fixes it; that file is
    git-ignored.
  - The runner counts a test as ok when a SCRIPT ERROR stops it partway. The screen test hit one: a broken Breakable can be
    freed, so it now records the prop's instance id.

### 9.6 On the wire

Unchanged from 8.5. The host decides the push (`NetMsg.KNOCK` {f, P, at, tier, t}). The fold, the lean, the arm slack and the
dust follow on every peer from the same tier and direction. The dust and the kick are presentation only. The cap's state (what
was added lately) lives on the host.

### 9.7 Open, for others

- **Severed pieces through walls** (not knockback's). In the critics' probes a forearm severed at t = 0 by a large charged
  Burst's wounds (after `blast_loose` had run, so knockback never pushed it) went straight through the perimeter wall at
  y ~ 2 m at a steady 5 m/s, and in another run through the floor. Every attached part and the trunk stayed inside. This is the
  collision of severed or blown pieces, on main: for the body/sever-anything and body/voxel-loss owners. A severed piece should
  keep the world in its collision mask, and continuous collision while it is fast.
- **For Guy**: can a wizard who is down (knocked down or thrown, about 1.2-1.4 s plus the rise) raise the Ward or cast?
  Knockback does not decide it and the casting side has no rule for it yet; it is his decision.

## 10. Fix round 2 (the critics' second findings)

### 10.1 What changed, by finding

1. **A tiny telekinetic hit floored him, and kept him down** (high). Telekinesis below a knockdown is now a hold, not a lift:
   `_grip` holds him `tk_hold_s` with his feet on the floor (only his drift and spin are stopped), then moves him at the
   push's own tier. Fighter.fall is never called for it. Only a knockdown or more lifts him (the "lift" grip, as before).
   From the grip until `cc_immunity_s` after he stands he is guarded (below). Measured: J 5 and J 20 keep him on his feet
   (0 steps off them; moved 0.07 m and 0.50 m). J 5 every 2.4 s for 12 s: on his feet 12.00 of 12 s, 5 grips.
2. **Juggling while he rises** (high). `Knockback.guarded(f)`: down, rising, gripped, or within `cc_immunity_s` after he
   stands (`_guards` keeps the clock from the moment he is taken off his feet). A push on a guarded man is a stagger at most.
   The old "re-fall while rising" is gone. On a man down or rising (`lying_k`) the push is at most 0.5 x tier_dv[0], with no
   lift and no pitch: a man halfway up, pitched, could not stand. `fall` is only called on a man standing, at a knockdown or
   more. Measured: a great bolt as he starts to rise is a stagger (tiers [2, 1]); a great push 0.5 s after he stands is a
   stagger.
3. **A bolt and a blast on the same part counted the push twice** (medium). HitQueue keeps each wizard's point events' J in
   quadrature (`pJ`) and passes it to `SpellHits.apply` as `point_J`. A point hit wins a distance tie with an area.
   The blast's push went through `on_blast` already. Soaked cloth scales a push once before `on_hit`.
   Measured: bolt alone P 71.30, bolt plus a Burst on the same part in the same step P 71.30.
4. **A ground blast at his feet did not push him** (medium). `blast_d` is the nearest live part's face distance, measured the
   way SpellHits.area measures. The way out runs from the blast's centre to his centre of mass (`com`). Measured: a Burst on
   the floor 0.3 m from his feet, radius 1 m: one push, 1.54 m, up 4.07 m/s.
5. **Telekinesis on a corpse or a severed part acted like air** (low). `_grip_dead`: the grip lifts the corpse (or the one
   part) at `tk_float_mps` for `tk_grip_s`. Then it throws it as one piece: every held part gets the common velocity plus the
   throw, its spin stilled. The grip then lets go over `tk_release_s`, the parts drawn to their common velocity, because the
   joints kicked the limbs apart in the first steps. Measured 0.07 s after the throw (J 62): the parts' largest deviation is
   0.19 m/s with telekinesis, 1.81 m/s with air.
6. **Process** (low).
   - The `HitEvent.push` contract field did not have the lead's OK, so it is withdrawn. `hit_event.gd` is main's again. A
     school's push rides as `ev.set_meta("knock_push", k)` (`KnockbackModel.set_push`; `event_k` reads it). The field can come
     back when the lead agrees.
   - main is merged (GATE.min 542 then; see 10.4).
   - "Every rune is different": the per-rune hook is on `combat/runes` (`Knockback.rune_push`, `own_push`, `rune_ward_k`).
     When it merges, its own "rising: fall again" branch must use `Knockback.guarded()` instead, or it brings juggling back.
   - Area events: `HitQueue.push_area` is the only way in for them (its doc says so). An area event that comes through
     `push` without a face vector logs a warning.
7. **The Ward did not keep him on his feet** (high). Wrecksmith's own `apply_hit` felled him when the blow's stagger passed
   0.95. That code is not ours to change, so a warded push sets `Fighter.keep_feet_t` (`ward_keep_s`). While it runs,
   Fighter.fall unforced is refused, and `_wards` keeps only `ward_stagger_k` of the stagger the blow adds. Measured: a
   warded great bolt is a stagger, 2.60 m/s, not down, standing at +1 s.
8. **He flew as a rigid plank, then stopped dead** (high).
   - Thrown, his legs take one flat share of the push (`leg_k`). His hips and knees go loose for a moment (`legs_loose`), so
     his legs trail behind the trunk's pitch (`pitch_radps` 8 for a throw).
   - The first `hip_lift_s` of a throw keeps his centre of mass's upward speed at the push's own, less gravity. It does this
     with impulses on the trunk and thighs, at most `hip_lift_max`, each part held under `vy_max`. The Fighter lost about
     0.8-1.3 m/s of it to the floor in the first steps. The lift goes into the hips first (`lift_k` 0.2 / 1.0).
   - Landing: no part goes up faster than `land_bounce_mps` for `land_hold_s`, because the floor's contact threw him back up
     at 3-4 m/s. He skids on (`skid`) with dust where the floor ahead is clear.
   - Measured: his trunk's apex is 0.24 m up, he tumbles 113 degrees, lands at 3.37 m and slides on 0.58 m, up 0.55 m/s
     after landing, 3 puffs.
9. **The rock and stagger tiers did not read from the caster's camera** (high).
   - Rock: Fighter.reel's lean peaks within `tilt_rise` (0.1) of `tilt_s`, with a `roll_deg` roll to the struck side, and
     `head_snap` is 0.12. Measured: his head moves at least 0.08 m within 0.1 s, at least 0.10 m in all, and his trunk
     leans at least 8 degrees.
   - Stagger: the step is `stagger_step_m` (0.5-0.95 m over the stagger's range) and the reel runs `2 x step / speed`,
     held to `reel_s`..`reel_max_s`. His arms flare forward and out (`arm_flare_mps`), and the turn is front-loaded
     (`turn_kick`) and given back over `turn_s`. Measured: a medium bolt moves him 0.60 m, his feet 0.44 m, his first foot
     lifts within 0.25 s, and he does not go down.
   - The off-centre turn: centre 4.2 degrees, right shoulder 25.6.
10. **The hitstop fell on an empty frame and the camera kick could not be seen** (medium, film). The stop now starts on the
    frame the orb touches him: the orb is held 4 steps, and a flash in the school's colour, with a light and sparks, swells
    there. The push lands as the stop ends. On a throw the duel camera kicks 1.2 degrees up over 2 frames and comes back in
    0.12 s. FeelService clamps the total at 2.
11. **Two thrown wizards got up through each other** (medium). `_rises`: a man about to rise whose trunk or hips lie in
    another live wizard waits `rise_wait_s`, and the two are pushed apart at `rise_part_mps`. Measured: the trunks are 0.68 m
    apart at the nearest while rising (7 rises put off).
12. **The victim's camera was hidden** (medium, film). A sphere cast (`CAM_CLEAR_M` 0.25 m) runs from his head out to the
    camera's place, against the world only (LAYER_WORLD: walls, columns, the fountain). The camera comes in before the
    world, and it cuts rather than sliding through a wall. Bodies, debris and rubble are not cast against.
13. **Hats flew off like confetti** (low). A rock holds the hat on (`WizardHat.hold_t`, `hat_hold_s`): no jolt test, and a
    blow on the head does not knock it off. From a stagger up, a hat that comes off is held once to `hat_cap` (x his push
    across, and up). Measured on a throw: the hat moves at 5.35 m/s across, his trunk at 5.96 m/s, and 1.92 m/s up.
14. **Glowing dust puffs, orange chips at his feet** (low). In the courtyard `Fx.lit_dust` makes dust shaded ("dust_lit":
    lit by the scene, darkened by `fx.dust_lit_dark`), and its grains are grey stone (`fx.dust_lit_grain_rgb`). A landing's
    debris is `chip_rgb`. This is a small change in the shared `scripts/game/fx.gd`, and it is off unless a map turns it on.
15. **The body sounds did not come through** (low). The `sound_gain` values are up (0.45 / 0.65 / 1.0 / 1.0). A knockdown or a
    throw plays a thump under the thud. A thrown man striking a prop plays the prop's own break or blow sound and a thud
    (`prop_sound_J`). In the film the release whoosh is 6 dB lower.
16. **The shoulder turn read late** (low). The turn is front-loaded: an angular kick at the hit (`turn_kick`), and Fighter.reel
    gives it back over `turn_s` with its own rise (`reel_turn_rise`), not at the lean's time.

### 10.2 Hooks (outside knockback.gd)

- `scripts/fighter/fighter.gd`, outside `apply_hit`:
  - `keep_feet_t`: `fall()` unforced is refused while it runs.
  - `legs_loose_t` / `legs_loose_k`: the leg drive is scaled down while it runs.
  - `reel(...)` has two more arguments, the lean's rise and the turn's own time.
- `scripts/ordan/wizard_hat.gd`: `hold_t`.
- `scripts/game/fx.gd`: `lit_dust`, and the kind "dust_lit".
- `scripts/spells/hit_queue.gd`: `pJ` and the `push_area` rule.
- `scripts/spells/spell_hits.gd`: unchanged.

### 10.3 Measured (tests/test_ordan_knockback.gd, open ground, 13/13)

| case | measured |
|---|---|
| small / medium / great bolt | 0.08 m / 0.60 m (feet 0.44, not down) / 3.95 m, 0.46 s in the air |
| medium bolt standing / in a jump | 0.60 m / 1.64 m |
| same J 31: fire / air / water / warded fire | 0.59 / 0.97 / 0.76 / 0.10 m |
| warded great bolt | stagger, 2.60 m/s, standing at +1 s |
| TK J 5 / J 20 | held, 0 steps off his feet, 0.07 / 0.50 m |
| TK J 5 every 2.4 s for 12 s | standing 12.00 s |
| corpse J 62, parts' deviation | TK 0.19 m/s, air 1.81 m/s |
| bolt alone / with a Burst, same part, same step | P 71.30 / 71.30 |
| ground Burst at his feet | 1 push, 1.54 m |
| throw: apex, tumble, slide, bounce | 0.24 m, 113 deg, 0.58 m, 0.55 m/s up |
| caps: trunk across / up, worst case | 6.89 m/s / 4.87 m/s (vy_max 4.5 + 0.6 allowed) |

### 10.4 Checks

- `run_suites`: 109 tests, 0 failed.
- test_ordan_knockback: 13/13.
- The physics gate, on this branch with main merged (86318f0): 84 suites in 11 chunks of at most 8, one Godot at a time:
  545 unique tests, 545 ok, 0 failed. `GATE.min` is 555: counted the way main's 542 was (the full gate in 4 chunks, where
  the runner's prefix filter runs test_verify_p3_1's `_foot` and `_warm` suites twice), that is 542 + the 13 here. The
  default 3-chunk run counts 545 (main's own would count 532 against its 542: the count depends on the split, not on us).
- Two tests failed only in one order of suites (column_topple, spell_hits, spell_never_hollow, knockback, verify_p3_1) and
  pass alone. Both are made robust in the test, with no change to the game:
  - `test_verify_p3_1` (column on a wizard, 1.6 m): it read "moved or still down" 5 s on, and in that order he had been
    put down and had risen where he stood (head 0.073 m off). It now also counts "put down at some point", which is
    what its own comment says the column does (`cover.topple_fell_J`). Knockback has no part in it: the column's blow is
    on no push record.
  - `test_no_juggling`, the "risen a moment ago" part: he did not stand within 8 s. It now turns his unforced falls off
    as the first part does and waits up to 16 s. In that order he stood at 10.6 s: see the stalled rise in 10.6.

### 10.5 On the wire

Unchanged from 9.6, with one difference: the school's push is no longer a HitEvent field. The host decides the push. A
guest needs only `NetMsg.KNOCK` (8.5) and the grip's start. `knock_push` is host-side meta and never goes over the wire.

### 10.6 Light hit at duel range and remaining checks

Run `godot --path . --resolution 1600x900 --fixed-fps 60 --write-movie rock.avi -- --probe rock_distance`.
The caster and target stood 12.006 m apart in the court. The actual lens was 12.715 m from the head at 62 degrees.
The probe puts a controlled 12.6 N s fire hit through the film's hit queue. It projects the head mesh and its pre-hit
position through the same camera each frame to remove camera kick. Distances refer to a 960 x 540 image.

| Capture | Peak in first 100 ms | At 200 ms | Final state |
| --- | ---: | ---: | --- |
| Physics alone | 0.21 px | — | standing |
| Hip roll on top of the simulated lean | 19.57 px at 50 ms | 0.53 px | standing |

The target is 15 px within 100 ms. The standing, unprotected wizard rolls the attached upper body, clothing and
grips around his hips. The angle scales with the horizontal push and the drawing settles by 205 ms. A ward, an
airborne hit or a stronger reaction skips or releases that pose. Feet, collision shapes, momentum and spell origin
stay with the simulation. Check rapid follow-up aim in human play as the head may briefly look offset from its collider.

Open items from the earlier film:

- **The mid-flight hip flex is still small** (about 23-33 degrees; the peak comes at landing). The plank is broken, not
  gone.
- **Wrecksmith's own rise can stall after a great throw.** In one test order he stood bent over (trunk tilt 1.0-1.6 rad)
  until his rise ran out, fell again, and rose a second time. It happens with no hit while he rises, so it is not the
  push. The juggling test turns his unforced falls off (`mods.unstoppable`; every fall Knockback makes is forced) so that
  it tests the push alone. This is for the Fighter's owner. Measured in the gate order above (a great fire bolt, J 100):
  his rise began at 1.21 s; at 3.0 s his trunk was at standing height (1.1 m) but bent 0.87 rad, and it bent on to
  1.83 rad by 10 s (rise_t 1, rise_stall cycling) before he came upright at 10.6 s. Nothing lay on him (his own wand
  0.7 m off). With his unforced falls on, Wrecksmith's restart (fall 0.4 after 3 x RISE_STALL) puts him down and up
  again, so a thrown man can take far longer than `down_s` to stand. A gameplay cost to look at before balance.
- **FeelService** (hitstop and kicks) is film-only. It is in the VFX branch's build and not on main.
- **`HitEvent.push`** waits for the lead's OK (10.1, item 6).

## 11. Runes in play (branch combat/runes)

Guy's order: "תוודא שכל רונה עושה השפעה אחרת, וגם שיהיה הדף תלוי בסוג הרונה". The design is section 2.10 and data/runes.json;
the build is `scripts/spells/rune_trap.gd` (RuneTrap, one node per rune):

- **wait**: up to `spell.duration_s.rune`; a FOE's foot (the lower end of a shin) inside the trigger radius and within `rune.step_h_m`
  of the glyph trips it (the caster and his side never do; a foot over it in a jump does not). Fighters by slot, no RNG.
- **warn**: `rune.warning_s` (the 0.1 s beat); with a RuneFx the burst lands on the effect's own burst frame (`attach_fx`: the
  SpellFx's on_impact is the trap's burst), so the picture and the push are one frame.
- **carve**: a rune is never carved where its push could throw a man off the map (DESIGN's ledge rule): `clear_of_ledge` steps it
  back toward the caster until no floor edge lies within `rune.ledge_clear_m` (rings of `rune.ledge_probe_dirs` rays every
  `rune.ledge_step_m`), and while its push runs a part whose next step would leave the floor loses its outward speed (the lip).
- **burst**: every body with a foot in the circle at the burst takes the rune (a foe who stepped out in the warning beat is let
  through: the rune fires empty): one blow per shin caught (`rune.leg_J[size]` x power, the school's
  damage kind, `can_sever = false`) through HitQueue -> SpellHits -> Fighter.apply_hit (voxels off the feet and shins, never a part
  off; the blades cut from outside the ring, `blades.rune_leg_k`), its statuses (one control at most, `rune.control_max_s`, the
  control immunity; a Ward aimed down `rune.ward_status_k` as long; the clock runs once a physics frame however many runes wait,
  and `RuneTrap.reset` clears it with the world), and its own push through `Knockback.rune_push` (the dir spec, k, `push_s`, the
  zone share). The push lands once his blows have landed (HitQueue's `landed`; at most `ceil(blows / per tick) + 1` ticks), so the
  chunks the blows cut fly with the body's speed before the push, not the push's. The blows' own push is switched off
  (`Knockback.own_push`): the rune's push is the rune's. The tier is `tier_of(dv)` capped by `KnockbackModel.tier_cap`;
  `tier_ref_k` is deliberately not applied to runes (DESIGN's rune tiers are the k column's own).
- **zones**: a spread push puts `share` (`rune.at_share`, or the dir's own) of every part's correction on its zone (fire: the hem,
  shins and thighs; water: the feet first, so the column visibly lifts him from below), the rest on the body; a stagger's step is
  deferred to the end of the column so the step does not bend its direction.
- **floor effects**: water leaves a puddle (`puddle_*` params: his grip x `puddle_friction` while a foot is in, soaked refreshed,
  his parts wetted through Matter); earth leaves its spikes standing as real Breakables ("RuneSpike", at most `spikes` (3) of `spike_slots` round the
  trigger foot at `spike_ring_m`, never past R + `spike_out_m`, never in the throw's sector or inside a body; fix round 8) for `spikes_stand`'s time, then they crumble. Both are on the floor, never on him
  (`"on": "floor"`). Burning, soaked and limp are read: soaked wets his parts, limp is the shins' own lost voxels.
- **holds**: ice pins each shin where it stood for the root (1.5 s) and pulls his trunk back to where it stood (`rune.root_hip_k`), so a
  foe who keeps walking stays rooted (his feet stray 0.04 m, his trunk 0.02 m); then the crown shatters out low at the shins.
  Telekinesis hangs him by the gripped ankle (lifted `hang_m` 0.45 m over `hang_rise_s` 0.45 s, turning slowly, held to 0.8 s), then
  throws him as one piece along the caster's carve aim; a throw below DOWN stands him back up first. An outside knockdown tears the
  root and lands a tier lower; the crown shatters with no push of its own (fix round 5); a hit on the hung foe drops him (the throw is
  lost).
- **the waiting glyph**: whenever there is a screen, RuneTrap draws a lit glyph for every school (`rune.look`: a segmented ring and
  bars, the air's dashed and unlit, the others lit): it breathes while it waits, fades with distance to `far_floor` (never hidden),
  goes white-hot and shrinks in the warning beat, and fades out `spent_s` after it fires. Its range is checked on the render
  (tests/runes_film.gd, `GLYPH_RANGE=1`, `rune.lab` film.range): a man's eye at 4, 8 and 15 m from the waiting glyph, the sRGB luma
  along its ring against the bare floor round it must stand `min_lift` over it at every range.
- **the look follows the mechanic**: `RuneFx.P.mech` (set by the trap at the burst from the hold he actually got): ice's frost crown
  shatters on the frame the root frees him; the telekinesis lens rises as high as the hand lifts him and lets go as it throws.
  Fire's pillar, water's geyser and the telekinesis lens rise under his feet inside the circle (`rune.burst_at_feet`), not at the
  glyph's centre: the pillar climbs his robe (fix round 3: on him it is one sheath of 18 tongues on the hem's 0.3 m radius,
  climbing over 0.3 s, `rune.fire` body; it was five separate tongues round him that read as candles), the geyser lifts him on its column; since fix round 2 earth's spikes and ice's crown
  do too (they erupted behind him); only air's gust stays on the glyph. The
  blades have no RuneFx yet (bible 4.5's TODO): the trap draws a placeholder ring that is seen at every range, and a ring of pale
  blades at the burst.

Measured (tests/test_ordan_runes.gd, in the gate, after runes fix round 3 and the merge of knockback fix round 2 (Knockback.guarded:
the no-juggling guard now also holds a man down or rising, and rune_push uses it); a dummy wizard walks onto
a medium rune on open ground, plain cast; push = the change of his centre of mass's speed over the push (the blades' too, since
fix round 2: the shins' speed read the cut, not the push), an impulse over the one tick it lands on (a standing man's support
spring takes a stagger's heave back on the next), a spread push over its spread, along the column; the tier is checked on his body:
a stagger steps his feet at least 0.15 m, a knockdown puts him down):

| rune | push m/s | off its dir | rise m | travel m | tier | hold s | on the body |
|---|---|---|---|---|---|---|---|
| fire (pillar) | 0.43 | 15 deg | 0.07 | 0.45 | stagger | - | feet step 0.42 m; the push leads on the hem |
| water (geyser) | 2.12 | 0 deg | 0.39 | 0.43 | knockdown | - | the feet lead the trunk upward by 1.84 m/s |
| earth (spikes) | 3.25 | 2 deg | 0.14 | 1.95 | knockdown | - | 5 of 7 spikes stand after him |
| air (launch) | 5.01 | 6 deg | 0.59 | 3.49 | fly | - | |
| ice (root) | 1.19 | 4 deg | 0.07 | 0.49 | stagger | 1.51 | walking on through it: feet stray 0.04 m |
| telekinesis (hang, throw) | 3.33 | 1 deg | 0.49 | 2.37 | knockdown | 0.81 | |
| blades (ring) | 1.26 | 5 deg | 0.08 | 0.43 | stagger | - | turn 47 deg; 46 voxels off, the largest piece 46 voxels (0.05 kg) |

Standing on it, by size (small / medium / great; every push within 25 deg of its dir, the tier the table's; leg voxels off):

| rune | push m/s | tier | leg voxels |
|---|---|---|---|
| fire | 0.23 / 0.36 / 1.28 | rock / stagger / knockdown | 22 / 34 / 48 |
| water | 0.49 / 2.08 / 5.39 | stagger / knockdown / fly | 21 / 34 / 49 |
| earth | 1.91 / 3.21 / 4.65 | stagger / knockdown / fly | 19 / 32 / 48 |
| air | 2.46 / 5.01 / 6.81 | knockdown / fly / fly | 20 / 34 / 48 |
| ice | 0.78 / 1.56 / 2.76 | rock / stagger / knockdown | 56 / 79 / 89 |
| telekinesis | 1.65 / 3.33 / 5.89 | stagger / knockdown / fly | 9 / 16 / 26 |
| blades | 0.63 / 1.25 / 2.32 | rock / stagger / knockdown | 53 / 58 / 58 |

Nothing severed in any run. A Ward aimed down takes earth to 1.95 m/s at 3 deg (a stagger) and halves ice's root (0.76 s); a foe who
steps out in the warning beat leaves the rune empty; a torn root still pushes (torn at 0.50 s: 1.56 m/s, as the timed release); a
rune carved 2 m from a ledge is moved back and the man thrown toward the edge stops 0.30 m short of it (one lip stop); the puddle
holds his grip at x0.30 and wets his shins through; three runes waiting at once run the status clock 1.000 s in 120 steps; the
caster walks over his own glyph and it waits, the foe after him trips it; two runs in fresh worlds give the same numbers.
Known gap: the stagger heave of a small earth rune is real on the push's tick but the standing support spring takes it back on the
next, so it does not show; Fighter's spring is not the runes' to change.
The film: tests/runes_film.gd (not in the gate; the 7 runes in play from the side, captioned with the numbers measured on his body).
Not built: the other 21 schools' own mechanics (portals, glass, the mirrored control...): they take their blows, statuses and push
from the dir spec only; the spell executor that carves a rune from a drawn glyph (P3-2); payload runes.

### 11.x Fix round 4 (the re-issued findings, 19 Dec evening)

The findings list was re-issued in full. Its code findings (rule 4's empty burst, ice's root against a walking foe and its torn
release, the ledge rule, the puddle and the standing spikes, the zones, tiers checked on the body at every size and under the
Ward, the status clock, the literals) were already fixed in fix rounds 1-3 above; re-checked here on the merged build
(gate test_compile, test_ordan_runes, test_ordan_knockback: 24 ok, 0 failed; run_suites 164 ok). What this round did:
- Merged origin/combat/knockback (09d5223: GATE.min 555) and origin/vfx/form-rune up to f5e8faf (the Rune critic's fix round
  1: chips thrown clear of the glyph, water's tapered mid-blue jet with a lit strip and droplets, earth's palette stone, ice's
  shatter, telekinesis rings at the trigger radius, the night academy set). Conflicts kept both sides: fire's sheath on a body
  over the critic's tongue shape, water's skin_gap before the lit strip, the critic's stone for earth (stone_rgb / stone_mix
  gone), the trap's telekinesis times with the critic's end_frames. Its WIP tip (3986efa: lab test and editor) is not taken.
- tests/runes_film.gd after the merge: the lab now draws no 3D before a take's CUT in, so the film turns it on in its own
  _play; and the lab's stage moved the foe to his 12 m spawn with the rune 1.5 m from him (earth's and ice's circles were
  under his feet at the carve: tripped at once), so the film keeps its own stage (rune.lab film.rune_m 5, foe_back_m 2.4).
- The film re-shot on the merged build (7 clips, 1600x900 at 30 fps, H.264 yuv420p, 40 s; the night academy set): every
  waiting glyph lit in its own colour and clear of chips, the white-hot tell on the step, fire's sheath on his robe and a
  burning hem after, water's broken light jet lifting him 0.38 m before he falls, earth's stone spikes on his feet and the
  standing crown, air's open gust throwing him out of the frame, ice's crown on his boots then the shatter and a step,
  telekinesis lifting him 0.50 m in the violet rings and throwing him, the razor ring closing on his shins and turning him
  48 deg (no piece of him leaves; the glyph goes out after it fires). Measured on his body in the film (push m/s, rise m,
  travel m, tier): fire 0.56 / 0.07 / 0.48 stagger; water 2.15 / 0.38 / 0.17 knockdown; earth 3.26 / 0.13 / 1.65 knockdown;
  air 5.03 / 0.53 / 2.88 fly; ice 1.60 / 0.06 / 0.53 stagger, hold 1.51 s; telekinesis 3.33 / 0.50 / 2.25 knockdown, hold
  0.81 s; blades 1.26 / 0.07 / 0.43 stagger. Nothing severed.
- Open: the walking ice step in the film took only 2 leg voxels (79 standing in the gate): the frost's blows land where the
  boot is at the burst and a boot in mid-stride takes the edge of it. The boots do not dip on the tell (no sink beat: moving
  the feet into the floor would fight the support spring); the tell is the glyph's flash and close-in. Air's throw leaves the
  side camera's frame.

### 11.x Fix round 5-6 (the critic's look findings, 20 Dec)

The rules findings were fixed in fix round 5 (commit bb5d185: allies chip at rune.ally_chip_J, ice's torn root a tier lower,
water's lift_m, hung takes draw and turn, a crater puts a glyph out, ice's frost surface chips, blades turn toward the cut leg).
The look findings, in code (tests/runes_film.gd shows them; RuneBodyFx draws what a rune leaves on the body it caught):
- One anchor for every school: the burst rises from the trigger foot's ground point (`RuneTrap.foot_point`, record.trip_foot;
  vfx_rune.json rune.burst_at_feet now has air too), and the waiting glyph collapses toward that point in the warning beat.
- The waiting glyph has its own life: each school's own symbol as its inner mark (RuneFx.template, not an asterisk for all), a
  per-school idle (fire flickers, water ripples, earth's mark drifts, air's dashed ring turns, frost creeps up and snaps back, a
  violet lens orbits telekinesis's ring, a bright notch runs round the blades'), and over its last 3 s it pulses 4x faster and
  dims (the countdown). tuning rune.look idle, last_s, last_pulse_k, last_dim.
- Razor Snare: the placeholder planks are gone; RuneBodyFx's ring of thin curved steel blades with a bright edge rises round the
  caught FOOT, closes on the shin in 0.08 s (2-3 frames at 30 fps), bites with a spark burst at the contact, then sinks. At a
  stagger the cut leg buckles him to one knee for 0.5 s (rune.react kneel, Fighter's own kneel), and the film walks him on for
  2 s after the burst so the cut leg's limp reads.
- Fire Snare: an ember edge with flames licking up each caught shin for the whole burn (BodyOverlay embers, its life the
  burning status's), and once the pillar's push has run (push_s) his free hand flies up before his face for 0.7 s (rune.react
  cover, through Fighter.control: never the wand hand, so it takes nothing he draws with; the gate checks no other rune does it).
- Wind Snare: open pale streaks trail his trunk and hands through the flight (air: open, unlit, never a closed ring); the side
  camera pans after his centre of mass (film.follow_hz, at most follow_max_m) so the landing stays in the frame.
- Mind-Hand Snare: at the hang's end a violet pulse opens round the gripped ankle, a closed violet ring holds round his trunk
  through the throw and drops small closed rings along his path. In the film the caster carves it from behind the foe's walk
  (film.caster_behind), so the throw along the caster's aim (DESIGN) carries him on past the glyph while air's gust throws him
  back out of it: opposite ways on the screen.
- Stone Snare: the standing spikes are the burst's stone (RuneFx rune.earth shades: a darker foot row, a lighter top row, a
  share of their own colour as light so no face reads black; runes.json spike_rgb gone) and grow out of the floor in 0.1 s.
- The reel: the foe sets off 1 s after the carve (was ~2.5 s), the take ends 2.2 s after the step (1.2 s after a release), and
  tools/runes_film_edit.py follows each take with a x0.4 slow-motion replay of its push (0.2 s before to 1.2 s after).
Not changed, and why: the standing spikes stay their 5 s (runes.json spikes_stand: DESIGN's cover, "the only rune that leaves
its weapon standing"); the burst's own spikes already rise a row a frame and sink after 26 frames. Air's launch angle stays
DESIGN's 53 degrees (lift 0.8; a medium rune lifts his trunk ~0.55-0.75 m, a great one ~1.2-1.6 m): a steeper launch is Guy's
call. The robe's hem is not cut at shin height by a separate rule: the blades' blows go through the clothes rule (cloth first).

### 11.x Fix round 7 (the findings re-issued, 20 Dec morning)

The list came back whole. Its rules findings were already in code (fix round 5, bb5d185) and its look findings in fix round 6
(72f88ed); re-checked on this build: gate test_ordan_runes, test_ordan_knockback, test_ordan_spell_hits, test_ordan_casting,
test_compile 37 ok, 0 failed; run_suites 166 ok, 0 failed. The ally lane (an ally's foot in a medium earth rune: 8 leg voxels
against the foe's 19), the torn root (4 m/s outside push on a rooted man: stagger, 0.97 m, its stored push 0.00 m/s), ice
16/16/16 leg voxels against earth's 19/32/48, the geyser's 0.01 / 0.39 / 0.87 m under lift_m 1.0, the hung wizard who cannot
start a stroke, the crater that puts a glyph out and the blades' turn toward the cut leg are all gate tests. What this round
changed, from the film re-shot on the round-6 build (it had not been re-shot since round 4):
- Stone Snare's standing spikes still read as smooth tan props beside the burst's blocky stone: `_spike_look` now builds them
  as the burst builds its spikes (RuneFx rune.earth: small blocks, spike_cells (3) across the foot, then 2, then 1 at wide_at,
  each block its own seeded shade at block_fill with jitter so the seams show, the foot row darker, the top lighter), one
  MultiMesh per spike, its palette colours read as sRGB (as linear they washed out to cream). tuning rune.look spike_steps
  gives way to spike_cells.
- The side camera's pan after a thrown man (air, earth) swung the set's near column, on the camera's side of the lane, across
  the landing: the film no longer draws the columns more than film.cam_side_clear_m (2 m) from the lane toward the camera.
- The reel's pacing: tools/runes_film_edit.py opens each take LEAD_S (1.4 s) before his step (the living glyph and his walk
  onto it), not at the carve (was ~2.2 s of waiting).
Still open, as before: the standing crown stands on the ring round the glyph and never under him (DESIGN: "none where a body
stands", cover), 5 s; air's 53 degree launch (a medium rune lifts his trunk 0.53 m in the film, 0.73 m in the gate's standing
test) is DESIGN's number, Guy's call; no game path carves a rune (P3-2 not on main) and wizards have no jump or dash yet, so
the warning-beat dodge test still teleports the stepper.

### 11.x Fix round 8 (the feel critic's film and the verifier, 20 Dec)

Rules:
- **Charge pushes more, never less.** A rune's own push on a man it has just caught lands at its own tier (`Knockback.rune_push`
  `fresh`: the juggling guard is for a man already down or flying before it burst, not for the burst's own blows, which had
  knocked him down a frame earlier and capped a charged rune's push at a stagger). Gate (test_push_grows_with_size): every MVP
  rune at sizes 0-2 x charge 1 / 1.5 / 2.5, tier and push non-decreasing with power (push within 0.15 m/s; the blades by their
  twist), nothing severed, the legs working (>= 0.3) unless the size cracks bones (earth great).
- **Leg damage capped**: the legs' blow impulse is `min(leg_J[size] x power, rune.leg_J_max)` (24 N s); the blades at most their
  `rune_max_size` (medium) whatever the size or charge (voxels off at most 1.25 x medium's, a piece at most `blades.rune_piece_max`);
  a rune's blow cracks no bone below its `vox.crack_size` (`bone_safe` hit key, Fighter.apply_hit).
- **Each rune takes voxels its own way** (runes.json `vox`, through `Chunk.style`): fire chars (dark tint, small 2-voxel crumbs
  falling slow), water and air sand-blast (1-4 voxel chips flung fast), earth craters (one wide heavy crater), telekinesis squeezes
  (a crush radius scaled by the blow), ice shatters (pale rimed 2-voxel shards), blades slice (their own cut). Gate: every pair of
  MVP runes differs in count, mean piece size or colour (`_vox_differ`; the old `_differ` no longer counts statuses).
- **HitQueue** never merges a rune's own-push blow with another event (the merge had carried `own_push` off).
- Magic numbers in rune_trap.gd (flicker weights, spike seeds, grow start) are named constants.

Body and burst:
- **Fire**: the column's updraft lifts him `updraft_m[size] x power` (0.14 / 0.28 / 0.42 m, held to 0.6; his legs let go as in
  a jump), then the heat drives him back (`rune.react` recoil: 0.9 s at 1.1 m/s through his own legs, his free hand up). Medium:
  rise 0.22 m, travel 0.81 m, stagger. The pillar wraps him: banded core / body / edge / dark tip, the tongues on the camera's
  side thinned (`front_deg`, `front_k`) so he stays visible.
- **Stone**: the spikes rise only round the trigger foot inside the glyph (above), in the floor's own slate (`rune.earth floor`).
- **Ice**: shards are crystals (tapering to a white-rimmed point, leaning 24-48 deg), frost creeps up the rooted boots
  (BodyOverlay "rime"), and he fights the root: his facing swings `struggle_deg` (28) either way through his own trunk while his
  boots stay locked (34 deg peak to peak at medium, feet stray 0.06 m), his arms flailing.
- **Razor**: the ring at the shin (rises to 0.38 m), closing from 1.1 to 0.7 m across over 0.3 s, spinning 2.5 rev/s, biting 0.35 s
  with glints; a stagger twists him 3/4 of `twist_deg`; he limps on the spot (film: 0.6 s of walk-on).
- **Thrown poses** (`rune.pose`): a knockdown or more slackens his arms and windmills them (thighs too in the air) for up to 0.9 s;
  on landing his limbs settle one after another (legs, trunk, arms, head last). Air tumbles him backward (`tumble_dps` 300 / 480
  at knockdown / fly x power up to 1.5: his trunk 167 deg from upright at a medium fly, feet over his head); telekinesis's throw
  leaves his limbs trailing (`trail_k` 0.3 of the throw's speed moved from limbs to trunk, momentum kept).
- **Contact**: a flash held 0.15 s at the trigger foot with a ripple running out over the floor (air's pale and unlit).
- **Film**: captions say what the screen shows; a range clip opens the reel (the waiting rune from 4, 10 and 20 m).

Still open: P3-2's cast-to-carve wiring (no game path carves a rune on this branch), payload runes, the chaos roll, and the 21
non-MVP runes' own mechanics (data only).



### Recovery and simultaneous hits on Windows

A point hit wins a distance tie against an area centred inside the same part. Both still
contribute to damage. Only the point hit contributes to the second push, irrespective
of insertion order. A fresh point hit on a severed part moves just that loose piece.
Earlier queued hits on that part expire when it comes off.

Telekinesis checks the recovery guard from every school. On the floor and while rising,
only a horizontal nudge up to the same lying cap applies. It cannot renew the existing flight,
grant immunity to the owner of a loose limb, or leave a standing target in continuous collision mode.

A flying hat clears its own wearer after `wizard.hat_clear_s` and leaves with the arena.
With this change, the minimum stagger step is 0.50 m to retain the intended medium fire travel.

## The aimed throw smashes (Guy, 31 Dec: "even harder into things")

Only the aimed throw of the social rooms (`PartyThrow.eligible`), only while `party.smash.on`. `scripts/duel/party_smash.gd`;
all numbers under `party.smash`. A flight that has no `smash` record (every other push, ranked, exams, cup, campaign) goes
the old way through every line of `Knockback`.

- **The snap.** Speed by the Bolt's own push (`throw_mps`), with a cap of its own in `_cap`; in the last `wind_s` of the hang he
  is drawn back, then goes, the held part first.
- **Furniture** leaves him `carry` of his speed; its pieces fly by the blow (`fling`, N s, so a guest's fly the same) and may
  strike `chains` other props.
- **Stone.** `blow` leaves a wall's or a floor's block (`holds`, from `holds_l` litres) `hold_frac` of itself at the first blow: it
  loses chunks, its neighbours chip (`answer`), he sticks to it (`stick_s`) and goes down along it. Anything slighter takes all
  of the blow; if it goes he flies on through it with `stone_carry`.
- **The floor.** `skid`: he ploughs; the line is drawn on every machine from one cue.
- **The bill of hit points is CrashWounds' as before**; only the mark is bigger (`wound`).
- **Time.** `lie_s` counts from the grip to the first move to rise.
- **Wire.** `Knockback.smashed` -> `["smash", 0, what, at, dir, mps]` (DuelWorld) -> `PartySmash.show`: picture, sound and camera.
  No hitstop. FeelService keeps the player's motion setting.

- **What falls on him** (`under`: FallingBlock, FallingShaft) is on the same bill, breaks no bone and spares a leg that is bad already.
- **However often he is thrown** (`mark`, `spare`, `spent`, `grips`): the Bolt that grips, the crash, the floor after it, what falls on
  him and a man he is thrown against are one move. None of it cuts a spinal cord (`Fighter.cord_mark`, `cord_back`: the voxels of the
  spine it tears out never count, so the next scratch there does not cut it either), the gripping Bolt takes no part off
  (`grip_spares`), a leg that is bad takes no more, a broken pelvis counted in, and the pelvis breaks only on legs that still carry him
  then (`pelvis_least`). In a landing on his feet (`Fighter._land_hard`) the good leg takes its own half, never the bad one's as well.
  Ranked, exams and the campaign have no such throw: as before.
- **The Bolt that grips takes hold, it does not dig** (`light`; `party.smash grip`): it tears the cloth where it has him and takes up to 16
  voxels of what was his skin (`VoxelPart.skin_at`), at most 3 hit points, and nothing of his head. Its push is the whole Bolt's. Before,
  each Bolt dug on in the hole of the last one until his bowels ran out.
- **One throw has one bill** (`toll`, `mark(f, part, h)`, `spare`; `party.smash toll`): crash, floor, falling stone and the landing on his
  feet together take at most 20 hit points of his trunk and 20 of his head, 13 % of the voxels of his trunk and 3 % of his head, never his heart or brain
  (`Fighter._within_toll`), and start at most 3 of bleeding, over all his parts. 4 x (20 + 3) is less than 100, and 3 of bleeding is 12 of
  100 blood in 10 s: FOUR THROWS IN A ROW NEVER KILL A SOUND MAN, from the fifth on he may die. The bill is opened by `launch`; who is hit
  by a flying man has one of his own. A new blow that belongs to a throw must go through `mark` and `spare` too, else it is not on the bill.
- **Up** (`up`): followed until he stands straight. Past `lie_s` he is helped up and turned upright; what he leans on lets him a step
  away; pieces of the wreck, and his own arms against his own body, do not meet him until then (`_past`, `_arms_free`, `done`).
- **The ward** (`fence`): no part of him goes into it further than its own skin.
- **The step's cost.** `warm`: while he hangs, the models on the line of his flight are read and their pieces' shapes worked out,
  `WARM_US` a step; the room's own benches and urns when it is furnished; a hall's files of block pieces on a thread while the two bow (`read_ahead`). A smash's wounds come every fourth step, the robe two steps later.
- **Light.** Pieces keep the whole's render layers (`Breakable.lit_layers`), else the wizards' key light turns them white; flying chips:
  `DustFx.grit`.

Measured by `-- --probe harder_probe` and, over edges, corners and every room, `-- --probe harder_edges` (LIST=arena:mode:seed,...);
tests in `tests/test_party_smash.gd` and `tests/test_crash_wounds.gd`. `tests/test_party_evening.gd` (beside the gate, about two minutes) plays
throws, the maps' own things, falls through the floor and rounds that end in the middle of them on all seven maps in one process.
