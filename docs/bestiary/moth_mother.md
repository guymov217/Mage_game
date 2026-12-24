# Mother of Moths (`moth_mother`): detailed design

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he takes cover. Her lamp fills the hall with glare, a screen spares him once and burns, and only after the glare does water reach the wick. Where the two differ, living_bosses.md holds.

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
| pane_glow | `#fccaa8` | the lit panes and the flame's light on the frame: apricot lamplight, 15.0 from the Ward (accent) |
| fed_glow | `#bade6f` | the moths' eyespots when they hunt or burn: the glyph moths' gilt-lime fed glow, grown (their kin), 30 from the panes (accent) |

## 2. Body plan and rig

**Inside:** never hollow: the lantern's frame is solid cast brass (2 cells thick) round a solid wax heart (3 x 4 x 3 cells) that holds the wick; the panes are solid glass; each great moth is its own body of wing membrane over a body of chitin, fat and moth-silk (a cut opens onto pale fat and silk); a crater in the frame opens onto bright fresh brass, a cut wing tears along its veins

She really flies: four bearer moths carry the lantern, and each carries a quarter of its weight. In the physics that is one driven carrier body (the ring) taking their summed lift, the lantern on one rope joint under it (4 substeps), the moths as followers on soft constraints: no 65 kg body hangs from four 2.5 kg bodies. Each douse scares a bearer away, so she sinks lower. A dead bearer's thread is taken by a hunter that climbs to it (1.5 s). Before the ember phase too few bearers only make her settle on her sealed grate; in the ember phase she falls. The panes are the gates: each is a breakable piece, and the flare shutter is a pane that opens by itself.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| lantern (root: frame, roof, finial, base grate) | 50 | cast brass, lacquered roof | root | cannot come off; it dents and cracks; at 75% of its cells lost the frame bursts (dead, the wear rule) |
| panes (6, two of them the flare shutter) | 8 | smoky glass in brass beading | fixed on `lantern`, axis -, limit 0 rad, kp 0 / kd 0 | a pane cracks at its first blunt, earth, ice or sound hit (or one water hit while the flame blazes: thermal shock) and breaks out at the second: an opening on that side for the rest of the fight |
| wax heart and wick | 5 | wax, a braided silk wick | fixed on `lantern`, axis -, limit 0 rad, kp 0 / kd 0 | cannot be reached except through an opening; it is the core and falls out when she is dead |
| handle ring and four silk threads (the carrier) | 2 | brass ring, moth silk | the driven carrier body; the lantern hangs from it on one rope joint, limit 1.3 rad, kd 0.4, 4 substeps | each thread is cut by one blade or arcane hit, or burned through by 1 s of fire: its bearer flies free (a hunter climbs to take the thread if one is left) |
| bearer moths (4) | 10 | wing membrane, chitin, fat, silk | soft follower on the carrier (ring), a distance constraint per thread; the lift is the carrier's force | lantern-fed and heavier-built than hunters: a Bolt below the heavy line tears one wing (it labours, the lantern dips 0.3 m on its side); a second torn wing, a heavy hit (J >= 60 N s: a medium water or earth Bolt, any great Bolt) or a blade or arcane hit on its body kills it; a dead bearer's thread is taken by a hunter that climbs to it (1.5 s, readable); each bearer carries a quarter of the lantern's weight |
| hunter moths (4) | 10 | wing membrane, chitin, fat, silk | free body (no joint): each flies on its own (a flight controller, gravity on, wing lift), leashed by the AI within 12 m of the lantern | a wing tears off at 2 strikes (it falls and flutters on the floor); any medium hit kills it |

- **Total mass:** 85 kg (the lantern 65 kg, the moths 20 kg). **Wear rule:** the flame has three stages and the fight is the flame: a douse (water through an opening) takes a stage; plain damage takes a stage at each 25% of the frame's cells lost, so the frame bursting at 75% is also the end (waves can win without the puzzle). Brass takes x0.5 from most hits and x0.8 from blunt matter; glass breaks by the pane rule; hunters die to any medium hit (12 N s); bearers need a heavy hit (60 N s) or two torn wings, and dead ones are replaced by climbing hunters while any are left
- **Poise (pushes on it):** hung from one driven carrier: a push swings and drifts her through the knockback model on the 65 kg lantern (section 11.1): a small fire Bolt rocks her (0.45 m/s, 5-10 degrees of swing), a medium fire Bolt staggers her (1.10 m/s: a flare in its tell is cancelled, the shutter slams), a medium earth or water Bolt knocks her down (she drops 0.8 m and the bearers labour 1.5 s back up), only great Bolts throw her (a 70 degree swing). Hunters (2.5 kg, take_k 0.15) tumble from a small Bolt and are thrown by air into walls

| how it died | what it leaves |
| --- | --- |
| doused | steam from the openings, the flame out, the moths scatter to the windows as ordinary night moths; the lantern sinks on slack threads, lands on its grate and tips over: a cold brass lantern with cracked panes, wax spilled |
| frame burst (wear) | the frame splits along a seam; the wax heart pours out and its flame dies on the floor in 2 s; brass plates and glass fall (sleeping pieces) |
| fallen (bearers killed in the ember phase) | it drops, the grate and two panes smash, it rolls onto its side; the flame gutters out unless fire feeds it |
| frozen (ice through an opening) | frost blooms over the inside of the panes, the wick freezes; the panes crack from the cold |
| every moth | a dead moth falls as a body (wings, chitin, scales), burnt to a curl if it died burning |
| always | the wick (the core) rolls out of the wax, still faintly glowing (in the trials it flies to the book) |

## 3. Animation set

The lantern is physics: it swings on its rope under the carrier, and hits swing it (section 3, hit reactions). The moths' wingbeats are procedural, and their tells are keyed poses (a dart's arc, wings in a V, a fold before a dive). The phase changes are their own animations: the douse's steam, the rekindle's spiral, the fall.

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
| attack_anticipation | 0 / 0.3 / 0.63 / 0.9 | 0.05 | keyed + physics | an envelope only: each move has its own pose track with its own tell, hold, contact and recovery (section 3, attack pose tracks) |
| attack_active | 0 / 0.08 / 0.3 | 0 | physics + keyed | an envelope only: the strike and contact frames of each move are in its own pose track (section 3) |
| attack_recovery | 0 / 0.5 | 0.1 | physics | an envelope only: overshoot, settle and the return to idle are in each move's pose track (section 3) |
| hatch | 0 / 0.75 / 1.5 | 0.1 | keyed | an egg of light swells in the flame (wax bubbling at the grate), then a wet moth crawls out through the top vent and opens its wings |
| doused | 0 / 0.2 / 1.2 / 2 | 0 | keyed + physics | the phase change: steam bursts from every opening, the flame coughs down a stage, the panes darken a step, a bearer and a hunter tear loose and flee to the room's edge, the lantern drops on its threads and swings |
| rekindle | 0 / 1 / 2 | 0.1 | keyed + flight | the fled moths spiral slowly back into the top vent (3 m/s, readable), each one bursting into a puff of light as it burns; two reaching the flame give it back a stage |
| grounded | 0 / 0.5 / 1.5 | 0 | physics | ember phase, too few bearers: threads go slack one by one, the lantern drops onto its grate, rocks and settles; the last moth tugs |
| hurt_flinch | 0 / 0.05 / 0.4 | 0 | physics | by direction and strength: the lantern swings away from the blow on its threads (5-30 degrees), glass rattles, the flame gutters toward the hit side; a struck moth tumbles 0.3 s and beats back into line |
| stagger | 0 / 0.6 | 0 | physics | a stagger-tier hit cancels a flare in its tell: the shutter slams, the bearers scatter half a metre and regroup |
| knockdown_getup | 0 / 0.8 / 1.5 | 0 | physics + righting | a knockdown-tier hit swings her 40 degrees and drops her 0.8 m; the bearers labour back up over 1.5 s (righting by the threads); a knocked-down moth flutters on its back, then rights itself |
| death | 0 / 0.3 / 1.5 / 3.5 | 0 | physics + keyed by cause | doused: steam, the flame goes out, the moths scatter silent to the windows and the lantern sinks; burst by damage: the frame splits and burning wax spills and dies; fallen: it smashes; frozen: frost blooms inside the panes; each moth that dies burning falls as a burnt curl |
| thread_climb | 0 / 0.5 / 1.2 / 1.5 | 0.1 | keyed + flight | a hunter flies up the dead bearer's slack thread to the ring in a tight spiral (wings beating slow and hard), grips the thread with all six legs, its eyespots dim from gilt-lime to the bearers' calm, and the thread pulls taut |
| settle | 0 / 0.6 / 1.5 | 0.1 | physics + carrier PD | before the ember phase, too few bearers: the carrier lowers her over 1.5 s, the grate meets the floor, the wax heart oozes down to seal it with a hiss; the last bearers hover over the ring waiting for hunters to climb |

### Attack pose tracks (critique of 80f0414, finding 7)

Every move has its own track in `attacks.<id>.anim` (data), built from its own tell, active and recovery times. Joint targets are radians on the rig channels below, root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the trials telegraph; active and recovery keys are seconds from the end of the anticipation. Every key is a named pose (wind-up, hold, contact, overshoot, settle...). **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose tell is longer or shorter (section 6 matrix), the hold grows or shrinks by the difference and every key after it moves with it.

Rig channels (limit, rad): `shutter` 1.6, `lantern_pitch` 1.2, `flame_lean` 0.5, `bearer_wings` 1.3, `forewings` 1.1, `hindwings` 1.1. the lantern's swing is physics; a track gives the carrier joint a target and the physics overshoots and settles on its own.

**Line feast (a hunter eats a long stroke) (hunter)** (telegraph 0.63 s; hold 0.4-0.6 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.25 rad overshoot, settles in 0.1 s). the dart (root z is the dart distance d, 3 m here; arrival at d / 9 s), the V-hover at the stroke's tip (the hold, at least 0.3 s), the bite at max(bite_at, arrival + 0.3 s); it clings 0.4 s, then shakes off and climbs to its picket

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | break-off | forewings -0.9, hindwings -0.9 | [0, 0, 0] |
| anticipation | 0.33 | arrive | forewings 0.3, hindwings 0.3 | [0, 0.05, 3.0] |
| anticipation | 0.4 | V-hold | forewings 0.6, hindwings 0.2 | [0, 0, 3.0] |
| anticipation | 0.63 | cock | forewings 0.8, hindwings 0.3 | [0, 0.03, 3.0] |
| active | 0.0 | snap | forewings -0.2, hindwings -0.1 | [0, -0.06, 3.05] |
| active | 0.08 | contact | forewings -0.4, hindwings -0.2 | [0, -0.08, 3.1] |
| recovery | 0.0 | cling | forewings 0.4, hindwings 0.4 | [0, -0.08, 3.1] |
| recovery | 0.2 | shake-off | forewings 0.9, hindwings 0.6 | [0.15, 0.1, 2.9] |
| recovery | 0.4 | climb-back | all 0 (rest) | [0.4, 0.6, 2.0] |

Secondary motion: abdomen pulses with each wingbeat during the hover; a trail of gold scales hangs 0.3 s along the dart's arc; on the bite the stroke's light breaks into flecks and the wand hand jerks 2 cm

**Orb sip (hunter)** (telegraph 0.4 s; hold 0.1-0.3 s; strike frame +0.0 s, contact frame +0.05 s; follow-through 0.1 rad overshoot, settles in 0.1 s). hover with feelers forward (the hold), then it lands on the orb with its wings folding up; it fans them slowly (each fan is a charge step) while the orb shrinks

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | approach | forewings 0.3, hindwings 0.3 | [0, 0, 0] |
| anticipation | 0.1 | feelers-forward | forewings 0.3, hindwings 0.3 | [0, 0, 0.1] |
| anticipation | 0.3 | hover-hold | forewings 0.35, hindwings 0.3 | [0, 0, 0.12] |
| anticipation | 0.4 | land | forewings 0.7, hindwings 0.7 | [0, -0.06, 0.15] |
| active | 0.0 | grip | forewings 0.7, hindwings 0.7 | [0, -0.06, 0.15] |
| active | 0.5 | fan | forewings 0.2, hindwings 0.2 | [0, -0.06, 0.15] |
| active | 1.0 | fan | forewings 0.7, hindwings 0.7 | [0, -0.06, 0.15] |
| active | 1.5 | fan | forewings 0.2, hindwings 0.2 | [0, -0.06, 0.15] |
| recovery | 0.0 | lift-off | forewings -0.3, hindwings -0.3 | [0, 0.1, 0.1] |
| recovery | 0.2 | rest | all 0 (rest) | [0, 0.4, 0] |

Secondary motion: the orb dims a step with each fan and the moth's abdomen glows brighter (fed); its legs slip on the orb's surface when the wand moves

**Lantern flare (fire Bolt through the shutter) (lantern + bearers)** (telegraph 0.9 s; hold 0.4-0.8 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.18 rad overshoot, settles in 0.6 s). the bearers brace, the shutter swings open with a hinge bounce (0.25-0.4 s), the flame swells and leans toward the target (the hold: the window into her), the fire Bolt leaves; the lantern recoils back on its rope and swings through

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | brace | bearer_wings 0.4, shutter 0.0, lantern_pitch 0.0 | [0, 0, 0] |
| anticipation | 0.25 | shutter-open | bearer_wings 0.5, shutter 1.6, lantern_pitch 0.08 | [0, 0, 0] |
| anticipation | 0.4 | hinge-bounce | bearer_wings 0.5, shutter 1.4, lantern_pitch 0.1, flame_lean 0.2 | [0, 0, 0] |
| anticipation | 0.8 | swell-hold | bearer_wings 0.5, shutter 1.4, lantern_pitch 0.12, flame_lean 0.4 | [0, 0, 0] |
| anticipation | 0.9 | fire | bearer_wings 0.6, shutter 1.4, lantern_pitch 0.12, flame_lean 0.5 | [0, 0, 0] |
| active | 0.0 | release | shutter 1.4, lantern_pitch 0.12, flame_lean 0.5 | [0, 0, 0] |
| active | 0.1 | recoil | shutter 1.4, lantern_pitch -0.18, flame_lean -0.3 | [0, 0.02, -0.15] |
| recovery | 0.0 | recoil-swing | shutter 1.4, lantern_pitch -0.18 | [0, 0.02, -0.15] |
| recovery | 0.25 | overshoot | shutter 0.3, lantern_pitch 0.07 | [0, 0, 0.05] |
| recovery | 0.3 | shutter-slam | shutter 0.0, lantern_pitch 0.05 | [0, 0, 0.03] |
| recovery | 0.4 | settle | shutter 0.08, lantern_pitch 0.0 | [0, 0, 0] |

Secondary motion: the recoil swing is a pendulum on the rope (it keeps swinging 0.18 rad, damped, for about 1.5 s after the track ends); the shutter slams and rebounds 0.08 rad; glass rattles; the bearers beat hard twice to steady it

**Wing gale (bearers + lantern)** (telegraph 0.6 s; hold 0.25-0.55 s; strike frame +0.0 s, contact frame +0.12 s; follow-through 0.2 rad overshoot, settles in 0.5 s). all four bearers raise their wings together and hang still (the hold), dust lifting under her; one great downbeat; the lantern is thrown up 0.28 m by the beat and sinks back

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | gather | bearer_wings 0.0 | [0, 0, 0] |
| anticipation | 0.25 | raise | bearer_wings 1.2 | [0, -0.05, 0] |
| anticipation | 0.55 | raised-hold | bearer_wings 1.25 | [0, -0.08, 0] |
| anticipation | 0.6 | cock | bearer_wings 1.3 | [0, -0.1, 0] |
| active | 0.0 | downbeat | bearer_wings 1.3 | [0, -0.1, 0] |
| active | 0.12 | contact | bearer_wings -0.6 | [0, 0.2, 0] |
| active | 0.3 | follow-through | bearer_wings -0.8 | [0, 0.28, 0] |
| recovery | 0.0 | rebound | bearer_wings -0.6 | [0, 0.25, 0] |
| recovery | 0.3 | overshoot | bearer_wings 0.2 | [0, -0.05, 0] |
| recovery | 0.8 | settle | bearer_wings 0.0 | [0, 0, 0] |

Secondary motion: the lantern lags the bearers by 0.1 s on its rope and bobs twice after the beat; scales stream off the wing edges in the cone; the flame flattens away from the beat

**Ember rain (flame and ember phases) (lantern)** (telegraph 0.7 s; hold 0.3-0.6 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.08 rad overshoot, settles in 0.25 s). the lantern tilts (the gold circle lights on the floor under her during the hold), wax beads pour through the grate for 1 s, then she rights herself and swings past level

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | level | lantern_pitch 0.0 | [0, 0, 0] |
| anticipation | 0.3 | tip | lantern_pitch 0.35, flame_lean -0.2 | [0, -0.05, 0] |
| anticipation | 0.6 | tip-hold | lantern_pitch 0.38, flame_lean -0.25 | [0, -0.05, 0] |
| anticipation | 0.7 | pour | lantern_pitch 0.45, flame_lean -0.3 | [0, -0.06, 0] |
| active | 0.0 | pour | lantern_pitch 0.45 | [0, -0.06, 0] |
| active | 0.5 | pour | lantern_pitch 0.5 | [0, -0.07, 0] |
| active | 1.0 | last-drips | lantern_pitch 0.45 | [0, -0.06, 0] |
| recovery | 0.0 | right | lantern_pitch 0.2 | [0, -0.03, 0] |
| recovery | 0.25 | overshoot | lantern_pitch -0.08 | [0, 0, 0] |
| recovery | 0.5 | settle | lantern_pitch 0.0 | [0, 0, 0] |

Secondary motion: wax drips keep falling 0.4 s after she rights (they are pieces); the bearers on the high side beat harder; the flame leans uphill

**Burning dive (ember phase) (hunter)** (telegraph 0.5 s; hold 0.15-0.45 s; strike frame +0.0 s, contact frame +0.5 s; follow-through 0.0 rad overshoot, settles in 0.0 s). it stops dead (wings flared as brakes), folds and points (the hold, glow brightening), pulls back 8 cm like a drawn bow and dives straight 6 m in 0.5 s; if it hits it crumples and falls burning

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | stop-dead | forewings 0.6, hindwings 0.6 | [0, 0, 0] |
| anticipation | 0.15 | fold | forewings -1.0, hindwings -1.0 | [0, 0.03, 0] |
| anticipation | 0.45 | point-hold | forewings -1.05, hindwings -1.05 | [0, 0.05, -0.05] |
| anticipation | 0.5 | launch | forewings -1.1, hindwings -1.1 | [0, 0.05, -0.08] |
| active | 0.0 | dive | forewings -1.1, hindwings -1.1 | [0, 0.05, 0] |
| active | 0.5 | contact | forewings -1.1, hindwings -1.1 | [0, -0.3, 6.0] |
| recovery | 0.0 | crumple | forewings 0.8, hindwings 0.8 | [0, -0.3, 6.0] |
| recovery | 0.6 | fall-burning | forewings 1.0, hindwings 1.0 | [0.2, -1.2, 5.8] |

Secondary motion: flame trails off the folded wings during the dive (fire school flames, small); a missed dive skids along the floor and tumbles; a hit leaves it smouldering on the floor

**Lantern fall (the bearers are gone) (lantern)** (telegraph 0.5 s; hold 0.2-0.45 s; strike frame +0.0 s, contact frame +0.6 s; follow-through 0.0 rad overshoot, settles in 0.0 s). ember phase only: the threads twang and snap one by one (the lurch steps), the flame gutters (the hold), she falls 1.8 m in 0.6 s, the grate and two panes smash, she bounces once and tips onto her side

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | lurch | lantern_pitch 0.1 | [0, -0.1, 0] |
| anticipation | 0.2 | thread-snap | lantern_pitch 0.22 | [0, -0.15, 0] |
| anticipation | 0.45 | gutter-hold | lantern_pitch 0.25, flame_lean 0.3 | [0, -0.18, 0] |
| anticipation | 0.5 | drop | lantern_pitch 0.25 | [0, -0.2, 0] |
| active | 0.0 | free-fall | lantern_pitch 0.25 | [0, -0.2, 0] |
| active | 0.6 | contact | lantern_pitch 0.3 | [0, -1.8, 0] |
| recovery | 0.0 | impact | lantern_pitch 0.3 | [0, -1.8, 0] |
| recovery | 0.15 | bounce | lantern_pitch 0.5 | [0, -1.7, 0] |
| recovery | 1.0 | tip-over | lantern_pitch 1.2 | [0.3, -1.8, 0] |

Secondary motion: loose threads whip upward after each snap; the surviving bearers are jerked down and flutter free; glass and wax fly from the impact as pieces

### Hit reactions: every spell visibly moves it (Guy, 20 Dec: "monsters do not look affected")

The pushes are calibrated against real spell momentum (section 11.1); within 0.1 s of any hit, from the 12 m camera, the struck part moves at least 0.05 m (or turns 0.14 rad), at least 4 pieces of its matter leave as real pieces, its matter flashes for one frame, a hurt sound plays by tier and the school's state starts where it hit.

- **Rock:** the lantern swings 5-10 degrees away from the blow on its rope, glass rattles, the flame gutters toward the hit, 4+ brass flakes or glass chips fall from the exact point, the struck panel flashes; a struck moth loses a puff of wing scales and tumbles 0.3 s
- **Stagger:** a 20-30 degree swing, the shutter slams if it was open (the flare is lost), the bearers scatter half a metre and beat back into line; a struck hunter is thrown 1-2 m
- **Knockdown:** a 40 degree swing and a 0.8 m drop on the threads, the bearers labour 1.5 s back up; a struck hunter is thrown down and flutters on its back
- **Fly:** a 70 degree swing that rattles every pane (a pane cracks if she meets a wall over 4 m/s); a struck moth is killed and thrown into the room
- **Flash:** the struck brass or glass cells brighten 30% toward white for one frame; a struck moth flashes its eyespots
- **Sound:** by tier: a brass knock and glass rattle (rock), a clang and creak of the rope (stagger), a heavy clang and the bearers' laboured whirr (knockdown); CC0, L1 game-crisp
- **School state:** water darkens and steams the brass where it lands, ice frosts the pane it hits, fire flares the flame toward the hit, earth leaves a dent, air swings her harder and scatters scales

## 4. Attacks

Two moves are the mechanic: the feast eats long strokes and the sip drains held orbs. Two keep wizards away: the gale and the ember rain. The flare is her shot, and it opens a window into her. The dive and the fall belong to the last phase. Every push is the knockback model's; where a move is a spell, its push is the spell's own.

### A1. Line feast (a hunter eats a long stroke)

- **Telegraph:** 0.63 s (trials; every tier and phase in section 6). 0.62 s into a stroke, the nearest hunter within 5 m breaks off its picket and darts on a visible arc to the stroke's newest point; it hovers there with wings in a tight V and its eyespots flaring gilt-lime for at least 0.3 s; then it bites
- **Range / area:** 0 / 5 m; the stroke being drawn and the wand hand
- **Timing:** active 0.08 s, recovery 0.4 s, cooldown 2.2 s.
- **Hit:** `HitEvent` kind `blunt`, 2.5 kg at 3 m/s, the wings slap the wand hand as it bites; can_sever false.
- **Push:** 7.5 N s -> dv 0.25 m/s: **rock**.
- **Voxels:** the glove or sleeve first, then 1-2 surface voxels of the wand hand; moth scales dust off on the hit
- **Effect:** the stroke ends at the bite as if released there (the recognizer judges what was drawn, so a long glyph comes out cut: likely a crumble or a misfire); one bite per stroke; the hunter stays on the hand 0.4 s, where any hit or a hand swap throws it (and a medium hit kills it)
- **Counter / dodge:** finish strokes under 1.25 s (1.1 s in the ember phase), break long spells into a chain with comma pauses, hide the wand's light with a shadow imbue, lure hunters with light, kill hunters (any medium hit), or use Echo
- **Draw-then-aim:** it reacts only to how long the stroke has run and to the wand's light, never to which glyph it is; a released orb cannot be eaten, but a held one can be sipped (A2)

### A2. Orb sip

- **Telegraph:** 0.4 s (trials; every tier and phase in section 6). a hunter hovers at the waiting orb with its feelers forward for 0.4 s, eyespots lit, then lands on it
- **Range / area:** 0 / 6 m; a charged orb waiting at a wand tip
- **Timing:** active 1.5 s, recovery 0.2 s, cooldown 2.2 s.
- **Hit:** no HitEvent (it does not touch the body).
- **Push:** none (it never touches the body).
- **Voxels:** none
- **Effect:** every 0.5 s perched the orb loses a charge step; at x1 the next step drops its size class; the orb still fires, and the moth riding it burns
- **Counter / dodge:** fire at once (the moth rides the orb and dies), swap hands, the Ward, or hold the orb under a shadow imbue (it is not seen)
- **Draw-then-aim:** the attack on holding a charge: in her hall a held orb is food

### A3. Lantern flare (fire Bolt through the shutter)

- **Telegraph:** 0.9 s (trials; every tier and phase in section 6). the shutter pane facing the wizard swings open on its hinge, the flame swells white-gold and leans toward him, the bearers brace; the open shutter is a window into the flame for 0.9 s plus 0.4 s after the shot
- **Range / area:** 0 / 13 m; a fire Bolt along the line to the target
- **Timing:** active 0.1 s, recovery 0.4 s, cooldown 4.7 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (her own medium fire Bolt from the shutter (not a copy): its HitEvents come from the spell executor exactly as for a wizard's cast).
- **Push:** the spell's own push: a medium fire Bolt, 31 N s x1.15, dv 1.20 m/s: stagger.
- **Voxels:** as a medium fire Bolt (chars and crumbles, the robe burns first)
- **Effect:** a real medium fire Bolt; the shutter is open the whole tell, so water fired into it douses a stage (the trial's best answer, and the chapter's lesson about holding a charge: hold a water orb and fire it into the open shutter)
- **Counter / dodge:** sidestep, the Ward, the counter glyph (water deflects fire), or answer it: a water Bolt into the open shutter before it fires cancels the flare and douses
- **Draw-then-aim:** draw and charge the water glyph early, hold it (beware the sip) and fire when the shutter opens

### A4. Wing gale

- **Telegraph:** 0.6 s (trials; every tier and phase in section 6). all four bearers raise their wings together and hang still for 0.6 s; dust starts to lift under her
- **Range / area:** 0 / 6 m; a 70 degree cone of wing wind toward the nearest wizard, 6 m
- **Timing:** active 0.3 s, recovery 0.8 s, cooldown 9 s.
- **Hit:** `HitEvent` kind `push`, 0 kg at 9 m/s, radius 6 m, a cone of moving air full of gold wing scales; can_sever false.
- **Push:** the blast below (no point push).
- **Push (wave):** blast 30 N s, r 6 m; dv at 1 m: 2.95 (knockdown), 2 m: 2.36 (stagger), 4 m: 1.18 (stagger).
- **Voxels:** a sand-blast of scales: 1-3 surface voxels within 2 m (cloth first)
- **Effect:** a push that staggers or knocks down close wizards; a stroke being drawn in the cone shakes 0.02 of screen height for 0.3 s; loose props and debris roll; it also clears her own embers and any eraser dust
- **Counter / dodge:** step out of the cone during the raised-wings hold, a Wall (any) blocks it, the Ward halves the push
- **Draw-then-aim:** a held orb's aim shakes 0.03 rad for 0.4 s

### A5. Ember rain (flame and ember phases)

- **Telegraph:** 0.7 s (trials; every tier and phase in section 6). the lantern tilts; the floor under it lights gold in a 2.5 m circle and the first wax beads drip and hiss
- **Range / area:** 0 / 2.5 m; a 2.5 m circle under the lantern, burning floor for 3 s
- **Timing:** active 1 s, recovery 0.5 s, cooldown 8 s.
- **Hit:** `HitEvent` kind `burn`, 0.02 kg at 5 m/s, fire heat 0.6 per bead (balance.hostile_heat); can_sever false.
- **Push:** 0.1 N s -> dv 0 m/s: **rock**.
- **Voxels:** fire's way: the robe chars and holes first, then a few charred surface voxels crumble
- **Effect:** keeps wizards from standing under her to douse through the grate; sets robes and wooden props alight (everything breaks: a burning table becomes a light she drifts to)
- **Counter / dodge:** leave the gold circle during the tilt; a wet robe resists; a water Burst up through the grate under her douses but costs you the burn
- **Draw-then-aim:** none special

### A6. Burning dive (ember phase)

- **Telegraph:** 0.5 s (trials; every tier and phase in section 6). a hunter with burning eyespots stops dead in the air within 6 m, folds its wings and points; its glow brightens for 0.5 s
- **Range / area:** 0 / 6 m; a straight dive at a wizard's chest
- **Timing:** active 0.5 s, recovery 0.6 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `blunt`, 2.5 kg at 12 m/s, the moth is burning: fire heat 0.6; can_sever false.
- **Push:** 30 N s -> dv 1.01 m/s: **stagger**.
- **Voxels:** a small blunt crater (about 0.03 m) and charred cloth where it strikes
- **Effect:** a stagger and a burning robe; the moth falls burning and dies if it hits
- **Counter / dodge:** sidestep (it cannot turn in the dive), the Ward, a Wall, or kill it in its 0.5 s hold
- **Draw-then-aim:** it dives at whoever holds the brightest light (a charged orb first)

### A7. Lantern fall (the bearers are gone)

- **Telegraph:** 0.5 s (trials; every tier and phase in section 6). in the ember phase, the last threads stretch, twang and snap one by one; the lantern lurches and the flame gutters
- **Range / area:** 0 / 1 m; the floor under the lantern, radius 1 m
- **Timing:** active 0.6 s, recovery 1 s, cooldown 0 s.
- **Hit:** `HitEvent` kind `blunt`, 65 kg at 6 m/s; can_sever false.
- **Push:** 390 N s -> dv 13.15 m/s: **fly**.
- **Voxels:** a large blunt crater on what it lands on; the floor's top layer cracks
- **Effect:** ember phase only: the bearers are gone, so she falls (before the ember phase she settles instead: body.lift.settle_rule); grounded in the ember phase the grate is an opening, and a douse through it counts half (two grate douses take the last stage)
- **Counter / dodge:** step out from under it during the snapping threads
- **Draw-then-aim:** none special
## 5. Mechanic and the 28 schools

**She disrupts the stroke's length and the held charge.** A stroke that lasts more than 1.25 s (1.1 s in the ember phase) is eaten, and an orb held near a hunter is sipped. **How the player beats her:** draw short glyphs or chains with comma pauses, hide the wand's light with a shadow imbue, lure the hunters with light, kill them, make an opening (break a pane, or wait for the shutter), and put water through it. Water on a closed blazing pane is not wasted: it cracks it.

| school | what happens to it |
| --- | --- |
| fire | feeds her: fire through an opening gives the flame a stage back (up to blaze); fire on the brass does nothing (x0); fire on a moth kills it (they are drawn to it and burn); a fire Wall is a light she drifts toward |
| water | THE answer: water through an opening (a broken pane, the open flare shutter, or in the ember phase the base grate) douses one stage (through the grate when grounded: half a stage); water on a closed pane while she blazes cracks it (thermal shock); on brass a splash (x0.5) that darkens and steams the metal; a wet moth is heavy and falls 2 s; before the ember phase the grate is sealed by wax and only steams |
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
| gravity | a well pulls moths down and the lantern 1 m lower for 3 s; a strong well under her with 3 bearers or fewer makes her settle (blaze, flame) or, in the ember phase, breaks their hold: she falls |
| space | water through a portal into an opening douses like any water; a portal can swallow a darting hunter |
| alchemy | glass to stone: that pane goes dark (no flare, no opening); water to oil inside an opening feeds her a stage (a trap); brass to lead: she sinks 1 m |
| size | a shrunk moth dies to any hit; a grown lantern burns brighter (the flare is power 1.3) |
| illusion | a false light lures every hunter for 4 s (they bite the illusion's line) |
| sound | cracks panes x2 (glass resonance: one sound hit cracks, two break); stuns moths within 3 m for 1 s |
| nature | vines grab her only when she is low (the ember phase or grounded): bound 4 s, no gale and no drift |
| light | a lure: a light spell draws hunters away from wizards for 4 s; a light Beam on her does nothing (she is light) |
| animation | nothing: the lantern is carried, not animated (the spell fizzles); an animated prop can be thrown into her |
| beasts | summoned glyph moths near her defect to her swarm (up to 8 moths in all), bite on her clock, and turn on their summoner; they can climb to empty threads like her hunters |
| chaos | acts as the rolled school |
| blades | cuts a silk thread in one hit (its bearer flies free), tears moth wings (a wingless moth falls), scratches brass (x0.3) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props crack panes (blunt rule) and kill moths; a wizard thrown into her swings the lantern and cracks the pane he hits; a falling column or beam that catches a thread snaps it.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | a water Bolt through an opening is the answer; earth, ice or sound Bolts on a pane crack and then break it; any Bolt kills a moth |
| burst | an air Burst throws hunters into walls; a water Burst from under her up through the grate douses in the ember phase (half a stage once she is grounded) |
| beam | a water Beam held 0.6 s on an opening douses a stage; a fire Beam feeds her; drawing a Beam is a stroke like any other (eaten if long) |
| wall | an air Wall blocks hunters and the gale; a fire Wall is a light she drifts toward (and feeds on if she touches it) |
| nova | clears the moths round the caster's head; a water Nova within 2 m of the grate douses |
| rune | she never touches the floor while she flies; a water Rune under her when she settles only steams on the sealed grate; in the ember phase, grounded, she douses half a stage when she drags onto it |
| raise | a raised pillar under her pushes her up 1 m; under a grounded lantern it tips her over, grate up |
| imbue | the chapter's form: a shadow imbue hides the wand's light from hunters (4 s); a water imbue drowns a hunter that sips the orb |

## 6. AI

The lantern keeps its distance and turns its wound away, but slowly: a wizard can circle faster than she turns. The hunters work like a sheepdog's: they picket each wizard and pounce on long lines and held light.

| state | enter when | leave when |
| --- | --- | --- |
| intro | the room's trial starts | 4.0 s |
| hover | intro done, or a move recovered | a move is ready |
| feast | a stroke has run the phase's commit time (0.62 s; 0.8 easy, 0.55 hard) within 5 m of a free hunter | the bite, or the stroke released or paused |
| sip | a charged orb waits within 6 m of a free hunter | 1.5 s, or the orb fired or the hand swapped |
| flare | flare ready, a wizard within 13 m | the Bolt leaves and the shutter closes (or a stagger-tier hit cancels it) |
| gale | a wizard within 4 m of the lantern, gale ready | after recovery |
| ember_rain | phase flame or ember, a wizard under her (within 2.5 m of the point below her) | after recovery |
| dive | phase ember, a burning hunter with a clear line to a wizard within 8 m | after recovery or the moth's death |
| hatch | fewer hunters than the tier's count and hatch ready | 1.5 s (water into an opening during the hatch kills the hatchling) |
| doused | a douse takes a stage | 2.0 s, into the next phase |
| rekindle | phase flame or ember, 8 s since the last douse, two fled moths alive | 2.0 s (two moths burned: a stage back), or a douse, or the moths killed |
| grounded | the ember phase and fewer than 2 bearers (it falls: A7) | dead |
| dead | the last stage doused (two grate douses count as one), or the frame burst (wear) | - |
| settle | blaze or flame phase and fewer than 2 bearers | two bearers again (hunters climbed or hatched and climbed): she lifts off over 1.5 s |
| climb | a bearer died or its thread was cut and a hunter is free | 1.5 s (the hunter is a bearer now), or the hunter is killed or thrown on the way |

- **Target choice:** hunters take the wizard whose stroke has run longest within 6 m, then whoever holds a charged orb; the flare goes to the wizard with the brightest light (a held orb, a fire spell, a lit robe), else the nearest; the gale and the rain take whoever comes close
- **Spacing:** she hangs 9 m from the nearest wizard (encounters distance) at the bearers' height and turns her broken side away at 0.6 rad/s (a wizard can circle faster); hunters picket 3-5 m from each wizard
- **Cover and breakables:** she drifts so the room's pillars and arches stand between her open side and the wizards; she seeks map light (lanterns, burning props) and rests beside it; her ember rain sets wooden props alight on purpose
- **In a group:** only one Mother per room; glyph moths in the room join her swarm (up to 8 moths in all); in waves she hangs behind the other creatures and her hunters picket the wizards they fight; joined glyph moths bite on her clock (one room, one stroke clock)

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| hunters | 4 | 3 | 4 | 5 |
| feast_commit_s | 0.62 | 0.8 | 0.62 | 0.55 |
| feast_telegraph_s | 0.63 | 0.7 | 0.63 | 0.55 |
| flare_telegraph_s | 0.9 | 1.1 | 0.9 | 0.7 |
| douses | 3 | 2 | 3 | 3 |
| hatch_s | 12 | 16 | 12 | 9 |
| dive | True | False | True | True |

**Tells by tier and phase** (s; `-` = the move is not used there; every cell >= 0.3 s, checked by the pure suite). easy has two stages: the second douse in the flame phase ends her, and the ember phase (burning hunters, dives, the fall) is never reached.

| trials | blaze | flame | ember |
| --- | --- | --- | --- |
| line_feast | 0.63 | 0.63 | 0.48 |
| orb_sip | 0.4 | 0.4 | 0.4 |
| lantern_flare | 0.9 | 0.9 | - |
| wing_gale | 0.6 | 0.6 | - |
| ember_rain | - | 0.7 | 0.7 |
| moth_dive | - | - | 0.5 |
| lantern_fall | - | - | 0.5 |

| easy | blaze | flame |
| --- | --- | --- |
| line_feast | 0.7 | 0.7 |
| orb_sip | 0.5 | 0.5 |
| lantern_flare | 1.1 | 1.1 |
| wing_gale | 0.75 | 0.75 |
| ember_rain | - | 0.85 |

| normal | blaze | flame | ember |
| --- | --- | --- | --- |
| line_feast | 0.63 | 0.63 | 0.48 |
| orb_sip | 0.4 | 0.4 | 0.4 |
| lantern_flare | 0.9 | 0.9 | - |
| wing_gale | 0.6 | 0.6 | - |
| ember_rain | - | 0.7 | 0.7 |
| moth_dive | - | - | 0.5 |
| lantern_fall | - | - | 0.5 |

| hard | blaze | flame | ember |
| --- | --- | --- | --- |
| line_feast | 0.55 | 0.55 | 0.45 |
| orb_sip | 0.35 | 0.35 | 0.35 |
| lantern_flare | 0.7 | 0.7 | - |
| wing_gale | 0.5 | 0.5 | - |
| ember_rain | - | 0.6 | 0.6 |
| moth_dive | - | - | 0.45 |
| lantern_fall | - | - | 0.5 |

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three stages of flame are her three phases. The douse is the step forward, the rekindle is her step back, and the bearers she loses make her lower and easier to reach with every stage.

- **Resolve:** her resolve is the flame: 3 stages (blaze, flame, ember; easy 2: blaze and flame). A douse takes a stage (a grate douse while grounded takes half); plain damage takes one at each 25% of the frame lost; fire through an opening and a finished rekindle give one back (never above blaze)
- **The puzzle:** make an opening (break a pane with two blunt, earth, ice or sound hits, or wait for the flare shutter to open), keep the swarm off your strokes (short glyphs, chains, a shadow imbue, light lures), and put water through the opening. Each douse scatters a bearer and a hunter, which lowers her; kill the fled moths before they rekindle her. Killing bearers does not skip it: they need heavy hits, hunters climb to their threads, and before the ember phase a grounded lantern only settles on a sealed grate
- **Enrage / end:** in the ember phase, 30 s without a douse makes her burn a hunter of her own to rekindle a stage (a 2.0 s spiral tell; kill it on the way). She cannot rekindle with no moths left. End: the last douse, the frame bursting (wear), or in the ember phase, fallen, two douses through the grate
- **Intro (4 s):** a dark reading hall; one moth lands on a cold lantern, the wick catches, the panes glow; four great moths settle on the ring, the threads tighten one by one and lift her off the floor; four more peel away over the floor
- **Defeat (3.5 s):** a column of steam, the ember dies, every moth stops mid-air for 0.3 s and then scatters silently to the windows; the threads go slack, the lantern drops, its grate breaks and the wick rolls out still glowing (in the trials it flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| blaze | the start | line_feast, orb_sip, lantern_flare, wing_gale | four bearers, the tier's hunters, she hangs at 3.23 m, panes closed | - |
| flame | the first douse (resolve 2 of 3) | line_feast, orb_sip, lantern_flare, wing_gale, ember_rain | a bearer and a hunter flee to the room's edge (rekindle fuel); she sinks to 2.6 m; ember rain starts | doused: steam bursts from every opening, the flame coughs down, the panes darken a step, two moths tear away |
| ember | the second douse (resolve 1 of 3) | line_feast, orb_sip, ember_rain, moth_dive, lantern_fall | the moths' eyespots catch fire: the feast commits at 0.62 s and bites at 1.1 s (hard 0.55 / 1.0), burning hunters dive; no more flares (the flame is too low), she sinks to 1.8 m (the grate is within a Burst's reach and opens: the wax has melted); only now can losing the bearers drop her (the fall) | doused again: every moth's eyespots ignite at once; the lantern drops and swings low |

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
| burning_moths | in the ember phase the eyespots burn in fed_glow (gilt lime) with small fire-school flames on the wings |
| climb | a hunter climbing a thread leaves a spiral of gold scales round it; the thread brightens as it pulls taut |
| hit_read | every hit: one-frame matter flash at the point, brass flakes or glass chips flying (pieces), the swing; hunters shed a puff of scales |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_moth_mother_feast (gate)`:
  - a stroke still drawn 0.62 s after it began draws a hunter within 5 m; it bites at max(1.25 s, arrival + 0.3 s) +- 1 tick
  - a 1.2 s stroke is never bitten; a comma pause resets the clock
  - in the ember phase the commit is 0.62 s and the bite 1.1 s (hard 0.55 / 1.0); joined glyph moths use her clock
  - every hunter hovers >= 0.3 s at the tip before it bites
  - a shadow imbue hides strokes and orbs from hunters for 4 s
- `test_moth_mother_douse (gate)`:
  - water through a broken pane, the open flare shutter or (grounded) the grate takes one stage
  - water on a closed blazing pane only cracks it; two blunt hits break a pane
  - fire through an opening gives a stage back; three douses end the fight (two on easy)
- `test_moth_mother_bearers (gate)`:
  - each douse makes one bearer and one hunter flee; the hang height follows 3.23 / 2.6 / 1.8 m
  - a bearer survives any Bolt under 60 N s (a wing tears); a dead bearer's thread is taken by a hunter after a 1.5 s climb
  - before the ember phase fewer than two bearers make her settle on a sealed grate (water there only steams); in the ember phase she falls after a 0.5 s tell; a wizard under her is thrown (dv >= 5)
  - killing every moth before the second douse never ends the fight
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
- `test_moth_mother_hits (gate)`:
  - a small fire Bolt on the lantern: it swings >= 5 cm or 8 degrees, >= 4 pieces leave, a hurt cue fires, all within 0.1 s
  - the knock calibration table holds on the lantern, a bearer and a hunter (section 11.1)
- `test_moth_mother_carrier (gate)`:
  - the lantern hangs from one driven carrier; no rope joint links bodies with a mass ratio above 10:1; the lantern stretches its rope less than 2 cm at 120 Hz with 4 substeps

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro lift-off: threads tightening and the lantern rising
- a hunter's dart and bite on a long stroke, foe camera at 12 m
- the flare: the open shutter and a water Bolt entering it
- the douse: steam from the openings and two moths fleeing
- the ember phase: burning eyespots and a dive
- the fall after the bearers die
- the defeat: the moths scattering to the windows and the wick flying to the book
- 12 m read check: lantern, lit panes and eyespots in greyscale
- a hunter climbing a dead bearer's thread, foe camera at 12 m
- a medium fire Bolt on the lantern: the swing, brass flakes and the flash (the hit read)

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:141-154, 223, 333-340): 8 moths on rotary hinges that never leave the lantern, a fire bolt every 4.7 s, any continuous stroke eaten at 1.25 s with only a gold flash at 0.62 s, and water on the lantern or its filigree kills instantly; there is no scatter phase. Changes: the moths really fly (bearers carry her on ropes, hunters hunt), the 0.62 s warning becomes a hunter's visible dart and 0.3 s hover, chains reset the clock, the orb sip is new, the douse is three stages through openings, each douse scatters moths and lowers her, the rekindle, ember rain, dive and fall are new, and plain damage wears her down for the waves.

## 11. Answers to the critique of 80f0414 (late group)

The adversarial review of this group, and Guy's complaint of 20 Dec that monsters do not look affected by the spells that hit them. Every number is in the data file; `tests/data/test_bestiary_late_bosses.gd` recomputes them.

### 11.1 Knockback calibrated against real spell momentum

The chapter 1-4 shared rule (docs/bestiary/ch1to4_shared.md 1): `dv = soft_cap(take_k x push_mult x gain_hit x J x school_k / M)`, tiers rock < 1.0 <= stagger < 2.5 <= knockdown < 5.0 <= fly. Three bodies take pushes: the lantern (65 kg, rigid brass and glass, take_k 1.0), a bearer (2.5 kg tethered to a quarter of the lantern: 18.75 kg effective, take_k 0.15: its thin wings let most of a Bolt through) and a free hunter (2.5 kg, take_k 0.15). A small fire Bolt rocks the lantern, a medium one staggers it (the flare in its tell is lost), no medium Bolt throws it; hunters tumble from any Bolt and air throws them into walls, as designed. Every hit reads within 0.1 s (section 3).

**Lantern** (65 kg, take_k 1.0):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 0.45 rock | 1.36 stagger | 1.57 stagger | 0.78 rock | 0.71 rock |
| medium | 1.10 stagger | 3.34 knockdown | 3.88 knockdown | 1.91 stagger | 1.76 stagger |
| great | 4.88 knockdown | 7.00 fly | 7.00 fly | 6.55 fly | 6.31 fly |

**Bearer** (18.75 kg effective, take_k 0.15):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 0.23 rock | 0.71 rock | 0.82 rock | 0.40 rock | 0.37 rock |
| medium | 0.57 rock | 1.74 stagger | 2.02 stagger | 0.99 rock | 0.91 rock |
| great | 2.54 knockdown | 6.28 fly | 6.71 fly | 4.42 knockdown | 4.07 knockdown |

**Hunter** (2.5 kg, take_k 0.15):

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 1.74 stagger | 5.29 fly | 5.72 fly | 3.03 knockdown | 2.79 knockdown |
| medium | 4.28 knockdown | 7.00 fly | 7.00 fly | 6.18 fly | 5.98 fly |
| great | 7.00 fly | 7.00 fly | 7.00 fly | 7.00 fly | 7.00 fly |

### 11.2 The bearers cannot be killed to skip the puzzle (finding 2)

- Bearers are lantern-fed and heavier-built: a Bolt under 60 N s only tears a wing (the lantern dips on that side); a second torn wing, a heavy hit (a medium water or earth Bolt, any great Bolt) or a blade or arcane hit kills one.
- A dead bearer's thread is taken by a hunter: it climbs the slack thread to the ring in 1.5 s (a spiral of gold scales; kill it on the way and the thread stays empty). Hatching refills the hunters, so the swarm refills the threads.
- Before the ember phase, fewer than two bearers make her **settle**: a controlled landing on her grate, which the wax heart seals (water there only steams). She lifts off again when hunters climb to the threads. Gravity wells do the same.
- Only in the ember phase (after the second douse) can losing the bearers drop her (A7). Grounded then, the grate is an opening, and a douse through it counts half: two grate douses take the last stage.
- So three small Bolts and three water hits no longer end her: the panes, the shutter and the chains stay the way through.

### 11.3 Timing that adds up (findings 9, 10, 11)

- **Feast:** hunters picket 3-5 m; a dart is 9 m/s (5 m in 0.56 s). The bite comes at max(the phase's bite time, arrival + 0.3 s): no hunter bites without its 0.3 s V-hover at the tip, and a far hunter bites later, never sooner.
- **Ember bite** raised from 0.9 s to 1.1 s (hard 1.0 s); it is never under the glyph moths' own 1.0 s. Glyph moths that join her swarm bite on her clock. A comma cannot split a single glyph, so the single glyph with its ending must fit under 1.1 s with 0.2 s to spare: that check runs on recorded human strokes when the corpus exists (none is in the repository yet), and the bite rises again if the median water Bolt does not fit.
- **Dive:** 6 m at 12 m/s, active 0.5 s (was 8 m in 0.35 s). **Fall:** 65 kg, the parts table's lantern (was 60), 390 N s.
- **Tier x phase:** section 6 has one table per tier with every phase it runs; easy runs two phases (blaze, flame) because it has two douses; every cell is at least 0.3 s and the suite checks each.

### 11.4 Findings answered

| finding | answer |
| --- | --- |
| 2 bearers skip the puzzle | heavy-hit bearers, the 1.5 s thread climb, settle (not fall) before the ember phase, the grate an opening only in the ember phase and only half a douse; 11.2 |
| 7 one generic animation row | per-move pose tracks with named poses, holds, contact, overshoot and settle; the flare's recoil swing on the rope, the gale's lift and bob, the fall's bounce and tip; section 3 |
| 9 dart, dive, fall arithmetic | bite at max(bite, arrival + 0.3 s); the dive's active time is its flight; the fall uses 65 kg; 11.3 |
| 10 tier x phase undefined | the matrix in section 6 (hard + ember is 0.55 / 1.0 for the feast, 0.45 tell); easy is two phases |
| 11 her stroke clock | joined glyph moths use her clock; ember bite 1.1 s, never under 1.0; the recorded-stroke check is a build gate |
| 12 colours | eyespots now the glyph moths' gilt lime `#bade6f` (30 from the panes); panes apricot `#fccaa8`, 15.0 from the Ward; no accent hex is shared with another boss |
| 14 26:1 rope chain | one driven carrier with follower moths; the lantern on one rope with 4 substeps; `test_moth_mother_carrier` |
| 17 "Push: none" on the flare | the flare's push is its spell's own (31 N s x1.15, stagger); the beads' tiny push is stated |
| Guy, 20 Dec: monsters do not react | 11.1 calibration on three bodies and the hit read in section 3: every spell visibly swings her, chips her and sounds |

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
