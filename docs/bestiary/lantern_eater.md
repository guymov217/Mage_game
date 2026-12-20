# Lantern Eater (`lantern_eater`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "אוכל פנסים: העיצוב המפורט"). Data: `data/creatures/bestiary/lantern_eater.json` (every number). Trial chapter 5. Disrupts: **sight and the aim phase (the charged orb waiting at the wand tip)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for. **Revised** after the critique of 80f0414 (section 11): the hooded-cloak body and its face-wrap are gone (they read as a Harry Potter Dementor and as a robed wizard at 12 m); the mechanics stay.

The academy keeps hundreds of lanterns, and every one that goes out leaves a little soot behind. In the oldest towers a snuffed lantern's soot learned to walk: it grew wick-legs, kept its brass cage as a stomach and its chimney as a throat, and now it hungers for light. The Lantern Eater scuttles over ceilings and walls, puts out the lamps it passes (its cage glows through the bars with what it ate), blacks out the room, and in its dark it goes for the brightest thing there is: a charged spell waiting at a wand tip. Light and fire expose it.

## 1. Concept, silhouette, matter, readability, colour

It is the darkest thing in the game (soot L* 5 to 23), so it lives by its accents: the warm light leaking through the cage's bars (one seam per lamp eaten) and the ember ring inside its chimney cap. Its silhouette is horizontal and many-legged: it hangs from ceilings, clings to walls and scuttles on floors, and never stands upright. Inside its own Snuff the bars dim but the cap's ember stays: a player always knows where it is, never what it is about to do until the tell.

- **Silhouette:** a squat brass lantern cage (0.62 m) slung between six bent wick-legs, clinging upside down to a ceiling or flat to a wall, with a long crooked chimney-neck (three sooty flue segments) curling out of the cage's top and ending in a blackened chimney cap that opens to gulp; warm light leaks through the cage's bars and seams (the lights it ate)
- **Original:** not a ghost, a wraith, a hooded figure, a lantern-man or a spider: it is a snuffed academy lantern whose spilled soot learned to walk; no cloak, no hood, no face, no hands; the cage is its stomach, the chimney its throat, the wicks its legs
- **Silhouette test (critique C1):** greyscale at 12 m it is wider than tall (1.7 x 0.85 m on the floor; 1.7 m across upside down on a ceiling), many-legged and horizontal; it never stands upright, so it cannot be read as a wizard (a tall narrow cone with a hat) or a hooded figure; the 12 m greyscale shot beside a wizard is a gate shot
- **Size:** 1.7 x 0.85 x 1.45 m (voxel 0.032 m); the chimney-neck reaches 2.4 m. From the foe camera at 12 m: 82.6 x 41.3 x 70.5 px (minimum 10 px).
- **Accent:** `eaten_light`, `flue_glow` cover at least 0.08 of the silhouette at L* >= 82. Accent family: warm lamp peach (eaten lamplight); no other creature in the bestiary uses it.

| key | colour | role |
| --- | --- | --- |
| soot | `#120f1c` | the soot core, legs and neck, shaded |
| soot_crust | `#221a33` | crusted soot catching a little light |
| soot_rim | `#3c3152` | leg and neck rims (separates it from night stone in value) |
| wick_heart | `#3a2a20` | the knot of charred wicks inside the cage |
| brass | `#6a5038` | the lantern cage and flue bands |
| brass_light | `#b08858` | lit brass edges |
| glass | `#5c6878` | the cage's dark glass panes |
| eaten_light | `#fec6a1` | light leaking through the cage's bars and seams, one seam per lamp eaten (accent, warm lamp peach) |
| flue_glow | `#fccdbf` | the ember ring inside the chimney cap (accent) |

## 2. Body plan and rig

**Inside:** never hollow: packed lamp soot all the way through (crumbly, a quarter the density of wood) inside a brass cage with dark glass panes; in the cage's middle the wick heart, a knot of charred wicks that holds every light it ate; the legs are wicks stiffened with soot, the chimney-neck is brass pipe packed solid with soot; a cut opens onto grey crumbling soot that puffs as dust, a deep cut or a light burn shows the heart glowing

Soot is solid matter: spells hit it, stones lodge in it or dent the cage, and nothing passes through. What makes it hard is that darkness feeds it: in its own dark it takes a third of the damage and regrows. That replaces today's immunity with a rule the player can see: make light, then hit it.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| cage (root, with the wick heart) | 6.5 | brass cage 3.5 kg, dark glass panes, soot core 2.0 kg, wick heart 1.0 kg | root | cannot come off (root); its panes break (Breakables), its door can be torn off; the heart dies by the wear rule |
| chimney-neck (neck_0, neck_1, neck_2) | 2.4 | brass flue pipe packed with soot, 0.6 m per segment | ball (6DOF swing x and y) x3, chained on `cage`, axis x, y, limit 0.9 rad, kp 50 / kd 3 | two stages (dented or deep-cut, then off) at any segment: the cut end falls as a soot-filled pipe; without the cap it cannot gulp |
| chimney cap (with the flue door) | 0.6 | blackened brass cap, hinged door | hinge (door) on `neck_2`, axis x, limit 1.2 rad, kp 30 / kd 1.5 | the door is torn off by a telekinesis grip or a cut at its hinge: no more gulps |
| wick-legs (6) | 6.0 | charred wick stiffened with soot, a waxy sticky foot | ball (6DOF swing) at the cage, x6 on `cage`, axis x, y, limit 1.0 rad, kp 60 / kd 3 | two stages each (deep cut or broken, then off): the leg falls and crumbles in 2 s; with 3 or fewer legs it cannot hold a ceiling |
| soot tufts (mantle) | 0.5 | loose soot on the cage's top | cells of the cage | blown or burned away (cosmetic, it regrows in its dark) |

- **Total mass:** 16 kg. **Wear rule:** dies when the wick heart has lost 60% of its cells or the whole body 55%. Damage taken depends on light: in its own darkness x0.35 and it regrows soot; in ordinary light x0.7 with no regrowth; exposed x1.5.
- **Grip:** its waxy feet hold it to a ceiling or a wall while 3 or more legs are planted (a tripod gait): an adhesion force of 1.0 x its weight per planted tripod; heat (fire, a light Beam) softens the wax and it lets go.
- **Poise (pushes on it):** 16 kg clinging: dv = 2 J / 16, so a medium bolt (31 N s, dv 3.9) knocks it off its perch to the floor (knockdown) and a small one (12.6 N s, dv 1.6) staggers it on its legs; exposed, its poise is halved (every push counts double)

| how it died | what it leaves |
| --- | --- |
| light (exposed and struck) | the cage door bursts open and the wick heart flares: the eaten lights fly out as small flames and relight their lamps; the soot falls as a dark rain of dust |
| fire | the soot smoulders to ash, the legs curl and crumble; the cage drops clanking, its door opens and a spark escapes |
| cut | severed legs and neck segments fall as soot-filled pieces and crumble to dust in 2 s; the cage stays |
| frozen and shattered | black ice-soot shards that sublime to dust; the cage cracks its panes |
| always | the brass cage (a breakable prop), soot stains 20 s |
| in the trials | the cage's door flies to the book |

## 3. Animation set

A tripod gait over any surface (three waxy feet always planted, IK on each), a neck of three ball-jointed flue segments that leads every move, and a cage that rocks a little each step. Knocked off its perch it falls on its back, legs waving, rolls over and climbs back. Its expressive part is the chimney-neck: it rears, curls, arches and strikes.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| scuttle | 2.0 | 0.6 | a tripod gait on floor, wall or ceiling: three legs planted (the waxy feet hold it), three swing; the cage rocks 0.03 m per step; the neck trails folded in an S |
| dark_dash | 3.5 | 0.35 | inside darkness (its Snuff or an unlit corner) the legs blur and the cage stays level |
| lamp_feed | 0.0 | 1.2 | it stops over a lamp; the chimney-neck curls down over the flame, which stretches up into the cap and goes out |
| drop | 0.0 | 0.6 | it lets go of a ceiling: a real fall, legs curling, and lands cage-first |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 1.2 / 2.4 | 0.3 | keyed + procedural | variants: breathe (the cage's soot swells against the bars and settles), taste (the neck uncurls toward the nearest light and sways), groom (one leg scrapes soot off another) |
| locomotion | 0 / 0.3 / 0.6 | 0.15 | procedural tripod gait + IK feet on any surface | scuttle: two alternating tripods, the cage rocks; dark dash: legs blur, cage level, neck streams back |
| turn | 0 / 0.3 | 0.1 | procedural | the neck turns first, the cage follows on its legs 0.15 s later; up to 3 rad/s |
| alert | 0 / 0.2 / 0.4 | 0.1 | keyed | the neck snaps toward a new light, the cap opens a crack (the flue glow), all six legs plant |
| attack_anticipation | 0 / 0.25 / 0.65 / 0.8 | 0.08 | keyed (per-attack pose tracks) | the base keys of the Snuff; every attack has its own track in attacks.<id>.anim (legs splay, the neck rears or arches, the cap opens) |
| attack_active | 0 / 0.1 / 0.15 | 0.0 | keyed + physics | the neck's strike, the exhale, the cage's fall (attacks.<id>.anim) |
| attack_recovery | 0 / 0.4 | 0.1 | keyed | the neck curls back into its S, the cap clicks shut |
| exposed | 0 / 0.15 / 4 | 0.0 | keyed + physics | a recoil: the wax softens and it lets go (it falls from a ceiling or slides down a wall), the bars glow, the wick heart shows; it scuttles to the nearest dark at 1 m/s for 4 s |
| hurt_flinch | 0 / 0.1 / 0.3 | 0.0 | physics + keyed | the struck leg or neck segment bends away (knock.bend_rad_per_mps) and puffs soot; the neck lags 0.04 s per segment |
| stagger | 0 / 0.3 / 0.7 | 0.0 | physics | pushed along its surface 0.3-1 m, legs skidding, two legs lose their grip and re-plant in 0.7 s |
| knockdown_getup | 0 / 0.6 / 1.2 | 0.0 | physics + righting torque | knocked off its perch it falls on its back (X/Z lock off), legs waving, rolls over with a righting torque and climbs back up |
| death | 0 / 0.3 / 1 / 2 | 0.0 | physics + keyed by cause | light: the door bursts open, the lights fly home, the soot rains down; fire: it smoulders from the legs up and crumbles, the cage drops; cut: the legs and neck fall and crumble; frozen: it drops stiff and shatters |

### Attack pose tracks (critique C2)

Every attack has its own track in `attacks.<id>.anim` (data). Joint targets are radians on the rig channels below (a slider is in metres), root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the telegraph; active and recovery keys are seconds from the end of the anticipation. **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose telegraph is longer or shorter, the hold grows or shrinks by the difference and every key after it moves with it. The gate test checks that the last anticipation key equals the telegraph and that the hold survives on every tier.

Rig channels (limit, rad): `neck_0.x` 0.9, `neck_0.y` 0.9, `neck_1.x` 0.9, `neck_1.y` 0.9, `neck_2.x` 0.9, `neck_2.y` 0.9, `flue_door` 1.2, `leg_fl.x` 1, `leg_fl.y` 1, `leg_fr.x` 1, `leg_fr.y` 1, `leg_ml.x` 1, `leg_ml.y` 1, `leg_mr.x` 1, `leg_mr.y` 1, `leg_bl.x` 1, `leg_bl.y` 1, `leg_br.x` 1, `leg_br.y` 1. leg .x positive lifts the leg off its surface, .y positive swings it forward; neck .x positive bends the segment toward the surface the eater clings to; the root y is away from that surface.

**Snuff (blackout)** (telegraph 0.8 s; hold 0.25-0.65 s; strike frame +0 s, contact frame +0 s; follow-through 0.3 rad overshoot, settles in 0.5 s). the hold is the long inhale with the flames leaning; the exhale snap ("thoomp") puts the lights out at once; the neck overshoots 0.3 rad and settles in 0.5 s

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |
| anticipation | 0.25 | neck_0.x -0.6, neck_1.x -0.2, flue_door 0.6, leg_fl.x -0.35, leg_fl.y 0.3, leg_fr.x -0.35, leg_fr.y -0.3, leg_ml.x -0.35, leg_ml.y 0.3, leg_mr.x -0.35, leg_mr.y -0.3, leg_bl.x -0.35, leg_bl.y 0.3, leg_br.x -0.35, leg_br.y -0.3 | [0, -0.08, 0] |
| anticipation | 0.65 | neck_0.x -0.6, neck_1.x -0.2, neck_2.x -0.15, flue_door 0.6, leg_fl.x -0.35, leg_fl.y 0.3, leg_fr.x -0.35, leg_fr.y -0.3, leg_ml.x -0.35, leg_ml.y 0.3, leg_mr.x -0.35, leg_mr.y -0.3, leg_bl.x -0.35, leg_bl.y 0.3, leg_br.x -0.35, leg_br.y -0.3 | [0, -0.08, 0] |
| anticipation | 0.8 | neck_0.x -0.7, neck_1.x -0.3, neck_2.x -0.15, flue_door 0.9, leg_fl.x -0.35, leg_fl.y 0.3, leg_fr.x -0.35, leg_fr.y -0.3, leg_ml.x -0.35, leg_ml.y 0.3, leg_mr.x -0.35, leg_mr.y -0.3, leg_bl.x -0.35, leg_bl.y 0.3, leg_br.x -0.35, leg_br.y -0.3 | [0, -0.1, 0] |
| active | 0 | neck_0.x -0.5, neck_1.x 0.2, flue_door 1.2, leg_fl.x -0.35, leg_fl.y 0.3, leg_fr.x -0.35, leg_fr.y -0.3, leg_ml.x -0.35, leg_ml.y 0.3, leg_mr.x -0.35, leg_mr.y -0.3, leg_bl.x -0.35, leg_bl.y 0.3, leg_br.x -0.35, leg_br.y -0.3 | [0, -0.1, 0] |
| active | 0.15 | neck_0.x -0.4, neck_1.x 0.1, flue_door 0.8, leg_fl.x -0.2, leg_fl.y 0.2, leg_fr.x -0.2, leg_fr.y -0.2, leg_ml.x -0.2, leg_ml.y 0.2, leg_mr.x -0.2, leg_mr.y -0.2, leg_bl.x -0.2, leg_bl.y 0.2, leg_br.x -0.2, leg_br.y -0.2 | - |
| recovery | 0 | neck_0.x -0.4, neck_1.x 0.1, flue_door 0.8 | - |
| recovery | 0.5 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |

**Orb gulp (snatches the charged spell)** (telegraph 0.5 s; hold 0.15-0.4 s; strike frame +0 s, contact frame +0.1 s; follow-through 0.2 rad overshoot, settles in 0.15 s). Tier telegraphs (`gulp_telegraph_s`): trials 0.6, easy 0.6, normal 0.5, hard 0.45 s. the neck uncoils like a spring and the cap snaps shut over the orb at 0.1 s (2.4 m reach); the hold stretches by tier (0.45-0.6 s telegraph)

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |
| anticipation | 0.15 | neck_0.x 0.5, neck_0.y 0.3, neck_1.x -0.8, neck_2.x 0.7, flue_door 0.3 | [0, 0, -0.05] |
| anticipation | 0.4 | neck_0.x 0.5, neck_0.y 0.3, neck_1.x -0.8, neck_2.x 0.7, flue_door 0.9 | [0, 0, -0.05] |
| anticipation | 0.5 | neck_0.x 0.5, neck_0.y 0.3, neck_1.x -0.9, neck_2.x 0.7, flue_door 1.1 | [0, 0, -0.06] |
| active | 0 | neck_0.x -0.2, neck_0.y 0.3, neck_1.x 0.1, flue_door 1.1 | [0, 0, 0.05] |
| active | 0.1 | neck_0.x -0.25, neck_0.y 0.3, neck_1.x 0.15, neck_2.x 0.05 | [0, 0, 0.05] |
| recovery | 0 | neck_0.x -0.1, neck_1.x 0.1 | - |
| recovery | 0.4 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |

**Soot breath (a blinding cloud)** (telegraph 0.6 s; hold 0.2-0.5 s; strike frame +0 s, contact frame +0.1 s; follow-through 0.15 rad overshoot, settles in 0.3 s). the neck arches over the target and squeezes (legs press, cage dips) before the exhale; the cloud blooms from the cap and reaches his head at 0.1 s

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |
| anticipation | 0.2 | neck_0.x -0.4, neck_1.x 0.6, neck_2.x 0.8, flue_door 0.5 | - |
| anticipation | 0.5 | neck_0.x -0.4, neck_1.x 0.6, neck_2.x 0.8, flue_door 0.5 | - |
| anticipation | 0.6 | neck_0.x -0.45, neck_1.x 0.65, neck_2.x 0.85, flue_door 0.6, leg_fl.x -0.15, leg_fr.x -0.15, leg_ml.x -0.15, leg_mr.x -0.15, leg_bl.x -0.15, leg_br.x -0.15 | [0, -0.03, 0] |
| active | 0 | neck_0.x -0.4, neck_1.x 0.5, neck_2.x 0.9, flue_door 1.2, leg_fl.x -0.15, leg_fr.x -0.15, leg_ml.x -0.15, leg_mr.x -0.15, leg_bl.x -0.15, leg_br.x -0.15 | [0, 0.02, 0] |
| active | 0.3 | neck_0.x -0.4, neck_1.x 0.55, neck_2.x 0.8, flue_door 0.8 | - |
| recovery | 0 | neck_0.x -0.2, neck_1.x 0.4, neck_2.x 0.5, flue_door 0.4 | - |
| recovery | 0.6 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |

**Cage drop** (telegraph 0.55 s; hold 0.15-0.45 s; strike frame +0 s, contact frame +0.55 s; follow-through 0.4 rad overshoot, settles in 0.25 s). two swings on its feet, the legs let go, a real 1.5 m fall cage-first; on landing the legs splay 0.4 rad past flat and it lies on its back (the recovery is its own get-up)

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |
| anticipation | 0.15 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.3, leg_fl.x 0.4, leg_fr.x 0.4, leg_ml.x 0.4, leg_mr.x 0.4, leg_bl.x 0.4, leg_br.x 0.4 | [0.06, 0, 0] |
| anticipation | 0.35 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.3, leg_fl.x 0.4, leg_fr.x 0.4, leg_ml.x 0.4, leg_mr.x 0.4, leg_bl.x 0.4, leg_br.x 0.4 | [-0.06, 0, 0] |
| anticipation | 0.45 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.3, leg_fl.x 0.4, leg_fr.x 0.4, leg_ml.x 0.4, leg_mr.x 0.4, leg_bl.x 0.4, leg_br.x 0.4 | - |
| anticipation | 0.55 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.4, leg_fl.x 0.7, leg_fr.x 0.7, leg_ml.x 0.7, leg_mr.x 0.7, leg_bl.x 0.7, leg_br.x 0.7 | - |
| active | 0 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.4, leg_fl.x 0.7, leg_fr.x 0.7, leg_ml.x 0.7, leg_mr.x 0.7, leg_bl.x 0.7, leg_br.x 0.7 | [0, -0.05, 0] |
| active | 0.55 | neck_0.x 0.6, neck_1.x 0.6, neck_2.x 0.4, leg_fl.x 0.7, leg_fr.x 0.7, leg_ml.x 0.7, leg_mr.x 0.7, leg_bl.x 0.7, leg_br.x 0.7 | [0, -1.5, 0] |
| recovery | 0 | neck_0.x 0.2, neck_1.x 0.2, neck_2.x 0.2, leg_fl.x -0.6, leg_fr.x -0.6, leg_ml.x -0.6, leg_mr.x -0.6, leg_bl.x -0.6, leg_br.x -0.6 | - |
| recovery | 0.6 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2, leg_fl.x -0.3, leg_fr.x -0.3, leg_ml.x -0.3, leg_mr.x -0.3, leg_bl.x -0.3, leg_br.x -0.3 | - |
| recovery | 0.9 | neck_0.x 0.3, neck_1.x 0.3, neck_2.x 0.2 | - |

### Hit reactions and interrupts (the chapter 1-4 convention, critique C3)

- **Knock tiers** (`knock.tier_dv`, dv of its centre of mass): stagger from 1 m/s, knockdown from 2.5, fly from 5; below the first it rocks. exposed_push_k.
- **Interrupts:** a stagger or more interrupts any telegraph: the attack is lost and its cooldown restarts at half.
- **Hurt flinch:** the struck part bends away by 0.2 rad per m/s of dv (capped at its joint limit), the parts beyond it follow as a lag chain (0.04 s each), and it sheds by tier (rock / stagger / knockdown / fly: 2 / 6 / 12 / 20; it is crumbly).
- **Per attack:** Snuff (blackout): a stagger or more during the inhale ends it (no dark, cooldown at half); any light spell inside ends a running Snuff and exposes it; Orb gulp (snatches the charged spell): a stagger or more cancels it; a rock-tier hit on the cap during the tell also slams the door shut (cancel); Soot breath (a blinding cloud): a stagger or more during the tell cancels it; Cage drop: a stagger or more during the tell knocks it off its perch early: it falls on its own spot and misses.

## 4. Attacks

Four moves around one idea: it makes the dark (Snuff), takes held charges (Gulp), blinds with soot (Soot breath) and drops its cage on whoever walks under it. The Snuff's tell is the best in the bestiary: every flame in the room leans toward it. It never cuts a stroke being drawn (that is the moth's and the bell's job, critique H3): it is the creature of sight and of the held charge.

### A1. Snuff (blackout)

- **Telegraph:** 0.8 s. its six legs splay flat against the ceiling or wall, the chimney-neck rears straight off the surface and the cap opens; it inhales, and every flame within the radius leans and stretches toward it: the room itself points at it
- **Range / area:** 0 / 7 m; a sphere of 7 m round it: every map light inside drops to 10%
- **Timing:** active 3.2 s, recovery 0.5 s, cooldown 8.0 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none
- **Effect:** darkness; glyphs, charged orbs, runes, its cage glow and every wand tip stay visible (emissive), so a duel's reads survive; the dark is its hunting ground (A2, A3 and its regrowth)
- **Counter / dodge:** leave the 7 m sphere during the 0.8 s lean; any light spell inside ends it at once and exposes it 4 s; fire lights 3 m round its flames
- **Draw-then-aim:** in the dark the brightest things are glyphs and orbs; it goes for the held orbs (never a glyph being drawn): fire fast
- **Interrupt:** a stagger or more during the inhale ends it (no dark, cooldown at half); any light spell inside ends a running Snuff and exposes it

### A2. Orb gulp (snatches the charged spell)

- **Telegraph:** 0.5 s. the chimney-neck draws back into a tight S aimed at the wand tip, the cage tilts, the cap's door swings open with a click on the ember glow
- **Range / area:** 0 / 2.4 m; the wand tip of a wizard holding a charged orb (only a held orb: it never cuts a glyph being drawn, critique H3)
- **Timing:** active 0.15 s, recovery 0.4 s, cooldown 3.7 s.
- **Hit:** `HitEvent` kind `push`, 1.5 kg at 5.0 m/s; the cap closes over the orb and the wand tip; the pull is toward the eater; can_sever false.
- **Push:** 7.5 N s -> dv 0.25 m/s: **rock**.
- **Voxels:** 1-2 surface voxels on the wand hand (soot cold), sleeve first
- **Effect:** the orb is snuffed into the cage (the spell is lost; its mana was paid at release); a light or fire orb poisons it: exposed 4 s and burned from inside by the orb's own hit. A glyph still being drawn is never touched: the eater is the sight-and-aim creature, the moth and the bell cut strokes
- **Counter / dodge:** click to fire before the tell ends (the orb leaves and may hit it), step back past 2.4 m, the Ward (the cap clangs on the pane: Ward cost 10), or feed it a light or fire orb on purpose
- **Draw-then-aim:** this is the attack on draw-then-aim: holding a charge near it is the mistake it punishes; it reacts to the orb's existence, never to what the glyph was
- **Interrupt:** a stagger or more cancels it; a rock-tier hit on the cap during the tell also slams the door shut (cancel)

### A3. Soot breath (a blinding cloud)

- **Telegraph:** 0.6 s. from the ceiling or wall above or beside the target the chimney-neck arches over him, the cap glows dull red inside, and black soot flakes start falling in front of his face with their shadows on the floor before him (a world cue in his forward view, critique M9); a rising wheeze
- **Range / area:** 0 / 2.4 m; a soot cloud of radius 1.2 m centred at the target's head height; it lasts 3 s and drifts 0.3 m/s with the room's draught
- **Timing:** active 3.0 s, recovery 0.6 s, cooldown 6.0 s.
- **Hit:** `HitEvent` kind `blast`, 6.0 N s from an emitter at the cap, radius 1.2 m; the exhale's puff (an emitter at the cap); then the cloud is a volume, not a hit.
- **Push:** blast 6.0 N s, r 1.2 m; dv at 0.3 m: 0.53 (rock), dv at 0.6 m: 0.35 (rock), dv at 0.9 m: 0.18 (rock).
- **Voxels:** hot soot stings: 1 surface voxel per 0.5 s on exposed skin inside the cloud (face, hands), the robe darkens and the hat brim smoulders first
- **Effect:** a blinding volume: inside it the wizard sees only emissive things (glyphs, orbs, runes, the eater's glow) and loses 10 focus/s; he is not held: walking 1.2 m clears it. The eater is free to gulp an orb held inside the cloud (the orb is the brightest thing there)
- **Counter / dodge:** step 1.2 m out of the falling flakes during the tell; any fire or light (from anyone) burns the cloud off in 0.2 s with a flash; air blows it away; the Ward toward the cap stops the exhale (the soot spreads on the pane)
- **Draw-then-aim:** inside the cloud a held orb is the brightest thing there: fire it out of the cloud or it is gulped
- **Interrupt:** a stagger or more during the tell cancels it

### A4. Cage drop

- **Telegraph:** 0.55 s. over a wizard it gathers its legs in and the cage swings twice on its feet; soot dust sifts down onto the floor spot below it (a ring of dust round the target, visible in his forward view); the cage's bars clink
- **Range / area:** 0 / 1 m; a wizard within 1.0 m of the spot under it (the spot is locked at the tell's start); in the open (no ceiling within 4 m) it pounces 2 m from the floor with the same tell
- **Timing:** active 0.6 s, recovery 0.9 s, cooldown 4.0 s.
- **Hit:** `HitEvent` kind `blunt`, 6.5 kg at 5.4 m/s; effective-mass rule, e 0.1; can_sever false.
- **Push:** 34.8 N s -> dv 1.17 m/s: **stagger**.
- **Voxels:** a blunt crater about 0.05 m where the cage lands (hat and head or shoulders); on the head, DESIGN's head-hit penalty (blurred line, a less forgiving recognizer for 15 s)
- **Effect:** a stagger; it lands on the floor on its back next to him (knocked down itself, 1.2 s): the window to hit it
- **Counter / dodge:** step 1 m out of the dust ring during the tell; the Ward overhead (cost 18); a stagger-tier hit on it during the tell knocks it off early (it falls where it is and misses)
- **Draw-then-aim:** it drops on whoever walks under it, orb or not
- **Interrupt:** a stagger or more during the tell knocks it off its perch early: it falls on its own spot and misses

## 5. Mechanic and the 28 schools

**It disrupts sight and the aim phase.** In its dark the player still sees glyphs, orbs, runes and its glow (Guy's read rule holds), but the room is gone, its soot breath blinds, and holding a charged orb near it gets the orb eaten. **How the player beats it:** fire charges at once (click right after the release), keep out of 2.4 m with a charge, carry light (a fire spell lights 3 m, a light spell exposes it 4 s), feed it a fire or light orb on purpose, knock it off its perch, and hit it while exposed (x1.5 damage, double push).

| school | what happens to it |
| --- | --- |
| fire | fire is light: exposed 2 s, its wax feet soften (it lets go of a ceiling) and soot burns x1.5 (smoulders 2 s, crumbles to ash); a fire orb it gulps exposes it 4 s and burns it from inside |
| water | wet soot clumps and the waxy feet slip: it drops from a ceiling, moves x0.6 and cannot Snuff for 6 s (wet wicks) |
| earth | the stone bursts soot in a cloud (crater 0.32) and lodges in the soot or dents the cage; 1.5 kg of lodged stone pulls it off its perch |
| air | blows soot off (crater x1.6: soot is loose), pushed x2.5 (knocked off its perch); an air Wall blocks it; a gust disperses the soot breath |
| ice | frost stiffens it 3 s: its wax feet lose their grip, it drops and clatters; a blunt hit then shatters the frozen legs |
| lightning | the flash is light: exposed 1.5 s; burns pit it |
| telekinesis | grips the cage 3 s (squeezing crumbles 4 cells/s); a grip on the chimney cap (pull over 30 N) tears the cap off: no more gulps, and it goes frantic (x1.3 speed) |
| levitation | lifted off its perch 4 s, legs flailing |
| metal | a magnet pulls the brass cage toward the caster (off its perch); a metal shot is blunt |
| psychic | confused 4 s: it wanders, its Snuff on cooldown |
| shadow | feeds it: shadow heals its soot and a shadow spell inside its Snuff doubles the dark's length (do not use shadow) |
| necromancy | nothing on soot (never alive); its dead wick heart raised becomes a small wick-wisp that follows the raiser as a light |
| life | nothing to heal or grow; a chip |
| blood | a cut through soot strips; no special |
| arcane | ends the Snuff at once (pure magic) without exposing it; no regrowth for 3 s |
| time | rewinds 2 s: a gulped orb pops back to the wand it came from |
| gravity | pulled down: it falls off its perch and cannot climb for 3 s |
| space | a portal moves it like any body |
| alchemy | soot to stone: a heavy statue for 5 s that falls off its perch and takes x2 from blows; to glass: black glass that shatters |
| size | shrunk: its Snuff is 3 m; grown x2: a 14 m blackout |
| illusion | an illusory light lures it 3 s (it eats light, so a false light is bait) |
| sound | shakes soot loose (crater x1.3) and stuns 1 s; sound reveals nothing |
| nature | vines bind its legs 3 s; soot crumbles where they hold |
| light | the answer: exposed 4 s and the Snuff ends; a light Beam held on it melts its feet (it drops), burns x2 and pins it in the beam |
| animation | animating its cage turns the cage against it: the door bursts open and spills the eaten light (exposed 4 s) |
| beasts | summoned creatures fight it by their AI; glyph moths flock to its glowing bars |
| chaos | acts as the rolled school |
| blades | cuts soot cleanly (crater as a cut plane) and severs a leg or a neck segment in two stages |

Plain matter (debris, thrown props, falls, a thrown wizard): debris bursts soot where it hits and lodges (or dents the cage); a thrown lit object (a candle, a torch, a burning prop) is light: exposed 2 s.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | a fire or light Bolt exposes it where it hits; any medium Bolt knocks it off its perch; a charged Bolt held near it is what it gulps |
| burst | fire or light Bursts expose it and burn its legs; a Burst inside the soot breath clears the cloud |
| beam | a light Beam pins and burns it x2; a fire Beam keeps it exposed while held |
| wall | a fire Wall is a light it will not cross (it eats it slowly: 1.2 s per metre) |
| nova | a fire or light Nova clears the soot breath and exposes it |
| rune | a light or fire Rune is a trap: it is drawn to it and triggers it |
| raise | nothing special |
| imbue | a fire imbue on the wand makes every orb you hold poison to it |

## 6. AI

It hunts by light: the target is the brightest wizard. It travels over ceilings and walls through dark cells, eats lamps to make dark corridors, Snuffs when it is close, and inside the dark it breathes soot, drops its cage or goes for the orb.

| state | enter when | leave when |
| --- | --- | --- |
| lurk | spawned, or no target | a wizard within 14 m |
| feed | a map light within 5 m and feed off cooldown | the lamp is out (1.2 s) |
| stalk | a target; it moves over ceilings and walls through the darkest cells, keeping 3-6 m | Snuff ready, or a gulp, breath or drop opening |
| snuff | target within 7 m, Snuff ready, an eaten light | the dark ends |
| hunt | inside its own dark | the dark ends or it is exposed |
| gulp | a held charged orb within 2.4 m | after recovery |
| soot_breath | a target within 2.4 m below or beside it, in the dark or lit | after the exhale (the cloud lives 3 s on its own) |
| cage_drop | a wizard within 1.0 m of the spot under its perch (or 2 m in the open) | landed; it gets up in 1.2 s |
| exposed | any light or fire touch | 4 s |
| dead | the wear rule | - |

- **Target choice:** the brightest wizard: +1.0 holding a charged orb, +0.3 cast fire or light in the last 5 s, - distance / 10; ties by id (drawing does not score: it never cuts strokes)
- **Spacing:** stalks at 3-6 m over ceilings and walls in dark cells; closes to 1-2.4 m above or beside its target only in the dark
- **Cover and breakables:** path cost x2.5 in light (above light 0.5), so it goes round lit pools over the ceiling and hides behind beams in shadow; it eats the lamps along its way, making dark corridors, and knocks hanging lanterns down (they break)
- **In a group:** two eaters share one Snuff token: one makes the dark while the other hunts inside it; they never Snuff together

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 1 | 1 / 1 | 1 / 2 | 2 / 2 |
| snuff_s | 3.2 | 2.5 | 3.2 | 4.0 |
| gulp_telegraph_s | 0.6 | 0.6 | 0.5 | 0.45 |
| soot_breath | False | False | True | True |
| damage_k | 1.0 | 0.8 | 1.0 | 1.25 |
| regrow_cells_per_s | 3.0 | 2.0 | 3.0 | 4.0 |

## 7. Where it appears

Chapter 5's second creature. The trials room is a gallery of lamps, so the player watches it eat the light room by room, scuttling across the vaulted ceiling, and learns that fire is light.

- **Trials:** chapter 5, after the leeches: the lantern gallery of the lab tower, two dozen lamps; it eats them as it comes. Lesson (existing line): light reveals the outline, strike while it is stunned. Fire is the chapter's light (the light school is chapter 8).
- **Waves:** from wave 4, one per wave (two on hard); it eats the gate lamps first
- **Deathmatch:** a 60 s creature: it scuttles in over the darkest ceiling and blacks out one part of the map; it hunts the wizard holding a charge
- **Summon:** not summonable.

## 8. Sound and VFX cues

Brass, wax, soot and a draught up a flue: the sound of a lamp going out. The shriek when exposed is bowed metal, never a voice.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| idle | soot shifting against brass bars, a slow airy breath through the flue (filtered noise, CC0 chimney draught recordings) |
| scuttle | dry ticking of six waxy feet on stone and the cage's soft clink (CC0 wax and small brass recordings, shortened) |
| feed | a flame being drawn off a wick: a soft suck and a sputter (CC0 candle recordings, reversed blow) |
| snuff_tell | a long rising inhale up the flue (reversed wind) under the leaning flames |
| snuff | a muffled thoomp from the flue and the sputter of every lamp in the radius |
| gulp | a pipe-snap whoosh, the cap door's clink and a muffled swallow in the cage |
| soot_breath | a rising wheeze in the flue, then a dry rushing exhale |
| cage_drop | the bars clink twice, a short drop whistle, a dull brass clang on landing |
| exposed | a glassy shriek (bowed metal, synthesized; not a voice) |
| death | an ember crackle burst, then the lamps relighting one by one (soft pff) |

| VFX cue | what it is |
| --- | --- |
| lean | every flame within 7 m leans and stretches toward it in the Snuff's tell |
| seams | warm light leaking through the cage's bars and seams, one seam per lamp eaten |
| darkness | map lights at 10%, a cool moon fill stays so floors read; emissive things keep full brightness |
| gulp | the orb drawn up the chimney-neck into the cage, its colour glowing through the bars for 0.5 s |
| soot_breath | black soot flakes falling before the victim's face, then a dense soot cloud with a dull ember shimmer inside; fire or light burns it off in a flash |
| dust_ring | soot dust sifting down onto the floor spot under it before a cage drop |
| exposed | the bars glowing, the wick heart showing through, soot ash falling |
| relight | small flames flying home to their lamps when it dies |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now (pose tracks, knock tiers, the silhouette guard, colours).

- `test_eater_snuff (gate)`:
  - lights within 7 m drop to 0.1 for 3.2 s after a 0.8 s tell
  - a glyph, an orb and a waiting rune keep full emission inside the dark
  - a light spell inside ends the dark and exposes it 4 s
- `test_eater_gulp (gate)`:
  - a charged orb held within 2.4 m is gulped after >= 0.3 s; clicking within the tell fires it first
  - a glyph being drawn within 2.4 m is never touched (it only takes held orbs)
  - a gulped fire orb exposes it and burns it from inside
  - the Ward stops the cap at cost 10
- `test_eater_damage (gate)`:
  - damage x0.35 in its dark with 3 cells/s regrowth; x0.7 lit; x1.5 exposed
  - it dies by plain damage in lit air (no immunity)
  - a medium bolt knocks it off a ceiling (dv >= 2.5)
- `test_eater_lights (gate)`:
  - it eats a lamp within 5 m in 1.2 s; a dead eater relights every lamp it ate
- `test_eater_determinism (gate)`:
  - same seed, same path through lit and dark cells
- `test_eater_breath (gate)`:
  - the cloud blinds 80% and drains 10 focus/s; walking 1.2 m clears it
  - a fire hit from a second wizard burns it off in 0.2 s
- `test_eater_climb (gate)`:
  - it holds a ceiling with 3 of 6 legs planted and falls with 2
  - exposed, it lets go of a ceiling within 0.2 s
- `test_eater_anim (gate)`:
  - every attack's pose track: the last anticipation key equals its telegraph on every tier; only the hold stretches

**Text (i18n):** the page name "Lantern Eater" is already in i18n/creatures (16 languages); any new line (lesson or page text) ships with its 16 translations in the same change.

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the Snuff tell: flames leaning toward it, foe camera at 12 m
- inside its dark: only the cage glow, a glyph and an orb visible
- the gulp: the chimney-neck taking an orb into the cage
- the soot breath from behind the victim: flakes falling in his forward view
- silhouette test: greyscale at 12 m beside a wizard, on the floor and on a ceiling (it must not read as a wizard or a hooded figure)
- exposed: it drops from the ceiling, the heart glowing through the bars
- the death: lights flying home to their lamps
- lit by day-light courtyard: separation from the stone by value

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:400-403, 490-500): a floating hooded cloak with an arm and a lantern (joints.json lantern_eater: cloak, shroud, reaching, snuffed_lantern); orbit drift, a 3.2 s blackout plus a shadow bolt at power 0.75; light exposes it 4 s and any hit kills it then; otherwise immune. Changes:

- **New body (critique C1):** a new model and joints.json entry: the cage root, three ball-jointed neck segments with the cap door, six ball-jointed wick-legs (the rig channels in section 3). The cloak, shroud, reaching arm and swinging lantern go. The voxel model is rebuilt to the new silhouette (1.7 x 0.85 x 1.45 m).
- **Movement:** gravity off only while 3+ legs grip a surface (an adhesion force, not a float); it falls when it loses its grip.
- **Attacks:** the shadow bolt goes (it is not a wizard), replaced by the gulp (held orbs only), the soot breath and the cage drop (body hits); the Snuff gets the leaning-flame tell.
- **Wear:** immunity becomes the light rule (x0.35 / x0.7 / x1.5) so waves can wear it down; map lamps are eaten and relit.
- **DESIGN.md:** the Hebrew summary is rewritten for the new body (no cloak or hood).

## 11. Answers to the critique of 80f0414

The adversarial review of this group (hand group, 80f0414) and what changed. Every number is in the data file.

| finding | answer |
| --- | --- |
| C1 a hooded dark cloak (a Dementor and its kiss; reads as a robed wizard) | new body: a squat lantern cage on six wick-legs that walks ceilings and walls, with a chimney-neck that reaches down to gulp; no cloak, hood, robe or face; wider than tall and never upright (silhouette test shot and a gate check); the face-wrap smother is replaced by the soot breath, a blinding cloud volume that fire or light burns off and walking 1.2 m clears; snuff, gulp, lantern-stomach and the light rule are kept |
| C2 animation is times only; one anticipation for four attacks | section 3 "Attack pose tracks": a track per attack on the new rig (neck .x/.y, flue door, six legs .x/.y), with hold, strike and contact frames, follow-through and recovery; the gulp's hold stretches with gulp_telegraph_s (0.45-0.6 s) |
| C3 knock tiers and interrupts | `knock.tier_dv` [1.0, 2.5, 5.0] (knockdown = knocked off its perch), the stagger interrupt rule, every attack's interrupt stated |
| C3 / M6 colours | accents eaten_light #fec6a1 and flue_glow #fccdbf: its own warm lamp-peach family, 16-17 from the Ward, >= 10 from every school |
| H3 the gulp also cut strokes | the gulp takes held orbs only; drawing no longer scores in its targeting; it is the sight-and-aim creature |
| M4 cloak spread and narrow folds; arm hinges only on z | no cloak; the Snuff splays existing hinged legs; the neck and legs are ball joints (two swing channels), so its reach aims in 3D |
| M9 attacks from behind or beside | the soot breath's tell drops black flakes and their shadows in front of the victim's face; the cage drop sifts a dust ring onto the floor round his feet |
| L6 the same float-and-bob as the echo | it no longer floats: a tripod scuttle on surfaces, and its get-up is a roll-over from its back |
| L7 i18n | the page name is already translated; any new line ships with 16 languages (section 9) |

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/lantern_eater.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
