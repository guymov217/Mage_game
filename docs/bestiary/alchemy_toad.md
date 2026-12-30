# Alchemy Toad (`alchemy_toad`): detailed design

**The story's fight (25 Dec, [living_fights.md](living_fights.md)):** after the first right answer the fight goes on: its brews decide what its leaps do.

DESIGN: "הבסטיארי הקסום" (table row and "קרפדת אלכימיה: העיצוב המפורט"). Data: `data/creatures/bestiary/alchemy_toad.json` (every number). Trial chapter 7. Disrupts: **the school and the mix (what you cast comes back brewed with what it ate before)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

The alchemy lab's familiar drank from every flask it could reach until its belly turned to glass. Spells that fly into its open mouth go into the jar, brew with whatever was there before, and come back out as a spit. It is the creature that teaches the grammar's order rule (subject then payload) and the rhythm channel (three spells fast make it burst).

## 1. Concept, silhouette, matter, readability, colour

A dull olive toad (nothing on its skin is saturated) carrying the brightest object in the room: a glass jar whose potion shows, in layers, the school colours of what it swallowed. The player can read the next spit through the glass: each school's layer has its own particle shape as well as its colour (critique L3), so two near colours never read the same.

**Potion layer shapes:** fire: rising spark triangles; water: round bubbles; earth: sinking square grit; air: spiral fizz streaks; ice: floating hexagon flakes; lightning: zigzag filaments; telekinesis: slow violet rings with a dark heart; levitation: motes drifting up; metal: heavy round beads that sink fast; psychic: pulsing dots; shadow: smoky wisps that hide the layer under them; necromancy: tiny bone chips; life: sprouting seeds; blood: dark droplets; arcane: never a layer (never swallowed); time: never a layer (never swallowed); gravity: grit that falls in spirals; space: pinprick stars; alchemy: crystals growing; size: bubbles that grow and shrink; illusion: shapes that flicker and vanish; sound: ripples on the layer's top; nature: leaf flecks; light: bright points; animation: bits that twitch; beasts: feathers and fur; chaos: shapes that change every 0.5 s; blades: tiny sharp slivers.

- **Silhouette:** a squat warty toad as wide as a barrel, a big glass jar for a belly with a brass rim at the neck and a scholar's stole over its shoulders; the potion in the jar glows in the colour of the spells inside
- **Original:** not a frog prince or a familiar from a story: a lab animal that drank from every flask until its belly turned to glass; the jar is the mechanic
- **Size:** 1.449 x 0.966 x 1.008 m (voxel 0.021 m). From the foe camera at 12 m: 70.4 x 46.9 x 49 px (minimum 10 px).
- **Accent:** `glints`, `eyes` cover at least 0.08 of the silhouette at L* >= 82. Accent family: rose quartz (eyes and glass sheen); no other creature in the bestiary uses it.

| key | colour | role |
| --- | --- | --- |
| hide | `#5f5a38` | olive warty hide |
| warts | `#7c7448` | lit warts |
| hide_dark | `#3e3c26` | shadowed hide and folds |
| belly | `#a89a6a` | pale throat and underside |
| stole | `#46304f` | the scholar's stole (dull plum velvet) |
| brass | `#6a5038` | the jar's rim and the charm |
| glass | `#6a7470` | the jar's glass shell |
| potion_idle | `#706a4c` | an empty, murky potion (before it has swallowed anything); was #7a6a4a, 9.7 CIE76 from earth |
| glints | `#fbc0e9` | rose sheen on the jar's glass (accent; was #ffddcc, 12 from the Ward, critique M6) |
| eyes | `#fdc1d7` | the bulging rose-quartz eyes (accent; was #eeccaa, 11 from the Ward) |

## 2. Body plan and rig

**Inside:** never hollow: warty hide over toad flesh and light cartilage bones (it bleeds a dark green-brown ichor); the jar is a thick glass shell (3 cells) full of liquid potion, never less than 40% full (it refills from its body); a cut into the jar cracks the glass and lets the potion out

Real flesh and cartilage (it bleeds), a glass jar that cracks and breaks, legs and a head that sever in two stages, a tongue that a cut takes off while it is out. The mouth is the puzzle, the jar is the kill, the rest is just a toad.

- **The swallow (critique H5):** critique H5: the swallow is physical and happens at the mouth. A spell (matter or energy) that enters the mouth zone while the jaw is open is gulped: its momentum still pushes the toad (dv = 2 J / 31), solid matter stays visible in the jar (a stone sits in the potion, ice floats, metal sinks), and it counts toward the overload. A spell that strikes the jar's glass but not the mouth cracks the jar (voxels by its kind: matter chips, lodges or bounces; fire crazes; a blunt hit stars the glass) and is not swallowed. So aiming at the jar is a choice: the jar is the way to kill it, the mouth feeds it. The mouth zone is 0.42 x 0.28 m (20.4 px at 12 m), 0.3 m deep. Gape: the jaw opens (gape pose, 0.6 rad) while it faces a wizard who is drawing or holding a charge, and for 1.0 s after a spit; shut, nothing is swallowed. Never swallowed: time, arcane, psychic (critique L2: time and arcane act on the jar (rewind, empty), psychic on its mind; they are never swallowed and never a layer).
- **Deformation:** critique M4: the throat's 1.4x is the throat-sac sub-body sliding out on its slider (a real collider); the cheek bulge and the slam's 1.15x swell are visual-only mesh scales on the head and body voxels, the colliders unchanged

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| body (root, with the jar) | 18 | flesh, cartilage, glass shell, liquid potion | root | the jar breaks at 50% of its cells (dead); the body can be cut in two (flesh, bone, potion spill) |
| haunches (2) | 7.0 | flesh, cartilage | hinge on `body`, axis x, limit 1.3 rad, kp 220 / kd 14 | two stages (deep cut or broken, then off): without a haunch it cannot hop and crawls at 0.6 m/s |
| arms (2) | 3.0 | flesh, cartilage | hinge on `body`, axis x, limit 1.3 rad, kp 120 / kd 8 | two stages; without an arm it lands lopsided (turn rate halved) |
| head (eyes, tongue) | 2.3 | flesh, cartilage, the tongue | hinge on `body`, axis x, limit 0.8 rad, kp 160 / kd 10 | two stages; off = dead. The tongue is cut off by one cut while it is out |
| jaw (with the mouth zone) | 0.4 | flesh, cartilage, a wide lipped mouth | hinge on `head`, axis x, limit 0.9 rad, kp 90 / kd 6 | goes with the head; a cut across the mouth splits the lip (it still gapes) |
| throat sac | 0.3 | thin stretchy hide over a potion-filled sac | slider (0 to 0.12 m out and down) on `head`, axis z-y (out and down), limit 0.12 m, kp 400 / kd 20 | pierced, it leaks potion and cannot swell (no spit until it heals 5 s) |

- **Total mass:** 31 kg. **Wear rule:** dies when the jar breaks (50% of its cells), the head comes off, the overload bursts it, or 60% of its flesh is gone. A spell that enters the open mouth is swallowed (the mouth zone); a spell that hits the jar's glass cracks it; everything else hits hide and flesh normally (x1.0)
- **Poise (pushes on it):** 31 kg on four feet: dv = 2 J / 31, so a medium fire bolt (31 N s, dv 2.0) staggers it a hop back; a medium air bolt (x2.5) on its flank or back tips it on its back (knockdown); a great charged bolt throws it. A swallowed spell pushes it the same way

| how it died | what it leaves |
| --- | --- |
| overload | the jar explodes, the toad flops deflated in a potion puddle that keeps the mixture's effect 8 s; glass shards lodge in whatever was near |
| jar broken | the glass breaks, the potion pours out, the toad collapses |
| burned | the hide chars and blisters, the legs curl |
| frozen | a frozen statue that shatters on a blunt hit into frozen flesh and jar shards |
| cut | head or trunk cut: flesh, cartilage and potion at both faces |
| always | the brass jar rim (in the trials it flies to the book) |

## 3. Animation set

The hop is physics (impulses on the root and haunches) with IK feet at the crouch and the landing, so it lands on steps and debris correctly; the potion sloshes as a shader on the jar's liquid voxels. Tipped on its back is a real state: the jar faces up and it cannot swallow.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| hop | 0.65 | 1.7 | crouch 0.35 s (haunches fold, IK feet planted), launch 2.25 m/s up and 2.4 m/s forward by real impulses on the root and haunches (0.46 s in the air, 1.1 m), legs trail, land on IK feet with a belly jiggle and a potion slosh |
| walk | 0.5 | 0.8 | alternating legs with IK feet, when it repositions a little |
| pivot | 0.0 | 0.6 | turns on its hands up to 1.5 rad/s, or up to 45 degrees in a hop |
| long_jump | 3.7 | 0.9 | a 2.2 m escape jump when a wizard is within 1 m behind it |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 0.8 / 2.4 | 0.2 | keyed + procedural | variants: throat pulse (the throat sac swells and falls at 1 Hz), blink (a slow double blink), stir (the potion swirls in the jar, the toad looks down at it) |
| locomotion | 0 / 0.35 / 0.81 / 1 | 0.1 | keyed + physics impulses + IK feet | crouch, launch, flight, land and settle; walk with IK feet |
| turn | 0 / 0.3 | 0.1 | keyed + IK feet | pivots on its hands, the feet step round |
| alert | 0 / 0.2 / 0.4 | 0.1 | keyed | the eyes swivel to the wizard, the throat swells, it turns its jar toward him |
| attack_anticipation | 0 / 0.3 / 0.65 | 0.05 | keyed | base keys of the spit; every attack has its own track in attacks.<id>.anim: spit (the throat sac slides out, it rears, the potion column rises), tongue (head down, jaw wide), slam (deep crouch, a visual-only 1.15x swell, its shadow spreads) |
| attack_active | 0 / 0.15 | 0.0 | keyed + physics | the spit, the tongue snap, the slam hop |
| attack_recovery | 0 / 0.5 | 0.1 | keyed | it settles, the throat deflates, the jar level drops |
| swallow | 0 / 0.1 / 0.3 | 0.0 | keyed | the jaw snaps shut on the spell in the mouth zone, the toad is pushed by its momentum, a gulp ripples down the throat sac, the potion takes the new layer on top (solid matter visible in it) |
| overload | 0 / 0.4 / 0.8 | 0.0 | keyed | it freezes, the eyes bulge, the jar swells and crack lines race over the glass glowing in the mixture's colours, then it bursts |
| hurt_flinch | 0 / 0.1 / 0.3 | 0.0 | physics + keyed | the struck side jerks away, the eyes shut, a croak; the jar sloshes the other way |
| stagger | 0 / 0.4 / 0.7 | 0.0 | physics | it is shoved a hop back, lands splayed, gathers its feet (IK) in 0.7 s; a slam in its wind-up is cancelled |
| knockdown_getup | 0 / 0.6 / 1.6 | 0.0 | physics + righting torque | tipped on its back (X/Z lock off), legs kicking, the jar facing up (it cannot swallow from there), it rocks itself over in 1.6 s |
| death | 0 / 0.3 / 1.5 | 0.0 | physics + keyed by cause | by cause, as the remains table: overload: a burst; jar broken: it pours out and collapses; burned: a charred curl; frozen: a statue that shatters; cut: flesh, cartilage and potion |

### Attack pose tracks (critique C2)

Every attack has its own track in `attacks.<id>.anim` (data). Joint targets are radians on the rig channels below (a slider is in metres), root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the telegraph; active and recovery keys are seconds from the end of the anticipation. **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose telegraph is longer or shorter, the hold grows or shrinks by the difference and every key after it moves with it. The gate test checks that the last anticipation key equals the telegraph and that the hold survives on every tier.

Rig channels (limit, rad): `haunch_l` 1.3, `haunch_r` 1.3, `arm_l` 1.3, `arm_r` 1.3, `head` 0.8, `jaw` 0.9, `throat_sac` 0.12. IK feet are solved on top of the keyed leg targets while a foot is planted.

**Swallow and spit** (telegraph 0.65 s; hold 0.2-0.55 s; strike frame +0 s, contact frame +0 s; follow-through 0.2 rad overshoot, settles in 0.25 s). Tier telegraphs (`spit_telegraph_s`): trials 0.65, easy 0.8, normal 0.65, hard 0.5 s. the throat sac slides out and it rears (the hold, 0.2-0.55 s on normal; hard 0.5 s keeps 0.2 s of it); the spit snaps the head down and empties the sac with a recoil

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.15 | head -0.15, jaw 0.1, throat_sac 0.06 | - |
| anticipation | 0.2 | haunch_l -0.5, haunch_r -0.5, arm_l 0.3, arm_r 0.3, head -0.15, jaw 0.1, throat_sac 0.1 | [0, 0.12, 0] |
| anticipation | 0.55 | haunch_l -0.5, haunch_r -0.5, arm_l 0.3, arm_r 0.3, head -0.15, jaw 0.1, throat_sac 0.1 | [0, 0.12, 0] |
| anticipation | 0.65 | haunch_l -0.5, haunch_r -0.5, arm_l 0.3, arm_r 0.3, head -0.3, jaw 0.3, throat_sac 0.12 | [0, 0.15, -0.03] |
| active | 0 | haunch_l -0.5, haunch_r -0.5, arm_l 0.3, arm_r 0.3, head 0.15, jaw 0.9 | [0, 0.1, -0.06] |
| active | 0.15 | haunch_l -0.3, haunch_r -0.3, arm_l 0.2, arm_r 0.2, head 0.1, jaw 0.6 | [0, 0.06, -0.04] |
| recovery | 0 | jaw 0.3 | - |
| recovery | 0.5 | all 0 (rest) | - |

**Tongue lash** (telegraph 0.5 s; hold 0.15-0.4 s; strike frame +0 s, contact frame +0.21 s; follow-through 0.15 rad overshoot, settles in 0.2 s). head down, jaw wide (the hold); the tongue is a 6-segment chain launched at 12 m/s (contact at 0.21 s at 2.5 m); the reel-in braces the arms (recovery includes the 0.5 s pull)

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.15 | head 0.4, jaw 0.6 | - |
| anticipation | 0.4 | head 0.4, jaw 0.6 | - |
| anticipation | 0.5 | arm_l 0.2, arm_r 0.2, head 0.5, jaw 0.8 | [0, -0.03, 0] |
| active | 0 | arm_l 0.2, arm_r 0.2, head 0.3, jaw 0.9 | - |
| active | 0.3 | arm_l 0.5, arm_r 0.5, head 0.2, jaw 0.9 | [0, 0, -0.05] |
| recovery | 0 | arm_l 0.5, arm_r 0.5, head 0.1, jaw 0.4 | - |
| recovery | 0.5 | jaw 0.2 | - |
| recovery | 0.6 | all 0 (rest) | - |

**Belly slam** (telegraph 0.6 s; hold 0.2-0.5 s; strike frame +0 s, contact frame +0.9 s; follow-through 0.3 rad overshoot, settles in 0.3 s). deep crouch (the hold), launch, a 1 m apex at 0.45 s, the belly lands on the locked spot at 0.9 s; the arms splay 0.3 rad past their pose and the jar sloshes

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.2 | haunch_l 1, haunch_r 1, arm_l 0.8, arm_r 0.8 | [0, -0.12, 0] |
| anticipation | 0.5 | haunch_l 1, haunch_r 1, arm_l 0.8, arm_r 0.8 | [0, -0.12, 0] |
| anticipation | 0.6 | haunch_l 1.2, haunch_r 1.2, arm_l 0.9, arm_r 0.9 | [0, -0.15, 0] |
| active | 0 | haunch_l -1, haunch_r -1, arm_l -0.4, arm_r -0.4 | - |
| active | 0.45 | haunch_l -0.3, haunch_r -0.3, arm_l -0.6, arm_r -0.6, head -0.2 | [0, 1, 1.25] |
| active | 0.9 | haunch_l 0.6, haunch_r 0.6, arm_l 0.6, arm_r 0.6, head 0.2 | [0, 0, 2.5] |
| recovery | 0 | haunch_l 0.6, haunch_r 0.6, arm_l 0.9, arm_r 0.9 | - |
| recovery | 0.8 | all 0 (rest) | - |

**Overload burst (its death, with a tell)** (telegraph 0.8 s; hold 0.1-0.7 s; strike frame +0 s, contact frame +0 s; follow-through 0 rad overshoot, settles in 0 s). it freezes, the eyes bulge and the sac swells (the hold: cracks racing), then the burst throws its limp body (ragdoll from the burst)

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.1 | head -0.2, throat_sac 0.12 | - |
| anticipation | 0.7 | head -0.2, throat_sac 0.12 | - |
| anticipation | 0.8 | haunch_l 0.2, haunch_r 0.2, head -0.25, jaw 0.5, throat_sac 0.12 | [0, 0.05, 0] |
| active | 0 | haunch_l -0.8, haunch_r -0.8, arm_l -0.8, arm_r -0.8, head -0.6, jaw 0.9 | - |
| recovery | 0 | haunch_l -0.8, haunch_r -0.8, arm_l -0.8, arm_r -0.8, head -0.6, jaw 0.9 | - |

### Hit reactions and interrupts (the chapter 1-4 convention, critique C3)

- **Knock tiers** (`knock.tier_dv`, dv of its centre of mass): stagger from 1 m/s, knockdown from 2.5, fly from 5; below the first it rocks. tipped on its back), fly].
- **Interrupts:** a stagger or more interrupts any telegraph: the attack is lost and its cooldown restarts at half (a spit's swallowed potion stays in the jar); the overload is its death and cannot be interrupted, only defused by time.
- **Hurt flinch:** the struck part bends away by 0.25 rad per m/s of dv (capped at its joint limit), the parts beyond it follow as a lag chain (0.04 s each), and it sheds by tier (rock / stagger / knockdown / fly: 1 / 3 / 6 / 10; slime drops and wart chips per tier).
- **Per attack:** Swallow and spit: a stagger or more cancels the spit (the brew stays in the jar); Tongue lash: a stagger or more during the tell cancels it; a cut while the tongue is out severs it; Belly slam: a stagger or more in the crouch cancels the slam; Overload burst (its death, with a tell): cannot be interrupted (it is its death); a time hit during the 0.8 s removes the last swallow and defuses it.

## 4. Attacks

A ranged answer (the spit), a pull (the tongue), a crush (the slam), and the overload, which is its death and the player's goal, now with a 0.8 s tell.

### A1. Swallow and spit

- **Telegraph:** 0.65 s. the throat sac slides out (to 1.4x), the cheeks bulge, a glowing column of potion (in the colours and particle shapes you will get) rises into the neck, and it rears on its haunches, mouth toward the target
- **Range / area:** 0 / 8 m; a Bolt of brewed potion at the target's position at the tell's start plus 0.2 s lead
- **Timing:** active 0.15 s, recovery 0.5 s, cooldown 2.8 s.
- **Hit:** the spit is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Numbers:** power_k 1.15, spit_mps 14, lead_s 0.2, power_cap 1.5.
- **Voxels:** as the brewed spell
- **Effect:** a spell built by the grammar: subject = the school it just swallowed, payload = the school already in the jar (the order rule: "water then fire" is boiling water, "fire then water" is a steam blast), form Bolt, power x1.15; a first swallow with nothing in the jar is spat back plain
- **Counter / dodge:** sidestep, the Ward, or the counter glyph of the subject school (it is a spell, so it deflects); better, do not feed it: hit the jar, or its flank or back, never the open mouth
- **Draw-then-aim:** when you draw or hold a charge in front of it, it turns to you and gapes: the open mouth is the tell that it will swallow; aim at the jar or wait for it to shut
- **Interrupt:** a stagger or more cancels the spit (the brew stays in the jar)

### A2. Tongue lash

- **Telegraph:** 0.5 s. the head drops, the jaw opens wide on a coiled pink tongue tip, the eyes squint, a gulping click
- **Range / area:** 1.5 / 3.5 m; a straight line to the target's wand hand or chest
- **Timing:** active 0.3 s, recovery 0.6 s, cooldown 4.0 s.
- **Hit:** `HitEvent` kind `push`, 0.4 kg at 12 m/s; critique M3: the sticky tip's strike pushes away (m v); the pull toward the toad is a separate tether force (pull); can_sever false.
- **Push:** 4.8 N s -> dv 0.16 m/s: **rock**.
- **Pull:** the tongue reels in: a tether force of 950 N for 0.5 s on the struck part (net of floor friction about 1.4 m toward the toad); the toad braces with its hands, and on ice it slides toward him instead (force_n 950, pull_s 0.5, pull_m 1.4)
- **Voxels:** a slime-wet sleeve (soaked cloth), 1 skin voxel where the tip struck
- **Effect:** the tip strikes (a rock-tier push away), then the tether pulls the wizard about 1.4 m toward the toad, into slam range. It takes nothing: a held orb stays at the wand tip (critique H3: the toad is about the mix and the angle, not the held charge)
- **Counter / dodge:** step out of the line during the 0.5 s; the Ward (the tongue sticks to the pane, Ward cost 12, and the toad is yanked a step forward instead); cut the tongue while it is out (any cut in the 0.15-0.6 s it is extended severs it: no more lashes, the toad staggers 1 s)
- **Draw-then-aim:** none special: the pull drags the aim with the body, the orb is not touched
- **Interrupt:** a stagger or more during the tell cancels it; a cut while the tongue is out severs it

### A3. Belly slam

- **Telegraph:** 0.6 s. a deep crouch with the haunches coiled, it swells (visual-only 1.15x), the jar creaks, and its shadow spreads on the floor where it will land
- **Range / area:** 0 / 2.5 m; the spot locked at the tell's start; a shock ring of 2.0 m
- **Timing:** active 0.9 s, recovery 0.8 s, cooldown 3.5 s.
- **Hit:** `HitEvent` kind `blunt`, 31 kg at 4.43 m/s, radius 2.0 m; effective-mass rule, e 0.1; can_sever false.
- **Push:** 99.2 N s -> dv 3.35 m/s: **knockdown**.
- **Push (wave):** blast 30 N s, r 2.0 m; dv at 0.5 m: 2.66 (knockdown), dv at 1 m: 1.77 (stagger), dv at 1.5 m: 0.89 (rock).
- **Voxels:** a blunt crater about 0.05 m on the part it lands on; the floor's top layer cracks in a shallow crater; props within the ring jump
- **Effect:** a knockdown under it, a stagger or a rock in the ring; a damaged jar cracks a little more on every slam
- **Counter / dodge:** move 1 m off the shadow during the crouch (the spot is locked), the Ward (half), or a stagger-tier hit in the crouch cancels the slam
- **Draw-then-aim:** none special
- **Interrupt:** a stagger or more in the crouch cancels the slam

### A4. Overload burst (its death, with a tell)

- **Telegraph:** 0.8 s. it freezes in place, the eyes bulge, the jar swells and crack lines race over the glass glowing in the mixture's colours, a rising boiling whistle
- **Range / area:** 0 / 2.2 m; a sphere of 2.2 m round the jar
- **Timing:** active 0.1 s, recovery 0.0 s, cooldown 0.0 s.
- **Hit:** `HitEvent` kind `blunt`, 4.0 kg at 15 m/s, radius 2.2 m; plus 12 glass shards (0.02 kg at 15 m/s, stab, they lodge) and the mixture's splash; can_sever false.
- **Push:** none.
- **Push (wave):** blast 60 N s, r 2.2 m; dv at 0.5 m: 5.47 (fly), dv at 1 m: 3.86 (knockdown), dv at 1.5 m: 2.25 (stagger), dv at 2 m: 0.64 (rock).
- **Numbers:** swallows 3, window_s 6, shards 12.
- **Voxels:** the blast's sand-blast chips by distance plus the shards' stab pits (they lodge in the part they hit)
- **Effect:** the toad dies; the potion splash applies the mixture of everything in the jar (the grammar's interactions: steam blinds 1.5 s, frost slows, burning oil burns, mud slows, charged water shocks) and stays as a puddle 8 s
- **Counter / dodge:** the burst is the player's goal: overload it from range (3 spells in 6 s) and be outside 2 m when the cracks race; the Ward halves the blast
- **Draw-then-aim:** a crescendo chain (three schools 0.2-0.8 s apart, DESIGN's rhythm channel) is the natural way to overload it
- **Interrupt:** cannot be interrupted (it is its death); a time hit during the 0.8 s removes the last swallow and defuses it

## 5. Mechanic and the 28 schools

**It disrupts the school and the mix:** your spell comes back with whatever it swallowed before as its payload. **How the player beats it:** hit the jar's glass, its flank or its back, never the open mouth (only the mouth swallows; the jar cracks), overload it with three spells in 6 s from beyond 2 m (a crescendo chain is perfect), feed it what you want back (life heals you, water then water is just water), or defuse it with time.

| school | what happens to it |
| --- | --- |
| fire | on flesh: the wet hide resists (x0.7), it croaks and hops away; swallowed: fire in the jar (burning potion) |
| water | on flesh: it loves water and heals 2 cells/s for 3 s; swallowed: water (pushes, soaks) |
| earth | on flesh: stones crater and lodge in the hide (each lodged 0.3 kg shortens its hop 15%); on the jar: a stone stars the glass; swallowed: the stone sits in the potion (mud, a blunt slowing spit) |
| air | on flesh: pushed x2.5; a medium air bolt on its flank or back tips it on its back; swallowed through the mouth: fizz (a gust spit) |
| ice | on flesh: legs frozen 3 s (no hop); swallowed: the jar frosts over inside (you cannot read the potion) and it spits shards; a frozen jar cracks x2 under blunt hits |
| lightning | on flesh: shocked 1 s; swallowed: charged potion that chains on the spit |
| telekinesis | grips 31 kg for 2 s and can tip it (jar up: no swallowing for 2 s); swallowed: a violet grip-and-throw spit |
| levitation | it floats flailing 3 s: no hop, no slam (it still swallows) |
| metal | on flesh: blunt; swallowed: a heavy quicksilver spit (blunt) |
| psychic | never swallowed (it acts on the mind): confused 4 s, it spits at a seeded random target |
| shadow | darkens the jar 4 s: you cannot read what it will spit; a shadow spit blinds |
| necromancy | swallowed: a necrotic spit (its school's bolt); no raise |
| life | heals it; swallowed: its spit heals the target (feed it life and it heals you) |
| blood | swallowed: a spit that opens a bleed (cut) |
| arcane | never swallowed (critique L2): an arcane hit on the jar empties the potion (the next spit has no payload) and does not count as a swallow; x1 on flesh |
| time | never swallowed: a time hit rewinds the jar: the last swallowed school is removed and the count drops by one (a way to defuse an overload) |
| gravity | pinned 3 s (no hop); swallowed: a heavy lobbed spit |
| space | its spits use portals; no special |
| alchemy | turns the potion to stone for 6 s: it cannot spit and hops half as far |
| size | shrunk: spits x0.5, burst x0.5; grown x1.5: a bigger burst |
| illusion | an illusory spell is swallowed and holds nothing, but it counts toward the overload (a cheap way to burst it) |
| sound | rattles the jar: jar damage x1.5 and a 1 s stun |
| nature | vines bind its legs 3 s |
| light | blinds it 2 s (it cannot track you) |
| animation | nothing special |
| beasts | summoned moths that fly at its mouth are eaten (not spells: no swallow count) |
| chaos | swallowed chaos becomes a seeded random school in the jar |
| blades | on flesh: cuts, severs limbs in two stages and the tongue in one; on the jar: scratches (x0.5) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props hit hide, flesh or the jar (the jar cracks); they are not spells, never swallowed even if they hit the mouth (they bounce off the lips); a thrown wizard landing on its jar cracks it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | swallowed only if it enters the open mouth; on the jar's glass it cracks the jar; anywhere else it hits flesh |
| burst | swallowed if the cone's matter enters the open mouth (it counts once); the rest of the cone hits jar and flesh |
| beam | a Beam held in the open mouth is swallowed after 0.5 s and counts once; held longer it overfills the jar (+0.15/s); on the jar it crazes and cracks it |
| wall | not swallowed; a Wall blocks its spit and its tongue |
| nova | not swallowed (it surrounds it); hits flesh all round |
| rune | it hops onto runes (each landing is a touch); not swallowed |
| raise | a raised pillar under it tips it on its back |
| imbue | an imbued wand is not a spell in flight: nothing to swallow |

## 6. AI

A tank that returns to sender: it targets whoever fed it, keeps its back to walls, gapes at a wizard who draws or holds a charge, and closes with tongue (a pull, never a theft) and slam.

| state | enter when | leave when |
| --- | --- | --- |
| sit | no target or after an attack | a target in 8 m |
| hop | keep 4-6 m, circling at 0.6 rad/s | an attack opening |
| face | a wizard drawing or holding a charge toward it | he releases or turns; it gapes while it faces him |
| swallow | a spell enters the open mouth zone | 0.3 s |
| spit | something swallowed and the cooldown over | after recovery |
| tongue | target at 1.5-3.5 m | after recovery (with the 0.5 s pull) |
| slam | target within 2.5 m | after recovery |
| overload | 3 swallows in 6 s | the burst (dead) |
| tipped | a knockdown-tier push | righted (1.6 s) |
| dead | the wear rule or the burst | - |

- **Target choice:** the wizard who last fed it (it returns to sender); otherwise the one drawing or holding a charge toward it (it gapes at him); otherwise the nearest
- **Spacing:** 4-6 m, hopping round its target; it closes with the tongue and the slam when he comes within 3.5 m
- **Cover and breakables:** it backs up to walls and big props so only its front (the jar) faces the room: break the wall or prop behind it, or go round
- **In a group:** two toads face different wizards; a toad's spit that hits another toad's front is swallowed (a brewing chain, power capped at x1.5)

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 2 | 1 / 1 | 1 / 2 | 2 / 2 |
| spit_telegraph_s | 0.65 | 0.8 | 0.65 | 0.5 |
| overload_swallows | 3 | 3 | 3 | 3 |
| overload_window_s | 6.0 | 8.0 | 6.0 | 4.0 |
| tongue_pull_m | 1.0 | 1.0 | 1.4 | 1.6 |

## 7. Where it appears

In waves and deathmatch it is a hazard that rewards angles and punishes spam into its face.

- **Trials:** chapter 7, in the alchemy lab after the echoes: one toad, then two. Lesson (existing line): land three spells in quick succession to overload the potion. The room teaches the order rule too: feed it water then fire and see what comes back.
- **Waves:** from wave 6, one or two; its back to the gate walls
- **Deathmatch:** a 60 s creature: a mixing machine in the middle of the fight (everyone's spells get brewed)
- **Summon:** not summonable.

## 8. Sound and VFX cues

Wet, glassy and heavy: croaks from real amphibian recordings, the slosh of the jar on every hop, a boiling whistle before the burst.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| croak | a stylized toad croak (CC0 amphibian recordings, short and dry) |
| hop | a soft heavy thud and a glass slosh |
| swallow | a gulp and a glass clink |
| brew | bubbling liquid in glass (CC0), rising through the spit's tell |
| spit | a wet ptoo and the brewed school's launch |
| tongue | a wet whip and a sticky thwap |
| slam | a heavy thud with glass rattle and floor crunch |
| overload | a rising boiling whistle, then a glass burst and a splash |
| death | a deflating croak |

| VFX cue | what it is |
| --- | --- |
| potion | layered school colours in the jar, newest on top, sloshing with every hop |
| rise | the potion column rising into the neck during the spit's tell |
| cracks | crack lines racing over the jar, glowing in the mixture's colours (the overload tell) |
| burst | glass shards, a potion splash, the mixture's cloud (steam, frost, fire) |
| shadow | its landing shadow spreading during the slam's crouch |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_toad_swallow (gate)`:
  - a water bolt into its open mouth then a fire bolt: the second spit is subject fire, payload water, power x1.15
  - a bolt into the open mouth pushes it (dv = 2 J / 31) and a stone bolt stays visible in the jar
  - a bolt on the jar's glass is not swallowed: it cracks the jar
  - a bolt into its back is not swallowed and takes flesh voxels
  - a bolt at the shut mouth hits flesh
  - time, arcane and psychic are never swallowed
  - the spit leaves >= 0.3 s after the tell starts on every difficulty
- `test_toad_overload (gate)`:
  - 3 swallows in 6 s: a 0.8 s tell, then the burst; dv at 1.0 m is knockdown tier, at 2.0 m rock
  - 12 shards lodge in what they hit
  - a time hit between the 2nd and 3rd swallow defuses it
- `test_toad_tongue (gate)`:
  - the tip push is 4.8 N s (rock, away); the pull moves a standing wizard 1.0-1.8 m toward it
  - a held orb is never taken
  - a cut while the tongue is out severs it
- `test_toad_slam (gate)`:
  - a direct landing knocks down; a 1 m sidestep in the crouch avoids it; the floor cracks
- `test_toad_physics (gate)`:
  - a medium air bolt on its flank tips it on its back; it rights in <= 1.6 s
  - a haunch severed: no hops
  - a hop travels 1.1 +- 0.05 m
- `test_toad_determinism (gate)`:
  - same seed, same hops and the same chaos roll in the jar

**Text (i18n):** the page name is in i18n/creatures; the lesson line stays; any new line ships with its 16 translations in the build change.

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the jar's layered potion readable at 12 m, also in greyscale (the particle shapes)
- the spit's tell: the throat sac and the potion column rising
- the open mouth at 12 m (20 px)
- a stone bolt swallowed and sitting in the potion
- a bolt cracking the jar
- the tongue pulling a wizard
- the slam's shadow and the landing
- the overload cracks, then the burst
- tipped on its back

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:664-695, 365-368): hops on a 1.7 s beat, swallows a spell and spits it back with the previous school as payload at x1.15; the third swallow in 6 s bursts the jar (a 3.5 m/s radial push within 2.2 m with no tell and no voxel loss) and it dies. Changes: the mouth zone (only a spell that enters the open mouth is swallowed; a jar hit cracks the glass; critique H5), the jaw and throat-sac sub-bodies, the 0.8 s overload tell and a real blast through the knockback model with shards and voxel loss, the tongue (a rock-tier tip and a pull; it takes no orb) and the slam (body hits on the effective-mass rule), IK feet, tipping, the jar as breakable glass, the wear rule.

## 11. Answers to the critique of 80f0414

The adversarial review of this group (hand group, 80f0414) and what changed. Every number is in the data file.

| finding | answer |
| --- | --- |
| C2 animation is times only | section 3 "Attack pose tracks": spit, tongue, slam and the overload each have a keyed track on the rig (haunches, arms, head, jaw, throat-sac slider), with hold, strike and contact frames, follow-through and recovery; the spit's hold stretches with spit_telegraph_s |
| C3 knock tiers and interrupts | `knock.tier_dv` [1.0, 2.5, 5.0]; a stagger in the slam's crouch cancels it; every attack names its interrupt |
| C3 / M6 colours | glints #fbc0e9 and eyes #fdc1d7: its own rose-quartz family, >= 10 CIEDE2000 from every school, >= 15 from the Ward; potion_idle #706a4c (was 9.7 CIE76 from earth) |
| H5 a 70 degree cone swallows a hit on the jar | the swallow is physical, at the mouth: a 0.42 x 0.28 m zone in front of the open jaw (20 px at 12 m); a hit on the glass cracks the jar; the swallowed spell still pushes it (2 J / 31) and solid matter stays visible in the potion |
| H3 the tongue stole orbs (the eater's job) | the tongue takes nothing: a rock-tier tip (0.4 kg at 12 m/s, J 4.8) then a 950 N pull for 0.5 s (about 1.4 m); the orb stays at the wand tip; difficulty `tongue_takes_orbs` became `tongue_pull_m` |
| M3 the tongue's 35 N s stagger came from nowhere | the hit and the pull are split: the tip is a point push from its real mass, the pull is a force over time (no tier), so the numbers add up |
| M4 a 1.4x throat on a rigid head | the throat sac is its own sub-body on a slider (0.12 m), the jaw its own hinge; the cheek and slam swells are visual only, colliders unchanged |
| M6 the slam's 2.9 m/s | 31 kg at 4.43 m/s (a 1.0 m drop from the hop), effective-mass rule e 0.1: J 99.2, knockdown under it; the wave is a separate 30 N s blast |
| L1 hop numbers did not add up; the air bolt tipped it from the front | travel 0.65 m/s (1.1 m per 1.7 s), launch 2.25 up and 2.4 forward (0.46 s in the air); the air bolt tips it only on its flank or back (a mouth hit is swallowed and still pushes) |
| L2 time, arcane and psychic as swallowed layers | never swallowed: time and arcane act on the jar (rewind, empty), psychic on its mind; they are never a layer |
| L3 near potion colours | each school's layer has its own particle shape (section 1) |
| L7 i18n | no new player text; any new line ships in 16 languages (section 9) |

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/alchemy_toad.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
