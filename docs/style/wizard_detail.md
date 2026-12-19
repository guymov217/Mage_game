# The wizard, in detail: art direction for the detail pass

Guy: "the wizard's level of detail also needs to improve". This is the character art director's audit of the wizard as he
is today and the plan for the detail pass: what is missing, the principles the pass follows, each area's spec, the cell
size each area gets, the performance budget, and how the pass lands beside the breakable-clothes layer without a merge
fight. Source of truth above it: docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים", "הגוף והבגדים", "קריאוּת לפני יופי",
"אישיות"; docs/style/style_guide.html; CLAUDE.md (never blocky, never a gladiator, never hollow, no Harry Potter).

Concept board: `wizard_detail_concept.png` (delivered beside the lookbook shots; not in the repo). It shows, for each
identity, today's cells and a mock-up of this plan painted on the SAME cells (an orthographic projection of
data/wizard_body.json and data/fine_head_wizard_*.json, recoloured by the rules below), with paint-overs for the parts
that need new shape (hood, mantle, stole, satchel, pouches, holster, sash tails, hat charm and patches).

## 0. The decisions in one table

| Area | Today | The pass | Cell size | Cost |
| --- | --- | --- | --- | --- |
| Face | Features thresholded from smooth shapes; speckled skin; mouth reads as a ring; eyes small and flat | Features placed as pixel-art stamps per identity; 3-tone planes, no speckle; eyes with lid shadow, iris, pupil, catch-light; lip line; ears with an inner shade; age marks per identity | 0.92 cm (head RES 3, unchanged) | paint only: 0 cells |
| Hair, beard, brows | One tone with a diagonal stripe; beard a flat mass; braid a rod | Strands in 3 tones along the flow; tufts at the silhouette; moustache its own mass; braid plaited | 0.92 cm | ~+150 cells (tufts) |
| Hands | Smooth capsules in one flat colour; no knuckles, nails or rings; the hand comes out of a black hole (the sleeve's inside) | Knuckle and nail tones in vertex colour, a crease shade; rings by rank; a linen cuff at the wrist; the sleeve mouth lined, not black | mesh (not cells) | +~300 triangles a hand, 0 draw calls |
| Robe | One flat colour; a thin trim stripe; folds in shape but barely in value; no seams; no layers | Fold shade and cloth AO baked into the cells' shade; seams; a wide embroidered band with the house motif; lining at every opening; hem wear; per-identity layer (hood / mantle / stole) | 1.375 cm (body RES 2, unchanged) | paint: 0; layers: ~+900 to +1 400 cells |
| Sash | A band and a short capsule knot | A knot with two hanging tails, fringed ends, a two-tone weave | 1.375 cm | ~+250 cells |
| Accessories | none | Clasps, a pouch, a wand holster, a satchel (book or scroll) by identity | 1.375 cm; brass 2x2 to 3x3 cells | ~+600 to +900 cells |
| Hat | One felt tone with grain; a plain band | Felt mottling, a crease ring and a dent, bent tip kept; a band with a buckle (adept), a hanging seal charm (scholar), patches and stitches (master) | 0.92 cm (hat RES 3, unchanged) | ~+60 cells (charm), roles only |
| Boots | Soft rounded shapes, one tone and a sole | Ankle folds, laces or straps, a welt and heel, toe and heel scuffs | 1.375 cm | paint only |
| Materials | Wool (kind 8) and leather (kind 2) only | Wool, velvet, leather, brass, linen, felt: each its own value range and roughness, two new shader kinds | - | 2 shader branches |
| Per identity | Three colours and three heads | A silhouette marker and a colour accent each (section 4.9) | - | - |

Total: at most +10 % cells a wizard (section 6), 0 new draw calls, no new runtime system. Everything is drawing:
nothing adds, moves or removes a voxel, an organ, a bone or a collider.

## 1. Ground rules for this pass

1. **Drawing only, never hollow.** Every detail lives in what the cells already carry (their paint, their shade, their
   kind) or in new outer cells laid over the body voxel under them, as the robe's cells are. A cut through any of it
   opens onto cloth, then linen, skin, fat, flesh and bone (`sub` is worked on the naked wizard and does not change).
2. **Wizard, never gladiator.** No armour plates drawn as metal, no studded leather harness, no bare skin below the
   neck but the hands. Leather is a pouch and a strap, never a cuirass. Brass is a clasp, never a pauldron.
3. **Original, no Harry Potter.** No crests with animals, no four house colours (no red-and-gold, green-and-silver,
   blue-and-bronze, yellow-and-black pairs), no striped scarves or neckties, no round spectacles, no lightning marks, no
   chest-patch school crest, no black school robe with a coloured hood lining. Houses are the academy's five towers
   (DESIGN "האקדמיה כתפריט") and their marks are abstract geometric motifs drawn for the cell grid (section 5).
4. **Spells first.** The wizard is a muted, matte frame for saturated magic (style guide: robes C* < 25; magic the only
   saturated and the only emissive thing). No emission anywhere on him, no sparkle, no glitter; metal is small, rough
   and few. Detail is value and shape, low contrast at a distance: up close it rewards the eye, at 12 m it averages to
   the robe's colour.
5. **Reads at 12 m, rewards at 1 m.** At duel distance three things read: the silhouette (hat, the identity's marker),
   the robe's colour, the wand's glow. Up close (the bow, the kill cam, the character screen): the face, the hands,
   the bands, the materials.
6. **The robe's colour stays the per-wizard variant** (FineBody.variant, WizardLook.build_of). Everything painted on the
   robe is a function of the variant colour (fold shade, AO, seams, wear) or a fixed accent chosen to sit on every robe
   colour of the style guide (trim, lining, thread).
7. **Survives the clothes layer.** Details are per cell paint and shade, so tearing, burning, freezing and soaking keep
   working; every new paint slot has a clothes class (section 8). fine_body.gd's damage code is not touched.

## 2. Audit: the wizard today

Fresh shots (tests/ordan_look.gd, MODE=ident per identity: front, 3/4, side, back, face, face front, hands; MODE=far:
the three at 12 m) and the cell projections behind the concept board. Numbers from data/wizard_body.json and
data/fine_head_wizard_*.json.

What works and must be kept: the slender build and the long robe to the shins with wide bell sleeves (the silhouette is
a wizard's, not a gladiator's, from every side); the three hats are different shapes (straight cone, wide brim folded
over, tallest crooked); the smooth fine skin; the master's braid and ring; the muted colours; the wand glow.

| # | Area | Finding |
| --- | --- | --- |
| A1 | Face | Features are thresholds of smooth shapes, so each feature is an irregular cluster of cells: the adept's lips make a ring (an "O" mouth), eyes are dark slits at 2 m, the scholar's eyes are two dots under one heavy bar. |
| A2 | Face | Skin carries per-cell random tone (noise 0.95 to 1.03, plus the face's shades with their own noise): at 1 m it reads as blotchy dirt, not as skin. Planes (forehead, cheekbone, under-cheek, jaw side) are there but too faint and broken by the noise. |
| A3 | Face | No catch-light; the eye white is a flat grey with no lid shadow on it, so the eye has no depth; lower lid missing on the adept. |
| A4 | Face | Ears barely read (one tone, no inner shade); the nose has a ridge light but no nostril darks that read; the mouth corners are not marked. |
| A5 | Hair | One tone with a diagonal stripe; the adept's hair is a helmet with a hard edge; no tufts or loose strands at the silhouette; the scholar's side hair is a strip. |
| A6 | Beard | The scholar's beard is a flat grey mass; the master's moustache is not separate from the beard; the braid is a smooth rod with a faint stripe. |
| A7 | Age | Age reads only from hair colour: the scholar has one forehead line, the master three lines and two folds; no crow's feet, bags, age spots, thinning. |
| A8 | Hands | Capsules in one flat colour (StandardMaterial3D): no knuckles, no nails, no creases, no rings. Fingers read at 1 m but not as hands with character. |
| A9 | Sleeve mouth | The inside of a bell sleeve is the robe x 0.42 at shade 140: a black void round the wrist (the "hands" shots: the hand comes out of a hole). There is no lining colour at the mouth and no shirt cuff. |
| A10 | Robe | One flat colour: the folds are in the shape (7 to 9 round the skirt) but only +-13 % in value, and the light flattens them; no cloth AO under the sash, at the armpits, under the collar. |
| A11 | Robe | No construction: no seams, no layers (collar, mantle, hood, stole), no opening, no lining seen anywhere but inside the hem lip. |
| A12 | Trim | The front placket is 3 cells wide and the hem band 2.5 cells tall, one tone with a 1-in-4 "stitch" dot: too thin to carry anything, and the stitch dots read as noise. |
| A13 | Sash | A band and one short capsule: no knot, no tails, nothing that moves. |
| A14 | Accessories | None: no clasp, pouch, satchel, holster. Nothing says "scholar of an academy" but the hat. |
| A15 | Hat | One felt tone with grain noise; a plain band; the bend and droop are good shapes but have no crease shade; no buckle, charm, patch. |
| A16 | Boots | Rounded soft shapes, one tone, a dark sole: read as slippers or blobs; no folds, laces, welt, heel. |
| A17 | Materials | Everything is wool (kind 8) or leather (kind 2): the shirt, the trim, the sash and the robe are all the same matte material, so nothing separates but hue. |
| A18 | Identity | At 12 m the three differ by hat and robe hue only; behind, adept and master are alike but for the hat. |
| A19 | Value structure | The face is darker than the robe's trim in torch light (the trim is the brightest thing on him): the eye goes to the trim stripe, not the face. |
| A20 | Hat and face | In torch light the brim puts the whole face in shadow from the brow down (the face close-ups): the eyes, the one place a duellist looks, are the darkest part of the head. The plan lifts the face's lit planes (4.1), keeps brims at most the head's width plus a hand, tilts the hat back a few degrees on the head, and gives the skin a faint warm bounce under the brim (paint, not light). |

## 3. Principles (what good stylized voxel character art does)

These are principles, not anyone's designs.

1. **Big, medium, small.** Read order: silhouette, then two or three large value masses (robe, face and hands, hat),
   then medium forms (layers, sash, satchel), then small detail (motif, laces, nails). Small detail never breaks a large
   mass: it stays within about +-10 % of the mass's value at 12 m.
2. **Place the cells, don't threshold them.** Features (eyes, brows, mouth, nostrils, buttons, motif) are authored as
   small stamps on the cell grid, cell by cell, the way pixel art is drawn, and positioned on the shape; a feature that
   is the side effect of a threshold is a random cluster. Generators keep shapes as SDFs but paint features as stamps.
3. **Ramps, not noise.** Each material gets a 3 to 4 step value ramp (shadow, mid, light, an accent) and is painted in
   planes. Per-cell random tone is for felt, wool and stone grain only, and small (<= 3 %); never on skin.
4. **Bake the light the engine does not give.** Cloth AO in folds, under the sash, at the armpits and inside openings;
   a fold's ridge lit and its valley in shade. It costs nothing at run time (the shade int every cell already carries)
   and survives every light setup.
5. **Value hierarchy points at the face and the hands.** The face and the wand hand are the highest local contrast on
   him; trim and bands are mid-value on the robe, never the brightest thing.
6. **Materials separate by value and roughness before hue.** Wool matte and mid, velvet dark with a lit rim, leather
   darker and a little glossy, linen light and soft, brass small and rough-bright, felt mottled.
7. **Detail density follows attention.** Front over back, top over bottom, face and hands over everything; the back of
   the skirt gets folds and wear, not embroidery.
8. **Asymmetry gives life.** One pouch, a satchel on one side, one bent hat tip, a ring on one hand, a tuft out of
   place. Symmetry only where the garment is symmetric.
9. **Every identity is one strong idea** (a silhouette marker plus one accent), not a pile of props.
10. **Detail tells the story of use.** Wear at the hem and cuffs, a patched hat, ink on the scholar's fingers, a scuffed
    toe: the master is old and travelled, the adept new and neat.

## 4. The spec, area by area

Each item says where it lives (generator, data, game) so it is built once and survives damage.

### 4.1 Face (tools/gen_wizard_head.py `colours`)

- **Skin.** Drop the per-cell noise on skin. Paint in planes with a 4-step ramp from the identity's skin: forehead
  x1.05, cheekbone top x1.08 (lit), mid x1.0, under the cheekbone x0.84 to x0.9 (deeper with age), jaw side x0.88,
  under the chin x0.86, nose ridge x1.12 and tip x1.12, nose sides x0.86, under the nose x0.74, under the lower lip x0.8.
- **Eyes** (stamps, per identity, mirrored): the white warm grey (0.86, 0.84, 0.80) with its top row in the lid's
  shadow (x0.72); iris 2 cells wide, 3 tall in the identity's iris colour; a 1-cell pupil; a 1-cell catch-light on the
  upper outer side of the iris (the same side on both eyes, toward the key light); the upper lid a dark 1-cell line
  with lashes running one cell past the outer corner; a lid crease 1 cell above it (x0.72); a lower lid lit rim (x0.92).
  The eye opening keeps its shape (sockets stay in the SDF).
- **Brows** by identity: adept thin, straight, dark; scholar thick and straight with grey hairs; master heavy, tufted,
  rising at the outer end with 2 to 3 stray cells upward (shape: +1 cell tufts in the SDF).
- **Mouth:** a 1-cell dark lip line (lip colour x0.38) the width of the mouth; the upper lip darker (x0.82), the lower
  lip lighter (x1.0) with its shade under it; a 1-cell shade at each corner. Never a ring. Lip colour per identity
  (adept rosy, scholar muted, master dark).
- **Nose:** nostril darks 1 x 1 each side of the tip (x0.38); the wings shaded; the master's hook lit at the bend.
- **Ears:** the inner ear a cell darker (x0.72), the rim lit; the ear set clearly forward of the hairline.
- **Age marks:** adept none (a faint warm cheek, no lines). Scholar: one forehead line, a nasolabial fold, crow's
  feet 2 lines of 2 cells, under-eye bags (x0.78). Master: three forehead lines shortening upward, deep nasolabial
  folds, crow's feet 3 lines, bags, hollow cheeks, 3 to 4 age spots (x0.78) on the scalp.
- **Expression at rest:** a slight set to the brows (focus), mouth closed. The bow and the cast can later swap a
  brow/mouth stamp (a second set of paint, same cells): out of scope here, but the stamps are built so it can.

### 4.2 Hair, beard, brows (gen_wizard_head.py `colours` and the SDFs)

- Strands in 3 tones (x0.82, x1.0, x1.15) along the hair's flow, as runs 2 to 4 cells long with a per-column offset (not
  a diagonal stripe, which reads as a pattern).
- Tufts: 1 to 2 cell bumps at the silhouette edge (hairline, temples, the beard's edge, brows' outer ends), placed by a
  seeded hash so they are the same every build. Shape, so they also read in the hat's shadow.
- Adept: a part line, the knot at the nape tied with a 1-cell leather tie. Scholar: grey streaks in runs, greyest at
  the chin; side hair with a tuft over the ear. Master: a moustache in its own tone (x0.9) apart from the beard; the
  braid plaited (alternating left/right chevrons of 2 cells); the copper ring lit on one side.

### 4.3 Hands (scripts/ordan/wizard_look.gd `put_hands`, the build's "hands")

Hands stay a drawn mesh over the forearm's fine cells (a finger at 1.375 cm cells is a mitten; the cells under it stay
his flesh and bone, a cut hand is the cells', as today).

- One mesh, vertex colours (`vertex_color_use_as_albedo`), so still one draw call a hand: knuckles a step lighter on
  the back of the hand (small spheres at each finger's base, radius 0.6 of the finger), the finger joints with a crease
  shade ring, nails a lighter and pinker cap on the last 35 % of each fingertip's top, the palm a step lighter than the
  back.
- Rings by rank, as small tori in the same mesh in a brass or copper vertex colour: adept none; scholar one signet
  ring (left ring finger); master two (wand hand index, left middle). Their roughness is the hand's: no sparkle.
- The scholar's wand-hand fingertips with an ink stain (the first two fingers' tips a dark blue-black): a story detail.
- Skin tone of the hands matches the face's mid tone exactly (today the hands are lighter than the face in torch light).
- At the wrist, a **linen cuff** (shirt) 2 cells deep inside the sleeve mouth (section 4.4), so the hand comes out of
  cloth, never out of a hole.

### 4.4 Robe (tools/gen_wizard_body.py `robe_parts`, `part_cells`)

Wool, kind 8, the variant colour. Detail is in the shade int each cell carries (0..255, 200 = as lit) and in paint.

- **Fold shade baked.** Along the existing fold field: ridge x1.07, valley down to x0.80, the valley scaled by how far
  down the skirt it is (full by mid-skirt). Do not quantize to the 6 SHADE_TONES (they were chosen to dodge banding
  that the smooth skin no longer has): store the shade as computed.
- **Hanging folds and gathers.** Short gather creases under the sash (1 cell wide, 6 to 10 cells long, seeded), the
  sleeve's stacked rings at the elbow (2 to 3 darker rings), the drape lines from the shoulders.
- **Cloth AO.** Under the sash (2 rows x0.78), under the collar (x0.85), the armpits and the inner sides of the trunk
  behind the hanging sleeves (x0.86), inside the bells (graded from x0.85 at the lip to x0.6 deep), inside the hem.
- **Seams.** A 1-cell darker line (x0.7) down each side of the skirt, over the shoulders, round the armholes and down
  the back's middle; on the front, the seam is the band's edge.
- **Layers by identity** (new outer shapes in the SDF, on the torso's lattice so they move with the trunk):
  adept: a hood lying folded on the back (its opening's lining showing); scholar: a short shoulder mantle (capelet)
  ending above the elbows, velvet, its edge banded; master: a stole (two long bands from behind the neck down the
  front to mid-thigh, y >= 0.8 m so they stay on the trunk), velvet, embroidered full length.
- **Lining at every opening.** A per-identity lining colour (a muted accent that sits on every style-guide robe, C*
  under 25) at the sleeve mouths (the turned-back 3 to 4 cells inside the bell, lit, not black), the hem lip, the hood's
  opening, the master's robe opening. The deep inside of a bell graded darker from that lining, never the robe x 0.42
  at once (A9).
- **The master's robe opens below the sash** onto a linen under-robe (an inverted V narrowing to the sash), banded
  both sides. Adept and scholar stay closed.
- **Hem wear:** the bottom 2 rows dusted toward a floor grey by a wear amount (adept 0.15, scholar 0.3, master 0.55);
  frayed dark cells on the very edge by a seeded hash; the master's hem a little ragged in shape (1-cell notches).
- **Collar:** the rolled collar keeps its shape, gets a lit top and a shaded underside; the linen V at the neck gets a
  1-cell edge and its own fold.

### 4.5 Trim and embroidery (gen_wizard_body.py paint; motifs in section 5)

- Bands are wider so a motif can live in them: the front placket 5 cells (6.9 cm), the hem band 5 rows (motif) plus
  rules by rank (7 to 9 rows, 9.6 to 12.4 cm), the cuff band 4 rows, the mantle and stole edges 5 rows.
- Thread colours are the trim's own value steps: dark thread trim x0.62, light thread trim x1.18. Never a new hue,
  never brighter than the face's lit planes. A motif element is at least 2 cells (no lone cells: they read as noise).
- The motif repeats along the band's arc length (not world x), aligned to the front centre, mirrored at the back seam.
- Back of the skirt: rules only, no motif (density follows attention).

### 4.6 Sash, clasps, pouches, satchel, holster (gen_wizard_body.py shapes, torso lattice)

- **Sash:** a two-tone weave (alternating cells x0.9 / x1.1), a knot at the front left, two tails hanging to mid-thigh
  (y >= 0.8 m), fringed (alternating 1-cell notches) and their ends a step lighter. Tails are loose cloth (no flesh
  under them; the clothes layer's "sash tail" region).
- **Clasps:** brass (kind 4) 2 x 2 to 3 x 3 cells at the collar; the master's two linked by a 1-cell chain across the
  chest; the scholar's mantle closed by one round clasp.
- **Pouch:** leather (kind 2), 6 x 6 cells, on the sash at the left hip, a flap with a lighter edge and a stitched rim
  (1-cell dashes, x1.3).
- **Wand holster:** a narrow leather sheath on the sash at the right hip, angled forward, empty while the wand is in
  his hand; a brass tip.
- **Satchel:** on a leather strap from the right shoulder to the left hip. Scholar: a book satchel (a flat box,
  10 x 12 cells, a buckled flap and two ribbon bookmarks, muted ochre, out of its top); master: a scroll case (a
  cylinder 4 cells round, 16 long, brass caps) hanging behind the left hip; adept: none (the pouch only).

### 4.7 Hat (tools/gen_wizard_head.py `hat`, scripts/ordan/wizard_hat.gd)

- **Felt:** mottled in 2 tones in patches 2 to 4 cells across (not per-cell grain), the crown's top a step lighter.
- **Crease and dent:** a crease ring where the cone bends (x0.8, 1 cell) and a dent on one side of the crown (a lit
  edge above a shaded hollow); the bent tip kept.
- **Band** per identity: adept a leather band with a brass buckle (3 x 3 cells, kind 4) at the side; scholar a cloth
  band with a hanging seal charm (a 2-cell cord and a 3 x 3 cell disc, brass); master a woven band and on the cone two
  patches (a different felt tone, 5 x 6 and 4 x 4 cells, with 1-cell stitch dashes round them).
- **Under the brim:** the shade there kept (today's 0.7) and the inside band a lining tone.
- New hat roles beside 0 felt, 1 band, 2 brim edge: 3 patch, 4 stitch, 5 brass, 6 felt light. WizardHat colours each
  role from the identity; the brass role draws with kind 4.

### 4.8 Boots (gen_wizard_body.py paint on the shins)

- Ankle folds: 2 dark rings on the shaft (x0.62, x0.7). A turned-down top 2 cells a step lighter.
- Fastening by identity: adept laces up the front (1-cell alternating cells), scholar two straps with brass buckles,
  master wrapped with a cloth binding over the shaft.
- The sole a welt (a lighter 1-cell band) and a separate heel block; toe and heel scuffed lighter (x1.18).

### 4.9 Materials by palette kind

| Material | Where | Kind | Value range (of its colour) | Look |
| --- | --- | --- | --- | --- |
| Wool | robe, hood, hem, sash | 8 (as today) | x0.6 to x1.08 | matte, tufts +-7 % (the shader's fur branch) |
| Velvet | mantle, stole, the master's hat band | **14 (new)** | x0.5 core, x1.15 rim | a lit rim at grazing angles (fresnel x0.25), darker facing; matte |
| Felt | hat | 8 (in the hat's MultiMesh) | x0.8 to x1.05 | mottled patches |
| Leather | boots, pouch, holster, satchel, straps, ties | 2 (as today) | x0.6 to x1.3 | a little gloss, stitches as paint |
| Brass, copper | clasps, buckles, charm, rings, caps, the beard ring | 4 (as today, with its patina) | x0.7 to x1.35 | rough metal; at most ~30 cells a wizard; no emission |
| Linen | shirt V, cuffs, under-robe, linen layer under torn cloth | **15 (new)** | x0.85 to x1.05 | soft, a faint weave, light value |
| Embroidery thread | bands | the band's kind | trim x0.62 / x1.18 | value only |

The two new kinds are branches in voxel_body.gdshader's fragment (its kind clamp goes 13 -> 15). Note: FineBody._layout
draws kind 1 (cloth) as 0 (skin) for fine cells, which is why the robe is kind 8; linen gets its own kind instead of
reviving 1.

### 4.10 Identities: one silhouette marker and one accent each

| Identity | Silhouette marker (reads at 12 m) | Accent (small, C* < 35) | House default | Rank |
| --- | --- | --- | --- | --- |
| The adept (slate) | straight tall cone; a hood folded on his back (reads from behind and the side); lean, neat | brass buckle on the hat; ochre-grey lining | Elements ("ember steps") | 1: placket and hem bands, no rules |
| The scholar (brown) | wide drooping brim; a shoulder mantle (broad, round shoulders); a book satchel at the hip | muted ochre bookmarks; dark green-grey lining | Mind ("lozenge and seed") | 2: bands with rules; mantle edge |
| The master (green) | tallest crooked hat; the long braid; the stole's two vertical bands; open robe | copper (ring, clasps, trim) on the stole; rust-brown lining | Life and death ("root and leaf") | 3: bands with rules and dots; full-length stole |

The house is a cosmetic choice (the character editor's archetypes, DESIGN "אישיות"); these are the identities'
defaults. Rank is shown by band count and width, never by colour or shine.

**With the wizard maker (docs/style/title_and_maker.md 4):** the three identities are now presets of the maker's catalogue
(data/wizard_options.json: apprentice, scholar, old master), not fixed characters. The house (embroidery) is the
player's choice; rank stays on band count only. Rings (4.3) become a choice (0-2), not a rank mark. The heads move to
the head-template form (title_and_maker.md 4.4: FineHead recolours skin, hair, beard, brows and iris at run time from the
look's swatches, `FineHead.retint`). The generator's paint-class table gains the boot fastening and the option slots; an
`opt` per-cell array sits beside `cl` and `acc` (the cell-mask options: hood, mantle, stole, accessories) once the
generator grows them.

## 5. Academy motifs (original; one per tower)

Drawn for the fine cell grid, 5 rows tall, repeating along the band. `.` the band, `x` dark thread, `o` light thread.
Rank adds a rule above and below (rank 2) and a dotted row inside each rule (rank 3).

```
Elements: "ember steps"   Forces: "crossed cords"   Mind: "lozenge and seed"   Life and death: "root and leaf"   Meta: "folded square"
........                  x...x.                    ...xx...                   ..oo....                          xxx...
.....xx.                  .x.x.o                    .xx..xx.                   ...oo...                          x.x.o.
....xx..                  ..x...                    x..oo..x                   xxxxxxxx                          xxx...
..xxx...                  .x.x.o                    .xx..xx.                   ....xx..                          ...xxx
xxx.....                  x...x.                    ...xx...                   ...x..x.                          ...x.x
```
They are abstract and geometric on purpose (no animals, no letters, no school glyphs: the glyphs belong to the spells
and must stay unique to them). Each is a repeating band pattern, never one of the school symbols (DESIGN "האסכולות":
M, wave, square, spiral, triangle, Z, open hand, arc, horseshoe, eye, crescent, star, heart, drop, infinity,
hourglass) drawn on its own; a first version had an eye-like lens (Mind) and horseshoe arcs (Forces) and was changed
for that reason.

## 6. Voxel scale and performance budget

### 6.1 Cell size per area

| Area | Cell | Decision and why |
| --- | --- | --- |
| Body and robe | 1.375 cm (RES 2) | Keep. A RES 3 body is 2.25x the surface cells (26-30 k -> 60-66 k a wizard), the data 3 -> ~7 MB, and the C++ core's layouts are built for it; the detail asked for is value and medium shape, which RES 2 carries once bands are >= 5 cells and features are stamps. |
| Head (face, hair, beard) | 0.92 cm (RES 3) | Keep for this pass: an eye is 5 x 3 cells, an iris 2 x 3, which is what the stamps need. Option, decided by the bow close-up: RES 4 (0.69 cm) for the head only (FineHead reads `res` from the file), about +2 k cells a wizard, the hat's res stays 3. Not before the stamps are done (A1 to A4 are paint problems, not resolution problems). |
| Hat | 0.92 cm (RES 3) | Keep. Already 4.4 to 5.5 k cells (more than the head); detail through roles and shade. |
| Hands | mesh | Keep a mesh: knuckles, nails, rings in the mesh; the cells under it are the flesh and bone. |
| Trim, motif | 1.375 cm | Bands 5 to 9 rows; motif elements >= 2 cells. |
| Clasps, buckles, rings | 2 x 2 to 3 x 3 cells (hat: 0.92 cm cells) | The smallest metal that reads; never one cell (a lone bright cell flickers). |
| Accessories | 1.375 cm on the torso's lattice | Satchel, pouch, holster, sash tails, hood, mantle, stole: outer cells over the body voxels under them, as the robe's. |

### 6.2 Budget (a wizard; two in a duel)

| What | Today | Budget after the pass | How it is held |
| --- | --- | --- | --- |
| Body cells | adept 26 018, scholar 28 789, master 29 528 | <= +10 % each (adept 28.6 k, scholar 31.7 k, master 32.5 k) | test_ordan_wizard_look counts cells per build against data/tuning.json `look.detail_cells_max_k` |
| Head cells | 2 516 / 2 674 / 3 030 | <= +8 % (tufts) | the same test |
| Hat cells | 4 382 / 5 528 / 5 398 | <= +5 % (the charm) | the same test |
| Draw calls | 9 part MultiMeshes + head + hat + 2 hands + wand | +0 | accessories in their part's MultiMesh; rings in the hand mesh |
| Hand mesh | capsules (wizard.hand_sides) | <= +300 triangles a hand | knuckles and rings at the same sides |
| Shader | kinds 0..13 | +2 kind branches | measured: the look probe's frame time A/B, <= +2 % |
| Data | wizard_body.json 3.07 MB | <= 3.5 MB | |
| Spawn | FineBody layout build | <= +10 % | test_ordan_wizard timing (re-run once on the loaded machine) |
| Low graphics | the same look, cheaper | kinds 14/15 fall back to 8 and 1->linen tone when FineSmooth is off | no second art set |

Paint and shade detail (most of this pass) costs nothing at run time: every cell already carries an int of shade and a
palette index.

## 7. Readability gates (asserted in tests, not hoped)

- **12 m:** in the far shot (tests/ordan_look.gd MODE=far, a 60 degree field of view at 12 m), the robe's mean colour
  per identity stays within DeltaE2000 5 of the plain variant colour; the three identities' silhouettes differ (hat
  height and the marker); no robe cell's chroma over C* 25, no accent over C* 35.
- **Spells first:** no emissive cell on a wizard; the brightest robe band stays at least 15 % darker in luminance than
  the lit face plane and far under any spell trail's colour (style guide palette).
- **Not noisy:** at 12 m the robe's luminance standard deviation inside his silhouette rises by at most 20 % over
  today's (folds yes, glitter no).
- **Up close:** the face close-up shows an iris, a pupil and a catch-light on both eyes, a closed mouth line, both
  ears; the hands show knuckles and nails.

## 8. Data model and the merge with the breakable clothes (body/clothes)

The clothes layer (docs/tech/clothes.md on its branch) classifies each robe cell by its paint into a cloth class and a
region (`cl`, bits 0..24), keeps cloth state in a shader texture, draws linen under a hole from `sub`, and cuts loose
cloth off as pieces. This pass is built so that all of that keeps working with no change to its runtime:

- **CELL stays 9** and every detail is in cells' paint, shade and kind; no per-cell runtime state is added.
- **Palette slots are append-only.** P_SKIN..P_INSIDE (1..9) keep their numbers and meanings. New slots from 10:
  P_LINING_ACC (the identity's lining at openings), P_THREAD_D, P_THREAD_L (embroidery), P_VELVET, P_LINEN (cuffs,
  under-robe), P_LEATHER (pouch, holster, satchel, straps), P_BRASS, P_HOOD_IN, P_SASH_TAIL.
- **One table maps paint to the clothes class,** next to the palette in gen_wizard_body.py:

  | Paint | Clothes class | Notes |
  | --- | --- | --- |
  | robe, lining, inside, lining accent, velvet, hood inside | 1 tight / 2 loose (by gap, as today) | |
  | trim, thread dark, thread light | 4 trim | a torn band shows the lining, then linen |
  | sash, sash tail | 5 sash | tails are a loose region |
  | linen | 1 tight | its linen colour under it too |
  | boot, sole, leather | 3 leather | slow to burn, scuffs |
  | brass | 6 hard (new) | does not tear or burn; falls as a piece with the cloth it was on |

  `cloth_bits` reads this table instead of naming P_ constants, so a new slot is one row. The 4-bit region field has
  one value left, so the accessories get their own field: bits 25..29 `acc` (0 none, 1 hood, 2 mantle, 3 stole L,
  4 stole R, 5 satchel, 6 strap, 7 pouch, 8 holster, 9 sash tail L, 10 sash tail R, 11 clasp, 12 charm). Bits 0..24
  are unchanged.
- **Hat roles** (4.7) are new role numbers in the hat's cells; the clothes layer's hat regions (crown, brim, tip, band)
  are unchanged and the new roles fall in them by position.
- **WizardLook.build_of** recolours slots 1..3 and 9 per robe variant as today, plus the derived slots (thread from the
  trim, lining accent per identity). The robe colour stays the variant.
- **fine_body.gd is not touched.** The new kinds 14/15 pass through `_layout` and `_custom` as any palette kind does.
- **Order:** body/clothes lands first; this pass rebases on it (the generator's palette, `part_cells` paint section and
  `cloth_bits` are the only shared code) and regenerates the data. If this pass lands first, the clothes branch takes the
  paint-class table as its classifier.

Files this pass will touch (and nothing else): tools/gen_wizard_body.py, tools/gen_wizard_head.py,
data/wizard_identities.json, data/wizard_body.json and data/fine_head_wizard_*.json (regenerated),
scripts/ordan/wizard_look.gd, scripts/ordan/wizard_hat.gd, shaders/voxel_body.gdshader (the two kind branches only),
data/tuning.json (look.* keys), tests/test_ordan_wizard_look.gd, tests/ordan_look.gd (the far shot, already in), and
this doc.

## 9. Steps

Each step ends with the body suites green (test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off,
test_bleed_out, test_ordan_wizard*, the physics gate) and fresh lookbook and 12 m shots for Guy.

1. **Face and hair stamps** (4.1, 4.2): paint only, no cells. The biggest win per hour.
2. **Robe value pass** (4.4 fold shade, AO, seams, lining at openings, hem wear; 4.8 boots): paint and shade only.
3. **Bands and motifs** (4.5, section 5): widen the placket and hem band, the motif stamps, the paint-class table.
4. **Hands** (4.3): vertex colours, knuckles, nails, rings, the linen cuff.
5. **Materials** (4.9): kinds 14 and 15 in the shader, the slots that use them.
6. **Layers and accessories** (4.4 layers, 4.6): hood, mantle, stole, sash tails, clasps, pouch, holster, satchel;
   the `acc` field.
7. **Hat** (4.7): felt patches, crease, dent, band trinkets, patches.
8. **Gates** (section 7) and the budget test; RES 4 head only if the bow close-up asks for it.

## 10. Tests to add (tests/test_ordan_wizard_look.gd)

- Each build's cell counts within `look.detail_cells_max_k` of the counts above.
- Every palette slot has a clothes class (the table), and every cell's paint is a known slot.
- No palette entry is emissive; robe slots under C* 25, accents under C* 35.
- The face has iris, pupil and catch-light cells on both eyes; no skin cell darker than the lip line but nostrils,
  lid line and pupil (no ring mouth).
- A cut through the band, the stole and the satchel opens onto lining or linen, then skin, fat, flesh, bone (the
  existing cut test, on the new cells).
- Determinism: the same build, the same cells (the seeded tufts and fray).
