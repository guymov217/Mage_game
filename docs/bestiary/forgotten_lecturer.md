# The Forgotten Lecturer (`forgotten_lecturer`): detailed design

**The story's fight (24 Dec, [living_bosses.md](living_bosses.md)):** he takes his place. Every lesson rings one seat, the ruler strikes the rest of the hall, and an answer counts only from the seat. Where the two differ, living_bosses.md holds.

DESIGN: "הבסטיארי הקסום" (table row and "המרצה שנשכח: העיצוב המפורט"). Data: `data/creatures/bestiary/forgotten_lecturer.json` (every number). Trial chapter 8. Disrupts: **recall under time pressure: what to draw, read from a foe's board, before he finishes**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

Nobody remembers the lecturer's name. They remember the lecture: it went on in the old hall long after he left. The chalk dust of a thousand lessons kept his shape, his gown, his spectacles and his pointer. He still teaches: he chalks a glyph on the board, stroke by stroke, and when it is finished it flies. Copy it before he finishes and the spell is yours, mana and all, and losing a lesson cracks him. Copy it wrong and he rings your mistake in red chalk and sends it back.

## 1. Concept, silhouette, matter, readability, colour

Pale chalk and a faded gown at a slate board: the board is the stage, and the only bright thing in the room is the chalk glyph on it, an old warm chalk white that reads as neither arcane white nor the Mirror Double's cold crack light. Today's teal model sits too near the space and sound colours, so the gown goes to slate green. The red correction is a soft chalk red, far from blood and fire.

- **Silhouette:** a stooped lecturer in a faded academic gown with wide sleeves and a square cap, a long beard and round spectacles, pointer in one hand and chalk in the other, his hem trailing into a drift of chalk dust; beside him a great slated board (3.2 x 3.0 m) on a rolling oak easel; his face and hands are pale packed chalk
- **Original:** not a ghost, a lich or a spirit of the dead: no one died. A lecture went on after its lecturer left the hall, and the chalk dust of a thousand lessons kept the shape of the man who gave them. He is habit and chalk; he never speaks, he taps the board
- **Size:** 4.3 x 3.6 x 1.8 m with the board (voxel 0.04 m). From the foe camera at 12 m: 209.0 x 175.0 x 87.5 px (minimum 10 px). The board is 3.2 x 3.0 m (lower edge 0.5 m, top 3.5 m) so a glyph at the read size (2.78 m) fits on it; he alone is 0.9 x 2.0 x 0.7 m and rises up to 1.5 m on his dust to reach the top strokes.
- **Accent:** `chalk_glyph`, `red_chalk` cover at least 0.1 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| gown | `#3e4a44` | the faded slate-green academic gown |
| gown_dark | `#23302a` | the slate board and the gown's folds |
| chalk | `#b0aca0` | his packed-chalk face, hands and beard |
| chalk_light | `#c8c4b8` | lit chalk and the dust drift at his hem |
| oak | `#4a3a2e` | the rolling easel and his desk |
| brass | `#6a5a48` | the pointer's ferrule, spectacles' rims, the easel's casters |
| chalk_glyph | `#f4d6d0` | the lesson's chalk lines and his spectacles' glint: an old warm chalk white under lamplight, 13.7 from arcane and 23.6 from the Mirror Double's cracks (accent) |
| red_chalk | `#fcbad8` | the rose-red chalk ring round a wrong copy, 15.3 from the lesson chalk (accent) |

## 2. Body plan and rig

**Inside:** never hollow: the gown is filled to its seams with packed chalk; his face, hands and beard are pressed chalk, harder at the core (a slate-chip spine runs down the middle); a crater opens onto white chalk that puffs dust, a cut shows layered chalk, water turns the struck chalk to grey paste

He is light and made of dust. Hits puff and scatter him, and he reforms unless he is wet. His board and desk are props that break, and breaking the board changes how he teaches.

**The board:** a map Breakable he rolls and leans on: 3.2 m wide and 3.0 m tall (lower edge 0.5 m, top 3.5 m), so a glyph at the read size (2.78 m) fits with a margin; the slate coat cracks at the first blunt or earth hit and the cloth tears through at the second; broken, he teaches from memory (chalk in the air). **Hovering:** a stooped 1.8 m figure reaches about 2.2 m; for the top of a 3.5 m board he rises on a column of his own packed dust, the hem stretching into it (readable: up for the upper strokes, down for the lower).

**Reform and pour (buildability):** regrowth from a stored cell mask: the body keeps its original cell mask; while dry, 1% of his cells per second come back, the lost cells nearest his dust drift first, each re-added cell taken from the drift (the drift visibly shrinks); per-cell damage state (wet paste, plaster, cracks) is kept and wet cells do not regrow for 6 s. This is a creature-specific regrowth on top of chip(), which only removes cells. while he is down or pouring, the voxel body is hidden and a stand-in carries him: one low granular heap body of the same 40 kg (a rigid proxy with a sliding-heap look of heavy particles) that keeps the cell mask and every damage state; when he rises the mask reassembles with the same cells missing (less what reformed) and the same wet or cracked cells, so pouring never heals him.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| mantle (root: the gown's body, packed chalk, slate-chip spine) | 24 | packed chalk in wool cloth | root | cannot come off; the gown burns and tears as cloth first, then the chalk under it craters |
| head (bust, beard, spectacles, cap) | 5 | pressed chalk, brass rims, cloth cap | hinge (neck) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis x, limit 0.6 rad, kp 60 / kd 4 | cracks, then breaks off (two stages); headless he still lectures, slower (chalk time x1.3), and his spectacles fall |
| sleeve_left (notes) | 4 | cloth sleeve over a chalk arm, a sheaf of notes | hinge (shoulder) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis z, limit 1.3 rad, kp 90 / kd 6 | the sleeve tears or burns as cloth; the chalk arm crumbles off at 2 strikes |
| sleeve_right (pointer, chalk) | 4 | cloth sleeve over a chalk arm, an oak pointer with a brass ferrule | hinge (shoulder) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis z, limit 1.3 rad, kp 90 / kd 6 | crumbles off at 2 strikes: no raps, and he chalks with the left hand (chalk time x1.2) |
| hem (dust train) | 3 | the gown's hem and the chalk drift it trails | hinge (cloth) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis x, limit 0.8 rad, kp 6 / kd 0.5 | cut or burned like cloth (cosmetic); the drift scatters and reforms |

- **Total mass:** 40 kg. **Wear rule:** his resolve is his lessons: each stolen lesson takes a step; plain damage takes a step at each 22% of his chalk lost, and 66% lost ends him (waves can win without copying). Dry chalk takes x0.5 and reforms 1% of his cells per second from his dust drift; wet chalk (water) takes x1.5 and does not reform for 6 s; air disperses x1.2 but it reforms
- **Poise (pushes on it):** light (40 kg) and hovering on his dust: pushed through the knockback model (section 11.1, take_k 0.7: the struck chalk puffs off and carries part of the push): a small fire Bolt rocks him (0.51 m/s, a puff of chalk), a medium fire Bolt staggers him (1.25 m/s: the chalk line skids off the slate and the lesson pauses 0.5 s), a medium earth or water Bolt knocks him down (he bursts into a heap and pours back), great Bolts throw him

| how it died | what it leaves |
| --- | --- |
| three lessons stolen (the puzzle) | class dismissed: he sets the chalk on the ledge and bows; the chalk pours out of his sleeves and hem into a heap, and the gown settles over it; the cap rolls |
| worn to dust (wear) | he bursts into a cloud of chalk that settles in a drift; the gown falls empty of shape over the drift (never hollow: the drift is him) |
| soaked | he slumps as grey paste that dries into a cracked lump |
| burned | the gown burns away and the chalk body, exposed, crumbles |
| always | the last stub of chalk (the core) stays on the board's ledge (in the trials it flies to the book) |

## 3. Animation set

The lesson is the animation: his hand chalks the recognizer's own strokes on the board in order, at the read size, so a player who knows the glyph recognises it halfway. His tells are a teacher's gestures: the raised pointer, the hand back to throw, the erasers clapped.

**Locomotion.**

| gait | speed m/s | cycle s | how it moves |
| --- | --- | --- | --- |
| glide | 0.5 | 1.6 | he hovers 0.25 m over his dust drift and glides between the board and the desk, turning to the class between lessons; while chalking he rises on a column of his own packed dust (up to 1.5 m) for the board's top strokes |
| easel_push | 1.2 | 0.8 | both hands on the easel, he rolls it on its brass casters to a new place (physics: a 45 kg prop) |
| pour | 2 | 0.6 | knocked away from the board, he slumps into a heap of chalk that slides along the floor like poured sand (a low moving drift, heavy grains rolling, never an airborne stream), and rises out of it at the board |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 2 / 4 | 0.3 | keyed + procedural dust | variants: he taps the board twice with the pointer; he leafs through his notes and looks over his spectacles at the class; he blows chalk dust off his fingers; the hem's dust drifts |
| locomotion | 0 / 0.8 / 1.6 | 0.2 | keyed + procedural cloth | a stooped glide, gown swaying, dust trailing; pushing the easel he leans in with both hands |
| turn | 0 / 0.5 | 0.2 | keyed | he turns from the board to the class with a sweep of the gown, pointer last |
| alert | 0 / 0.5 | 0.1 | keyed | a wizard enters: he peers over his spectacles (a chalk_glyph glint), raps the board once and lifts the chalk |
| attack_anticipation | 0 / 0.4 / 0.7 | 0.05 | keyed + the glyph's own strokes | an envelope only: each move has its own pose track with its own tell, hold, contact and recovery (section 3); a 5 s lesson and a 0.4 s stub never share keys |
| attack_active | 0 / 0.1 / 0.3 | 0 | keyed + physics | an envelope only: strike and contact frames per move are in its pose track (section 3) |
| attack_recovery | 0 / 0.6 / 1.15 | 0.1 | keyed | an envelope only: overshoot, settle and rest per move are in its pose track (section 3) |
| judge | 0 / 0.2 | 0 | keyed | the moment a wizard releases during a lesson: he stops chalking and turns his head to the wizard's glyph (he judges what was released, never a stroke in progress) |
| stolen | 0 / 0.15 / 0.6 / 1.15 | 0 | keyed + physics | a correct copy: the chalk lines leap off the board into the copier's light thread, the chalk snaps in his fingers, a crack opens in his chest with a puff of dust, he staggers a step and straightens his cap |
| correction | 0 / 0.25 / 0.45 | 0 | keyed | a wrong copy: he draws the wizard's wrong glyph on the board in red chalk and rings it with a hard red circle, then points |
| from_memory | 0 / 1 / 2 / 4 | 0.1 | keyed + dust | the board broken, he presses the lesson into the air as solid lines of packed chalk that hang where drawn (never a stream), at the same read size |
| hurt_flinch | 0 / 0.06 / 0.4 | 0 | physics + keyed | by direction and strength: the struck side puffs chalk dust and he sways away from it; a hit on the board side jolts the easel; he steadies his cap |
| stagger | 0 / 0.5 / 0.9 | 0 | physics | a stagger-tier push: he stumbles back from the board, the chalk line he was drawing skids off the slate (the lesson pauses 0.5 s) |
| knockdown_getup | 0 / 0.5 / 1.4 / 2.2 | 0 | physics (the angular lock released) + pour | a knockdown-tier hit topples him: he bursts into a heap of chalk that slumps and slides along the floor to the board (heavy grains, a low moving drift) and rises back into the gown over 2.2 s, damage kept |
| death | 0 / 1 / 2.5 / 4 | 0 | keyed + physics by cause | by cause: lessons stolen: the bow and the slow pour into a heap; worn to dust: a burst of chalk; soaked: a slump into paste; burned: the gown burns off and the chalk crumbles; each leaves the chalk stub on the ledge |
| reform | 0 / 1 | 0.2 | procedural (cell mask regrowth) | while dry: lost cells come back one by one from the drift nearest them (1% a second), each a chalk grain hopping up out of the drift and packing into place; the drift shrinks |

### Attack pose tracks (critique of 80f0414, finding 7)

Every move has its own track in `attacks.<id>.anim` (data), built from its own tell, active and recovery times. Joint targets are radians on the rig channels below, root offsets are metres `[x side, y up, z toward the target]`; anticipation keys are seconds from the tell's start and the last one is the trials telegraph; active and recovery keys are seconds from the end of the anticipation. Every key is a named pose (wind-up, hold, contact, overshoot, settle...). **Difficulty stretches only the hold segment** (the strike, the contact and the physics never change speed): on a tier whose tell is longer or shorter (section 6 matrix), the hold grows or shrinks by the difference and every key after it moves with it.

Rig channels (limit, rad): `chalk_shoulder` 2.6, `chalk_elbow` 2.2, `notes_shoulder` 2.6, `notes_elbow` 2.2, `spine` 0.7, `head` 0.6, `easel` 1.0. the chalk hand follows the glyph's strokes by IK on the board; the track gives the envelope (rise, stroke rhythm, finish).

**Chalk lesson (the glyph on the board) (lecturer)** (telegraph 5.0 s; hold 0.4-4.6 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.1 rad overshoot, settles in 0.2 s). he lifts the chalk, rises on his dust for the top strokes and sinks through the glyph (the hold is the chalking itself and stretches with the tier's chalk time), finishes with a tap, flicks and the lines fly; he steps back and regards the board

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | lift-chalk | chalk_shoulder 1.0, chalk_elbow 1.2, head 0.1 | [0, 0, 0] |
| anticipation | 0.4 | rise | chalk_shoulder 1.9, chalk_elbow 0.6, spine -0.1 | [0, 1.2, 0] |
| anticipation | 2.5 | mid-strokes | chalk_shoulder 1.5, chalk_elbow 0.5 | [0, 0.6, 0] |
| anticipation | 4.6 | low-strokes | chalk_shoulder 1.1, chalk_elbow 0.4, spine 0.2 | [0, 0.0, 0] |
| anticipation | 5.0 | last-stroke-tap | chalk_shoulder 1.2, chalk_elbow 0.2, spine 0.15, head 0.15 | [0, 0, 0] |
| active | 0.0 | flick | chalk_shoulder 1.4, chalk_elbow -0.1 | [0, 0, 0.05] |
| active | 0.1 | lines-fly | chalk_shoulder 1.3, chalk_elbow 0.0 | [0, 0, 0.05] |
| recovery | 0.0 | step-back | chalk_shoulder 0.6, spine -0.05 | [0, 0, -0.3] |
| recovery | 0.6 | regard | chalk_shoulder 0.3, head 0.1 | [0, 0, -0.3] |
| recovery | 1.15 | dust-hands | chalk_shoulder 0.5, notes_shoulder 0.5 | [0, 0, -0.2] |

Secondary motion: each stroke shakes the board 1 cm and knocks a small fall of chalk grit off it (heavy, straight down); the gown hangs 0.2 s behind his rise and sink; the beard swings at the tap

**Red correction (a wrong copy comes back) (lecturer)** (telegraph 0.45 s; hold 0.1-0.3 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.1 rad overshoot, settles in 0.15 s). the wrong spell is caught on the board, he chalks it in red and rings it (the hold), then points at the caster: it goes back, and the board spell follows

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | red-up | chalk_shoulder 1.6, chalk_elbow 0.8, head 0.15 | [0, 0.3, 0] |
| anticipation | 0.1 | catch | chalk_shoulder 1.6, chalk_elbow 0.6 | [0, 0.3, 0] |
| anticipation | 0.3 | ring | chalk_shoulder 1.9, chalk_elbow 0.4 | [0, 0.35, 0] |
| anticipation | 0.45 | point | chalk_shoulder 1.4, chalk_elbow 0.0, head 0.2 | [0, 0.3, 0.05] |
| active | 0.0 | return | chalk_shoulder 1.4, chalk_elbow 0.0 | [0, 0.3, 0.05] |
| active | 0.3 | board-fires | chalk_shoulder 1.2, chalk_elbow 0.2 | [0, 0.2, 0] |
| recovery | 0.0 | lower | chalk_shoulder 0.8 | [0, 0.1, 0] |
| recovery | 1.15 | rest | all 0 (rest) | [0, 0, 0] |

Secondary motion: the red ring is a hard, fast stroke that knocks a spray of red grit off the slate; his spectacles glint on the point

**Pointer rap (on the knuckles) (lecturer)** (telegraph 0.45 s; hold 0.2-0.38 s; strike frame +0.0 s, contact frame +0.05 s; follow-through 0.25 rad overshoot, settles in 0.15 s). he peers over his spectacles, lifts the pointer high and holds it (the hold), a sharp downward rap on the wand hand: contact, the pointer bounces off and overshoots, settles; two little taps on his palm

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | peer | head 0.25, chalk_shoulder 1.0 | [0, 0, 0] |
| anticipation | 0.2 | lift | chalk_shoulder 2.4, chalk_elbow 1.0, spine -0.15 | [0, 0, 0] |
| anticipation | 0.38 | lift-hold | chalk_shoulder 2.45, chalk_elbow 1.05, spine -0.18 | [0, 0, 0] |
| anticipation | 0.45 | drop | chalk_shoulder 2.2, chalk_elbow 0.8 | [0, 0, 0] |
| active | 0.0 | swing | chalk_shoulder 1.4, chalk_elbow 0.3, spine 0.15 | [0, 0, 0.1] |
| active | 0.05 | contact | chalk_shoulder 0.7, chalk_elbow 0.1, spine 0.25 | [0, 0, 0.15] |
| active | 0.1 | overshoot | chalk_shoulder 0.45, chalk_elbow 0.0, spine 0.3 | [0, 0, 0.15] |
| recovery | 0.0 | bounce | chalk_shoulder 0.7, spine 0.25 | [0, 0, 0.12] |
| recovery | 0.15 | settle | chalk_shoulder 0.55, spine 0.2 | [0, 0, 0.1] |
| recovery | 0.4 | tap-tap | chalk_shoulder 0.9 | [0, 0, 0] |

Secondary motion: the pointer flexes on contact (a visual bend of 0.1 rad that springs back); the brass ferrule glints; his sleeve flaps after the arm

**Chalk stub (pop quiz) (lecturer)** (telegraph 0.4 s; hold 0.15-0.3 s; strike frame +0.0 s, contact frame +0.36 s; follow-through 0.2 rad overshoot, settles in 0.15 s). the chalk hand goes back past his ear (in the seminar three stubs fanned in his fingers), held (the hold), a snap throw; the stub flies 0.36 s and bursts on the wand hand

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | hand-back | chalk_shoulder 1.7, chalk_elbow 1.9 | [0, 0, 0] |
| anticipation | 0.15 | cock | chalk_shoulder 1.9, chalk_elbow 2.0, spine -0.1 | [0, 0, -0.05] |
| anticipation | 0.3 | cock-hold | chalk_shoulder 1.95, chalk_elbow 2.05, spine -0.12 | [0, 0, -0.05] |
| anticipation | 0.4 | throw | chalk_shoulder 1.6, chalk_elbow 1.2 | [0, 0, 0] |
| active | 0.0 | release | chalk_shoulder 1.2, chalk_elbow 0.3, spine 0.1 | [0, 0, 0.05] |
| active | 0.36 | contact | chalk_shoulder 0.9, chalk_elbow 0.2, spine 0.12 | [0, 0, 0.05] |
| recovery | 0.0 | follow-through | chalk_shoulder 0.8, spine 0.12 | [0, 0, 0.05] |
| recovery | 0.3 | rest | all 0 (rest) | [0, 0, 0] |

Secondary motion: a puff of chalk leaves his fingers at release; the burst leaves a white mark on the robe (cosmetic) and chalk grit that falls

**Eraser clap (seminar and after) (lecturer)** (telegraph 0.6 s; hold 0.3-0.5 s; strike frame +0.0 s, contact frame +0.8 s; follow-through 0.1 rad overshoot, settles in 0.2 s). two erasers raised and clapped once (a hard puff that drops), held, thrown end over end; they burst at 0.8 s and the heavy chalk falls and settles into a drift over 2.5 s

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | raise-erasers | chalk_shoulder 1.4, notes_shoulder 1.4, chalk_elbow 1.2, notes_elbow 1.2 | [0, 0, 0] |
| anticipation | 0.3 | clap | chalk_shoulder 1.5, notes_shoulder 1.5, chalk_elbow 0.9, notes_elbow 0.9 | [0, 0, 0] |
| anticipation | 0.5 | clap-hold | chalk_shoulder 1.6, notes_shoulder 1.6, chalk_elbow 1.4, notes_elbow 1.4, spine -0.1 | [0, 0, -0.05] |
| anticipation | 0.6 | throw | chalk_shoulder 1.8, notes_shoulder 1.8, chalk_elbow 0.8, notes_elbow 0.8 | [0, 0, 0] |
| active | 0.0 | release | chalk_shoulder 1.2, notes_shoulder 1.2, chalk_elbow 0.2, notes_elbow 0.2, spine 0.15 | [0, 0, 0.05] |
| active | 0.8 | burst | chalk_shoulder 0.6, notes_shoulder 0.6, spine 0.1 | [0, 0, 0] |
| active | 3.3 | settled | all 0 (rest) | [0, 0, 0] |
| recovery | 0.0 | brush-off | chalk_shoulder 0.5, notes_shoulder 0.5 | [0, 0, 0] |
| recovery | 0.5 | rest | all 0 (rest) | [0, 0, 0] |

Secondary motion: the clap's puff falls straight down in heavy grains round his hands; the erasers tumble visibly in flight; the drift they leave stays on the floor (footprints show in it)

**Easel ram (seminar and after) (lecturer + easel)** (telegraph 0.7 s; hold 0.3-0.6 s; strike frame +0.0 s, contact frame +1.7 s; follow-through 0.35 rad overshoot, settles in 0.6 s). hands on the frame, a lean (the hold, casters squeaking), he pushes off and the easel rolls 5 m in 1.7 s; at the end its brake bites: a hard stop, the board tips forward on its casters and rebounds 20 cm, rocks and settles

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | hands-on-frame | chalk_shoulder 0.9, notes_shoulder 0.9, chalk_elbow 0.8, notes_elbow 0.8 | [0, 0, 0] |
| anticipation | 0.3 | lean | chalk_shoulder 1.0, notes_shoulder 1.0, chalk_elbow 0.9, notes_elbow 0.9, spine 0.5, easel 0.1 | [0, 0, -0.05] |
| anticipation | 0.6 | lean-hold | chalk_shoulder 1.0, notes_shoulder 1.0, chalk_elbow 1.0, notes_elbow 1.0, spine 0.55, easel 0.15 | [0, 0, -0.08] |
| anticipation | 0.7 | push-off | chalk_shoulder 1.1, notes_shoulder 1.1, chalk_elbow 0.4, notes_elbow 0.4, spine 0.5, easel 0.15 | [0, 0, 0.1] |
| active | 0.0 | roll | chalk_elbow 0.1, notes_elbow 0.1, spine 0.4, easel 0.12 | [0, 0, 0.3] |
| active | 1.7 | hard-stop | chalk_elbow 0.1, notes_elbow 0.1, spine 0.3, easel 0.35 | [0, 0, 5.0] |
| recovery | 0.0 | rebound | spine 0.2, easel -0.12 | [0, 0, 4.8] |
| recovery | 0.2 | rock | spine 0.15, easel 0.05 | [0, 0, 4.82] |
| recovery | 0.8 | settle | easel 0.0 | [0, 0, 4.8] |

Secondary motion: the board flexes and booms at the stop; chalk dust shakes off the ledge in a falling sheet; he lets go and glides after it; whoever it hits is knocked down at the contact frame wherever on the path that is

**Examination (two glyphs at once, last phase) (lecturer)** (telegraph 3.5 s; hold 0.4-3.1 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.1 rad overshoot, settles in 0.2 s). both hands up; the right chalks on the board, the left presses a solid chalk line into the air beside him (both at read size, both stroke by stroke: the hold stretches with the tier); a double tap, then the two spells leave 0.4 s apart

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | both-hands-up | chalk_shoulder 1.6, notes_shoulder 1.6, chalk_elbow 0.8, notes_elbow 0.8 | [0, 0.3, 0] |
| anticipation | 0.4 | rise | chalk_shoulder 1.9, notes_shoulder 1.8, chalk_elbow 0.5, notes_elbow 0.6 | [0, 1.2, 0] |
| anticipation | 3.1 | low-strokes | chalk_shoulder 1.1, notes_shoulder 1.2, chalk_elbow 0.4, notes_elbow 0.4, spine 0.2 | [0, 0.0, 0] |
| anticipation | 3.5 | double-tap | chalk_shoulder 1.2, notes_shoulder 1.2, chalk_elbow 0.2, notes_elbow 0.2, head 0.15 | [0, 0, 0] |
| active | 0.0 | flick-board | chalk_shoulder 1.4, chalk_elbow -0.1 | [0, 0, 0.05] |
| active | 0.4 | flick-air | notes_shoulder 1.4, notes_elbow -0.1 | [0, 0, 0.05] |
| recovery | 0.0 | step-back | chalk_shoulder 0.6, notes_shoulder 0.6 | [0, 0, -0.3] |
| recovery | 1.15 | rest | all 0 (rest) | [0, 0, -0.2] |

Secondary motion: he rises and sinks on his dust for both glyphs at once; the air glyph sheds chalk lumps as it is drawn; the gown swings between the two arms

**Lesson from memory (the board is broken) (lecturer)** (telegraph 4.0 s; hold 0.4-3.6 s; strike frame +0.0 s, contact frame +0.0 s; follow-through 0.1 rad overshoot, settles in 0.2 s). no board: he presses solid chalk lines out of his fingers into the air (rods of packed chalk that hang where drawn, at read size), rising and sinking on his dust; a push and they fly

| phase | t (s) | pose | joint targets (rad) | root (m) |
| --- | --- | --- | --- | --- |
| anticipation | 0.0 | raise-fingers | chalk_shoulder 1.4, chalk_elbow 0.6, head 0.1 | [0, 0.3, 0] |
| anticipation | 0.4 | rise | chalk_shoulder 1.9, chalk_elbow 0.5 | [0, 1.2, 0] |
| anticipation | 3.6 | low-strokes | chalk_shoulder 1.1, chalk_elbow 0.4, spine 0.2 | [0, 0.0, 0] |
| anticipation | 4.0 | press | chalk_shoulder 1.3, chalk_elbow 0.1, head 0.15 | [0, 0, 0.05] |
| active | 0.0 | push | chalk_shoulder 1.4, chalk_elbow -0.1 | [0, 0, 0.08] |
| active | 0.1 | lines-fly | chalk_shoulder 1.3 | [0, 0, 0.08] |
| recovery | 0.0 | step-back | chalk_shoulder 0.6 | [0, 0, -0.3] |
| recovery | 1.15 | rest | all 0 (rest) | [0, 0, -0.2] |

Secondary motion: lumps fall off the hanging lines as he works (pieces, heavy); his fingers wear down a little each lesson (cells lost from the hand, regrown by the reform)

### Hit reactions: every spell visibly moves it (Guy, 20 Dec: "monsters do not look affected")

The pushes are calibrated against real spell momentum (section 11.1); within 0.1 s of any hit, from the 12 m camera, the struck part moves at least 0.05 m (or turns 0.14 rad), at least 6 pieces of its matter leave as real pieces, its matter flashes for one frame, a hurt sound plays by tier and the school's state starts where it hit.

- **Rock:** the struck side is knocked back 5-10 cm and sways, a hard puff of chalk bursts from the exact point and falls (heavy particles), 6+ chalk lumps drop and roll, his cap tips and he steadies it
- **Stagger:** he stumbles back a step from the board, the chalk line skids off the slate and the lesson pauses 0.5 s, chalk lumps and a dust fall on the floor
- **Knockdown:** he bursts into a heap of chalk that slumps and slides across the floor, then rises back into the gown at the board over 2.2 s (damage kept)
- **Fly:** thrown: his body bursts in mid-air into falling chalk that settles in a drift where he lands; he reforms from it
- **Flash:** the struck chalk brightens 30% toward white for one frame
- **Sound:** by tier: a dry chalk crack and puff (rock), a scrape of chalk on slate and a heavier crumble (stagger), a heap slumping (knockdown); CC0, L1 game-crisp; never a voice
- **School state:** water turns the struck chalk to grey paste that drips, fire scorches the gown then hardens wet chalk to plaster, ice frosts it, earth craters it, air blows chalk off the struck side in a falling puff

## 4. Attacks

Two moves are the mechanic: the lesson and its red correction. The examination and the lesson from memory are its later forms. The rest are a teacher's ways of keeping the class in order: a rap on the knuckles for drawing at his elbow, a chalk stub at the drawing hand, an eraser fall and the rolling board. Only releases aimed at the board or at him (a 15 degree cone) are judged; every other cast acts as normal.

### A1. Chalk lesson (the glyph on the board)

- **Telegraph:** 5 s (trials; every tier and phase in section 6). the glyph is chalked on the board stroke by stroke, in the recognizer's own stroke order, 2.78 m tall (the 15% read size at 12 m) on a 3.2 x 3.0 m board; he rises on his dust for the top strokes and sinks for the low ones; the player sees which school it is long before it is done
- **Range / area:** 0 / 13 m; the board's spell: a medium Bolt of the chalked school at the target
- **Timing:** active 0.1 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (its own).
- **Push:** the board spell's own push: a medium Bolt of the chalked school (example fire: 31 N s x1.15, dv 1.20: stagger).
- **Voxels:** as a medium Bolt of the chalked school
- **Effect:** if nobody copies it, the chalk lines fly off the board as the spell; copied correctly (same school; in the seminar the same chain) before the chalk stops, the lesson is stolen: the board spell never fires, the copier's spell goes out at x1.5 and lands on him (a real hit: push, voxels) with its mana refunded, and his resolve drops a step
- **Counter / dodge:** copy it (the lesson), or dodge, Ward or counter the board's Bolt like any spell
- **Draw-then-aim:** the copy is judged on release, like any foe judges a glyph; drawing it early and holding the orb is allowed and wise. Only releases aimed at the board or at him are judged (the judge cone: within 15 degrees of the line to the board's centre or to him); every other release (a Ward, a Wall, a spell at an echo or a bell) acts as normal

### A2. Red correction (a wrong copy comes back)

- **Telegraph:** 0.45 s (trials; every tier and phase in section 6). he draws the wizard's wrong glyph on the board in red chalk, rings it with a hard red circle and points at him
- **Range / area:** 0 / 13 m; the wizard's own wrong spell, caught and returned at him, then the board spell
- **Timing:** active 0.3 s, recovery 1.15 s, cooldown 0 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (its own).
- **Push:** the returned spell's own push (example: a medium fire Bolt, 31 N s x1.15, dv 1.20: stagger), then the board spell's.
- **Voxels:** as the returned spell
- **Effect:** a judged wrong copy (a release aimed at the board or at him, of another school) is caught by the board: it never lands on him; he chalks it in red, rings it and returns it at its caster, and the board spell fires 0.45 s after the red circle closes
- **Counter / dodge:** sidestep and the Ward; the counter glyph deflects the return; better: copy the right glyph
- **Draw-then-aim:** only releases aimed at the board or at him (the judge cone, 15 degrees) are judged; anything else is ignored and acts as normal

### A3. Pointer rap (on the knuckles)

- **Telegraph:** 0.45 s (trials; every tier and phase in section 6). he lifts the pointer high and fixes the wizard over his spectacles
- **Range / area:** 0 / 2.2 m; the pointer's reach, aimed at the wand hand
- **Timing:** active 0.1 s, recovery 0.4 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `blunt`, 0.6 kg at 12 m/s, oak with a brass ferrule; can_sever false.
- **Push:** 7.2 N s -> dv 0.24 m/s: **rock**.
- **Voxels:** a small blunt crater (about 0.02 m) on the wand hand; the glove first
- **Effect:** a stroke being drawn is cut where it is (rapped knuckles); a held orb's aim shakes 0.03 rad for 0.3 s
- **Counter / dodge:** keep 2.2 m off him while drawing, step back during the lift, the Ward
- **Draw-then-aim:** it punishes drawing at his elbow, not the glyph

### A4. Chalk stub (pop quiz)

- **Telegraph:** 0.4 s (trials; every tier and phase in section 6). his chalk hand goes back past his ear; in the seminar he holds up three stubs
- **Range / area:** 0 / 9 m; one stub (three in the seminar and after) at the wand hand
- **Timing:** active 0.36 s, recovery 0.3 s, cooldown 2.5 s.
- **Hit:** `HitEvent` kind `stab`, 0.02 kg at 25 m/s, brittle chalk: it bursts on contact and never lodges; can_sever false.
- **Push:** 0.5 N s -> dv 0.02 m/s: **rock**.
- **Voxels:** 1-2 surface voxels (cloth first) and a white chalk mark that stays on the robe
- **Effect:** a stub on the wand hand while drawing shakes the line 0.015 of screen height for 0.2 s
- **Counter / dodge:** sidestep, the Ward, any Wall
- **Draw-then-aim:** it aims at the hand that draws

### A5. Eraser clap (seminar and after)

- **Telegraph:** 0.6 s (trials; every tier and phase in section 6). he raises two felt erasers and claps them once (a hard puff of chalk that drops straight down); then throws them, end over end
- **Range / area:** 0 / 8 m; a chalk cloud 3 m across where the erasers burst, for 2.5 s
- **Timing:** active 3.3 s, recovery 0.5 s, cooldown 10 s.
- **Hit:** `HitEvent` kind `push`, 0.15 kg at 10 m/s; can_sever false.
- **Push:** 1.5 N s -> dv 0.05 m/s: **rock**.
- **Voxels:** none from the cloud; an eraser that hits takes 1 surface voxel
- **Effect:** where they burst a heavy chalk fall comes down 3 m across: thick grains fall under gravity like flour from a sack and settle into a drift on the floor over 2.5 s (no streaks, no swirl: never air magic); inside it the view drops to 30% and a glyph drawn there is smudged (accuracy -0.15); the board stays clear: he wants you to read it from outside
- **Counter / dodge:** step out of the cloud; water turns it to falling paste at once, air blows it away, the bearers' gale or any Nova clears it
- **Draw-then-aim:** draw outside the cloud and walk in with the charged orb

### A6. Easel ram (seminar and after)

- **Telegraph:** 0.7 s (trials; every tier and phase in section 6). he sets both hands on the easel's frame and leans; the casters squeak and the board tips toward the wizard
- **Range / area:** 0 / 5 m; the rolling easel's path, 1.4 m wide
- **Timing:** active 1.7 s, recovery 0.8 s, cooldown 9 s.
- **Hit:** `HitEvent` kind `blunt`, 45 kg at 3 m/s; can_sever false.
- **Push:** 135 N s -> dv 4.55 m/s: **knockdown**.
- **Voxels:** a broad blunt crater about 0.05 m where the frame strikes
- **Effect:** a knockdown; at the end of its 5 m the easel hits a hard stop (its brake), rocks forward on its casters and rebounds 20 cm; the board ends up somewhere new (a moving piece of cover for both sides)
- **Counter / dodge:** step out of its path (it rolls straight), a Raise in its path stops it; breaking the board takes the ram away
- **Draw-then-aim:** none special

### A7. Examination (two glyphs at once, last phase)

- **Telegraph:** 3.5 s (trials; every tier and phase in section 6). he chalks one glyph on the board and, with his other hand, a second one in the air beside him in chalk dust, both at the read size, both stroke by stroke
- **Range / area:** 0 / 13 m; two board spells at the target
- **Timing:** active 0.4 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (its own).
- **Push:** none (it never touches the body).
- **Voxels:** as the two Bolts
- **Effect:** copy either glyph to steal it; the other fires; copying both (two releases in time) steals both and takes two steps
- **Counter / dodge:** copy one and dodge the other, or dodge both
- **Draw-then-aim:** draw the shorter one first

### A8. Lesson from memory (the board is broken)

- **Telegraph:** 4 s (trials; every tier and phase in section 6). the board broken, he chalks the lesson in the air: each stroke is a solid line of packed chalk pressed out of his fingers that hangs where it is drawn (a chalk rod, not a stream), at the read size, stroke by stroke; lumps drop off it as he works
- **Range / area:** 0 / 13 m; as the chalk lesson
- **Timing:** active 0.1 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast (its own).
- **Push:** none (it never touches the body).
- **Voxels:** as a medium Bolt of the chalked school
- **Effect:** as the chalk lesson, but with no board there is no red correction: a wrong copy just misses its chance; an air or blunt spell breaks the hanging chalk lines (they fall as pieces) and he must start again
- **Counter / dodge:** as the chalk lesson
- **Draw-then-aim:** as the chalk lesson
## 5. Mechanic and the 28 schools

**He disrupts recall under pressure:** he shows you the glyph and dares you to draw it faster and cleaner than he does. **How the player beats him:** recognise the glyph as it is drawn, copy it and release it at the board or at him before his last stroke (only releases aimed within 15 degrees of the board or of him are judged: a Ward, a Wall or a spell at an echo is never judged; a right copy lands on him, a wrong one is caught by the board and returned). Lesson schools: the lecture from chapters 1-4, the seminar's chains from chapters 1-6, the examination from every school taught before his room. Slow him down with water on the board or telekinesis on his chalk, restart a half-drawn lesson with air, and never draw within 2.2 m of his pointer.

| school | what happens to it |
| --- | --- |
| fire | chalk does not burn: x0.5; fire burns the gown away first (cloth rule), exposing chalk that then takes x1.2; fire dries wet chalk into hard plaster (x0.6, no reform for 6 s) |
| water | turns struck chalk to paste: x1.5 and no reform for 6 s; on the board, wet slate will not take chalk: his lesson takes 1.5 s longer; water clears the eraser cloud at once |
| earth | blunt x1 on chalk; on the board the slate cracks (first hit) and breaks (second): he teaches from memory |
| air | disperses chalk x1.2 (it reforms); a gust on the board scatters a half-drawn glyph: he starts that lesson again; blows the eraser cloud away |
| ice | frosts the board: the chalk skids, chalk time x1.3; wet chalk frozen then struck shatters x2 |
| lightning | chalk does not conduct (x0.5); the brass ferrule does: he drops the pointer 2 s |
| telekinesis | pulls the chalk out of his fingers: the lesson stops and he fetches a new stub from the desk (2 s); grips the pointer away (no raps 6 s); rolls the easel (45 kg) away from him |
| levitation | lifts him (40 kg) off his dust: he cannot reach the board for 3 s (the lesson pauses) |
| metal | a magnet pulls the pointer from his hand (no raps 6 s) and drags the easel on its brass casters |
| psychic | he forgets where he was: the half-drawn glyph is wiped and a new lesson starts 1 s later (a new school from the seeded list) |
| shadow | a shadow on the board hides the glyph from everyone for 3 s (it still fires): a trap for the caster |
| necromancy | nothing: he is not dead; nobody died (a teaching point of the design) |
| life | nothing: chalk is not alive |
| blood | scratches chalk (x0.6) |
| arcane | unbinds the lesson: the chalked glyph fizzles and falls as dust (no shot, no steal), and he cannot chalk for 3 s |
| time | rewinds his chalk 1.5 s (more time to copy); on him it slows his glide and his raps for 4 s |
| gravity | pulls his dust down: glide x0.5 and the hem drags for 4 s |
| space | a portal can carry a copy to him from out of his sight; no special reaction |
| alchemy | chalk to stone: a statue for 4 s (no chalking), blunt only x0.5; chalk to salt: water melts him x2 |
| size | shrunk: he cannot reach the top of the board (lessons x1.5 slower); grown: x0.8 faster |
| illusion | an illusory copy is not the school: it counts as wrong (red correction) |
| sound | the chalk screeches on the slate: he winces and the lesson pauses 1 s; x1 on chalk |
| nature | vines climb the easel and bind it 6 s (no ram, no rolling) |
| light | a light hit on his spectacles dazzles him 1.5 s (the chalk stops) |
| animation | animates his desk: it shoves him 1 m away from the board (a lesson pause) |
| beasts | nothing special; summoned creatures attack him normally |
| chaos | acts as the rolled school; a chaos copy counts only if it rolls the lesson's school |
| blades | cuts the gown (cloth) and the chalk (x0.8); cuts the pointer in two (no raps) |

Plain matter (debris, thrown props, falls, a thrown wizard): debris and thrown props crater chalk (x1) and crack the slate; a wizard thrown into him bursts him into dust that reforms; his own easel can be rolled back into him.

**The eight forms.**

| form | against it |
| --- | --- |
| bolt | a copied Bolt is the usual answer; an earth Bolt on the board cracks the slate |
| burst | a copy may be any form; an air Burst on the board scatters a half-drawn lesson; a Burst bursts him into dust that reforms |
| beam | a copied Beam counts at release; a water Beam on the board soaks it (+1.5 s per lesson while wet) |
| wall | a Wall blocks the board's Bolt and the easel ram; it does not hide the board (he wants it read) |
| nova | clears the eraser cloud; bursts him into dust round the caster |
| rune | he hovers on his dust and does not trigger runes; the easel's casters do (a rune under its path stops a ram) |
| raise | a raised pillar in the easel's path stops the ram; under him it lifts him off the board for 2 s |
| imbue | a copy imbued on the wand counts as cast when its first touch lands (a slow way to steal) |

## 6. AI

He is a teacher, not a hunter: he stays at his board, turns to the class, and punishes inattention (the board spell goes to whoever has not answered lately) and crowding (the rap).

| state | enter when | leave when |
| --- | --- | --- |
| intro | the room's trial starts | 5.0 s |
| lecture | rest done; a wizard within 13 m | the last chalk stroke (the board spell fires), or a release (judge) |
| judge | a wizard releases a spell aimed at the board or at him (the 15 degree judge cone) while a lesson is on the board | 0.2 s: stolen if right (it lands on him), correction if wrong (caught by the board) |
| stolen | a correct copy | 1.15 s rest, or into the next phase |
| correction | a wrong copy (board standing) | the board spell and the returned spell have fired |
| rap | a wizard within 2.2 m, rap ready | after recovery |
| stub | a wizard drawing within 9 m, stub ready, not chalking the last 1.0 s of a lesson | after recovery |
| clap | seminar or later, two or more wizards within 6 m of each other or one closing in, clap ready | after recovery |
| ram | seminar or later, a wizard in the easel's line within 5 m, ram ready | after the roll |
| from_memory | the board is broken | dead (he never gets a new board) |
| pop_quiz | 90 s in the examination phase | dead |
| dead | the last lesson stolen, or 66% of his chalk lost | - |

- **Target choice:** the board spell goes to the wizard who has stolen least recently (the one not paying attention), else the nearest in the front of the board; raps and stubs go to whoever draws closest
- **Spacing:** he stays within 1.5 m of the board and keeps the board between himself and the wizard holding the strongest charged orb when he can; he turns to the class between lessons
- **Cover and breakables:** he steps behind his desk (a Breakable) when a charged orb is aimed at him and he is not chalking; he rolls the easel as a moving wall and a ram; the board and the desk break, and then he has neither
- **In a group:** one lecturer per room; in waves wandering echoes and living bells come with him (echoes repeat stolen spells; a bell's ring erases a copy in progress, so copy between rings)

**Difficulty.** Trials is the academy chapter; easy / normal / hard are the players-vs-bots tiers.

| value | trials | easy | normal | hard |
| --- | --- | --- | --- | --- |
| lessons | 3 | 2 | 3 | 4 |
| chalk_telegraph_s | 5 | 6.5 | 5 | 4 |
| chain_telegraph_s | 6 | 7.5 | 6 | 5 |
| exam_telegraph_s | 3.5 | 5 | 3.5 | 3 |
| wrong_telegraph_s | 0.45 | 0.6 | 0.45 | 0.4 |
| raps | True | False | True | True |

**Tells by tier and phase** (s; `-` = the move is not used there; every cell >= 0.3 s, checked by the pure suite). easy: two lessons, the second (a seminar chain) ends him and the examination is never reached; hard: four lessons, the examination phase takes two (two examinations, or one examination copied twice).

| trials | lecture | seminar | examination |
| --- | --- | --- | --- |
| chalk_lesson | 5 | 6 | - |
| red_correction | 0.45 | 0.45 | 0.45 |
| pointer_rap | 0.45 | 0.45 | 0.45 |
| chalk_stub | 0.4 | 0.4 | 0.4 |
| eraser_clap | - | 0.6 | 0.6 |
| easel_ram | - | 0.7 | 0.7 |
| examination | - | - | 3.5 |
| lesson_from_memory | 4 | 4.8 | 2.8 |

| easy | lecture | seminar |
| --- | --- | --- |
| chalk_lesson | 6.5 | 7.5 |
| red_correction | 0.6 | 0.6 |
| chalk_stub | 0.5 | 0.5 |
| eraser_clap | - | 0.75 |
| easel_ram | - | 0.85 |
| lesson_from_memory | 5.2 | 6 |

| normal | lecture | seminar | examination |
| --- | --- | --- | --- |
| chalk_lesson | 5 | 6 | - |
| red_correction | 0.45 | 0.45 | 0.45 |
| pointer_rap | 0.45 | 0.45 | 0.45 |
| chalk_stub | 0.4 | 0.4 | 0.4 |
| eraser_clap | - | 0.6 | 0.6 |
| easel_ram | - | 0.7 | 0.7 |
| examination | - | - | 3.5 |
| lesson_from_memory | 4 | 4.8 | 2.8 |

| hard | lecture | seminar | examination |
| --- | --- | --- | --- |
| chalk_lesson | 4 | 5 | - |
| red_correction | 0.4 | 0.4 | 0.4 |
| pointer_rap | 0.4 | 0.4 | 0.4 |
| chalk_stub | 0.35 | 0.35 | 0.35 |
| eraser_clap | - | 0.5 | 0.5 |
| easel_ram | - | 0.6 | 0.6 |
| examination | - | - | 3 |
| lesson_from_memory | 3.2 | 4 | 2.6 |

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three lessons are his three phases: single glyphs, then chains, then two glyphs at once. Each stolen lesson cracks him a little more and makes the next harder.

- **Resolve:** his resolve is his lessons: 3 (easy 2: lecture and seminar; hard 4: the examination takes two). A stolen lesson takes one (an examination copied twice takes two); plain damage takes one at each 22% of his chalk lost, and 66% lost ends him; chalk reforms 1% per second while dry, so plain damage needs water or steady pressure
- **The puzzle:** read the glyph as he chalks it, draw it yourself and release before his last stroke: right, and his spell is yours (mana back, x1.5 at him, a step of resolve); wrong, and he circles your mistake in red and sends it back with his own. Water on the board slows him, air restarts a half-drawn lesson, telekinesis takes his chalk
- **Enrage / end:** after 90 s in the examination phase a bell rings somewhere in the academy: a pop quiz, his chalk time x0.75 (never under 2.6 s). If the board is broken he lectures from memory (no corrections, more raps). End: the last lesson stolen or 66% of his chalk lost
- **Intro (5 s):** an empty lecture hall; a stub of chalk rises by itself and rules a line across the board; chalk dust pours from the board's ledge into an old gown on a stand, filling it; the cap settles; he taps the board twice with the pointer and the first lesson begins
- **Defeat (4 s):** class dismissed: he sets the last stub of chalk on the board's ledge, gives a small bow, and pours out of his sleeves and hem into a heap of chalk; the gown settles over it and the cap rolls; the stub stays glowing faintly (in the trials it flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| lecture | the start | chalk_lesson, red_correction, pointer_rap, chalk_stub, lesson_from_memory | one glyph per lesson from the schools of chapters 1-4 (fire, water, earth, air, ice, lightning, telekinesis, levitation), chalked over 5 s | - |
| seminar | the first lesson stolen | chalk_lesson, red_correction, pointer_rap, chalk_stub, eraser_clap, easel_ram, lesson_from_memory | chains: two glyphs with a comma on the board (subject and payload), chalked over 6 s; three stubs at a time; the clap and the ram; the chains come from the schools of chapters 1-6 | stolen: the chalk snaps, a crack opens in his chest; he rolls the board to the middle of the room and wipes it clean with one sweep |
| examination | the second lesson stolen | examination, red_correction, pointer_rap, chalk_stub, eraser_clap, easel_ram, lesson_from_memory | two glyphs at once (board and air), 3.5 s; the bell enrage after 90 s; a broken board means lessons from memory in any phase; the glyphs come from every school taught before his room; on hard this phase takes two lessons | stolen again: his cap falls, he picks it up, wipes the board, and writes with both hands |

**Core it drops (a proposal for DESIGN "ליבות מהבוסים", whose table still lists Wrecksmith's mythic cores; the name enters i18n/creatures with the core system): Last Chalk** (school: none). The last stub of the lecture's chalk, worn to a nub. **Trait:** an answer in kind: a spell of the same school as a foe's last cast, released within 2 s after it, refunds 25% of its mana.

## 7. Where it appears

He is the last creature of the trials and a wave 10 boss. In waves the whole class answers him, and bots copy by drawing like players.

- **Trials:** chapter 8 (the advanced schools): the old lecture hall after the living bells, the last creature before the duel with the academy's Rector. Lesson (existing line, kept): complete the symbol on the board before your teacher; it tests every glyph learned so far.
- **Waves:** one of the wave 10 bosses: he lectures the whole class; any wizard may steal a lesson, the board spell goes to whoever has stolen least recently, and bots copy by drawing like players (the bot rule); echoes and bells come with him
- **Deathmatch:** not a 60 s creature (a lesson takes 5 s and the fight needs three); on maps with a slate board a chalk lesson may appear by itself as a map event: the first wizard to copy it gets its spell with the mana back
- **Summon:** not summonable (a boss).

## 8. Sound and VFX cues

Chalk on slate, a pointer's tap, a rap, a clap of erasers, dust pouring. He never speaks.

| sound cue | what it is (non-human; CC0 or our synthesis, L1 game-crisp) |
| --- | --- |
| chalk | chalk on slate, one stroke per glyph stroke (CC0 chalkboard recordings, stylized L1: short, dry; the squeak kept rare and soft) |
| tap | the pointer tapping the board twice (CC0 wood on slate) |
| snap | the chalk snapping when a lesson is stolen, and a puff |
| red | a heavier, harder chalk stroke and a ringing circle for the correction |
| rap | a sharp wooden rap |
| stub | a light whizz and a powdery crack on impact |
| clap | two felt erasers clapped: a soft thump and a dust puff |
| easel | brass casters rattling and a heavy wooden thud |
| dust | a soft pour of dust as he reforms or dies |
| voice | none: he never speaks (no voice, no text-to-speech); he taps the board |

| VFX cue | what it is |
| --- | --- |
| lesson | the glyph's chalk lines in chalk_glyph drawn stroke by stroke at the read size; dust falls from each stroke |
| stolen | the board's lines leap off the slate and stream into the copier's light thread, taking the school's colour as they go |
| red | a red chalk ring closing round the wrong glyph |
| cloud | a heavy chalk fall: thick grains drop under gravity in hard puffs and settle into a drift on the floor (no streaks along a travel, no swirl, never pale open streams: those are air's); it reads as flour from a sack |
| reform | chalk grains hopping up out of his drift and packing into the gown where cells are missing (heavy, short hops; never a stream) |
| glint | his spectacles glint when he looks at a wizard (the alert) |
| memory | the from-memory glyph: solid rods of packed chalk hanging in the air at read size, shedding lumps |
| hit_read | every hit: a hard puff of chalk from the point that falls, chalk lumps dropping as pieces, one-frame flash, the struck side knocked back |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_lecturer_lesson (gate)`:
  - the board glyph is chalked in the recognizer's canonical stroke order over chalk_telegraph_s at 2.78 m (the 15% read size at 12 m) on a 3.2 x 3.0 m board; he hovers up to 1.5 m for the top strokes
  - a correct copy released before the last stroke refunds 100% of its mana, never lets the board spell fire, lands on him at x1.5 and takes one step
  - the copy is judged only on release, never during a stroke
- `test_lecturer_wrong (gate)`:
  - a wrong school released at the board or at him (within 15 degrees) during a lesson is caught (it never lands on him), circled in red, returned at its caster; the board spell fires 0.45 s later
  - a release aimed elsewhere (a Ward, a Wall, a spell at an echo) is never judged
- `test_lecturer_phases (gate)`:
  - the seminar needs the chain's subject and payload
  - the examination fires the uncopied glyph and steals the copied one
  - three lessons end him (two on easy, four on hard)
- `test_lecturer_board (gate)`:
  - two blunt hits break the slate and he lectures from memory
  - water on the board adds 1.5 s; an air gust restarts a half-drawn lesson; telekinesis takes the chalk for 2 s
- `test_lecturer_melee (gate)`:
  - the rap cuts a stroke in progress within 2.2 m
  - the easel ram knocks down (dv >= 2.5) and stops at a Raise
- `test_lecturer_telegraph (gate)`:
  - every cell of the tier x phase matrix is >= 0.3 s; the chalk never runs under 2.6 s even in the pop quiz
  - easy has two phases, hard four lessons over three phases
- `test_lecturer_wear (gate)`:
  - dry chalk reforms 1% per second from the stored cell mask; wet chalk does not for 6 s; 66% lost ends him with no lesson stolen
  - pouring hides the body behind a 40 kg heap proxy and keeps every damage state: he rises with the same cells missing
- `test_lecturer_determinism (gate)`:
  - the same seed chalks the same lessons in the same order
- `test_lecturer_hits (gate)`:
  - a small fire Bolt: the struck side moves >= 5 cm, >= 6 chalk lumps leave, a hard puff falls, a hurt cue fires, all within 0.1 s
  - the knock calibration holds (section 11.1)

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro: the gown filling with chalk dust
- a lesson half-chalked on the board, foe camera at 12 m, in greyscale too
- a stolen lesson: the lines streaming into the player's light thread
- the red correction and the returned spell
- the easel ram
- the examination: two glyphs at once
- the defeat: the bow and the pour into a heap, the chalk stub to the book
- the eraser cloud falling and settling into a drift next to an air Burst, side by side, unlabelled (they must not read alike)
- a lesson chalked at 2.78 m on the 3.2 x 3.0 m board with him hovering for the top stroke, foe camera at 12 m

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:126-134, 172-176, 212-218, 241-271): he chalks a glyph on the board over 5 s and fires it; a correct copy refunds the mana and advances the stage, a wrong copy shortens the tell to 0.45 s and replays the player's spell back; two copies win; no body attack, no phases beyond the count, teal colours. Changes: a chalk body that wears and reforms; three phases (single glyphs, chains, two at once); the stolen lesson is cast at him at x1.5; the red circle as the correction's tell; the rap, stub, eraser clap and easel ram; the board as a breakable with a from-memory mode; the bell's pop-quiz enrage with a 2.6 s floor; slate-green recolour; a 3.2 x 3.0 m board he hovers to reach; only aimed releases are judged.

## 11. Answers to the critique of 80f0414 (late group)

The adversarial review of this group, and Guy's complaint of 20 Dec that monsters do not look affected by the spells that hit them. Every number is in the data file; `tests/data/test_bestiary_late_bosses.gd` recomputes them.

### 11.1 Knockback calibrated against real spell momentum

`dv = soft_cap(take_k x push_mult x gain_hit x J x school_k / M)` (docs/bestiary/ch1to4_shared.md 1) on his 40 kg of packed chalk (take_k 0.7: the struck chalk puffs off and carries 30% of the push away). A small fire Bolt rocks him with a hard puff of falling chalk, a medium fire Bolt staggers him (the line skids off the slate, the lesson pauses 0.5 s), a medium earth or water Bolt bursts him into a heap that pours back, only great Bolts throw him:

| Bolt | fire | water | earth | air | ice |
| --- | --- | --- | --- | --- | --- |
| small | 0.51 rock | 1.54 stagger | 1.79 stagger | 0.88 rock | 0.81 rock |
| medium | 1.25 stagger | 3.80 knockdown | 4.41 knockdown | 2.17 stagger | 2.00 stagger |
| great | 5.52 fly | 7.00 fly | 7.00 fly | 6.96 fly | 6.69 fly |

### 11.2 What is judged (finding 6)

Only releases aimed at the board or at him (within 15 degrees of the line to the board's centre or to him) are judged during a lesson. A right copy flies on and lands on him at x1.5 (a real hit: push, chips, the stolen beat). A wrong copy is caught by the board: it never lands; he rings it in red and returns it. Everything else is never judged and acts as normal: a Ward, a Wall, a spell at an echo or a bell, and plain damage on him between lessons (the waves' wear path keeps the 6 s of each cycle when he is not chalking, and any release outside the cone).

### 11.3 Reading the board, and building him (findings 4, 13, 14)

- The board is 3.2 x 3.0 m, lower edge 0.5 m: a glyph at the read size (2.78 m) fits with a margin. He is a stooped 1.8 m figure: he rises on a column of his own packed dust (up to 1.5 m) for the top strokes and sinks for the low ones, a readable motion that also shows where in the glyph he is. The catalog size becomes 4.3 x 3.6 x 1.8 m.
- Chalk dust is heavy, never air's shape language: the eraser cloud is a chalk fall that drops under gravity in hard puffs and settles into a drift; the pour is a heap sliding along the floor; the from-memory glyph is solid rods of packed chalk hanging in the air. The side-by-side shot with an air Burst is in section 9.
- Reform is regrowth from a stored cell mask (1% a second, cells nearest the drift first, the drift shrinking); a 40 kg heap proxy stands in while he pours and keeps every damage state, so pouring never heals him.

### 11.4 Findings answered

| finding | answer |
| --- | --- |
| 4 the glyph is taller than his set | a 3.2 x 3.0 m board, he hovers up to 1.5 m; catalog 4.3 x 3.6 x 1.8 m; 11.3 |
| 6 any release is judged | only releases aimed at the board or at him (15 degrees); a wrong copy is caught, never landed; 11.2 |
| 7 one key list for a 5 s lesson and a 0.4 s stub | per-move pose tracks; the lesson's hold is the chalking (it stretches with the tier); the rap's overshoot and settle; the easel's hard stop and rebound; section 3 |
| 9 the easel ram | 5 m at 3 m/s: active 1.7 s, a hard stop and a 20 cm rebound; the stub's and erasers' flights are in their active times |
| 10 four lessons, three phases | hard: the examination takes two lessons; easy: two lessons, lecture and seminar; the section 6 matrix per tier and phase |
| 12 chalk shares the Double's hex and reads as arcane | chalk `#f4d6d0` (13.7 from arcane, 23.6 from the Double's cracks), red chalk `#fcbad8` (15.3 from the chalk) |
| 13 dust looks like air | heavy chalk falls, drifts and hanging chalk rods; 11.3 |
| 14 reform and pour need regrowth | the stored cell mask and the heap proxy; 11.3 |
| 17 "the copy is a real spell" on lessons | the board's spell is his own, not a copy; its push is the spell's own (a medium Bolt of the chalked school) |
| 18 the seminar and examination pools | lecture chapters 1-4, seminar 1-6, examination every school taught before his room (`copy_rules.lesson_pools`) |
| Guy, 20 Dec: monsters do not react | 11.1 and section 3: every hit knocks him back, bursts chalk off him in falling puffs, drops lumps and sounds |

## Conventions (shared by every creature in this group)

- **Bosses (this group: Mother of Moths, Mirror Double, Forgotten Lecturer):** phases run on *resolve*, not hit points.
  A puzzle answer takes a big step of resolve; plain damage wears it down by the wear rule, so a waves team can win
  without the puzzle (slower), and the trial lesson stays the fast way. Every phase change is its own readable
  animation (never an instant swap), and the core is a real piece of the body that falls out of it (in the trials it
  flies to the book).

- **Units:** metres, seconds, kilograms, N s (momentum), m/s. Times in tables are from the start of the state. All numbers live
  in `data/creatures/bestiary/forgotten_lecturer.json` as `{value, doc, impl}`; this file is rendered from the same source.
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
