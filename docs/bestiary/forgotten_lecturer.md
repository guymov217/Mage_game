# The Forgotten Lecturer (`forgotten_lecturer`): detailed design

DESIGN: "הבסטיארי הקסום" (table row and "המרצה שנשכח: העיצוב המפורט"). Data: `data/creatures/bestiary/forgotten_lecturer.json` (every number). Trial chapter 8. Disrupts: **recall under time pressure: what to draw, read from a foe's board, before he finishes**. Status: design for the build; what exists today on beasts/chapter1 is listed in section 10 with the changes this design asks for.

Nobody remembers the lecturer's name. They remember the lecture: it went on in the old hall long after he left. The chalk dust of a thousand lessons kept his shape, his gown, his spectacles and his pointer. He still teaches: he chalks a glyph on the board, stroke by stroke, and when it is finished it flies. Copy it before he finishes and the spell is yours, mana and all, and losing a lesson cracks him. Copy it wrong and he rings your mistake in red chalk and sends it back.

## 1. Concept, silhouette, matter, readability, colour

Pale chalk and a faded gown at a slate board: the board is the stage, and the only bright thing in the room is the chalk glyph on it. Today's teal model sits too near the space and sound colours, so the gown goes to slate green. The red correction is a soft chalk red, far from blood and fire.

- **Silhouette:** a stooped lecturer in a faded academic gown with wide sleeves and a square cap, a long beard and round spectacles, pointer in one hand and chalk in the other, his hem trailing into a drift of chalk dust; beside him a tall slate board on a rolling oak easel; his face and hands are pale packed chalk
- **Original:** not a ghost, a lich or a spirit of the dead: no one died. A lecture went on after its lecturer left the hall, and the chalk dust of a thousand lessons kept the shape of the man who gave them. He is habit and chalk; he never speaks, he taps the board
- **Size:** 3.48 x 2.96 x 1.8 m (voxel 0.04 m). From the foe camera at 12 m: 169.1 x 143.9 x 87.5 px (minimum 10 px).
- **Accent:** `chalk_glyph`, `red_chalk` cover at least 0.1 of the silhouette at L* >= 82.

| key | colour | role |
| --- | --- | --- |
| gown | `#3e4a44` | the faded slate-green academic gown |
| gown_dark | `#23302a` | the slate board and the gown's folds |
| chalk | `#b0aca0` | his packed-chalk face, hands and beard |
| chalk_light | `#c8c4b8` | lit chalk and the dust drift at his hem |
| oak | `#4a3a2e` | the rolling easel and his desk |
| brass | `#6a5a48` | the pointer's ferrule, spectacles' rims, the easel's casters |
| chalk_glyph | `#d8f0ff` | the lesson's chalk lines on the board and his spectacles' glint (accent) |
| red_chalk | `#ffc4b4` | the red correction circle round a wrong copy (accent) |

## 2. Body plan and rig

**Inside:** never hollow: the gown is filled to its seams with packed chalk; his face, hands and beard are pressed chalk, harder at the core (a slate-chip spine runs down the middle); a crater opens onto white chalk that puffs dust, a cut shows layered chalk, water turns the struck chalk to grey paste

He is light and made of dust. Hits puff and scatter him, and he reforms unless he is wet. His board and desk are props that break, and breaking the board changes how he teaches.

| part | kg | matter | joint | sever / break |
| --- | --- | --- | --- | --- |
| mantle (root: the gown's body, packed chalk, slate-chip spine) | 24 | packed chalk in wool cloth | root | cannot come off; the gown burns and tears as cloth first, then the chalk under it craters |
| head (bust, beard, spectacles, cap) | 5 | pressed chalk, brass rims, cloth cap | hinge (neck) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis x, limit 0.6 rad, kp 60 / kd 4 | cracks, then breaks off (two stages); headless he still lectures, slower (chalk time x1.3), and his spectacles fall |
| sleeve_left (notes) | 4 | cloth sleeve over a chalk arm, a sheaf of notes | hinge (shoulder) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis z, limit 1.3 rad, kp 90 / kd 6 | the sleeve tears or burns as cloth; the chalk arm crumbles off at 2 strikes |
| sleeve_right (pointer, chalk) | 4 | cloth sleeve over a chalk arm, an oak pointer with a brass ferrule | hinge (shoulder) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis z, limit 1.3 rad, kp 90 / kd 6 | crumbles off at 2 strikes: no raps, and he chalks with the left hand (chalk time x1.2) |
| hem (dust train) | 3 | the gown's hem and the chalk drift it trails | hinge (cloth) on `mantle (root: the gown's body, packed chalk, slate-chip spine)`, axis x, limit 0.8 rad, kp 6 / kd 0.5 | cut or burned like cloth (cosmetic); the drift scatters and reforms |

- **Total mass:** 40 kg. **Wear rule:** his resolve is his lessons: each stolen lesson takes a step; plain damage takes a step at each 22% of his chalk lost, and 66% lost ends him (waves can win without copying). Dry chalk takes x0.5 and reforms 1% of his cells per second from his dust drift; wet chalk (water) takes x1.5 and does not reform for 6 s; air disperses x1.2 but it reforms
- **Poise (pushes on it):** light (40 kg) and hovering on his dust: dv = 2 J / 40; a medium bolt (31 N s) shoves him 1.55 m/s and spills dust; a knockdown-tier hit topples him and he pours back up out of his own drift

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
| glide | 0.5 | 1.6 | he hovers 0.25 m over his dust drift and glides between the board and the desk, turning to the class between lessons |
| easel_push | 1.2 | 0.8 | both hands on the easel, he rolls it on its brass casters to a new place (physics: a 45 kg prop) |
| pour | 2 | 0.6 | knocked away from the board, he collapses into a dust stream and pours back across the floor, rising at the board |

**States.** Keys are seconds from the state's start; `blend` is the crossfade in.

| state | keys (s) | blend s | drive | what the player sees |
| --- | --- | --- | --- | --- |
| idle | 0 / 2 / 4 | 0.3 | keyed + procedural dust | variants: he taps the board twice with the pointer; he leafs through his notes and looks over his spectacles at the class; he blows chalk dust off his fingers; the hem's dust drifts |
| locomotion | 0 / 0.8 / 1.6 | 0.2 | keyed + procedural cloth | a stooped glide, gown swaying, dust trailing; pushing the easel he leans in with both hands |
| turn | 0 / 0.5 | 0.2 | keyed | he turns from the board to the class with a sweep of the gown, pointer last |
| alert | 0 / 0.5 | 0.1 | keyed | a wizard enters: he peers over his spectacles (a chalk_glyph glint), raps the board once and lifts the chalk |
| attack_anticipation | 0 / 0.4 / 0.7 | 0.05 | keyed + the glyph's own strokes | lesson: his chalk hand draws the glyph on the board stroke by stroke in the recognizer's own order, the board shaking with each stroke, chalk dust falling; rap: the pointer rises (0.45 s); stub: the hand drawn back past his ear (0.4 s); clap: two erasers raised and knocked together, a puff (0.6 s); ram: both hands on the easel, a lean, casters squeak (0.7 s) |
| attack_active | 0 / 0.1 / 0.3 | 0 | keyed + physics | the last chalk stroke and the lesson's spell leaving the board; the rap; the flick; the thrown erasers; the shove |
| attack_recovery | 0 / 0.6 / 1.15 | 0.1 | keyed | he steps back and regards the board, dusts his hands, the rest before the next lesson (boss_ai.json lecturer_rest_s) |
| judge | 0 / 0.2 | 0 | keyed | the moment a wizard releases during a lesson: he stops chalking and turns his head to the wizard's glyph (he judges what was released, never a stroke in progress) |
| stolen | 0 / 0.15 / 0.6 / 1.15 | 0 | keyed + physics | a correct copy: the chalk lines leap off the board into the copier's light thread, the chalk snaps in his fingers, a crack opens in his chest with a puff of dust, he staggers a step and straightens his cap |
| correction | 0 / 0.25 / 0.45 | 0 | keyed | a wrong copy: he draws the wizard's wrong glyph on the board in red chalk and rings it with a hard red circle, then points |
| from_memory | 0 / 1 / 2 / 4 | 0.1 | keyed + dust | the board broken, he draws the lesson in the air with a stream of chalk dust from his fingers, at the same read size |
| hurt_flinch | 0 / 0.06 / 0.4 | 0 | physics + keyed | by direction and strength: the struck side puffs chalk dust and he sways away from it; a hit on the board side jolts the easel; he steadies his cap |
| stagger | 0 / 0.5 / 0.9 | 0 | physics | a stagger-tier push: he stumbles back from the board, the chalk line he was drawing skids off the slate (the lesson pauses 0.5 s) |
| knockdown_getup | 0 / 0.5 / 1.4 / 2.2 | 0 | physics (the angular lock released) + pour | a knockdown-tier hit topples him: he bursts into a dust stream that pours back to the board and rises into the gown over 2.2 s |
| death | 0 / 1 / 2.5 / 4 | 0 | keyed + physics by cause | by cause: lessons stolen: the bow and the slow pour into a heap; worn to dust: a burst of chalk; soaked: a slump into paste; burned: the gown burns off and the chalk crumbles; each leaves the chalk stub on the ledge |

## 4. Attacks

Two moves are the mechanic: the lesson and its red correction. The examination and the lesson from memory are its later forms. The rest are a teacher's ways of keeping the class in order: a rap on the knuckles for drawing at his elbow, a chalk stub at the drawing hand, an eraser cloud and the rolling board.

### A1. Chalk lesson (the glyph on the board)

- **Telegraph:** 5 s. the glyph is chalked on the board stroke by stroke, in the recognizer's own stroke order, at a size the foe camera reads (at least the 15% rule at 12 m); the player sees which school it is long before it is done
- **Range / area:** 0 / 13 m; the board's spell: a medium Bolt of the chalked school at the target
- **Timing:** active 0.1 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as a medium Bolt of the chalked school
- **Effect:** if nobody copies it, the chalk lines fly off the board as the spell; copied correctly (same school; in the seminar the same chain) before the chalk stops, the lesson is stolen: the board spell never fires, the copier's spell goes out at x1.5 against him with its mana refunded, and his resolve drops a step
- **Counter / dodge:** copy it (the lesson), or dodge, Ward or counter the board's Bolt like any spell
- **Draw-then-aim:** the copy is judged on release, like any foe judges a glyph; drawing it early and holding the orb is allowed and wise: the release is what counts, and it must come before his last stroke

### A2. Red correction (a wrong copy comes back)

- **Telegraph:** 0.45 s. he draws the wizard's wrong glyph on the board in red chalk, rings it with a hard red circle and points at him
- **Range / area:** 0 / 13 m; the wizard's own wrong spell, returned at him, then the board spell
- **Timing:** active 0.3 s, recovery 1.15 s, cooldown 0 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as the returned spell
- **Effect:** the wrong spell (a different school released during the lesson) is cast back at its caster, and the board spell fires 0.45 s after the red circle closes
- **Counter / dodge:** sidestep and the Ward; the counter glyph deflects the return; better: copy the right glyph
- **Draw-then-aim:** none special: any release during a lesson is judged

### A3. Pointer rap (on the knuckles)

- **Telegraph:** 0.45 s. he lifts the pointer high and fixes the wizard over his spectacles
- **Range / area:** 0 / 2.2 m; the pointer's reach, aimed at the wand hand
- **Timing:** active 0.1 s, recovery 0.4 s, cooldown 3 s.
- **Hit:** `HitEvent` kind `blunt`, 0.6 kg at 12 m/s, oak with a brass ferrule; can_sever false.
- **Push:** 7.2 N s -> dv 0.24 m/s: **rock**.
- **Voxels:** a small blunt crater (about 0.02 m) on the wand hand; the glove first
- **Effect:** a stroke being drawn is cut where it is (rapped knuckles); a held orb's aim shakes 0.03 rad for 0.3 s
- **Counter / dodge:** keep 2.2 m off him while drawing, step back during the lift, the Ward
- **Draw-then-aim:** it punishes drawing at his elbow, not the glyph

### A4. Chalk stub (pop quiz)

- **Telegraph:** 0.4 s. his chalk hand goes back past his ear; in the seminar he holds up three stubs
- **Range / area:** 0 / 9 m; one stub (three in the seminar and after) at the wand hand
- **Timing:** active 0.3 s, recovery 0.3 s, cooldown 2.5 s.
- **Hit:** `HitEvent` kind `stab`, 0.02 kg at 25 m/s, brittle chalk: it bursts on contact and never lodges; can_sever false.
- **Push:** 0.5 N s -> dv 0.02 m/s: **rock**.
- **Voxels:** 1-2 surface voxels (cloth first) and a white chalk mark that stays on the robe
- **Effect:** a stub on the wand hand while drawing shakes the line 0.015 of screen height for 0.2 s
- **Counter / dodge:** sidestep, the Ward, any Wall
- **Draw-then-aim:** it aims at the hand that draws

### A5. Eraser clap (seminar and after)

- **Telegraph:** 0.6 s. he raises two felt erasers and claps them once, a puff of dust; then throws them
- **Range / area:** 0 / 8 m; a chalk cloud 3 m across where the erasers burst, for 2.5 s
- **Timing:** active 2.5 s, recovery 0.5 s, cooldown 10 s.
- **Hit:** `HitEvent` kind `push`, 0.15 kg at 10 m/s; can_sever false.
- **Push:** 1.5 N s -> dv 0.05 m/s: **rock**.
- **Voxels:** none from the cloud; an eraser that hits takes 1 surface voxel
- **Effect:** inside the cloud the view drops to 30% and a glyph drawn there is smudged (accuracy -0.15); the board stays clear: he wants you to read it from outside
- **Counter / dodge:** step out of the cloud; water turns it to falling paste at once, air blows it away, the bearers' gale or any Nova clears it
- **Draw-then-aim:** draw outside the cloud and walk in with the charged orb

### A6. Easel ram (seminar and after)

- **Telegraph:** 0.7 s. he sets both hands on the easel's frame and leans; the casters squeak and the board tips toward the wizard
- **Range / area:** 0 / 5 m; the rolling easel's path, 1.4 m wide
- **Timing:** active 1.2 s, recovery 0.8 s, cooldown 9 s.
- **Hit:** `HitEvent` kind `blunt`, 45 kg at 3 m/s; can_sever false.
- **Push:** 135 N s -> dv 4.55 m/s: **knockdown**.
- **Voxels:** a broad blunt crater about 0.05 m where the frame strikes
- **Effect:** a knockdown; the board ends up somewhere new (a moving piece of cover for both sides)
- **Counter / dodge:** step out of its path (it rolls straight), a Raise in its path stops it; breaking the board takes the ram away
- **Draw-then-aim:** none special

### A7. Examination (two glyphs at once, last phase)

- **Telegraph:** 3.5 s. he chalks one glyph on the board and, with his other hand, a second one in the air beside him in chalk dust, both at the read size, both stroke by stroke
- **Range / area:** 0 / 13 m; two board spells at the target
- **Timing:** active 0.4 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as the two Bolts
- **Effect:** copy either glyph to steal it; the other fires; copying both (two releases in time) steals both and takes two steps
- **Counter / dodge:** copy one and dodge the other, or dodge both
- **Draw-then-aim:** draw the shorter one first

### A8. Lesson from memory (the board is broken)

- **Telegraph:** 4 s. he draws the lesson in the air with a stream of chalk dust from his fingers, at the read size, stroke by stroke
- **Range / area:** 0 / 13 m; as the chalk lesson
- **Timing:** active 0.1 s, recovery 1.15 s, cooldown 5.25 s.
- **Hit:** the copy is a real spell; its `HitEvent`s come from the spell executor exactly as for a wizard's cast.
- **Push:** none.
- **Voxels:** as a medium Bolt of the chalked school
- **Effect:** as the chalk lesson, but with no board there is no red correction: a wrong copy just misses its chance; an air spell scatters the dust glyph and he must start again
- **Counter / dodge:** as the chalk lesson
- **Draw-then-aim:** as the chalk lesson

## 5. Mechanic and the 28 schools

**He disrupts recall under pressure:** he shows you the glyph and dares you to draw it faster and cleaner than he does. **How the player beats him:** recognise the glyph as it is drawn, copy it and release before his last stroke. Slow him down with water on the board or telekinesis on his chalk, restart a half-drawn lesson with air, and never draw within 2.2 m of his pointer.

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
| judge | a wizard releases a spell while a lesson is on the board | 0.2 s: stolen if right, correction if wrong |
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

### Boss: resolve, phases, puzzle, enrage, intro, defeat, core

Three lessons are his three phases: single glyphs, then chains, then two glyphs at once. Each stolen lesson cracks him a little more and makes the next harder.

- **Resolve:** his resolve is his lessons: 3 (easy 2, hard 4). A stolen lesson takes one (an examination copied twice takes two); plain damage takes one at each 22% of his chalk lost, and 66% lost ends him; chalk reforms 1% per second while dry, so plain damage needs water or steady pressure
- **The puzzle:** read the glyph as he chalks it, draw it yourself and release before his last stroke: right, and his spell is yours (mana back, x1.5 at him, a step of resolve); wrong, and he circles your mistake in red and sends it back with his own. Water on the board slows him, air restarts a half-drawn lesson, telekinesis takes his chalk
- **Enrage / end:** after 90 s in the examination phase a bell rings somewhere in the academy: a pop quiz, his chalk time x0.75 (never under 2.6 s). If the board is broken he lectures from memory (no corrections, more raps). End: the last lesson stolen or 66% of his chalk lost
- **Intro (5 s):** an empty lecture hall; a stub of chalk rises by itself and rules a line across the board; chalk dust pours from the board's ledge into an old gown on a stand, filling it; the cap settles; he taps the board twice with the pointer and the first lesson begins
- **Defeat (4 s):** class dismissed: he sets the last stub of chalk on the board's ledge, gives a small bow, and pours out of his sleeves and hem into a heap of chalk; the gown settles over it and the cap rolls; the stub stays glowing faintly (in the trials it flies to the book)

| phase | enter when | moves in use | what changes | transition the player sees |
| --- | --- | --- | --- | --- |
| lecture | the start | chalk_lesson, red_correction, pointer_rap, chalk_stub | one glyph per lesson from the schools of chapters 1-4 (fire, water, earth, air, ice, lightning, telekinesis, levitation), chalked over 5 s | - |
| seminar | the first lesson stolen | chalk_lesson, red_correction, pointer_rap, chalk_stub, eraser_clap, easel_ram | chains: two glyphs with a comma on the board (subject and payload), chalked over 6 s; three stubs at a time; the clap and the ram | stolen: the chalk snaps, a crack opens in his chest; he rolls the board to the middle of the room and wipes it clean with one sweep |
| examination | the second lesson stolen | examination, red_correction, pointer_rap, chalk_stub, eraser_clap, easel_ram, lesson_from_memory | two glyphs at once (board and air), 3.5 s; the bell enrage after 90 s; a broken board means lessons from memory in any phase | stolen again: his cap falls, he picks it up, wipes the board, and writes with both hands |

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
| cloud | a soft chalk cloud with clear edges (it must read as dust, not as smoke or air magic) |
| reform | thin dust streams crawling back into the gown |
| glint | his spectacles glint when he looks at a wizard (the alert) |

## 9. Tests and shots

Gate suites to write with the build; `tests/data/test_bestiary_late_bosses.gd` checks this file now.

- `test_lecturer_lesson (gate)`:
  - the board glyph is chalked in the recognizer's canonical stroke order over chalk_telegraph_s and is at least the 15% read size at 12 m
  - a correct copy released before the last stroke refunds 100% of its mana, never lets the board spell fire, and takes one step
  - the copy is judged only on release, never during a stroke
- `test_lecturer_wrong (gate)`:
  - a wrong school released during a lesson is circled in red; the board spell fires 0.45 s later and the wrong spell is returned at its caster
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
  - every move's tell is >= 0.3 s on every tier; the chalk never runs under 2.6 s even in the pop quiz
- `test_lecturer_wear (gate)`:
  - dry chalk reforms 1% per second; wet chalk does not for 6 s; 66% lost ends him with no lesson stolen
- `test_lecturer_determinism (gate)`:
  - the same seed chalks the same lessons in the same order

**Shots the renders must show** (1600x900, foe camera at 12 m unless said):

- the intro: the gown filling with chalk dust
- a lesson half-chalked on the board, foe camera at 12 m, in greyscale too
- a stolen lesson: the lines streaming into the player's light thread
- the red correction and the returned spell
- the easel ram
- the examination: two glyphs at once
- the defeat: the bow and the pour into a heap, the chalk stub to the book

## 10. Today on beasts/chapter1, and what changes

Today (boss_ai.gd:126-134, 172-176, 212-218, 241-271): he chalks a glyph on the board over 5 s and fires it; a correct copy refunds the mana and advances the stage, a wrong copy shortens the tell to 0.45 s and replays the player's spell back; two copies win; no body attack, no phases beyond the count, teal colours. Changes: a chalk body that wears and reforms; three phases (single glyphs, chains, two at once); the stolen lesson is cast at him at x1.5; the red circle as the correction's tell; the rap, stub, eraser clap and easel ram; the board as a breakable with a from-memory mode; the bell's pop-quiz enrage with a 2.6 s floor; slate-green recolour.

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
