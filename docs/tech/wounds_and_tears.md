# Every kind of blow leaves its own wound and its own tear: the design

Guy's order: "improve the damage, the hit and the tearing of the clothes from different blows". How it looks and how
clear it is come before everything else.

**The whole chapter in one line.** A stranger with the sound off, who sees only the man AFTER the blow, says "a blade",
"fire", "he was thrown into a wall", "ice", "lightning", "acid", "gravel". He says it from ten metres, by the shape
first and the colour second.

This chapter says what is to be seen, how the work is split between two teams, and the contract between them. It stands
on docs/DESIGN.md ("הגוף והבגדים", "כל פגיעה מורידה ווקסלים", "קריאוּת לפני יופי"), docs/tech/clothes.md and
docs/tech/knockback.md. Where it names a number that is not in the code yet, it is a first guess to tune by eye, and
says so by standing in section 8.

Words used below: a **cell** is one small cube of the drawn robe (0.01375 m, half a body voxel), a **voxel** is one cube
of the body (0.0275 m). The **heart** of a blow is where flesh was lost; the **mark** is everything it did to the cloth.

---

## 1. Why it does not read today

Found by filming every kind of blow on one man by day (tests/film_blows.gd) and by reading the code.

| What is seen | Why | Where |
| --- | --- | --- |
| Any blow that wounds ends as the same round red hole. | Once a voxel is gone only the op "ring" runs: a ring two voxels wide round whatever was removed. The slit, the hole and the dust are for blows that did NOT wound. | `ClothLayer.on_hit`, `after_chips`, `cloth.wound_frame_cells` |
| A red field on the shoulder, larger than the wound. | Every linen cell of that ring is flagged EDGE, and EDGE on linen is drawn as blood; the linen near a wound is bloodied again within 2.3 voxels. | `ClothSurface.open_wound`, `_lin_write`, the EDGE branch of voxel_body.gdshader |
| Lightning leaves small flames for seconds, shadow is wet, metal and thorns are stone. | The picture borrows a school that has effects, and the blow takes the borrowed school with it. | `SpellPresenter.fx_school`, `opts_of`; the HitEvents of solid_pieces.gd and spell_physics.gd that take `p.school` |
| Coarse cubes lie on whole cloth. | Each blow spawns an overlay on the body by school, whether or not anything was opened. | `VfxDirector.body_hit`, BodyOverlay |
| A cut nobody sees. | The blade stays in him and hides it. | the lodge of solid_pieces.gd |
| Every crash into a wall looks alike and bleeds. | The speed is capped at 10 m/s, so almost every throw pays the full bill; every matter sticks brown slivers in him. | `knockback.crash.max_mps`, `CrashWounds._stick` |
| Every blow sounds the same. | `body.flesh_hit` for all; `body.cut` and `body.stab` are made and never played. | `SoundDirector._on_hit_taken` |
| A hole on a leg looks like a wound. | The trousers under the robe are dark brown. | `cloth.trouser_rgb` |

**What is good and stays:** the hat that flies off, the stars, the furniture that breaks, the rime on him, the
char-brown lining, the violet lip, the small charred windows with pale linen of a Lightning Burst, the layers of flesh
in an opened limb, the weave of the robe, the way he falls.

---

## 2. Five rules that make a mark readable

1. **Ten metres.** At 1080 lines and a lens of 62 degrees a metre at ten metres is 90 pixels; one cell is 1.2 pixels.
   So a mark of a real blow is at least 0.12 m across, or a line at least two cells wide and 0.25 m long. Anything
   smaller is a detail for the near eye and never the thing that tells the blow.
2. **Shape first.** Cover the picture with grey in your mind: a long line, one round hole with a black rim, many small
   dots, a white angular plate, a wide worn streak, a pressed bowl with rays, two dots joined by a branching line, runs
   that drip down. No two are alike. Colour only confirms.
3. **Two tones at every edge.** Each mark carries one light and one dark tone side by side (pale linen and dark slit,
   pale plaster and dark crease, white rime and dark crack, mustard rim and eaten hole). So it reads on a black robe, on
   a white one and on a red one.
4. **Three steps from outside in: cloth, linen, wound.** The cloth opens widest. Between its edge and the wound there
   is always a band of pale linen, at least two cells. Blood is a narrow uneven rim on the flesh itself, and at most one
   or two cells of stain on the linen that touches it. Never red on the robe.
5. **Size tells how hard.** Light and heavy are the same shape at two sizes, and the man does more at the heavy one.
   `k` is the power of the blow, 0 to 1 (section 7): light is about 0.25, heavy is 0.7 and more.

---

## 3. The twelve signatures

"Flies" means loose voxels that really fall and lie down. Everything that flies takes its colours from what it was
torn from (his robe, his linen, his skin), never from a fixed list.

### 3.1 The blade (cut): one long slanted line

| | light | heavy |
| --- | --- | --- |
| Cloth | A straight slit along the travel of the edge, 0.12 to 0.18 m long, two cells wide in the middle and one at the ends. | 0.35 to 0.50 m across his chest, 5 to 7 cells wide in the middle, pointed at both ends like an eye half shut. The slit may cross from torso to sleeve: it is one line in the world, not one a part. |
| Edge | Clean. The upper lip one cell proud and lighter, the lower lip in its shadow. | The same, and a few loose threads, 3 to 5 cells long and one thin, cross the gap. |
| What hangs | Nothing. | The lower lip sags outward as a tongue, 0.06 to 0.12 m, hinged at the far end of the cut (top-hinged; a flap hinged below lies on him and does not read). |
| What falls | One or two threads. | One strip of cloth if the edge left on the other side of him; a sleeve end or a hem when it crossed one (as today). |
| Body | A groove one voxel deep, in the middle third of the slit. | A groove 2 to 3 voxels deep, in the middle 60 % of the slit, walls sheer: pale fat at the lips, flesh below, bone only when the damage says so. |
| Colour | Linen pale on both sides, a thin red line within. | The same. The red never reaches the ends of the slit. |

Glass is the fine version: see 3.6.

### 3.2 The point (pierce): one small deep hole

A hole of 3 to 5 cells, frayed: short threads point INWARD, along the travel. A star of 4 to 6 short creases pulls
toward it. Body: a channel one or two voxels wide, as deep as today. Heavy: the same hole, 6 to 8 cells, with a second
one where it went out of loose cloth, and the thing itself stays in for at most 0.7 s (an ice shard, an arrow and a thorn
may stay). The pale ring of linen is thin here: a dark dot in a pale ring in pulled cloth.

### 3.3 The blunt blow (stone, fist, hammer, telekinetic crate): a pressed bowl with rays, and NO hole

| | light | heavy |
| --- | --- | --- |
| Cloth | Whole. A dusty print 0.12 m across in the shape of what hit him (a stone: a rough square; a ball: a round). | Whole but for a **burst seam**: a short vertical split, 0.12 to 0.15 m, at the nearest seam (front band, side, shoulder), with 4 or 5 stitches still across it. |
| Press | One cell deep. | The cloth is pressed in, 3 to 4 cells at the centre over 0.30 m, and 7 to 9 creases run out from it, each a dark line with a light ridge. |
| Colour | Grey-brown dust (stone), and the dust has grain: never an even wash. | The same, thick in the middle, loose dots outside. |
| What falls | Dust. | Dust, 3 to 6 crumbs of the stone, a button or a stitch. |
| Body | A bruise: the skin darkens under the seam. | Through the seam: a shallow bowl, one or two voxels deep, torn edge, dull, no clean walls. |

This is the one kind whose mark is a **relief and not an opening**. A blunt blow that took many voxels (a crush, a
blast) still opens the cloth over what is gone (rule 7.4), as a burst star of seams and not as a disk.

### 3.4 Gravel, hail, sand (a spray): a scatter of pocks

20 to 40 small holes of 2 to 4 cells over the whole side that was hit, chest, sleeve and skirt together, thinner
toward the rim of the spray. Every one has a pale ring and a dark middle; about a third go through to the linen, five
or six have a red dot, 2 to 4 hold a pebble that stays. Light: 8 to 12 pocks, none through. The body loses one or two
voxels in each of a few pocks and not one crater: same count as today, dealt out. Sand alone wears: a soft pale patch
with no holes.

### 3.5 The wall: a worn pale streak from shoulder to hip

One broad band on the side that met the wall, 0.15 m wide and as long as he slid (0.5 to 0.8 m), crossing torso,
sleeve and skirt. Inside it the cloth is rubbed pale along parallel lines in the direction he slid, torn through in 3 to
6 long thin openings with linen in them; plaster or stone dust sits in the weave and on his shoulder, his cheek and the
hat. Skin that met the wall (cheek, knuckles, elbow) is scraped one voxel deep: pink, dry, with dust in it. **Few drops
of blood, no hole.** Light (a brush, under 5 m/s): only dust and the pale lines. Heavy: openings, a torn elbow, a heap
of plaster where he stood.

Wood leaves the same streak narrower, with 3 to 5 real splinters of the colour of that wood caught in the cloth. Metal
leaves a square-edged dent in the cloth, like a blunt blow, with a clean dark print of the thing's edge.

### 3.6 Glass: many fine cuts that twinkle

15 to 25 short slits, one cell wide, 0.03 to 0.10 m long, in two crossing directions over the side that went through.
Small clear glints stay in the wool and catch the light when he moves (6 to 10, each one cell, at most 10 s; they fall one
by one as he walks). Almost no linen shows; a few slits have a red line. From ten metres: a scratched, glittering side.

### 3.7 Fire: one large hole with a black eaten rim

| | light | heavy |
| --- | --- | --- |
| Cloth | A brown scorch 0.10 m across with a black centre, one small hole. | An opening of 0.18 to 0.28 m, its outline a slow wave with tongues eaten upward (fire climbs). |
| Edge | Brown to black over 2 cells. | Black, curled outward, 3 cells; inside it, for 2 to 4 s, a **broken** line of ember one cell wide, that goes out from below upward. |
| Linen | Whole, browned. | Browned at the rim, pale in the middle, with its own smaller hole. |
| Body | Red skin, no hole, if the numbers say none. | A shallow wide crater, dark cooked crust at the rim, red only at the bottom. No drops. |
| What falls | Two flakes of ash. | 8 to 14 black flakes, slowly, and a smoking rag when it let go. |

Flames on him are small: 3 to 6 tongues of 2 to 4 cells standing on the burning edge, never a cloud of cubes before his
face. The fire's damage over time is the same and has the same clock.

### 3.8 Lightning: two small burnt holes joined by a thin branching black line

It goes in at one place and comes out at another: the far one is 0.35 to 0.50 m lower, or at a hand, the belt buckle, a
boot. Each hole is 0.04 to 0.06 m, black rim one cell, pale linen, a small red middle in the first only. Between them a
black line two cells wide with 4 to 6 branches one cell wide, in angles and not in curves. No flames, no ember longer
than 0.4 s. His hair stands up and the tip of his hat smokes. Light: one hole and a line of 0.15 m. Burst: the small
charred windows of today, each with a short branch to its neighbour.

### 3.9 Frost: a white stiff plate, broken in angles

The cloth stands stiff and white in an area of 0.25 to 0.40 m whose outline is a star of straight edges. It is divided
into plates of 0.04 to 0.07 m by dark cracks one cell wide, each plate at its own height (0 to 2 cells). 2 to 4 plates
have fallen out as angular holes with linen in them; the fallen ones lie on the floor and melt. The ice shard stays in
the middle, blue, with the blue and white of the rime round it. Light: rime and cracks, no plate missing. The frozen
skirt does not swing. As it thaws (the thaw of today) the white goes back from the rim inward and leaves the cloth dark
and wet; the holes stay.

### 3.10 Water: dark cloth that clings and drips

No hole. From the place of the hit down everything is darker by 0.42 (as today) with a sharp wet edge above that is
shaped like a splash, and it clings: the skirt narrows onto his legs by 2 to 3 cells and the folds run straight down.
Drops fall from hem and sleeve for 4 s; beard and hat brim droop. Only a heavy blow bruises and bursts a seam (3.3).
Water washes dust, soot and plaster away where it runs, and leaves everything else.

### 3.11 Acid: patches that run down and go on eating

2 to 4 rounded patches of 0.06 to 0.12 m, joined, with runs 0.10 to 0.25 m long down from each. Outline soft and lumpy,
never pointed. Rim: dull yellow (mustard, no glow) two cells, then brown, then an opening with yellowed linen. It grows
for 3 s after the blow, by at most 30 % across, and stops. Threads of half-eaten cloth cross the openings. Body: shallow
smooth pits with a pale wet rim. Flies: drops that leave small yellow dots on the floor.

### 3.12 Air and force: nothing missing, everything out of place

Air: no hole. The robe is twisted round him by a quarter of a turn at the hem, the collar is up, the sash blown behind
him, the hat gone. It settles in 1.5 s except for the collar and the hat.
Telekinesis: as if a great hand had taken hold: five finger-wide dents in the cloth, a wrung spiral of creases, a violet
lip for 0.4 s (kept from today).

---

## 4. All 28 schools

The true school of the blow chooses the line. `form` is the shape function of section 7; all others are the same shape in
other colours and sizes.

| School | form | What makes it its own |
| --- | --- | --- |
| fire | burn | 3.7 |
| water | soak | 3.10 |
| earth | blunt; spray when it comes as gravel | 3.3, 3.4 |
| air | twist | 3.12 |
| ice | frost | 3.9, the shard may stay |
| lightning | arc | 3.8 |
| telekinesis | grip | 3.12 |
| levitation | twist | everything hangs UP for 0.6 s: hem, sleeves, sash, then falls |
| metal | blunt, square print; cut or pierce by the piece | sharp-edged print of the thing; a grey rub mark |
| psychic | none | cloth whole; the hat crumpled like a squeezed tin; he holds his temple |
| shadow | moth | 8 to 15 round clean moth holes of 2 to 6 cells, grey and not black, no blood, cloth round them faded |
| necromancy | rot | a grey-green ragged hole with long thin hanging threads; the cloth round it thin enough to see linen through |
| life | pierce | small holes with a green shoot two or three leaves high in each |
| nature | pierce, slashes | thorns left in the cloth, three short crooked scratches |
| blood | pierce | one small hole and ONE dark run under it, at most 0.12 m |
| arcane | grip, oval | an oval dent with the violet lip, its rim stitched with fine straight creases |
| time | fade | a patch faded almost white and worn so thin that the linen shows as a grid; clean, no dust |
| gravity | press | the whole robe pressed downward: folds pile up at belt and hem, hat pushed down over his brow |
| space | punch | one geometric piece is missing, a clean circle or square with a perfectly sharp edge, linen cut out too |
| alchemy | acid | 3.11 |
| size | seams | seams burst all along one side (he grew in it), or the piece there hangs in loose folds (he shrank) |
| illusion | none | nothing at all stays. That is its joke: he looks for the hole and finds none |
| sound | rings | concentric creases round the point, 3 to 4, light and dark; buttons gone |
| light | bleach | a round bleached spot with a thin brown rim, 0.10 m, no hole when light, a pin hole when heavy |
| animation | grip | the sash or the sleeve is tied in a knot |
| beasts | claws | three (bite: two rows of) parallel slits, 0.05 m apart, 0.15 to 0.25 m, torn ends |
| chaos | by seed | one of the others, chosen by the seed of the blow: host and guest the same |
| blades | cut | 3.1 |

Pairs of two schools take the form of what TOUCHED him (its HitEvent), not of the two names.

---

## 5. The 0.3 seconds of the hit

| Time | Cloth | Body | Sound |
| --- | --- | --- | --- |
| 0 | The cells press in by one or two cells at the point. A ring begins to run outward. | The voxels at the point leave (today's count). | Matter on cloth and flesh, at the point and not at the navel. |
| 0 to 0.08 s | The mark **opens from the point outward** (a slit unzips along the travel of the blade; a hole widens; cracks run). | A short burst out of the wound, away from the blow: cloth shreds first, then linen, then his own voxels. | |
| 0.05 to 0.25 s | One ripple, 2 cells high, 0.15 m long, runs 0.6 m through robe and skirt and dies. Loose cloth goes on swinging (as today). | The pieces arc and fall. | 0.06 s later: cloth (`world.robe_sudden`), louder with `k`. |
| 0.3 s | Still. Everything that is to hang hangs. | | Crumbs, glass or splinters as they reach the floor. |

What flies, by form (all small, capped in section 8): cut: 3 to 8 straight thread shreds to the side of the travel.
Blunt: a low puff of grey crumbs. Gravel: pebbles that bounce off. Wall: plaster crumbs and dust down the wall. Wood: 4 to 9
splinters of its colour. Glass: clear flakes that land last. Fire: ash upward, slowly. Lightning: 6 to 12 white sparks along
the black line, gone in 0.15 s. Frost: white plates that break again on the floor. Water: drops. Acid: heavy drops.
Nothing may cover his face, and nothing glows stronger than the spell that made it.

**Sounds, all from what exists:**

| form | at the point | after |
| --- | --- | --- |
| cut, glass, claws | `body.cut` | `world.robe_sudden` low |
| pierce | `body.stab` | |
| blunt, press, grip | `body.flesh_hit`, and `spell.earth.impact` at -10 dB if the thing was stone | `world.rubble` at -12 dB when crumbs land |
| spray | `world.rubble` short, three quick ones | |
| wall, wood | the crash's own (`world.wood_hit`, `world.rubble`) | `world.robe_move` along the slide |
| burn | `spell.fire.impact` stays | `world.wood_burn` at -18 dB while the edge glows |
| arc, frost, soak, acid | the spell's own impact | nothing new |

There is no sound of tearing cloth in the game. It is worth making one (`body.cloth_tear`, 0.15 to 0.35 s, three takes,
dry, no reverb); until then `world.robe_sudden` pitched up 15 % stands in. Who makes it: FLESH team, last step.

---

## 6. How he takes it

Small, physical, with the FREE hand only, and never one moment longer out of control than today. The reel, the fall and
the push are untouched. The gesture begins after them, lasts at most 1.2 s, and any act of his (walking fast, drawing,
Ward, aiming, jumping, a new blow) ends it at once: the hand simply lets go. It costs nothing and gives nothing.

Always at a heavy blow; at a light one about one time in three, by the seed. At most one in 2.5 s. The same wound a second
time: he only looks.

| Blow | Light | Heavy |
| --- | --- | --- |
| cut | looks down | pinches the two lips of the slit together; lets go; they fall open again; he looks at the man who did it |
| pierce | slaps the place, as at a wasp | claps the hand on it; with an ice shard: tugs at it once, in vain |
| blunt | rubs the place | bends over his hand, coughs out a puff of dust |
| spray | brushes himself once | brushes himself twice; a pebble rolls out of his sleeve |
| wall | dusts his shoulder | hand to the small of his back, straightens with effort, dust falls off him |
| glass | shakes the sleeve: it tinkles | plucks one glint from his chest with two fingers and throws it away |
| fire | blows on it | pats the ember out with fast little slaps, shakes his hand in the air |
| lightning | one jerk of the shoulders | two jerks, hair on end; he pats the smoking tip of his hat |
| frost | shivers | hugs himself, knocks on his own stiff sleeve |
| water | shakes the sleeve | wrings out his beard, or the hem if he has none |
| acid | sniffs at it, turns his head away | lifts the robe off himself with two fingers and looks through the hole |
| air | holds his hat (if he still has it) | both the hat and the skirt: the hand goes to one, then to the other |
| no mark (psychic, illusion) | touches his temple | pats himself all over, looks for the hole, shrugs |

**What he does about his clothes afterwards** (once each, when he has stood still for 1.5 s and nothing is near him): the
hem is short: he pulls it down, it springs back. The belt is gone: he holds the robe shut. A strip hangs: he tucks it in, it
falls out. The hat has a hole: he feels for it with one finger, the finger comes out on the other side.

His face: a grimace at the blow (exists), eyes to the place for 0.5 s, then to the foe.

---

## 7. The contract: `BlowMark`

One description of each blow, made once, used by both teams. New file `scripts/spells/blow_mark.gd`, **written first,
by the CLOTH team, in the first commit, and then frozen**: afterwards it is changed only by both together.

```gdscript
class_name BlowMark
extends RefCounted

var form := "blunt"          ## cut pierce blunt spray scrape glass burn arc frost soak acid twist grip moth rot fade
                             ## press punch seams rings bleach claws none
var matter := ""             ## what touched him: stone wood glass metal ice plaster thorn flame "" (colour and sound)
var school := ""             ## the TRUE school (never the one whose picture was borrowed)
var k := 0.0                 ## the power, 0..1: size of the mark and of the gesture
var at := Vector3.ZERO       ## the point, in the PART's own space (rest pose)
var dir := Vector3.FORWARD   ## the way of the blow, same space
var along := Vector3.RIGHT   ## the way the mark runs: the edge's travel, the slide on the wall, down for acid
var half := Vector2.ZERO     ## half its length along `along`, half its width (m, already times his size)
var part := 0                ## index in Fighter.parts
var seed := 0

static func of(f, part, h: Dictionary, ev: HitEvent = null) -> BlowMark     ## builds it from today's hit; pure
func cloth(u: float, v: float) -> float     ## u along, v across, metres from the point: 0 outside .. 1 in the heart
func flesh(u: float, v: float) -> bool      ## whether the wound may take a voxel here (always inside cloth >= 0.6)
func rim(u: float, v: float) -> float       ## distance in metres to the nearest edge of the opening (+ outside)
func pack() -> Array                        ## the cue's fields, rounded; static func unpack(a) -> BlowMark
func rng() -> RandomNumberGenerator         ## a new one from `seed`; never the global randf
```

**How it travels.** `SpellHits.hit_dict` and `CrashWounds` put it in the hit as `h["mark"]`. `Fighter.apply_hit` hands the
hit through as it is today: **no change in fighter.gd**. A hit without a mark (fists, a fall, old callers) gets one from
`BlowMark.of` in the hook.

**The rules of the contract**

1. **One outline.** The CLOTH team opens the cells where `cloth()` says so; the FLESH team takes its voxels where
   `flesh()` says so. Neither works out a shape of its own.
2. **Flesh keeps its number.** How many voxels go, how deep, what it costs: today's (`chip.vox_per_dmg` and the rest).
   `flesh()` only chooses WHICH ones, as `HitChips._pick` does now with its shapes. If the outline has too few, it grows
   evenly until the number is met.
3. **The seed** is a hash of the caster, the wizard, the part, the spell and the point rounded to 1 cm. Same blow, same
   mark, on host, guest and replay.
4. **Nothing lost under whole cloth.** After the flesh is taken, the cloth over every removed voxel is open, whatever the
   outline says. This replaces the ring of today.
5. **Order in one blow:** mark made → flesh (apply_hit, `HitChips.after`) → cloth (`on_hit`, `after_chips`) → `hit_taken`
   → shreds, sound, gesture.
6. **What the cloth gives back**, in `res.cloth`: `{"ops": [...], "opened": n, "mark": BlowMark, "bits":
   PackedColorArray}`; `bits` is up to 12 colours of what was torn, robe first and linen after. The FLESH team throws the
   shreds with them.
7. **Parts share a mark.** A cut from chest to sleeve is one BlowMark whose neighbours are found by the CLOTH team
   (`ClothMarks.spread`), in the pose of that moment. The flesh stays on the part that was hit.

**True school.** `HitEvent.school` is the true one everywhere. What the numbers take today from the borrowed school
(hardness, sharpness, heat, wet, charge, kind, force) goes on being taken from it by a second field,
`HitEvent.numbers_school` (empty: the same as `school`). So damage, mana, push and severing do not move by one digit, and
the look follows the truth. The damage over time keeps its kind and its clock; only what is drawn follows `school`.

**Guest and replay.** Cloth ops are not sent today: a guest opens the ring over voxels that went, and hears "crash". A new
event `["tear", slot, mark.pack()]` beside `["crash", …]` in duel_world.gd, checked in `_valid`, at most `MAX_SLAMS` a
tick, given to `ClothLayer.mark_from_cue`. The guest's ring (`open_over`) then only fills what the mark left covered.

---

## 8. Who builds what

### 8.1 Never the same function

| CLOTH team | FLESH team |
| --- | --- |
| `scripts/spells/blow_mark.gd` (first, then frozen) | `scripts/fighter/hit_chips.gd` |
| `scripts/body/cloth_layer.gd`, `cloth_surface.gd`, `cloth_layout.gd`, `cloth_flap.gd`, `cloth_piece.gd` | the wound functions of `scripts/fighter/fine_body.gd` (after the blow-cost branch is joined) |
| new `scripts/body/cloth_marks.gd`: each form on the cells | `scripts/spells/spell_hits.gd`, `scripts/contracts/hit_event.gd` (`numbers_school`) |
| the cloth and linen lines of `voxel_body.gdshader` | `scripts/spells/crash_wounds.gd` |
| `WizardHat`: notch, hole, cut tip, hair through it; boots | `scripts/fighter/fire.gd`: what burns on skin; small flames |
| the "tear" event in `duel_world.gd`, `duel_pose.gd` | the `school` field in `spell_presenter.gd`, `spell_physics.gd`, `solid_pieces.gd`; the 0.7 s of a lodged blade |
| keys `cloth.*` | `vfx_director.gd` `body_hit`, `body_overlay.gd`: no overlay on whole cloth |
| | new `scripts/fighter/hit_bits.gd`: what flies; `sound_director.gd` `_on_hit_taken` |
| | new `scripts/duel/hurt_gesture.gd`, one line in `Wizard.drive_input`; keys `chip.*`, `knockback.crash`, `hurt.*` |

**Neither team** opens `Fighter.apply_hit`, `_leg_end` or the trunk's servo (the blow-cost and the getting-up branches
are there), nor the hanging pieces and the scraped face after a wall (mended in the third join). `tests/film_blows.gd` is
shared and only added to.

### 8.2 CLOTH: functions

- `ClothLayer.on_hit`: takes `hit.mark` or makes it, calls `ClothMarks.apply(layer, f, surf, mark)`, then `cover(removed)`
  (rule 4). "ring" stays as an op for old recordings.
- `ClothMarks.cut / pierce / blunt / spray / scrape / glass / burn / arc / frost / soak / acid / …`: each returns ops for
  `_op`, so determinism, the record and the hash stay as they are. They write cells, never nodes.
- `ClothMarks.spread(f, mark)`: the cells of neighbour parts within the mark.
- **A second texel for each cell** (`stain_tex`, made only when a part gets its first mark): R kind of stain (dust,
  plaster, soot, acid, bleach, rot), G how much, B lift (128 is none, in tenths of a cell), A when it shows (the
  unzipping, in 1/100 s from `hit_at`). The flags byte of `cloth_tex` is full, so nothing is squeezed into it.
- `ClothSurface.mat`: `hit_at`, `hit_point`, `hit_k` (the ripple, in the vertex step, one at a time for each part). No
  instance uniforms: there is no free one.
- `ClothSurface.open_wound`: only linen within `cloth.blood_cells` of a REMOVED voxel is EDGE. The rest of the ring is
  plain linen.
- `cloth.trouser_rgb` becomes pale linen, a shade darker than his shirt: long drawers. With a darned patch on the seat.

### 8.3 FLESH: functions

- `HitChips._pick`: candidates by `mark.flesh(u, v)`; the shapes table keeps depth and layers. `_mark` colours the
  rim: cut: fat and flesh, no dark rim; burn: crust; frost: pale blue; acid: pale and smooth; scrape: dust.
- `CrashWounds._wound`: `max_mps` 10 → 16, so that a throw of 8 and one of 15 differ; form and matter by `matter_of`
  (stone, plaster → scrape; wood → scrape with splinters; glass → glass; metal → blunt); `along` is the way he slid.
  The bill in voxels for the same speed below 10 m/s stays what it is. Above 10 it must not grow: the number is capped
  where it is today and only the mark grows. (Damage does not change.)
- `CrashWounds._stick`: slivers only from wood, glints only from glass.
- `SolidPieces`: a lodged blade or stone that hides its wound falls out after `chip.lodge_show_s`; its effect keeps its
  time. Ice, thorns and every pair whose rule needs the piece in him are left alone (list them by test, not by name).
- `HitBits.burst(mark, res)`: shreds from `res.cloth.bits`, matter from `mark.matter`. One MultiMesh for each arena with a
  fixed number of slots, simple arcs on the CPU, asleep on the floor; no bodies, no lights.
- `HurtGesture`: the pattern of hat_gesture.gd (a mark for the free hand, asked by `drive_input`).

### 8.4 Keys (first guesses)

`cloth.cut_w_cells` [2, 7] · `cloth.cut_len_m` [0.12, 0.50] · `cloth.linen_band_cells` 2 · `cloth.blood_cells` 1.5 ·
`cloth.press_cells` [1, 4] · `cloth.crease_n` [5, 9] · `cloth.pock_n` [8, 36] · `cloth.scrape_w_m` 0.15 · `cloth.arc_w_cells` 2
· `cloth.frost_plate_m` 0.055 · `cloth.acid_grow_s` 3.0 · `cloth.acid_grow_k` 0.3 · `cloth.unzip_s` 0.08 ·
`cloth.ripple` {h_cells 2, long_m 0.15, mps 3.0, life_s 0.25} · `cloth.glints` [6, 10] · `cloth.marks_per_part` 12 ·
`chip.lodge_show_s` 0.7 · `chip.bits_per_blow` 24 · `chip.bits_arena` 160 · `chip.bits_life_s` 20 ·
`hurt.life_s` 1.2 · `hurt.again_s` 2.5 · `hurt.light_share` 0.33 · `hurt.heavy_k` 0.5

---

## 9. What stays: a man like a diary

Every mark stays for the whole round, each in its own shape and its own order. After five blows one can read him from top
to bottom.

- **Marks do not melt together.** A new mark over an old one is drawn on top, with its own rim. Only when more than 60 %
  of a part's cloth is open does the rest become rags: long strips hinged above.
- **One place, one great mark.** Tried by painting: four marks of full strength on one chest and lap, over each other, are
  a muddle in which not one of them can be read. So where a new mark covers more than half of an older one, the older one
  keeps only its openings and loses its stains, creases and loose threads; the newest is always the clearest.
- **They age.** Ember goes out (4 s), ice melts and leaves wet, wet dries, blood turns brown (20 s), dust falls off at each
  hard landing. The shape never goes.
- **They talk to each other.** Water washes off dust and soot. Fire dries wet cloth. A blade through frozen cloth breaks
  plates. Fire on a slit widens it from the lips.
- **At the cap** (12 a part) the oldest DUST goes first; openings are never closed.

**Funny and decent.** Under the robe he wears a linen shirt and long linen drawers to the ankle, and these open only at a
wound. Nobody is ever naked. What can become of him:

- The robe cut off at the knees: long drawers with a darned patch, and boots that now look very large.
- One sleeve short and one long.
- The hat: a round hole with a tuft of hair looking out; a notch in the brim; the tip cut off, so that it is flat on top, and
  the tip lies on the floor; the tip burnt and bent.
- The belt gives way and slides down; the robe hangs open over the shirt like a bathrobe.
- The back of the robe worn through to the patch on his seat.

A wounded man is never made ridiculous by blood, only by cloth.

---

## 10. Robes, sizes, cost

- **All robes and colours.** The edge's two tones are worked out from the robe (`_robe_colour`): light lip = robe toward
  white by 0.5, dark = robe toward black by 0.6; for a robe darker than 0.15 the lip is lighter still; for one lighter than
  0.75 the dark line is two cells. Linen keeps at least 0.25 in lightness from the robe (`cloth.read_min_dist` is there).
- **Grown and shrunk.** `half` is multiplied by his size. Cells grow with him, so counts stay. The gesture is in lengths of
  his own arm.
- **Cost.** A blow costs no more than now, after the blow-cost branch. Measured today: the cloth step about 830 µs. One
  mark touches at most 1 600 cells; what does not fit in `cloth.budget_hit_us` is drawn in the next frame, from the point
  outward, which is the unzipping anyway. State is always set at once. Ripple, unzipping and stain are in the shader.

---

## 11. Tests

Each is a file `tests/test_mark_*.gd`. Before any of them: the whole cloth, crash and wounded suites of today stay green
(test_cloth_*, test_crash_wounds, test_wounded, test_cloth_no_damage_change).

| Test | Team | It holds |
| --- | --- | --- |
| `mark_shapes` | CLOTH | Pure. For each pair of the twelve forms at k 0.3 and 0.8 the outlines, laid over each other at the best of 8 turns, share less than 60 % of their area, or differ in number of openings. The heavy one is at least 1.6 times as long or as large. |
| `mark_ten_metres` | CLOTH | Each heavy mark is at least 0.12 m wide or a line of 2 cells by 0.25 m. |
| `mark_numbers` | FLESH | **The great one.** Every school in every form, before and after: damage, mana, push, severing, voxels lost, the same numbers as a table recorded on today's code. |
| `mark_school` | FLESH | The school that reaches `hit_taken` is the school that was cast, for all 28. |
| `mark_blood` | CLOTH | No EDGE on robe cells. On linen only within 1.5 cells of a removed voxel. Blood is less than 25 % of the opening. |
| `mark_cover` | CLOTH | No removed voxel under whole cloth; at least 2 cells of linen round the wound on 80 % of its rim. |
| `mark_same` | CLOTH | Host, guest and replay: the same `state_hash` after the same 12 blows, with the global seed changed between them. |
| `mark_gesture` | FLESH | Never the wand hand; over within 1.2 s; ends in the same tick as any act; speed, draw time and Ward time unchanged. |
| `mark_decent` | CLOTH | After 60 random blows: linen over all of torso and legs where no voxel is missing. |
| `mark_face` | CLOTH | Eyes, nose and beard are there after every blow that leaves the head on. |
| `mark_robes` | CLOTH | All robes and colours: light and dark of each edge at least 0.25 apart from the robe or from each other. |
| `mark_sizes` | both | At size 0.5 and 2.0 the mark is in the same place and the same share of him. |
| `mark_falls` | both | Every loose piece and bit rests on something within 3 s; none hangs still in the air for 1 s; caps hold after 100 blows. |
| `mark_cost` | both | Median and worst of 40 blows not above the numbers recorded on the joined blow-cost branch. |

**The eye, which decides:** `tests/film_blows.gd` near and from ten metres, by day and in the library's dark, on a teal, a
black and a white robe. Pictures without names go to someone who has not seen this chapter; he writes what hit the man.
Ten of twelve right near, eight of twelve from ten metres, or the form goes back.

---

## 12. Order, by what it is worth to the one who plays

Each step is whole in itself and can be joined alone.

| | Step | Team |
| --- | --- | --- |
| 0 | `BlowMark` with its pure tests; record today's numbers for `mark_numbers`. | CLOTH; FLESH |
| 1 | **Blood down to a rim; the true school.** The red shoulder and the false flames are gone: the greatest gain for the least work. | CLOTH; FLESH |
| 2 | **Cut, pierce, blunt, spray** in their own shapes; no overlay on whole cloth; blades out after 0.7 s; pale drawers. | both |
| 3 | Burn and arc; small flames on the edge. | both |
| 4 | Wall, wood, glass: the streak, speed that matters, real splinters. | both |
| 5 | The moment: ripple, unzipping, shreds, sounds of matter. | both |
| 6 | The man: gestures; the hat's holes; tongues that hang. | FLESH; CLOTH |
| 7 | Frost plates, acid, water that clings; then the rest of the 28. | both |
| 8 | The diary: ageing, washing, rags; belt, patch, short hem. | CLOTH |

If time runs out after step 4, blade, stone, gravel, fire, lightning, wall and glass read as they should. Ice and acid
need step 7: if those two are wanted sooner, take them out of step 7 and do them after step 4, before the moment.

---

## 13. What this chapter does not know

- The pictures of the aim are painted onto the real man in the engine. Nobody has measured what the second texel and the
  ripple cost on a weak machine: measure at step 0, before building on them.
- **The man cut off at the knees is not ready to be shown.** Tried with the real cut of today (`ClothLayer.sweep`): the
  legs come out as loose tufts of linen with red between them, and the cut ring of the skirt stands round his boots like a
  second pair. The drawers need a closed surface of their own, and the fallen ring must lie flat. That is step 8, CLOTH.
- Water that clings by narrowing the skirt is an idea and has not been painted or tried.
- Whether the gestures are funny is known only when they are seen. Build cut, fire and wall first and look at them.
- Some pairs of two schools may lean on a blade that stays in him. `chip.lodge_show_s` must not be switched on for them
  before the pair suites have been run.
