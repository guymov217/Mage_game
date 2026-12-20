# Mother of Moths (`moth_mother`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "אם העש: העיצוב המפורט"). Data: `data/creatures/bestiary/moth_mother.json` (every number). Trial chapter 6. Disrupts: **the length of the stroke (long lines are eaten) and the held charge (light is food)**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

In the night reading hall a great lantern burned for three hundred years, and every night the moths came. Some hatched in its wax and fed on its light until they were as big as a raised hand. Now they carry it. Four great moths hold it up by silk threads and four more hunt over the floor. They are drawn to the wand's light, and they eat any line that is drawn too slowly. The flame is the mother: put it out and the swarm scatters.

## 1. Concept, silhouette, matter, readability, colour

The lantern is warm light behind smoky glass, never fire orange: fire orange is reserved for the fire school, and it shows only on the Bolts she shoots and on moths that burn. The moths are the glyph moths' grown kin, the same wings and the same eyespots, so a player who met the glyph moths knows what they do. The flame's three stages show as three clear steps of pane brightness, readable in greyscale at 12 m.

- **Silhouette:** a tall six-sided reading lantern of dark brass and smoky glass with a peaked plum roof, hanging from a ring by four taut silk threads; at the top of each thread a great moth (0.9 m span) beats slowly, so the lantern hangs from four living kites; four more great moths circle low over the floor; the panes glow warm, and the flame inside rises and falls like breath
- **Original:** not a fairy, a spirit or a giant insect queen: a lantern from the academy's night reading hall, fed by moths for so long that the moths that hatched in its wax grew big and now carry it; the 'mother' is the flame. Its moths are the glyph moths' grown kin (same wings and eyespots), so the player already knows what they do
- **Size:** 4.62 x 5.005 x 4.18 m (voxel 0.055 m). From the foe camera at 12 m: 224.5 x 243.2 x 203.1 px (minimum 10 px).
- **Accent:** `pane_glow`, `fed_glow` cover at least 0.14 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| brass | `#6a5a3a` | the lantern frame, aged brass |
| brass_light | `#a88c58` | lit edges and the filigree |
| roof | `#4a3a46` | the peaked roof (dull plum lacquer) |
| glass | `#5a5248` | the smoky panes when the flame is low (they glow from inside) |
| wax | `#8a7a6a` | the wax heart and drips on the base grate |
| wing | `#8f7690` | the great moths' wings (the glyph moths' wing, grown) |
| wing_pale | `#cdbca6` | wing margins and the silk threads |
| vein | `#4a3a4c` | wing veins and bodies |
| pane_glow | `#ffdcb8` | the lit panes and the flame's light on the frame (accent) |
| fed_glow | `#ffddcc` | the moths' eyespots when they hunt or burn (accent) |

## 2. Body plan and rig

**Inside:** never hollow: the lantern's frame is solid cast brass (2 cells thick) round a solid wax heart (3 x 4 x 3 cells) that holds the wick; the panes are solid glass; each great moth is its own body of wing membrane over a body of chitin, fat and moth-silk (a cut opens onto pale fat and silk); a crater in the frame opens onto bright fresh brass, a cut wing tears along its veins

She really flies: four bearer moths carry the lantern on rope joints, and each carries a quarter of its weight. Each douse scares a bearer away, so she sinks lower. Kill the bearers and she falls. The panes are the gates: each is a breakable piece, and the flare shutter is a pane that opens by itself.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| lantern (root: frame, roof, finial, base grate) | 50 | cast brass, lacquered roof | root | cannot come off; it dents and cracks; at 75% of its cells lost the frame bursts (dead, the wear rule) |
| panes (6, two of them the flare shutter) | 8 | smoky glass in brass beading | fixed on `lantern`, axis -, limit 0 rad, kp 0 / kd 0 | a pane cracks at its first blunt, earth, ice or sound hit (or one water hit while the flame blazes: thermal shock) and breaks out at the second: an opening on that side for the rest of the fight |
| wax heart and wick | 5 | wax, a braided silk wick | fixed on `lantern`, axis -, limit 0 rad, kp 0 / kd 0 | cannot be reached except through an opening; it is the core and falls out when she is dead |
| handle ring and four silk threads | 2 | brass ring, moth silk | rope on `lantern`, axis -, limit 1.3 rad, kp 0 / kd 0.4 | each thread is cut by one blade or arcane hit, or burned through by 1 s of fire: its bearer flies free |
| bearer moths (4) | 10 | wing membrane, chitin, fat, silk | rope on `handle ring and four silk threads`, axis -, limit 1.3 rad, kp 0 / kd 0.4 | a wing tears off at 2 strikes (the moth falls); any medium hit kills it; each bearer carries a quarter of the lantern's weight |
| hunter moths (4) | 10 | wing membrane, chitin, fat, silk | free body (no joint): each flies on its own (a flight controller, gravity on, wing lift), leashed by the AI within 12 m of the lantern | a wing tears off at 2 strikes (it falls and flutters on the floor); any medium hit kills it |

- **Total mass:** 85 kg. **Wear rule:** the flame has three stages and the fight is the flame: a douse (water through an opening) takes a stage; plain damage takes a stage at each 25% of the frame's cells lost, so the frame bursting at 75% is also the end (waves can win without the puzzle). Brass takes x0.5 from most hits and x0.8 from blunt matter; glass breaks by the pane rule; the moths die to any medium hit (12 N s), so the swarm can be thinned by anyone
- **Poise (pushes on it):** hung from four flying threads, a push swings and drifts her: dv = 2 J / 85; a medium bolt (31 N s) swings the lantern 0.73 m/s and the bearers labour 1.5 s to steady it; a stagger-tier dv (1.0 m/s) cancels a flare in its tell; a knockdown-tier one (2.5 m/s) drops her 0.8 m and the bearers fight back up. A 2.5 kg moth is thrown by anything: a small bolt (12.6 N s) gives it 10 m/s and walls kill it

| how it died | what it leaves |
| --- | --- |
| doused | steam from the openings, the flame out, the moths scatter to the windows as ordinary night moths; the lantern sinks on slack threads, lands on its grate and tips over: a cold brass lantern with cracked panes, wax spilled |
| frame burst (wear) | the frame splits along a seam; the wax heart pours out and its flame dies on the floor in 2 s; brass plates and glass fall (sleeping pieces) |
| fallen (bearers killed) | it drops, the grate and two panes smash, it rolls onto its side; the flame gutters out unless fire feeds it |
| frozen (ice through an opening) | frost blooms over the inside of the panes, the wick freezes; the panes crack from the cold |
| every moth | a dead moth falls as a body (wings, chitin, scales), burnt to a curl if it died burning |
| always | the wick (the core) rolls out of the wax, still faintly glowing (in the trials it flies to the book) |

## 3. Animation set

The lantern is physics: it swings on its threads, and hits swing it. The moths' wingbeats are procedural, and their tells are keyed poses (a dart's arc, wings in a V, a fold before a dive). The phase changes are their own animations: the douse's steam, the rekindle's spiral, the fall.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| carried | 1.3 | 0.33 | the bearers fly and the lantern swings under them on real rope joints: she drifts 9 m from the nearest wizard and turns her broken side away (yaw 0.6 rad/s) |
| hunter_patrol | 4 | 0.25 | each hunter pickets 4-6 m from a wizard in a lazy figure eight at head height |
| hunter_dart | 9 | 0.12 | the dart to a stroke's tip: a straight, readable arc, wings swept |
| grounded_drag | 0.4 | 1.2 | with fewer than two bearers the lantern sits on its grate; the last moth tugs it along the floor in jerks, scraping |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 1.5 / 3 | 0.3 | physics (threads) + procedural wingbeat + keyed flame | variants: the flame breathes (pane glow up and down over 3 s); a bearer pair swaps places over the ring; a hunter lands on the roof and grooms its feelers; wax drips from the grate and hisses |
| locomotion | 0 / 0.17 / 0.33 | 0.2 | procedural wingbeat + physics | carried: bearers beat in alternating pairs, the lantern swings 5-8 degrees behind them; grounded: the lantern lurches and scrapes |
| turn | 0 / 0.6 | 0.2 | bearers bank (keyed) + physics | the bearers bank round the ring; the lantern lags and swings to put its broken side away from the wizard |
| alert | 0 / 0.4 | 0.1 | keyed | a wizard draws or lights an orb: every moth turns its eyespots to him at once and the flame flares a step brighter |
| attack_anticipation | 0 / 0.3 / 0.63 / 0.9 | 0.05 | keyed + physics | feast: a hunter breaks off and darts on a visible arc, hovering at the stroke's tip with wings in a tight V (0.63 s); flare: the shutter facing the wizard swings open and the flame swells white-gold (0.9 s); gale: all four bearers raise their wings together (0.6 s); ember rain: the lantern tilts, the floor under it lights gold (0.7 s); dive: a burning hunter stops dead and folds its wings (0.5 s) |
| attack_active | 0 / 0.08 / 0.3 | 0 | physics + keyed | the bite snaps the stroke; the flare's fire Bolt leaves the shutter; the gale's downbeat; embers pour; the dive |
| attack_recovery | 0 / 0.5 | 0.1 | physics | the shutter swings shut, the hunter climbs back to its picket, the bearers level the lantern |
| hatch | 0 / 0.75 / 1.5 | 0.1 | keyed | an egg of light swells in the flame (wax bubbling at the grate), then a wet moth crawls out through the top vent and opens its wings |
| doused | 0 / 0.2 / 1.2 / 2 | 0 | keyed + physics | the phase change: steam bursts from every opening, the flame coughs down a stage, the panes darken a step, a bearer and a hunter tear loose and flee to the room's edge, the lantern drops on its threads and swings |
| rekindle | 0 / 1 / 2 | 0.1 | keyed + flight | the fled moths spiral slowly back into the top vent (3 m/s, readable), each one bursting into a puff of light as it burns; two reaching the flame give it back a stage |
| grounded | 0 / 0.5 / 1.5 | 0 | physics | threads go slack one by one, the lantern drops onto its grate, rocks and settles; the last moth tugs |
| hurt_flinch | 0 / 0.05 / 0.4 | 0 | physics | by direction and strength: the lantern swings away from the blow on its threads (5-30 degrees), glass rattles, the flame gutters toward the hit side; a struck moth tumbles 0.3 s and beats back into line |
| stagger | 0 / 0.6 | 0 | physics | a stagger-tier hit cancels a flare in its tell: the shutter slams, the bearers scatter half a metre and regroup |
| knockdown_getup | 0 / 0.8 / 1.5 | 0 | physics + righting | a knockdown-tier hit swings her 40 degrees and drops her 0.8 m; the bearers labour back up over 1.5 s (righting by the threads); a knocked-down moth flutters on its back, then rights itself |
| death | 0 / 0.3 / 1.5 / 3.5 | 0 | physics + keyed by cause | doused: steam, the flame goes out, the moths scatter silent to the windows and the lantern sinks; burst by damage: the frame splits and burning wax spills and dies; fallen: it smashes; frozen: frost blooms inside the panes; each moth that dies burning falls as a burnt curl |

## 4. Attacks

Two moves are the mechanic: the feast eats long strokes and the sip drains held orbs. Two keep wizards away: the gale and the ember rain. The flare is her shot, and it opens a window into her. The dive and the fall belong to the last phase.

### A1. Line feast (a hunter eats a long stroke)

- **Telegraph:** 0.63 s. 0.62 s into a stroke, the nearest hunter within 6 m breaks off its picket and darts on a visible arc to the stroke's newest point; it hovers there with wings in a tight V and its eyespots light; then it bites
- **Range / area:** 0 / 6 m; the stroke being drawn and the wand hand
- **Timing:** active 0.08 s, recovery 0.4 s, cooldown 2.2 s.
- **Hit:** `HitEvent` kind `blunt`, 2.5 kg at 3 m/s, the wings slap the wand hand as it bites; can_sever false.
- **Push:** 7.5 N s -> dv 0.25 m/s: **rock**.
- **Voxels:** the glove or sleeve first, then 1-2 surface voxels of the wand hand; moth scales dust off on the hit
- **Effect:** the stroke ends at the bite as if released there (the recognizer judges what was drawn, so a long glyph comes out cut: likely a crumble or a misfire); one bite per stroke; the hunter stays on the hand 0.4 s, where any hit or a hand swap kills or throws it
- **Counter / dodge:** finish strokes under 1.25 s, break long glyphs into a chain with comma pauses, hide the wand's light with a shadow imbue, lure hunters with light, kill hunters (any medium hit), or use Echo
- **Draw-then-aim:** it reacts only to how long the stroke has run and to the wand's light, never to which glyph it is; a released orb cannot be eaten, but a held one can be sipped (A2)

### A2. Orb sip

- **Telegraph:** 0.4 s. a hunter hovers at the waiting orb with its feelers forward for 0.4 s, eyespots lit, then lands on it
- **Range / area:** 0 / 6 m; a charged orb waiting at a wand tip
- **Timing:** active 1.5 s, recovery 0.2 s, cooldown 2.2 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none.
- **Voxels:** none
- **Effect:** every 0.5 s perched the orb loses a charge step; at x1 the next step drops its size class; the orb still fires, and the moth riding it burns
- **Counter / dodge:** fire at once (the moth rides the orb and dies), swap hands, the Ward, or hold the orb under a shadow imbue (it is not seen)
- **Draw-then-aim:** the attack on holding a charge: in her hall a held orb is food

### A3. Lantern flare (fire Bolt through the shutter)

- **Telegraph:** 0.9 s. the shutter pane facing the wizard swings open on its hinge, the flame swells white-gold and leans toward him, the bearers brace; the open shutter is a window into the flame for 0.9 s plus 0.4 s after the shot
- **Range / area:** 0 / 13 m; a fire Bolt along the line to the target
- **Timing:** active 0.1 s, recovery 0.4 s, cooldown 4.7 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as a medium fire Bolt (chars and crumbles, the robe burns first)
- **Effect:** a real medium fire Bolt; the shutter is open the whole tell, so water fired into it douses a stage (the trial's best answer, and the chapter's lesson about holding a charge: hold a water orb and fire it into the open shutter)
- **Counter / dodge:** sidestep, the Ward, the counter glyph (water deflects fire), or answer it: a water Bolt into the open shutter before it fires cancels the flare and douses
- **Draw-then-aim:** draw and charge the water glyph early, hold it (beware the sip) and fire when the shutter opens

### A4. Wing gale

- **Telegraph:** 0.6 s. all four bearers raise their wings together and hang still for 0.6 s; dust starts to lift under her
- **Range / area:** 0 / 6 m; a 70 degree cone of wing wind toward the nearest wizard, 6 m
- **Timing:** active 0.3 s, recovery 0.8 s, cooldown 9 s.
- **Hit:** `HitEvent` kind `push`, 0 kg at 9 m/s, radius 6 m, a cone of moving air full of gold wing scales; can_sever false.
- **Push:** none.
- **Push (wave):** blast 30 N s, r 6 m; dv at 1 m: 2.95 (knockdown), 2 m: 2.36 (stagger), 4 m: 1.18 (stagger).
- **Voxels:** a sand-blast of scales: 1-3 surface voxels within 2 m (cloth first)
- **Effect:** a push that staggers or knocks down close wizards; a stroke being drawn in the cone shakes 0.02 of screen height for 0.3 s; loose props and debris roll; it also clears her own embers and any eraser dust
- **Counter / dodge:** step out of the cone during the raised-wings hold, a Wall (any) blocks it, the Ward halves the push
- **Draw-then-aim:** a held orb's aim shakes 0.03 rad for 0.4 s

### A5. Ember rain (flame and ember phases)

- **Telegraph:** 0.7 s. the lantern tilts; the floor under it lights gold in a 2.5 m circle and the first wax beads drip and hiss
- **Range / area:** 0 / 2.5 m; a 2.5 m circle under the lantern, burning floor for 3 s
- **Timing:** active 1 s, recovery 0.5 s, cooldown 8 s.
- **Hit:** `HitEvent` kind `burn`, 0.02 kg at 5 m/s, fire heat 0.6 per bead (balance.hostile_heat); can_sever false.
- **Push:** none.
- **Voxels:** fire's way: the robe chars and holes first, then a few charred surface voxels crumble
- **Effect:** keeps wizards from standing under her to douse through the grate; sets robes and wooden props alight (everything breaks: a burning table becomes a light she drifts to)
- **Counter / dodge:** leave the gold circle during the tilt; a wet robe resists; a water Burst up through the grate under her douses but costs you the burn
- **Draw-then-aim:** none special

### A6. Burning dive (ember phase)

- **Telegraph:** 0.5 s. a hunter with burning eyespots stops dead in the air, folds its wings and points; its glow brightens for 0.5 s
- **Range / area:** 0 / 8 m; a straight dive at a wizard's chest
- **Timing:** active 0.35 s, recovery 0.6 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `blunt`, 2.5 kg at 12 m/s, the moth is burning: fire heat 0.6; can_sever false.
- **Push:** 30 N s -> dv 1.01 m/s: **stagger**.
- **Voxels:** a small blunt crater (about 0.03 m) and charred cloth where it strikes
- **Effect:** a stagger and a burning robe; the moth falls burning and dies if it hits
- **Counter / dodge:** sidestep (it cannot turn in the dive), the Ward, a Wall, or kill it in its 0.5 s hold
- **Draw-then-aim:** it dives at whoever holds the brightest light (a charged orb first)

### A7. Lantern fall (the bearers are gone)

- **Telegraph:** 0.5 s. the last threads stretch, twang and snap one by one; the lantern lurches and the flame gutters
- **Range / area:** 0 / 1 m; the floor under the lantern, radius 1 m
- **Timing:** active 0.6 s, recovery 1 s, cooldown 0 s.
- **Hit:** `HitEvent` kind `blunt`, 60 kg at 6 m/s; can_sever false.
- **Push:** 360 N s -> dv 12.14 m/s: **fly**.
- **Voxels:** a large blunt crater on what it lands on; the floor's top layer cracks
- **Effect:** it is not chosen: players killed the bearers; grounded, the grate is reachable: a water hit on the grate douses like an opening
- **Counter / dodge:** step out from under it during the snapping threads
- **Draw-then-aim:** none special

## 5. Mechanic and the 28 schools

**She disrupts the stroke's length and the held charge.** A stroke that lasts more than 1.25 s is eaten, and an orb held near a hunter is sipped. **How the player beats her:** draw short glyphs or chains with comma pauses, hide the wand's light with a shadow imbue, lure the hunters with light, kill them, make an opening (break a pane, or wait for the shutter), and put water through it. Water on a closed blazing pane is not wasted: it cracks it.

| school | what happens to it |
| --- | --- |
| fire | feeds her: fire through an opening gives the flame a stage back (up to blaze); fire on the brass does nothing (x0); fire on a moth kills it (they are drawn to it and burn); a fire Wall is a light she drifts toward |
| water | THE answer: water through an opening (a broken pane, the open flare shutter, or the base grate when she is grounded or low) douses one stage; water on a closed pane while she blazes cracks it (thermal shock); on brass a splash (x0.5); a wet moth is heavy and falls 2 s |
| earth | breaks panes (blunt x1.5: two hits); stones that go through an opening smother (two take a stage); stones dent the brass (x0.8) and fall; a stone kills a moth |
| air | throws moths (2.5 kg) into walls (dead); a gust through an opening makes the flame gutter (a flare in its tell is cancelled); it swings the lantern on its threads; an air Wall blocks the hunters |
| ice | on a pane: frosts it 4 s (no flare from that side); through an opening: freezes the wick (counts as half a douse: two take a stage); a frozen moth falls and shatters |
| lightning | arcs between moths within 1.5 m (chains through a swarm); the brass frame conducts: the bearers jolt 1 s and the lantern dips 0.5 m |
| telekinesis | grips a moth and throws it (dead); grips the lantern (85 kg) to hold it still 3 s or turn it, bringing its broken side round to you; squeezing a thread snaps it |
| levitation | lifts a fallen moth helplessly; on the lantern it takes weight off the bearers: she rises 1 m and drifts 3 s (no use) |
| metal | a magnet pulls the brass lantern 1 m/s toward the caster for 2 s (drags her into reach); metal shot dents brass (x0.8) |
| psychic | confuses hunters 4 s: they chase another wizard's stroke or circle the lantern; on the lantern nothing (a flame has no mind) |
| shadow | the chapter's lesson: a shadow imbue on the wand hides its light: hunters do not see your strokes or your orb for 4 s; a shadow spell on the lantern dims it: no flare and no hatch for 3 s |
| necromancy | raises a dead moth for the caster for 8 s: it bumps the lantern and the hunters (weak, but it draws a hunter off) |
| life | a moth touched by life calms and lands for 3 s; no effect on the lantern |
| blood | cuts moths (x1); scratches brass (x0.3) |
| arcane | snaps a silk thread (its bearer flies free); on a moth: it unravels (dead) |
| time | rewinds a rekindle in progress (the moths spiral back out); on the flame: it holds its stage 5 s (no rekindle) |
| gravity | a well pulls moths down and the lantern 1 m lower for 3 s; a strong well under her (3 bearers or fewer) breaks their hold: she falls |
| space | water through a portal into an opening douses like any water; a portal can swallow a darting hunter |
| alchemy | glass to stone: that pane goes dark (no flare, no opening); water to oil inside an opening feeds her a stage (a trap); brass to lead: she sinks 1 m |
| size | a shrunk moth dies to any hit; a grown lantern burns brighter (the flare is power 1.3) |
| illusion | a false light lures every hunter for 4 s (they bite the illusion's line) |
| sound | cracks panes x2 (glass resonance: one sound hit cracks, two break); stuns moths within 3 m for 1 s |
| nature | vines grab her only when she is low (the ember phase or grounded): bound 4 s, no gale and no drift |
| light | a lure: a light spell draws hunters away from wizards for 4 s; a light Beam on her does nothing (she is light) |
| animation | nothing: the lantern is carried, not animated (the spell fizzles); an animated prop can be thrown into her |
| beasts | summoned glyph moths near her defect to her swarm (up to 8 moths in all) and turn on their summoner |
| chaos | acts as the rolled school |
| blades | cuts a silk thread in one hit (its bearer flies free), tears moth wings (a wingless moth falls), scratches brass (x0.3) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props crack panes (blunt rule) and kill moths; a wizard thrown into her swings the lantern and cracks the pane he hits; a falling column or beam that catches a thread snaps it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | a water Bolt through an opening is the answer; earth, ice or sound Bolts on a pane crack and then break it; any Bolt kills a moth |
| burst | an air Burst throws hunters into walls; a water Burst from under her up through the grate douses when she is low (ember phase or grounded) |
| beam | a water Beam held 0.6 s on an opening douses a stage; a fire Beam feeds her; drawing a Beam is a stroke like any other (eaten if long) |
| wall | an air Wall blocks hunters and the gale; a fire Wall is a light she drifts toward (and feeds on if she touches it) |
| nova | clears the moths round the caster's head; a water Nova within 2 m of the grate douses |
| rune | she never touches the floor while she flies; a water Rune under a grounded lantern douses when she drags onto it |
| raise | a raised pillar under her pushes her up 1 m; under a grounded lantern it tips her over, grate up |
| imbue | the chapter's form: a shadow imbue hides the wand's light from hunters (4 s); a water imbue drowns a hunter that sips the orb |

## 6. AI

The lantern keeps its distance and turns its wound away, but slowly: a wizard can circle faster than she turns. The hunters work like a sheepdog's: they picket each wizard and pounce on long lines and held light.

| state | enter when | leave when |
| --- | --- | --- |
| intro | the room's trial starts | 4.0 s |
| hover | intro done, or a move recovered | a move is ready |
| feast | a stroke has run 0.62 s (0.45 s in the ember phase) within 6 m of a free hunter | the bite, or the stroke released or paused |
| sip | a charged orb waits within 6 m of a free hunter | 1.5 s, or the orb fired or the hand swapped |
| flare | flare ready, a wizard within 13 m | the Bolt leaves and the shutter closes (or a stagger-tier hit cancels it) |
| gale | a wizard within 4 m of the lantern, gale ready | after recovery |
| ember_rain | phase flame or ember, a wizard under her (within 2.5 m of the point below her) | after recovery |
| dive | phase ember, a burning hunter with a clear line to a wizard within 8 m | after recovery or the moth's death |
| hatch | fewer hunters than the tier's count and hatch ready | 1.5 s (water into an opening during the hatch kills the hatchling) |
| doused | a douse takes a stage | 2.0 s, into the next phase |
| rekindle | phase flame or ember, 8 s since the last douse, two fled moths alive | 2.0 s (two moths burned: a stage back), or a douse, or the moths killed |
| grounded | fewer than 2 bearers | dead |
| dead | the third stage doused, or the frame burst (wear) | - |

- **Target choice:** hunters take the wizard whose stroke has run longest within 6 m, then whoever holds a charged orb; the flare goes to the wizard with the brightest light (a held orb, a fire spell, a lit robe), else the nearest; the gale and the rain take whoever comes close
- **Spacing:** she hangs 9 m from the nearest wizard (encounters distance) at the bearers' height and turns her broken side away at 0.6 rad/s (a wizard can circle faster); hunters picket 4-6 m from each wizard
- **Cover and breakables:** she drifts so the room's pillars and arches stand between her open side and the wizards; she seeks map light (lanterns, burning props) and rests beside it; her ember rain sets wooden props alight on purpose
- **In a group:** only one Mother per room; glyph moths in the room join her swarm (up to 8 moths in all); in waves she hangs behind the other creatures and her hunters picket the wizards they fight

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| hunters | 4 | 3 | 4 | 5 |
| feast_commit_s | 0.62 | 0.8 | 0.62 | 0.5 |
| feast_telegraph_s | 0.63 | 0.7 | 0.63 | 0.5 |
| flare_telegraph_s | 0.9 | 1.1 | 0.9 | 0.7 |
| douses | 3 | 2 | 3 | 3 |
| hatch_s | 12 | 16 | 12 | 9 |
| dive | True | False | True | True |

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three stages of flame are her three phases. The douse is the step forward, the rekindle is her step back, and the bearers she loses make her lower and easier to reach with every stage.

- **Resolve:** her resolve is the flame: 3 stages (blaze, flame, ember; easy 2). A douse takes a stage; plain damage takes one at each 25% of the frame lost; fire through an opening and a finished rekindle give one back (never above blaze)
- **The puzzle:** make an opening (break a pane with two blunt, earth, ice or sound hits, or wait for the flare shutter to open), keep the swarm off your strokes (short glyphs, chains, a shadow imbue, light lures), and put water through the opening. Each douse scatters a bearer and a hunter, which lowers her; kill the fled moths before they rekindle her
- **Enrage / end:** in the ember phase, 30 s without a douse makes her burn a hunter of her own to rekindle a stage (a 2.0 s spiral tell; kill it on the way). She cannot rekindle with no moths left. End: the third douse, the frame bursting (wear), or all bearers dead and a douse through the grate
- **Intro (4 s):** a dark reading hall; one moth lands on a cold lantern, the wick catches, the panes glow; four great moths settle on the ring, the threads tighten one by one and lift her off the floor; four more peel away over the floor
- **Defeat (3.5 s):** a column of steam, the ember dies, every moth stops mid-air for 0.3 s and then scatters silently to the windows; the threads go slack, the lantern drops, its grate breaks and the wick rolls out still glowing (in the trials it flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| blaze | the start | line_feast, orb_sip, lantern_flare, wing_gale | four bearers, the tier's hunters, she hangs at 3.23 m, panes closed | - |
| flame | the first douse (resolve 2 of 3) | line_feast, orb_sip, lantern_flare, wing_gale, ember_rain | a bearer and a hunter flee to the room's edge (rekindle fuel); she sinks to 2.6 m; ember rain starts | doused: steam bursts from every opening, the flame coughs down, the panes darken a step, two moths tear away |
| ember | the second douse (resolve 1 of 3) | line_feast, orb_sip, ember_rain, moth_dive, lantern_fall | the moths' eyespots catch fire: the feast commits at 0.45 s and bites at 0.9 s, burning hunters dive; no more flares (the flame is too low), she sinks to 1.8 m (the grate is within a Burst's reach) | doused again: every moth's eyespots ignite at once; the lantern drops and swings low |

**Core it drops (a proposal for DESIGN "ליבות מהבוסים", whose table still lists Wrecksmith's mythic cores; the name enters i18n/creatures with the core system): Mother's Wick** (school: fire). The braided silk wick from her wax heart, still warm. **Trait:** the light you hold does not fade: a charged orb holds its full charge 1.0 s longer before the auto-fire, and creatures cannot sip or steal it.

## 7. Where it appears

She is a wave 10 boss and the chapter 6 finale. In waves every wizard's long strokes are at risk, so the team must chain and cover each other.

- **Trials:** chapter 6 boss (psychic, shadow, Imbue): the night reading hall after the glyph moths. Lesson (existing line, kept): use a short water glyph to put out the lantern; the room also teaches chains, a shadow imbue and holding a water orb for the shutter.
- **Waves:** one of the wave 10 bosses (with the Mirror Double and the Forgotten Lecturer; seeded by the run), also a wave 5 boss on hard; she brings 3-6 glyph moths that join her swarm. With several players, any of them can douse; hunters split across the wizards
- **Deathmatch:** not a 60 s creature: a boss is a several-minute puzzle and a 60 s visitor must die inside its minute; her kin appear instead as glyph moths, and a map lamp may hatch two of them
- **Summon:** not summonable (a boss); beasts-school glyph moth summons near her defect to her swarm.

## 8. Sound and VFX cues

Wings made of paper and cloth recordings, a flame breathing inside glass, and steam on the douse. All non-human, L1 game-crisp.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| wings | the bearers' slow paper-cloth wingbeat (CC0 cloth and paper flutter, stylized L1: short, dry, a little low weight) |
| flame | a soft breathing roar inside glass (CC0 fire, filtered through a resonant glass body by our synthesis) |
| dart | a hunter's quick whirr rising in pitch as it darts (CC0 flutter sped and shortened) |
| bite | a dry snap and the stroke's light breaking (the glyph moth's bite, lower) |
| shutter | a brass hinge creak and clack as the flare shutter opens and shuts |
| flare | the flame's whoomp and the fire Bolt's own release |
| gale | a deep whump of wings and a gust with grit |
| embers | wax drips sizzling on stone |
| douse | a big steam hiss and a coughing flame (CC0 water on fire) |
| crack | glass cracking, then breaking out of its beading |
| fall | threads twang, a heavy brass clang and glass smash |
| hatch | wax bubbling and a wet unfolding flutter |

| VFX cue | what it is |
| --- | --- |
| panes | the panes glow from inside in pane_glow; brightness follows the flame stage (three readable steps) |
| dart | a hunter's darting arc leaves a short trail of gold scales so its path reads at 12 m |
| bite | the stroke breaks at the bite into fading flecks; scales puff from the wand hand |
| shutter | the open shutter shows the flame's core as a bright window (the target for water) |
| steam | a douse bursts steam from every opening; the panes darken a step |
| embers | a gold circle on the floor under her before the rain, then dripping embers and short-lived floor flames |
| burning_moths | in the ember phase the eyespots burn in fed_glow with small fire-school flames on the wings |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_moth_mother_feast (gate)`:
  - a stroke still drawn 0.62 s after it began draws a hunter within 6 m; it is bitten at 1.25 s +- 1 tick
  - a 1.2 s stroke is never bitten; a comma pause resets the clock
  - in the ember phase the commit is 0.45 s and the bite 0.9 s
  - a shadow imbue hides strokes and orbs from hunters for 4 s
- `test_moth_mother_douse (gate)`:
  - water through a broken pane, the open flare shutter or (grounded) the grate takes one stage
  - water on a closed blazing pane only cracks it; two blunt hits break a pane
  - fire through an opening gives a stage back; three douses end the fight (two on easy)
- `test_moth_mother_bearers (gate)`:
  - each douse makes one bearer and one hunter flee; the hang height follows 3.23 / 2.6 / 1.8 m
  - with fewer than two bearers she falls after a 0.5 s tell; a wizard under her is thrown (dv >= 5)
  - a blade or arcane hit cuts a thread
- `test_moth_mother_rekindle (gate)`:
  - 8 s after a douse, two fled moths reaching the flame give a stage back; killing one on its 3 m/s spiral prevents it
- `test_moth_mother_telegraph (gate)`:
  - every move's tell is >= 0.3 s on every tier and in every phase
  - the flare shutter stays open 1.3 s
- `test_moth_mother_wear (gate)`:
  - with no water at all, plain damage ends her at 75% of the frame lost
- `test_moth_mother_determinism (gate)`:
  - the same seed gives the same hunter choices, hatch ticks and flight paths

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro lift-off: threads tightening and the lantern rising
- a hunter's dart and bite on a long stroke, foe camera at 12 m
- the flare: the open shutter and a water Bolt entering it
- the douse: steam from the openings and two moths fleeing
- the ember phase: burning eyespots and a dive
- the fall after the bearers die
- the defeat: the moths scattering to the windows and the wick flying to the book
- 12 m read check: lantern, lit panes and eyespots in greyscale

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:141-154, 223, 333-340): 8 moths on rotary hinges that never leave the lantern, a fire bolt every 4.7 s, any continuous stroke eaten at 1.25 s with only a gold flash at 0.62 s, and water on the lantern or its filigree kills instantly; there is no scatter phase. Changes: the moths really fly (bearers carry her on ropes, hunters hunt), the 0.62 s warning becomes a hunter's visible dart, chains reset the clock, the orb sip is new, the douse is three stages through openings, each douse scatters moths and lowers her, the rekindle, ember rain, dive and fall are new, and plain damage wears her down for the waves.

## Conventions (shared by every creature in this group)

- **Bosses (this group: Mother of Moths, Mirror Double, Forgotten Lecturer):** phases run on *resolve*, not hit points.
  A puzzle answer takes a big step of resolve; plain damage wears it down by the wear rule, so a waves team can win
  without the puzzle (slower), and the trial lesson stays the fast way. Every phase change is its own readable
  animation (never an instant swap), and the core is a real piece of the body that falls out of it (in the trials it
  flies to the book).

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/moth_mother.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
- **Colours:** school colours and the Ward's #f3ead2 are reserved. Matter colours keep chroma C* <= the file's
  `matter_chroma_max`; bright accents reach L* >= `accent_lstar_min` and sit at least `reserved_de_min` (CIEDE2000) away
  from every school colour and the Ward. Only magic is saturated.
