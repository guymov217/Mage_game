# Living Bell (`living_bell`): detailed design

**The story's fight (25 Dec, [living_fights.md](living_fights.md)):** after the first right answer the fight goes on: off its beam, it rolls.

DESIGN: "הבסטיארי הקסום" (table row and "פעמון חי: העיצוב המפורט"). Data: `data/creatures/bestiary/living_bell.json` (every number). Trial chapter 8. Disrupts: **timing (the rhythm of drawing)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

For three hundred years this bell rang the academy's lesson hours. It rang so long that it learned the beat by heart, and now it rings by itself. Each ring is a pressure wave that erases any glyph still being drawn within 8 m. It does not hunt: it keeps time, and the player must learn to draw between its beats.

## 1. Concept, silhouette, matter, readability, colour

Aged bronze with green patina and a polished lip, hung from a carved oak wall arm. The only light on it is a band of twelve engraved hour marks round its waist (straight clock ticks, never glyphs or a rune circle, critique M7), which light one by one over the whole interval: the countdown is on the bell itself, and it is computed from the real swing.

- **Silhouette:** a big bronze bell hung from a carved oak wall arm by bronze yoke rings, a velvet pennant on the arm; a band of engraved hour marks round its waist lights one mark at a time as the countdown to the next ring; the clapper ball shows below the lip
- **Original:** not a cursed church bell or a monster with a face: a lesson bell that rang for so long it learned the beat by heart; no eyes, no mouth, the clapper is the only thing that moves by itself
- **Geometry (critique H2):** critique H2: the lip hangs 1.85 m above the floor at rest (head height: the swinging lip strikes heads and shoulders in its arc); the clapper ball (0.24 m) hangs 0.15 m below the lip, its centre 1.58 m up, so an ice Bolt from a standing wand at 12 m has a clear line to it (lip 1.85 m up, 1.6 m from the pivot, mouth radius 0.9 m; clapper ball 0.24 m = 11.7 px at 12 m).
- **Size:** 3.182 x 2.494 x 1.763 m (voxel 0.043 m). From the foe camera at 12 m: 154.6 x 121.2 x 85.7 px (minimum 10 px).
- **Accent:** `hour_marks` cover at least 0.09 of the silhouette at L* >= 82. Accent family: verdigris mint (the patina lit from inside); no other creature in the bestiary uses it; the ring wave has no warm-white rim.

| key | colour | role |
| --- | --- | --- |
| bronze | `#5a4a30` | aged bronze shell |
| bronze_light | `#9a8a62` | lit shoulders |
| verdigris | `#5e7a6a` | green patina patches |
| lip | `#c4b08a` | the worn, polished lip band |
| inside | `#3a3024` | the shell's inner face |
| clapper | `#2e2a22` | the wrought-iron clapper |
| oak | `#3a2a20` | the corbel arm |
| pennant | `#46304f` | the velvet pennant (dull plum) |
| hour_marks | `#a7deb4` | twelve engraved hour marks in a band round the waist (straight ticks, clock-like; never a ring of glyphs, so never the Rune form's shape language, critique M7), lit verdigris-mint one by one as the countdown (accent) |

## 2. Body plan and rig

**Inside:** never hollow: a bell is open at the mouth by nature, but its wall is solid bell bronze through its whole thickness (3 to 4 cells), the clapper solid wrought iron, the yoke solid bronze rings, the corbel oak with brass bands; a crater opens onto bright fresh bronze, a crack runs through the wall

A heavy body (542 kg, not today's 80) because a bell's weight is its menace: it barely sways under small spells, it slams a wizard off his feet, and when players break its yoke or the corbel it falls. The corbel is a map Breakable (everything breaks), so dropping the bell is a real answer, and a fallen bell is a second, slower fight.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| yoke (root, hinged to the corbel) | 20 | bronze rings | hinge (swing) + slow yaw on `corbel (map Breakable)`, axis z (swing), y (yaw 0.5 rad/s), limit 0.61 rad, kp 4000 / kd 300 | breaks at 50% of its cells, or when the corbel (a map Breakable) breaks: the bell falls (A4) |
| shell | 480 | bell bronze | fixed to the yoke (they swing together) on `yoke`, axis -, limit 0.0 rad, kp 0 / kd 0 | cannot come off; it cracks (the crack rule) and, fallen and battered, splits into 2-3 pieces |
| clapper | 40 | wrought iron on an iron strap | hinge (pendulum with its own motor) on `shell`, axis z, limit 0.5 rad, kp 900 / kd 40 | the strap breaks at 2 strikes (DESIGN's two stages) or shatters in one blow when frozen: the clapper falls and the bell is dead |
| pennant | 2 | velvet cloth on a brass rod | hinge on `corbel`, axis x, limit 1.3 rad, kp 4 / kd 0.3 | cut, torn or burned like cloth (cosmetic, and the great toll's tell) |

- **Total mass:** 542 kg. **Wear rule:** dead when the clapper is gone (frozen and shattered, or its strap broken), when the shell is cracked (45% of the shell's cells lost, or a crack: craters that join in a line of 6 cells from the lip, each at least 60% of the wall deep), or when alchemy makes it glass and it rings itself apart. Bronze is hard: x0.4 from most hits, x0.6 from blunt matter, x0.3 from fire and cuts; a hot bell struck by ice or water cracks x3 (thermal shock).
- **Poise (pushes on it):** hung, a push becomes swing: dv at the lip = 2 J / 542; a medium bolt (31 N s) sways it about 2 degrees, a great charged earth bolt (386 N s) about 24 degrees. A push changes the swing's phase and amplitude, and the hour band is recomputed from the real swing every tick, so the countdown never lies: a stagger-tier push (0.5 m/s at the lip) shifts the next ring, a knockdown-tier one (1.5) damps the swing below ring amplitude and the band empties and starts again. Fallen, it rocks and rolls like any heavy body.

| how it died | what it leaves |
| --- | --- |
| clapper shattered | the bell sways to rest and hangs silent, hour marks dark: an ordinary bell; iron and ice shards below |
| clapper severed | the clapper falls clanging; the bell hangs silent |
| cracked | its last ring is a dull broken clang; the crack glows and dims; it hangs cracked |
| fallen and battered | the bell split into 2-3 bronze pieces (sleeping Breakables) |
| glass (alchemy) | it rings itself to shards |
| always | the clapper (in the trials it flies to the book) |

## 3. Animation set

Almost all physics: the swing is a PD motor on the yoke hinge, the clapper a pendulum with its own motor, and pushes become swing. The swing is a real pendulum: effective length 0.994 m, natural period 2.0 s, so a half-swing is 1.0 s and the ring interval is a whole number of half-swings (critique H1: it never holds at the apex). The keyed part is the tell (swing amplitude targets and the hour band) and the clapper's draw-back.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| hung | 0 | 2.0 | it does not travel: it swings at its natural period (2.0 s) on its yoke, the amplitude building each half-swing toward the ring (a PD pump on the swing hinge adds energy at the bottom of each swing, never a keyed path); the swing plane yaws 0.5 rad/s toward the nearest wizard |
| rock_roll | 0.6 | 0.9 | fallen on its side, a truncated cone rolls in a circle round its crown (radius 1.9 m, the slant height); the clapper's rocking inside drives it and steers the crown's pivot; the circle's centre (the crown) is the tell of where the lip will pass |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 2 / 4 | 0.3 | physics swing + procedural | variants: a slow 3 degree sway, the clapper drifting and ticking the wall softly, the pennant moving in the draught; the hour band shows the countdown even at rest |
| locomotion | 0 / 0.3 / 0.6 / 0.9 | 0.2 | physics (rocking body) | fallen: it rocks and rolls in an arc round its crown |
| turn | 0 / 1 | 0.3 | PD yaw on the yoke | the swing plane turns toward the nearest wizard at 0.5 rad/s, the yoke creaking (the front of a bell is its swing plane: a mouth-down bell is symmetric under yaw) |
| alert | 0 / 0.3 | 0.1 | keyed | a wizard within 10 m: a single soft tick of the clapper and the mouth turns to him |
| attack_anticipation | 0 / 0.35 / 0.7 | 0.05 | PD swing targets + keyed clapper | ring: the last 0.7 s of the final half-swing: all twelve hour marks lit, the clapper drawn back and glowing, dust falling from the yoke (the countdown before it, over the whole interval, is the band filling mark by mark with a swing that grows each half-swing); toll and fall: their own tracks |
| attack_active | 0 / 0.05 / 0.5 | 0.0 | physics | the clapper strikes; the wave leaves the bell; the slam's arc |
| attack_recovery | 0 / 0.6 | 0.1 | physics (swing decays) | the swing dies away, the hour marks fade to rest |
| frozen_clapper | 0 / 0.7 / 5 | 0.0 | physics + keyed | it swings to ring but the frosted clapper does not move: a shudder and a dull thunk, frost smoking |
| great_toll | 0 / 1.2 / 2.2 / 3.2 | 0.0 | PD swing + keyed | the pennant flares up, every hour mark lights at once, then three rings a second apart |
| hurt_flinch | 0 / 0.05 / 0.4 | 0.0 | physics | the struck shell sways away and hums; dust and a few patina flakes fall from the crater |
| stagger | 0 / 0.5 | 0.0 | physics | a push changes the swing: the band recomputes at once and shows the new countdown (it never lies) |
| knockdown_getup | 0 / 1 / 2 | 0.0 | physics | hung: a violent swing restarts its wind-up; fallen: it tips onto its side and rocks back upright over 2 s |
| death | 0 / 0.5 / 3 | 0.0 | physics + keyed by cause | as the remains table: falls silent and sways to rest, or a broken clang and a glowing crack, or it falls and splits |

### Attack pose tracks (critique C2)

Every attack has its own track in `attacks.<id>.anim` (data). Joint targets are radians on the rig channels below (a slider is in metres), root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the telegraph; active and recovery keys are seconds from the end of the anticipation. **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose telegraph is longer or shorter, the hold grows or shrinks by the difference and every key after it moves with it. The gate test checks that the last anticipation key equals the telegraph and that the hold survives on every tier.

Rig channels (limit, rad): `yoke` 0.61, `yoke_yaw` 3.14, `clapper` 0.5, `pennant` 1.3. the yoke keys are the physical swing the PD pump drives (a pendulum cannot pause at its apex); they are never stretched.

**Ring** (telegraph 0.7 s; hold 0-0.15 s; strike frame +0 s, contact frame +0 s; follow-through 0.12 rad overshoot, settles in 0.3 s). Tier telegraphs (`telegraph_s`): trials 0.8, easy 0.9, normal 0.7, hard 0.7 s. the swing is physics and is never stretched: the hold here is the full-band moment before the clapper draws back, so easier tiers light the whole band earlier in the same swing (trials 0.8, easy 0.9 s); the clapper strikes the far wall at the forward apex, rebounds 0.12 rad and settles in 0.3 s

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | yoke -0.22, clapper 0.1, pennant 0.1 | - |
| anticipation | 0.15 | yoke -0.12, clapper 0.2, pennant 0.1 | - |
| anticipation | 0.45 | yoke 0.12, clapper 0.32, pennant 0.05 | - |
| anticipation | 0.7 | yoke 0.38 | - |
| active | 0 | yoke 0.38, clapper -0.38 | - |
| active | 0.05 | yoke 0.37, clapper -0.2 | - |
| active | 0.5 | yoke 0.2, clapper 0.05 | - |
| recovery | 0 | yoke 0.2, clapper 0.05 | - |
| recovery | 0.6 | yoke -0.1 | - |

**Swing strike (the arc)** (telegraph 0.5 s; hold 0-0 s; strike frame +0 s, contact frame +0 s; follow-through 0 rad overshoot, settles in 0 s). the strike is the swing itself (a pendulum cannot pause at its apex): the keys are the physical swing from the backswing apex to the bottom, never stretched

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | yoke -0.38, clapper 0.1 | - |
| anticipation | 0.1 | yoke -0.36, clapper 0.1, pennant -0.3 | - |
| anticipation | 0.3 | yoke -0.24, clapper 0.05, pennant -0.1 | - |
| anticipation | 0.5 | clapper -0.05, pennant 0.1 | - |
| active | 0 | clapper -0.05 | - |
| active | 0.3 | yoke 0.3, clapper -0.1 | - |
| recovery | 0 | yoke 0.3, clapper -0.1 | - |
| recovery | 0.5 | yoke 0.38 | - |

**Great toll** (telegraph 1.2 s; hold 0.3-0.6 s; strike frame +0 s, contact frame +0 s; follow-through 0.15 rad overshoot, settles in 0.4 s). the pennant flares and the swing is pumped to 28 degrees; three strikes at three apexes 1.0 s apart

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.3 | yoke -0.3, clapper 0.1, pennant -1.2 | - |
| anticipation | 0.6 | yoke -0.45, clapper 0.2, pennant -1.2 | - |
| anticipation | 0.9 | clapper 0.1, pennant -1.2 | - |
| anticipation | 1.2 | yoke 0.49, pennant -1.2 | - |
| active | 0 | yoke 0.49, clapper -0.45, pennant -1.2 | - |
| active | 1 | yoke -0.49, clapper 0.45, pennant -1.2 | - |
| active | 2 | yoke 0.49, clapper -0.45, pennant -1.2 | - |
| recovery | 0 | yoke 0.3, pennant -0.6 | - |
| recovery | 1 | all 0 (rest) | - |

**Fall (when its mount breaks)** (telegraph 0.5 s; hold 0.15-0.35 s; strike frame +0 s, contact frame +0.62 s; follow-through 0.1 rad overshoot, settles in 0.4 s). the yoke shudders (the hold), it drops 1.85 m (contact at 0.62 s), the clapper clangs inside, the shell rings dull and rocks to rest

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | all 0 (rest) | - |
| anticipation | 0.15 | yoke 0.05 | - |
| anticipation | 0.35 | yoke -0.05 | - |
| anticipation | 0.5 | all 0 (rest) | [0, -0.1, 0] |
| active | 0 | all 0 (rest) | [0, -0.1, 0] |
| active | 0.62 | clapper 0.4 | [0, -1.85, 0] |
| recovery | 0 | clapper -0.3 | - |
| recovery | 1 | all 0 (rest) | - |

**Roll over (fallen)** (telegraph 0.9 s; hold 0.3-0.6 s; strike frame +0 s, contact frame +0.3 s; follow-through 0.1 rad overshoot, settles in 0.3 s). the clapper rocks it three times (root x is the rock about the crown), then it rolls 0.6 m along its circle

| phase | t (s) | joint targets (rad) | root (m) |
| --- | --- | --- | --- |
| anticipation | 0 | clapper 0.3 | - |
| anticipation | 0.3 | clapper -0.3 | [0.05, 0, 0] |
| anticipation | 0.6 | clapper 0.4 | [-0.08, 0, 0] |
| anticipation | 0.9 | clapper -0.45 | [0.1, 0, 0] |
| active | 0 | clapper -0.45 | [0.1, 0, 0] |
| active | 0.6 | clapper 0.3 | [0, 0, 0.6] |
| recovery | 0 | clapper 0.2 | - |
| recovery | 0.6 | all 0 (rest) | - |

### Hit reactions and interrupts (the chapter 1-4 convention, critique C3)

- **Knock tiers** (`knock.tier_dv`, dv of its centre of mass): stagger from 0.5 m/s, knockdown from 1.5, fly from 99; below the first it rocks. hung, dv at the lip [stagger: the swing shifts, knockdown: the swing is damped and the band restarts]; it cannot be thrown while hung.
- **Interrupts:** the ring is never cancelled by a push: the ring follows the real swing and the band always shows the true next ring; a stagger shifts it, a knockdown damps the swing and the countdown restarts from empty; the fall cannot be stopped; a knockdown-tier push on a fallen bell stops its roll.
- **Hurt flinch:** the struck part bends away by 0 rad per m/s of dv (capped at its joint limit), the parts beyond it follow as a lag chain (0.12 s each), and it sheds by tier (rock / stagger / knockdown / fly: 0 / 3 / 8 / 15; patina flakes and dust per tier).
- **Per attack:** Ring: the ring is never cancelled by a push: the ring follows the real swing and the band always shows the true next ring; a stagger shifts it, a knockdown damps the swing and the countdown restarts from empty; the fall cannot be stopped; a knockdown-tier push on a fallen bell stops its roll; Swing strike (the arc): physics, not a choice: a push changes the swing and so the strike; ice in the clapper does not stop the swing; Great toll: as the ring: never cancelled by a push; ice in the clapper ends it; Fall (when its mount breaks): cannot be stopped once the yoke or the corbel breaks (it is gravity); Roll over (fallen): a knockdown-tier push on it stops the roll.

## 4. Attacks

The ring is the mechanic; the slam keeps players from hiding under it; the great toll is its late-fight escalation; the fall and the roll are what happens when players break its mount.

### A1. Ring

- **Telegraph:** 0.7 s. the countdown: the bell swings at its natural period and the twelve hour marks round its waist light one by one over the whole interval, starting the moment the last ring ends, while each half-swing grows; the strong tell is the last 0.7 s of the final half-swing: every mark lit, the clapper drawn back and glowing, dust falling from the yoke
- **Range / area:** 0 / 8 m; a sphere expanding at 16 m/s to 8 m (0.5 s to the edge); beside the swing plane the radius is x0.6
- **Timing:** active 0.5 s, recovery 0.6 s, cooldown 4.0 s.
- **Hit:** `HitEvent` kind `blast`, 8.0 N s from the shell, radius 3.0 m, erases strokes within 8.0 m; can_sever false.
- **Push:** blast 8.0 N s, r 3.0 m; dv at 0.5 m: 0.79 (rock), dv at 1 m: 0.63 (rock), dv at 2 m: 0.31 (rock).
- **Self ring:** critique L4: a ring the players cause (a 40 N s hit, lightning, sound) gives a 0.3 s hum first: the marks flicker and the shell hums, then the wave (hum_s 0.3)
- **Net:** one rule for every creature effect on a stroke (the moth's bite, the bell's erase, the leech's tremor): it is judged on the shared simulation clock against the stroke's own tick-stamped samples (StrokeSample.tick), never against local frame time. The drawing client predicts it with the same seeded sim; the server's result is final. On a mismatch the client shows the server's truth within 0.1 s: a stroke the server cut snaps back to the cut point and the trimmed tail fades grey (the same fade as a cancel); a cut the client predicted but the server did not re-lights the tail. Test: the same input recording and seed on host and client give the same tick for the bite or the erase.
- **Countdown:** the band fills over the whole interval: one mark per interval / 12, from the moment the last ring ends; it is recomputed from the real swing every tick (marks 12)
- **Numbers:** wave_mps 16, aim_jitter_rad 0.02, aim_jitter_s 0.3, crack_glass_m 4, side_k 0.6.
- **Voxels:** within 1.5 m of the lip a sand-blast of 1-3 surface voxels (cloth first); none farther out
- **Effect:** as the front passes a wizard, any stroke he is drawing is erased (DESIGN; no mana was paid, the focus spent is lost); a charged orb survives (the glyph was finished) but the aim shakes 0.02 rad for 0.3 s; glass, ice and crystal within 4 m crack (everything breaks)
- **Counter / dodge:** draw right after a ring (the band empties: a full interval to draw), draw short, stand past 8 m or beside the swing plane (x0.6), use Echo, freeze the clapper, grip it with telekinesis, or cancel the ring with a sound spell in the wave's path
- **Draw-then-aim:** the bell's lesson: draw right after a ring and hold the charge through the next one; the orb is safe, the stroke is not
- **Interrupt:** the ring is never cancelled by a push: the ring follows the real swing and the band always shows the true next ring; a stagger shifts it, a knockdown damps the swing and the countdown restarts from empty; the fall cannot be stopped; a knockdown-tier push on a fallen bell stops its roll

### A2. Swing strike (the arc)

- **Telegraph:** 0.5 s. the backswing's apex: the bell hangs a moment at the top of its backswing, the yoke groans and the pennant whips, then the lip comes down through head height; the arc's plane is the plane it has turned toward you
- **Range / area:** 0 / 1.5 m; the lip's arc at head and shoulder height: a band 1.5 m either side of the bell along the swing plane, 0.5 m across it
- **Timing:** active 0.3 s, recovery 0.5 s, cooldown 1.0 s.
- **Hit:** `HitEvent` kind `blunt`, 480 kg at 1.94 m/s; effective-mass rule, e 0.2; can_sever false.
- **Push:** 122.87 N s -> dv 4.14 m/s: **knockdown**.
- **By amplitude:** the strike grows with the swing: a 6 degree build swing (lip 0.53 m/s) staggers, the 22 degree ring swing (1.94 m/s) knocks down (build_6deg_J 33.6, ring_22deg_J 122.9)
- **Voxels:** a blunt crater about 0.06 m where the lip strikes (hat, head or shoulder); on the head, DESIGN's head-hit penalty
- **Effect:** a knockdown: the wizard is thrown 1-2 m off his feet away from the bell
- **Counter / dodge:** do not stand in the arc; step 0.5 m out of the swing plane during the backswing; duck under nothing (the lip is at head height); the Ward halves it
- **Draw-then-aim:** none special
- **Interrupt:** physics, not a choice: a push changes the swing and so the strike; ice in the clapper does not stop the swing

### A3. Great toll

- **Telegraph:** 1.2 s. the pennant flares straight up and every hour mark blazes at once; a deep creak from the yoke and the swing pumped high (28 degrees)
- **Range / area:** 0 / 10 m; three rings 1.0 s apart, each to 10 m
- **Timing:** active 2.5 s, recovery 1.0 s, cooldown 12.0 s.
- **Hit:** `HitEvent` kind `blast`, 8.0 N s from the shell, radius 3.0 m, erases strokes within 10.0 m; can_sever false.
- **Push:** blast 8.0 N s, r 3.0 m; dv at 0.5 m: 0.79 (rock), dv at 1 m: 0.63 (rock), dv at 2 m: 0.31 (rock).
- **Numbers:** rings 3, gap_s 1, clapper_hitbox_k 1.5, when_shell_lost 0.25.
- **Voxels:** as the ring
- **Effect:** three erasing rings a half-swing apart (the clapper is let strike both walls); while it tolls the clapper swings wide out of the mouth and is easier to hit (x1.5 hitbox)
- **Counter / dodge:** get out of 10 m during the 1.2 s tell, or draw only short glyphs in the 1.0 s gaps; freeze or strike the exposed clapper
- **Draw-then-aim:** hold a charge from before the toll and fire between rings
- **Interrupt:** as the ring: never cancelled by a push; ice in the clapper ends it

### A4. Fall (when its mount breaks)

- **Telegraph:** 0.5 s. the yoke cracks visibly, dust pours from the corbel, a long creak; its shadow on the floor sharpens
- **Range / area:** 0 / 0.9 m; the lip circle (radius 0.9 m) under the mouth
- **Timing:** active 0.7 s, recovery 1.0 s, cooldown 0.0 s.
- **Hit:** `HitEvent` kind `blunt`, 480 kg at 6.0 m/s; effective-mass rule capped: critique H2: the push is capped, not 480 kg x 6 m/s: the lip lands on a foot or a shin (a crush on that part, the two-stage break rule: first broken, then off on a second crush or the roll) and the body is shoved off the lip line at the knockback cap; a wizard inside the lip circle is not thrown at all: the inner crown strikes his hat and head, drives him to his knees and he is trapped; can_sever false.
- **Push:** 120.0 N s -> dv 4.05 m/s: **knockdown**.
- **Trap:**  (lip_r_m 0.9, lift_m 0.3, lift_s 0.6, ring_stun_s 2)
- **Voxels:** at the lip line: a crush on the foot and shin it lands on (blunt, two-stage break); inside: a blunt crater on the hat and the crown of the head; the floor's top layer cracks in a ring
- **Effect:** players break the yoke or the corbel; the bell drops. A wizard inside the lip circle is trapped under it (dark, muffled: the game's sound low-passed for him); he gets out by blasting (a knockdown-tier Burst or Nova inside lifts the lip 0.3 m for 0.6 s and he crawls out) or levering (telekinesis or an earth Raise lifts it); a ring from inside stuns him 2 s. Fallen, its ring is muffled (radius 4 m, every 3 s) and it rolls (A5)
- **Counter / dodge:** step out from under it during the 0.5 s creak
- **Draw-then-aim:** none special
- **Interrupt:** cannot be stopped once the yoke or the corbel breaks (it is gravity)

### A5. Roll over (fallen)

- **Telegraph:** 0.9 s. fallen on its side it rocks three times; the crown is the pivot and the lip sweeps a circle round it (radius 1.9 m): the crown and the swept dust show where the lip will pass
- **Range / area:** 0 / 1.2 m; the lip's path on its circle round the crown, one body length per roll
- **Timing:** active 0.6 s, recovery 0.6 s, cooldown 2.0 s.
- **Hit:** `HitEvent` kind `blunt`, 480 kg at 0.6 m/s; effective-mass rule, e 0.1; can_sever false.
- **Push:** 34.83 N s -> dv 1.17 m/s: **stagger**.
- **Numbers:** muffled_radius_m 4, muffled_interval_s 3.
- **Voxels:** crushed feet: blunt voxels on the foot and shin it rolls on (the two-stage break rule)
- **Effect:** a stagger and crushed feet; fallen, its muffled ring still erases strokes within 4 m every 3 s
- **Counter / dodge:** step off its circle: it can only roll round its crown; move toward the crown or out past the circle
- **Draw-then-aim:** none special
- **Interrupt:** a knockdown-tier push on it stops the roll

## 5. Mechanic and the 28 schools

**It disrupts timing.** Its ring erases a stroke in progress, so the player must draw in the gaps. **How the player beats it:** draw right after a ring, short glyphs, Echo, hold a charge through a ring (a finished glyph survives), freeze the clapper and strike it, grip the clapper with telekinesis, cut its strap, cancel a ring with a sound spell, drop it by breaking the yoke or the corbel, or crack it (thermal shock: heat it with fire, then ice or water).

| school | what happens to it |
| --- | --- |
| fire | bronze takes x0.3, but three fire hits within 4 s make it hot (dull red glow) for 6 s: a hot bell struck by ice or water cracks x3 (thermal shock) |
| water | a splash; on a hot bell: steam and thermal shock (x3 crack) |
| earth | dents (blunt x0.6); stones bounce off and fall (they do not lodge in bronze); a blow of 40 N s or more on the shell rings it on its own (half radius) after a 0.3 s hum |
| air | pushes its swing: the band recomputes and shows the new countdown at once (the ring may come earlier or later); no damage |
| ice | on the clapper: frozen 5 s (DESIGN), and any hit on the frozen clapper shatters it (dead); on the shell: frosted, the next ring is muffled (radius x0.5); a hot shell cracks x3 |
| lightning | bronze conducts: it arcs to wizards within 1.5 m of it, and the jolt makes it ring on its own after a 0.3 s hum |
| telekinesis | grips the clapper still for 3 s (no ring); squeezing the strap breaks it in two stages; the 480 kg shell cannot be lifted |
| levitation | nothing while it hangs; fallen it is too heavy (over 120 kg) |
| metal | a magnet swings the bronze bell toward the caster (it can be swung into a foe) or holds the iron clapper 3 s; a metal shot rings it |
| psychic | nothing: no mind |
| shadow | nothing: it keeps the beat, it does not see |
| necromancy | nothing |
| life | nothing |
| blood | a scratch (cut x0.3) |
| arcane | unbinds its animation 3 s: no self-ring |
| time | rewinds its swing 2 s: the band drops back with it |
| gravity | a well under it drags the swing (damping): the amplitude builds slower and the next ring is one half-swing later (the band shows it); a strong well tears a damaged yoke (30% lost) and drops it |
| space | nothing special |
| alchemy | bronze to lead: a dead tone, no ring for 6 s; to glass: its next ring shatters it |
| size | shrunk: ring radius x0.5; grown: x1.5 |
| illusion | nothing |
| sound | a sound spell meeting the ring's wave cancels both (interference); sound on the bell makes it ring on its own (half) after a 0.3 s hum; a charged sound Nova cracks it x2 (resonance) |
| nature | vines climb the corbel and bind the yoke 4 s: no swing (the band freezes and dims), a ring at half radius when they break |
| light | nothing |
| animation | nothing: it is already animated (the spell fizzles) |
| beasts | nothing special |
| chaos | acts as the rolled school |
| blades | cuts the clapper's strap in two stages; scratches bronze (x0.3) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props dent it and, at 40 N s or more, ring it; a thrown wizard hitting the shell rings it (half radius)..

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | dents and swings it; at 40 N s rings it (after a hum); aimed at the clapper ball below the lip (11.7 px at 12 m) it is the ice answer |
| burst | reaches the lip (1.85 m) from within the cone's range; it pushes the swing (the band recomputes) |
| beam | a fire Beam heats it fast (hot in 1 s held); an ice Beam on the clapper freezes it in 0.3 s |
| wall | a Wall does not stop the ring (it is a pressure wave); glass and ice Walls within 4 m crack on each ring |
| nova | under or beside the bell a Nova pushes its swing; inside a fallen bell a knockdown-tier Nova lifts the lip and frees a trapped wizard |
| rune | it never touches the floor while it hangs; a fallen bell rolls onto runes |
| raise | a raised pillar under the mouth stops a fallen bell's roll or levers it up off a trapped wizard; beside a hung bell it blocks the arc |
| imbue | an ice imbue on the wand lets one touch of a Bolt freeze the clapper (no charge needed) |

## 6. AI

Hardly an AI at all: a beat, a mouth that turns to the nearest wizard, a slam for whoever stands under it. There is no hold on any tier (a pendulum cannot pause at its apex); hard is faster only by fewer half-swings per ring.

| state | enter when | leave when |
| --- | --- | --- |
| hang | no wizard within 10 m | a wizard within 10 m |
| alert | a wizard within 10 m | 0.3 s |
| wind | the last ring ended: the band starts filling and the swing builds | the ring, at the forward apex of the last half-swing |
| ring | wind done | the wave has reached its radius |
| slam | a wizard in the swing arc (physics: every pass strikes) | he leaves the arc |
| toll | 25% of its shell lost (or the first crack line) or the clapper frozen once, toll ready | three rings |
| frozen_clapper | ice on the clapper | 5 s, or shattered (dead) |
| fallen | the yoke or the corbel broke | dead |
| dead | the wear rule | - |
| trapped | fallen onto a wizard inside the lip circle | he blasts or levers out, or the bell is moved |

- **Target choice:** the ring is on its beat and hits everyone; the swing plane turns to the nearest wizard (the wave is weaker beside the plane); the arc strikes whoever stands in it
- **Spacing:** none (it hangs). It never holds a ring: the ring follows the swing, and a pendulum cannot pause at its apex (critique H1: the hard tier's 0.4 s hold is removed)
- **Cover and breakables:** cover does not stop the ring (it is a pressure wave through the room); glass, ice and crystal props within 4 m crack on every ring
- **In a group:** two bells ring half a beat apart (their swings in opposite phase), so the gaps are half the interval; each has its own band, so the player reads both countdowns

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| count | 1 / 1 | 1 / 1 | 1 / 2 | 2 / 2 |
| interval_s | 4.0 | 5.0 | 4.0 | 3.0 |
| half_swings | 4 | 5 | 4 | 3 |
| telegraph_s | 0.8 | 0.9 | 0.7 | 0.7 |
| radius_m | 8.0 | 7.0 | 8.0 | 9.0 |
| toll | False | False | True | True |

## 7. Where it appears

It needs an anchor (a wall arm), so it appears on maps that have one; in waves and deathmatch its beat becomes the rhythm of the whole fight.

- **Trials:** chapter 8 (the advanced schools): the old bell tower before the Forgotten Lecturer. Lesson (existing line): freeze the clapper, then strike between rings. The room has a breakable corbel, so dropping it is a second answer.
- **Waves:** from wave 7, on maps with bell anchors (a wall arm by a gate): it hangs there for the wave and its beat sets the wave's rhythm
- **Deathmatch:** a 60 s creature on maps with a bell anchor: it rings over the whole fight for 60 s or until silenced
- **Summon:** not summonable.

## 8. Sound and VFX cues

Real bell recordings, stylized: the attack hard and the tail cut short (L1), so the ring is a beat, not a wash. Its creaks and ticks are the cues before the beat.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| ring | a real bell strike (CC0 bell recordings), stylized L1: a hard attack, the tail cut to about 1.2 s, almost dry |
| wind | the yoke's wooden creak at the bottom of each swing (CC0 wood creak), louder as the swing grows, and a rising metal hum in the last 0.7 s |
| tick | a soft clapper tick on the wall |
| slam | a low bronze whoosh and a deep bonk on contact |
| toll | three rings a second apart, the first preceded by a long creak |
| frozen | a dull iron thunk and ice crackle |
| crack | a broken clang (the bell sound with a buzzing split) |
| fall | a groan, a splintering crack, a huge clang on the floor |
| muffled | a choked clank from the fallen bell |
| hum | a 0.3 s shell hum before a self-ring the players caused (synth on a real bell partial) |
| trapped | inside a fallen bell: the world low-passed, a ring is a deafening dull boom |

| VFX cue | what it is |
| --- | --- |
| hour_band | twelve engraved hour marks (straight ticks in a band, never glyphs or a rune circle) light one by one over the whole interval from the moment the last ring ends; in the last 0.7 s all twelve blaze and the clapper glows drawn back |
| wave | one thick expanding shell of refracting air: a cool refraction rim with a faint mint edge, never a warm-white rim (it must never read as a Ward or a Ward burst, critique M6), floor dust kicked as it passes (one shell, never the sound school's three nested arcs) |
| erase | a stroke the wave passes shatters into fading grey flecks |
| dust | dust falling from the yoke on the wind-up |
| hot | a dull red glow on a hot shell, steam on thermal shock |
| crack | a crack line glowing along the wall, then dimming |
| trap | a trapped wizard's screen: dark, the hour band glowing faintly through the bronze above him |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_hand_group.gd` checks this file now.

- `test_bell_ring (gate)`:
  - a stroke in progress 6 m away is erased when the wave reaches it (0.375 s after the strike)
  - a stroke at 9 m is not
  - a charged orb survives; its aim shakes <= 0.02 rad
  - the ring comes every half_swings x 1.0 s (4.0 +- 1 tick on normal)
  - the ring blast is 8 N s and pushes only within 3 m
- `test_bell_telegraph (gate)`:
  - the band fills over the whole interval from the end of the last ring and is recomputed from the swing every tick
  - a 31 N s push in the countdown changes the next ring tick and the band shows it on the same tick
  - the strong tell is >= 0.3 s on every difficulty; no tier holds a ring
  - the swing period is 2.0 s on every tier
  - a self-ring hums 0.3 s before its wave
  - the great toll's tell is 1.2 s
- `test_bell_clapper (gate)`:
  - ice on the clapper: no ring for 5 s; a hit on the frozen clapper kills it
  - telekinesis on the clapper: no ring for 3 s
  - two cuts on the strap drop the clapper
  - an ice Bolt from 12 m at standing wand height (1.4 m) hits the clapper ball on a clear line
- `test_bell_slam (gate)`:
  - a wizard in the arc at the ring swing is knocked down (dv >= 2.5); at a 6 degree build swing he staggers
  - 0.5 m out of the swing plane is untouched
- `test_bell_fall (gate)`:
  - breaking the corbel drops it after a 0.5 s creak
  - a wizard at the lip line takes a crush on a foot or shin and a capped push (120 N s)
  - a wizard inside the lip circle is trapped; a knockdown-tier Burst inside lifts the lip 0.3 m for 0.6 s
  - fallen, it rings at 4 m every 3 s and rolls on a circle round its crown
- `test_bell_physics (gate)`:
  - a great charged earth bolt swings it about 24 degrees and delays the ring
  - a hot bell hit by ice cracks x3
  - glass within 4 m cracks on a ring
- `test_bell_determinism (gate)`:
  - the same seed rings on the same ticks
- `test_bell_toll (gate)`:
  - the toll comes at 25% of the shell lost (before death at 45%)
- `test_bell_net (gate)`:
  - the same input recording and seed on host and client give the same erase tick for every stroke

**Text (i18n):** the page name is in i18n/creatures; the lesson line stays ("Freeze the clapper, then strike between rings."); any new line ships with its 16 translations in the build change.

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the countdown: the hour band filling over an interval, foe camera at 12 m
- the strong tell: all marks lit, the clapper drawn back
- the wave passing a wizard and his stroke breaking into grey flecks (no warm-white rim)
- the arc strike throwing a wizard
- the frozen clapper at 12 m (the ball below the lip)
- the fall after the corbel breaks, and a wizard trapped under it
- the fallen bell rolling round its crown
- the cracked bell's last clang

## 10. Today on beasts/chapter1, and what changes

Today (creature_ai.gd:392-399): it floats with gravity 0 and no rope, rings every 4 s cancelling drawing within 8 m with no sound cue; ice on the clapper freezes it 5 s, then any hit kills it, or the clapper severed; otherwise immune. Changes: it hangs from a breakable corbel by a hinged yoke (real swing), the ring is a travelling wave with a push, a sound and glass cracking, the slam, the great toll and the fall/roll phase are new, bronze takes damage by the wear rule and cracks by thermal shock, and the mass is raised to 542 kg (critique L8: `data/creatures/encounters.json` still says 80; the build sets 542). With the critique: the ring follows the swing (interval = half-swings), the hour band of twelve marks, the side-of-plane radius (x0.6), the hum before a player-made ring, the great toll at 25% shell lost, the capped fall with its trap, and the roll around the crown.

## 11. Answers to the critique of 80f0414

The adversarial review of this group (hand group, 80f0414) and what changed. Every number is in the data file.

| finding | answer |
| --- | --- |
| H1 the swing period and the ring interval disagree; hard held a ring at the apex | the swing is a real pendulum (0.994 m, period 2.0 s): the ring comes on a whole number of half-swings (trials 4 / easy 5 / normal 4 / hard 3), the countdown band is recomputed from the real swing every tick, and no tier holds a ring |
| H2 the great toll at "half its shell", but it dies at 45% lost; clapper out of reach | the toll comes when 25% of the shell is lost; the lip hangs at 1.85 m and the clapper ball (0.24 m, 11.7 px at 12 m) 0.15 m below it, in a clear line from a standing wand |
| C2 animation is times only | section 3 "Attack pose tracks": ring, strike, toll, fall and roll each have a track on the yoke hinge, clapper and roll channels, with hold, strike and contact frames, follow-through and recovery |
| C3 knock tiers and interrupts | hung `knock.tier_dv` [0.5, 1.5, 99] at the lip (it cannot be knocked down while hung) and `fallen_tier_dv` for the fallen bell; every attack names its interrupt |
| C3 / M6 colours | the accent is hour_marks #a7deb4 (verdigris mint, its own family); ring_rim was too near sound and is removed (the wave has no warm-white rim) |
| the ring pushed with a made-up wave model | the ring is a blast through the knockback model: J 8, r 3 (a stagger at most up close), erase radius 8 m; behind_k is gone (behind is the wall), beside the swing plane the radius is x0.6 |
| the swing slam had no real speed | renamed "Swing strike (the arc)": 480 kg at the lip's 1.94 m/s on the ring swing, effective-mass rule e 0.2, J 122.9: knockdown; a 6 degree build swing gives J 33.6 (stagger) |
| the fall used 542 kg x free-fall speed on a wizard | the fall's J is capped at 120 (the rim lands first and the bell rocks; cap_note in data), active 0.7 s; a wizard under the mouth is trapped (lifts 0.3 m in 0.6 s, a 2 s ring stun inside) |
| the roll rolled like a barrel | fallen, it rocks and rolls in arcs round its crown (a bell is a cone); 480 kg at 0.6 m/s, e 0.1, J 34.8 |
| M7 the rune band reads as the Rune form | twelve straight hour ticks, clock-like, never glyphs or a ring of signs |
| L4 a self-made ring had no tell | a ring the players cause (a 40 N s hit, lightning, sound) hums 0.3 s first: the marks flicker, then the wave |
| M5 network | the erase is judged on the sim tick against the stroke's tick-stamped samples; the client predicts, the server is final, a mismatch shows within 0.1 s |
| L8 encounters.json mass 80 | listed as a TODO in data (`todo`) and section 10; the build sets 542 |
| L7 i18n | no new player text; any new line ships in 16 languages (section 9) |

## Conventions (shared by every creature in this group)

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/living_bell.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
