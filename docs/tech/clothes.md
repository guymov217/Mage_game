# Clothes as their own breakable layer: technical plan

Guy's order: "the clothes can be cut and destroyed in general, not only the player's body". The source of truth is
docs/DESIGN.md "הגוף והבגדים" (the rules, the table by damage type, fire, water, ice, flaps, debris, rune robes,
gameplay vs look, network, performance), "קריאוּת לפני יופי" and the holes subsection "### בגדים". This file says how
to build it on the code as it is on phase3/foundations. Every number named here is a tuning key (`cloth.*`, doc
"הגוף והבגדים", impl: true unless the doc sets it: 6 flaps per wizard, 16 pieces per wizard, 48 per arena).

## 1. What is there today (read before touching anything)

| What | Where | What it means for clothes |
| --- | --- | --- |
| The robe's cells | tools/gen_wizard_body.py `part_cells` -> data/wizard_body.json | Only the OUTER shell of the robed body is drawn: `skin = occ & out_n`. Each cell is 9 ints (ix, iy, iz, cx, cy, cz, shade, ao, paint); `cx..cz` is the body voxel it lies over (the outermost voxel under it, by the naked map `k`). Paint is a palette index: 1 skin, 2 robe, 3 lining, 4 trim, 5 sash, 6 shirt (only at the neck V), 7 boot, 8 sole, 9 sleeve inside. Kinds: 8 cloth (wool, matte), 2 leather. ~26 000 cells a wizard (torso 5 441, each forearm 1 737, each shin ~4 100). |
| Loose cloth | same, `shell_max` | The bell sleeves (forearm, `SLEEVE_SHELL_MAX` 0.03) and the whole skirt over the legs (`LEG_SHELL_MAX` 0) have no collider shell. The skirt is a FILLED cone (only its hem lip is hollow), so nothing of the legs is drawn inside it above the lip; the same for the bell above its mouth. |
| What is under a cell | FineBody `sub` / `code` | Each voxel's eight half cells: 1 skin, 2 fat, 3 the voxel's own (flesh, organ, bone), worked out on the NAKED wizard. A wound draws an `_open` voxel's eight cells in the wound MultiMesh (`_expose`, `_write_wound`). |
| Drawing | FineBody.build / shown / colored / statuses / swell / guests / dangle_on / lay, and the C++ core (Greedy.core(): fine_show, fine_colored, fine_swell, fine_taken, lay_band) | The core writes transforms and colours of fine cells from the voxels (`p.alive`, `p.colors`, `p.glowing`). Its source is not in this repo (native/bin only). Anything cloth writes into the MultiMesh directly is overwritten by the next core write (a bruise's swell re-shows a hidden cell, `fine_colored` repaints it, `lay_band` re-lays a dangling limb every frame). |
| Smooth skin | FineSmooth.skin | A per-layout material copy with a data texture (`smooth_tex`, read in vertex() by INSTANCE_ID). Precedent for a per-instance data texture. |
| Inside faces | voxel_body.gdshader `inner_flesh`, `inward` | Once a part is wounded, every cell face that looks into the body is drawn as red flesh. Seen through a hole in the robe that would read as a wound: must change for cloth. |
| Blows | Fighter.apply_hit (fighter.gd:9631) | The one choke point: SpellHits.apply, Combat (missiles, P3-2), Throwables, the fall (`_land_hard`, fighter.gd:3617). Edge: wounds when `J*eff > 3*big_c` (else nothing is removed); `align < 0.35` is a glance (`res.slid`). Point: wounds when `J*eff > 2.5`. Blunt removes only on crush/blast. Armour (`_armor_near`, `_knock_plate`, `plate_wear`) takes the blow first where plates are. Ends with `hit_taken.emit(self, res)`. |
| Fire | Fire.add_spot / Fire.tick (run by Matter every step) | Spots on a part's voxels; marks `p.colors` (ember, char), removes voxels at heat 1.2. The robe looks charred only because its cells take the voxel's mark. Uses the global randf (not seeded per event). |
| Element state | Matter (per part: wet, heat, cold, charge; `douse_part` at `matter.douse_wet`) | A single number per part, no place on it. |
| Hat | WizardHat (its own MultiMesh, res 3 on the head, cells with role 0 felt, 1 band, 2 brim edge) | Owned only by WizardHat: no core writes into it. Flies off as a RigidBody on a hard blow (cosmetic plates "hat_wizard_*"). |
| Debris | Chunk (flesh lumps, can be drawn from a fine-cell buffer: FineBody.put_cell's 20 floats), Breakable.Piece (CAP 220 / CAP_LOW 70, frozen after rest) | ClothPiece reuses Chunk's cell buffer format; cloth is NOT counted in Breakable.CAP. |
| Flesh flaps | Fighter._check_flaps, Chunk.flap_of / flap_joint | A Jolt joint per flap: too heavy for cloth (6 per wizard). Cloth flaps get their own cheap hinge (below). |
| Rune robes | not in the code | No ward plates exist yet; they are planned here as Wrecksmith armour plates. |

## 2. The model: a cloth layer that never touches the body

Nothing below adds, removes or moves a body voxel, an organ, a bone or a collider. Cloth state lives beside the
body, per drawn cell, and is applied in the shader so no core write can undo it.

### 2.1 Static cloth data (generator, once per build)

tools/gen_wizard_body.py writes one more array per part, `"cl"`: one int per cell, in cell order (CELL stays 9: the
core reads cells with stride 9). Bits:

| bits | field | values |
| --- | --- | --- |
| 0..2 | class | 0 not cloth (skin: hands, neck, face), 1 tight robe, 2 loose robe, 3 boot (leather), 4 trim/collar, 5 sash |
| 3..6 | region | 0 none, 1 bell R, 2 bell L, 3 skirt R share, 4 skirt L share, 5 skirt top (torso), 6 hem lip, 7 sash tail, 8 collar, 9 chest/back, 10 shoulder, 11 upper arm, 12 boot shaft, 13 boot foot |
| 7..11 | bin | the cell's angle round its region's hang axis, 32 bins (the generator's `ang` for the skirt; round the forearm's line for a bell) |
| 12..19 | t | the hang coordinate 0..255: skirt `rob["t"]` (waist 0, hem 1), bell `sb` (elbow 0, mouth 1), sash tail along its knot |
| 20..24 | gap | how far the cell is off the naked body, in fine cells (0..31): the generator's `dn` |

Hat cells (tools/gen_wizard_head.py `hat`) get the same int as a 7th number: region crown / brim / tip / band, bin
round the cone, t from the crown up (tip) or from the head out (brim).

Per layout (FineBody._layout, shared by every wizard of the build) the cloth module builds once, lazily on the first
cloth event of that build-part: cell centres in drawn part-local space (the layout's `xf` origins), a coarse bucket
grid over them (4 fine cells a bucket), and for each loose region its cells sorted by (bin, t) with the start of each
bin (so "everything below t in bins a..b" is a contiguous slice, never a flood fill).

### 2.2 Dynamic state (per wizard, per part, made on first damage)

`ClothSurface` (scripts/body/cloth_surface.gd, RefCounted), one per damaged part and one for the hat:

- `wear: PackedByteArray` (per cell): the cloth's "hp". Light hits add to it; a cell tears at `cloth.wear_tear`.
- `st: Image` RGBA8, two texels per cell (width 512 = 256 cells a row), uploaded as `cloth_tex`:
  - texel 0, static (filled once from `cl`): class, region, t, and "over a plate" (rune robes).
  - texel 1, dynamic: R flags (bit0 gone, bit1 torn edge, bit2 burning edge, bit3 frozen stiff, bit4 in a flap,
    bit5 linen shown under it; bit1 on a linen cell: it frames a wound and is soaked with blood;
    bit7 beside a wound of the trunk: the robe's inside is wet with blood), G char 0..255, B wet 0..255, A frost 0..255.
- `lin`: the linen under-layer (2.4), `flaps` (2.6), `fronts` (fire, 2.7).
- `dirty: bool`: the image is uploaded once per frame at most (`ImageTexture.update`), whatever happened that frame.

States the task asks for map to: intact (texel 1 all zero), torn (gone + edge on its rim), charred (G), burning
(flag 2), frozen (A + flag 3), soaked (B), gone (flag 0). Memory: 8 bytes a cell, only for damaged parts (a whole
wizard all damaged: ~210 KB).

### 2.3 Shader (voxel_body.gdshader; uniforms default off: zero cost for every other body)

- `uniform bool cloth_on = false; uniform sampler2D cloth_tex : filter_nearest; uniform vec3 cloth_inside;`
- vertex(): when `cloth_on`, read texel 1 by INSTANCE_ID; gone -> collapse the box (`VERTEX = vec3(0.0)`), so no
  fragment cost and no shadow. This is what makes cloth state survive every core write (swell, fine_show,
  fine_colored, guests, lay_band): the core can write what it likes, the cell stays gone.
- fragment(): wet darkens (albedo x (1 - `cloth.wet_dark` x wet), a little glossier); frost mixes toward pale frost
  with a fine sparkle and full roughness; char mixes toward Fire.CHAR; the burning edge adds a thin, dim ember
  emission (`cloth.ember_glow`, small on purpose: it must not read as a fire spell); a torn edge is drawn in the
  thread/lining colour with a noise discard on its outer half (a frayed line, never a box step: with smooth geometry
  the neighbours' rounded corners close over the gap).
- inward faces: when `cloth_on` and the cell is cloth (static texel class 1..5), a face that looks into the body is
  `cloth_inside` (the robe x WizardLook.INSIDE_K), never `inner_flesh`'s red. This is the fix for "a hole in the robe
  shows red flesh": through a hole you see the robe's inside and the linen, never a wound.
  With a designed look (docs/style/title_and_maker.md 4.6) `cloth_inside` is the look's lining swatch graded darker
  inward (the build's SLOT_INSIDE: lining x look.lining_deep_k; ClothSurface._inside_colour), not the robe x INSIDE_K;
  the cloth layout is keyed per build (FineBody.variant: the frame and its palette now; the cut and the option mask
  when the generator grows them), not per identity.

Per-part material: the first cloth event on a part sets `fine.mi.material_override` to a duplicate of the layout's
skin material (or of VoxelPart.body_material when FineSmooth is off: low graphics), registered with FineSmooth's
`_skins` list so the Options AO change still follows it, with `cloth_on`, `cloth_tex`, `cloth_inside`. Same shader, so
no new pipeline; one more uniform set per damaged part. A limb drawn bent at a break (`dangle_on`, `far_mm`, other
instance ids) gets its own texture in far-slot order (rebuilt in a hook at the end of dangle_on/dangle_off).

### 2.4 Never hollow: the linen layer comes from `sub`, not from new geometry

Under a robe cell `s` lies voxel `j = par[s]`. Its skin sub cells (`code` 1) are exactly the naked wizard's skin
there (the generator worked `sub` out on the naked man). So when a cloth cell goes while its voxel is alive, the
layer draws voxel `j`'s code-1 sub cells in LINEN: the shirt on the trunk and arms, the trousers on the legs
(identity `shirt_hex`; an optional `trousers_hex`), placed with `FineBody.mapped(p, d, at, 0.97)` exactly as
`_write_wound` places a wound's skin cells. No new cells in the data file, no generator geometry.

- Drawn in a per-part MultiMesh made on first need (slots of 8, as the wound's: `fine.lin_mm`), its colour the linen
  lit as the skin is, with the voxel's marks on it (blood, char from Fire: `FineBody._color` rule).
- Loose cloth: the leg or forearm is centimetres inside the skirt or bell. A hole there reveals the voxels under all
  loose cells within `gap x cloth.loose_reveal_k` of it (bucket lookup), so a big hole in the skirt shows the leg in
  its trousers from an angle too, not the skirt's empty inside.
- When the voxel itself is bared by a wound (`FineBody._expose`) its linen slot is freed (the wound's cells draw its
  skin, fat and flesh); `_cover` gives it back. When the voxel dies (`shown`, off) its slot goes. Hooks: one line at
  the end of `_expose`, `_cover`, `shown`.
- What shows, outside in, is therefore always: robe (inside: lining colour) -> linen -> skin -> fat -> flesh -> bone.
- The flesh behind a wound (`FineBody._fill`, `fine.fill`): a wound bares only the voxels face to face with those it took, and the
  body's map (`k`) draws them nearer his middle than the robe and not all alike, so past their edges and through slits between them one
  saw the robe's empty inside, or clean through him, though every voxel lived. So every living voxel next to what is gone, and those just
  under his skin up to four voxels off, are drawn too, one box each, in a MultiMesh of their own made at the part's first wound.
  Not on a limb hanging bent at a break, and not on beasts (no `k`). `tests/drawn_eye.gd` looks with rays at what is DRAWN, not at voxels.
- A fitted robe's inside is soaked with blood round a wound (`ClothSurface.SOAKED`, bit 7; `cloth.soak_inside_m`): looking along him under the robe one
  sees a red wet strip, not an empty robe. A torn edge frays in the cloth's own colour, in shade, not in one pale thread colour.
- Severing a limb with damaged cloth: `FineBody.taken` takes the script path for that part (not the core's), skips
  gone cells, tints the rest from the state, and adds the linen cells, so the falling limb looks as it did on him.

### 2.5 How a hit is split between cloth and flesh

Cloth reduces no damage (design). So the body's blow is computed exactly as today, and the cloth reads the same
numbers:

1. `Fighter.apply_hit` fills `res.cloth_ctx` in each branch (a few lines, no change to what it computes):
   edge: `lp, ld, la, n, width, reach_lo, reach_hi, m = J*eff, W = 3*big_c, slid`; point: `lp, la, r, depth,
   m = J*eff, W = 2.5`; blunt: `lp, ld, J, crush, blast/blast_r, fall` (the fall: `_land_hard` adds `"fall": true` to
   its hit). Then, right before `hit_taken.emit`, `ClothLayer.on_hit(self, part, hit, res)` (a static Callable set by
   Ordan; null for Wrecksmith's own fighters). Early returns (blocked, stone, shield) are no cloth event.
2. `q = m / W` is the blow measured against the skin's wound threshold:
   - `q < cloth.mark_k`: nothing.
   - `cloth.mark_k <= q < cloth.tear_k`: touch. Cells near the point get `wear += q` and a mark (dust/scuff is a
     colour, frost/wet/char as the element says); a cell whose wear reaches `cloth.wear_tear` opens (repeat hits on
     the same spot open what one hit could not: "cloth hp").
   - `q >= cloth.tear_k` and nothing removed: tear. Edge: a slit along the cut line in the plane `n`, length
     `min(reach_lo + reach_hi, cloth.slit_len_k x q)`, one cell wide, rim cells flagged edge. Point: a hole of
     radius `r x cloth.hole_k` (an ice shard's rim also gets frost). Chips (earth's small stones, many small point
     hits): small holes. Blunt: no cut; crumple (shade + dust) unless crush/column/blast over `cloth.blunt_tear_J`,
     which tears where it pressed; a fall/scrape wears knees, elbows, back (wear on the contact cells; long wear
     becomes a hole).
   - removed voxels (a wound): their cloth cells go with them (the core already hides them); in addition the ring of
     cloth cells within `cloth.wound_frame_cells` of the removed voxels goes and its rim is flagged edge, so every
     wound sits inside torn cloth and never peeps out from under whole cloth.
3. Glancing (`res.slid`, or a point at a flat angle): always at least a tear on the cloth along its slide, never
   less than a touch.
4. Material: per class a multiplier on the thresholds (robe 1, trim/sash `cloth.trim_k`, boots `cloth.leather_k`,
   hat felt `cloth.felt_k`).
5. Rune robes: when `res.armor_hit`/`res.stopped`, the cloth over the plate still tears by the same rule (the plate
   stopped the blade, not the cloth); see 2.10.

Never: a cloth event emits no `hit_taken`, changes no focus, no bleed, no stagger. HitQueue is untouched.

### 2.6 Loose cloth: cut off clean, no wound

Two ways a blow meets loose cloth:

- **On the way to the body**: the hit's line (`lp - ld x reach` to `lp`) crosses loose cells before the collider.
  on_hit cuts them along the line (it already has the line).
- **Near miss**: a missile, beam or blade arc passes through the sleeve or the skirt and never touches a collider.
  `ClothLayer.sweep(f, a, b, radius, kind, heat, wet, cold)`: the segment in each part's local space, its bucket DDA,
  sphere-vs-cell. Called by the spell executors each physics step for every wizard whose AABB the step's segment
  meets (P3-2 missiles, beams, the blades school's arcs). A cloth-only event (2.5 "Never").

Cutting: the line crosses some bins of a region at some `t` per bin. In the crossed bins the cells past the cut
(`t > t_cut(bin)`) are a contiguous slice of the sorted region. If the crossed bins are at least
`cloth.cutoff_bins_k` of the region's ring (a bell) or of its panel (a skirt share): that slice detaches as one
ClothPiece (across parts: the skirt's thigh and shin shares and the torso's top are one region with one `t` and one
`ang`, so a cut through the thigh share takes the shin share below it too). Otherwise it is a slit (short) or a flap
(long, 2.8). A slanted cut gives a different `t_cut` per bin: the skirt stays short on one side, the sleeve slanted.
The bell's mouth and the hem lip are just the high-`t` end of their regions.

### 2.7 ClothPiece (scripts/body/cloth_piece.gd): light debris

- Built from the detached cells' world transforms at the moment of the cut, drawn with Chunk's fine-cell buffer
  format (FineBody.put_cell, 20 floats a cell) in the cloth material (`cloth_inside` so its inner side is lining).
  A slab collider: a thin BoxShape3D on the cells' principal axes. Mass `cloth.areal_kg_m2 x area`.
- Falling: drag-dominated, the falling-leaf model in `_integrate_forces`: velocity split along the piece's normal
  (drag `cloth.drag_n`, high) and across it (`cloth.drag_t`, low), a torque turning it broadside to its fall, a
  deterministic flutter (sin of its age and a seed from the event); so it glides, turns and settles flat.
  Wet: heavier and less flutter; frozen/ice pieces: no drag, rigid, bounce, break into particles on the second hit.
  Burning: carries its front; lands on straw -> Matter prop ignite there.
- Collides with the world and rubble only (not bodies, weapons, spells). Sleeps after `cloth.rest_s` still (freeze
  static, as Breakable.Piece). Asleep pieces within `cloth.merge_m` merge into one flat patch MultiMesh; patches
  fade after `cloth.patch_life_s` or when room is needed.
- Caps (design): 16 a wizard, 48 in the arena (oldest first: a patch before a piece in the air). Not in
  Breakable.CAP. Low graphics: `cloth.pieces_low` a wizard, flaps drawn stiff. Local cosmetic only: never sent.
- Ash, embers, frost, dust are Fx particles, not bodies. Drawn under spell trails and glyphs (render priority below
  them); dim.

### 2.8 Flaps: a hinge per flap, cheapest believable

A long cut on tight cloth (slit longer than `cloth.flap_min_len`) or a big tear: the cells on the free side of the cut
within `cloth.flap_depth` form a flap. Those cells are flagged "in a flap" (collapsed in the part's MultiMesh, linen
shown under them) and drawn in a small MultiMeshInstance of their own under the part, rotated about the hinge line
(the uncut edge) by one angle: a damped pendulum in script (gravity in the part's frame, the part's acceleration by
finite difference, wind from Matter/air later; wet: heavier and more damped; frozen: angle held). ~5 µs a flap a
frame. Why not a vertex-shader sway: the shader does not know the hinge per cell without more texture data, and a
single rigid swing per flap reads right at this cell size. Rules: at most 6 a wizard (design), a 7th tears the
oldest off into a ClothPiece; a flap that would hang over the wand hand or across the wand's tip/the drawn line
(`cloth.flap_hand_m` from the wand hand) is torn off at once; a flap hanging on fewer than `cloth.flap_hold_k` of its
hinge cells (a second hit, a sharp move over `cloth.flap_snap_mps2`, a gust) tears off. Slits open and close with
movement: second step (edge cells pushed apart by a per-part `cloth_flex` instance uniform from the joint angle);
static slits first.

### 2.9 Elements on cloth

- **Fire (ClothFire, part of ClothSurface).** SpellHits.element_side: where the cell at `at` is intact dry cloth,
  `ClothLayer.ignite(part, at, heat)` INSTEAD of Fire.add_spot; on bare skin/linen/flesh, Fire.add_spot as today.
  A front `{centre, r, t_left}` grows at `cloth.burn_mps` (x `cloth.air_burn_k` under air), worked at 5 Hz, one
  surface per physics step (as Fire.SPOT_EVERY / DUE_PER_STEP). Cells inside `r - cloth.char_w` go: gone, linen
  charred under them (the linen's voxel gets Fire's CHAR mark), ash flakes and embers as particles. The ring
  `r - char_w .. r` is the burning edge (flag + char). Wet cells (B over `cloth.wet_stop`) do not catch: steam puff,
  they dry by `cloth.dry_by_fire` a tick; a front with no dry edge left goes out. Where the cloth over a voxel has
  gone and the front still has `t_left` after `cloth.skin_delay_s`, it calls Fire.add_spot on the flesh there once:
  the flesh burns only where the cloth is gone (design). Out: water (Matter.wet_part / douse_part call
  `ClothLayer.douse`), the edge reaching wet cloth, the burning piece cut off (its front goes with the ClothPiece), or
  burnt out. Loose cloth burns `cloth.loose_burn_k` faster and a burnt band across a bell or the skirt detaches what
  is below it as a burning piece. "He is burning" (the +20% focus rule) = `Fire.is_burning(f) or
  ClothLayer.burning(f)`, one helper every caller uses. Deterministic: no randf (hash of wizard slot, part, front seq).
- **Water.** `ClothLayer.soak(part, at, amount)` from element_side's wet: B up within `cloth.soak_r x amount`, a slow
  spread along `t` downward (it runs down), drying at `matter.dry_per_s`, faster near a front. Gameplay (design):
  `ClothLayer.soak_k(f)` (mean wet of his robe, cached per change) lowers push blows by `cloth.wet_push_k`
  (SpellHits, push kind) and makes a fall `cloth.wet_fall_k` harder (`_land_hard` reads a mods key); Matter's per-part
  wet still rules douse, conduction and freezing.
- **Ice.** Cold hits: A (frost) within `cloth.frost_r x k`; wet cells freeze at once and harder (frost = max); frozen
  cells are flagged stiff: their flaps hold their angle. A blunt hit, earth chips or a fall on frozen cells over
  `cloth.shatter_J` shatters them: gone, spawned as ice ClothPieces (rigid, no drag). A cut on frozen cloth cracks it
  (edge in frost colour, no flap). A frozen cell over a rune plate that shatters knocks the plate. Thaw (Matter's
  cold relaxing): frost decays per tick and becomes wet.
- **Lightning.** A small charred hole at entry and exit, a thin char line between (cells along the segment).
- **Acid.** A spreading eaten patch: the fire front's code with no burning edge, a yellowish smoking rim colour.
- Arcane, earth, air: through the physical hit they make (2.5).

### 2.10 Hat, boots, rune robes

- **Hat.** WizardHat builds a ClothSurface over its own cells (no core writes into its MultiMesh, so state can be
  written straight into its colours and transforms; it still uses the shader texture for one code path). A head hit
  whose line passes hat cells, or a sweep through the hat: hole (point), slit (edge), brim cut, tip cut off (cells of
  the tip region above the cut -> ClothPiece; a burnt band through the cone does the same, the tip bending over first
  by a fixed hinge angle for a beat). Knocked off as today; a flown hat keeps its surface (it can still burn).
- **Boots.** Class 3 cells on the shins: leather thresholds (`cloth.leather_k`), slow burn (`cloth.leather_burn_k`),
  scuffs from falls and scrapes (wear and a lighter colour on heel and toe). Burned through: the linen/leg under it,
  and Fire on the flesh (design: that is the gameplay part).
- **Rune robes.** A Data.armor piece "robe_rune_<id>" of plates on the torso and upper arms only (tight cloth),
  coarse tiles never drawn (as the hat's), so Wrecksmith's armour does all of the stopping, wear and knocking. Per
  plate, the cloth cells over its footprint (static texel "over a plate"). A slit over a live plate shows the plate
  in the linen layer's place (dark metal, a faint rune emission: the glint). When `cloth.plate_bare_k` of a plate's
  cells are gone (burned, cut, shattered) it is knocked (`Fighter._knock_plate`) even if not worn: fire and blades
  strip plates, slowly, never from one touch.

## 3. Network

Host-authoritative, as everything. The host runs on_hit/sweep/ignite and emits compact ops; guests apply ops, they
never decide cloth themselves. An op is a geometric instruction re-run on the shared layout, never a cell list:

`{"t": "cloth", "w": slot, "s": surface (part index, 15 = hat), "op": mark|slit|hole|cutoff|flap|ring|ignite|out|soak|frost|shatter|plate, "c": anchor cell (u16), "a": plane or direction (octahedral, u16), "l": length, "r": radius/width (u8 in fine cells), "k": amount (u8), "q": seq}`

About 16 bytes; a hard hit is 1 to 3 ops. Fire growth is deterministic from `ignite` and frames; the host sends `out`.
The host puts a 32-bit hash of each damaged surface's state bytes into STATE once a second; a guest that differs asks
for that surface's state (RLE of texel 1, a few hundred bytes). Flaps, pieces, ash, embers: local, never sent.
This needs a contract change: `NetMsg.CLOTH := "cloth"` (host -> all) with its sanitizer ranges. Contracts change only
through the lead: that is step C0 below.

## 4. Budget

| What | Target | How |
| --- | --- | --- |
| Whole cloth | 0 a frame | Nothing runs, no texture, no material copy, until the first cloth event on a part |
| A hit (on_hit) | <= 300 µs typical, <= 1.5 ms worst (the whole skirt cut off) | Bucket lookups, the (bin, t) slices, piece buffer built in one PackedFloat32Array; apply_hit itself is 2.6 to 14 ms |
| A sweep | <= 20 µs a wizard a step | AABB reject, then bucket DDA on the parts it meets |
| Texture upload | <= 60 µs a damaged part, once a frame at most | dirty flag, ImageTexture.update |
| Fire on cloth | <= 200 µs on the step it is due, one surface a step | 5 Hz, staggered as Fire |
| Flaps | ~5 µs each, <= 12 in a duel | one angle each |
| Pieces | <= 48 bodies, most asleep | sleep after `cloth.rest_s`, merge, fade |
| Two wizards burning, 6 flaps each | <= 0.3 ms a frame on average | the above |

Keys: `cloth.budget_hit_us`, `cloth.budget_frame_us` (the tests assert them, with the re-run-once rule for timing
flakes on the loaded machine).

## 5. Readability (asserted, not hoped)

- Cloth damage colours are cloth only: frayed thread/lining, black char with a thin dim ember edge, pale frost,
  darker wet; linen is pale and far from both skin and blood. A test measures every cloth-state colour against
  FineBody.FRESH / CLOT / BLOOD / MUSCLE (a minimum distance in Lab) and the inward-face rule (no flesh red on cloth).
- Blood from a wound still stains the cloth round it (the voxel's mark), so a wound reads red inside torn cloth.
- Short flaps, flaps over the wand hand torn off, debris and ash drawn under spell trails and glyphs, dim embers,
  pieces fall fast from the line of sight and sleep.

## 6. Steps (each ends with its tests green and the body suites green)

- **C0 (lead)**: NetMsg.CLOTH contract; the shader uniforms (off by default); the hook points (apply_hit `cloth_ctx`
  and the call before `hit_taken`, `_land_hard`'s `fall`, FineBody `_expose` / `_cover` / `shown` / `taken` /
  `dangle_on` / `dangle_off`, SpellHits.element_side's ignite/soak/frost redirect); `cloth.*` keys in data/tuning.json.
- **C1 data**: `cl` in gen_wizard_body.py, hat regions in gen_wizard_head.py, `trousers_hex` optional; regenerate
  data/wizard_body.json and the head files. test_cloth_layout.
- **C2 layer**: ClothSurface, per-part material, shader state, linen layer, taken/dangle paths. test_cloth_never_hollow.
- **C3 hit split**: tiers, slits, holes, chips, scrape, the wound ring, glancing. test_cloth_light_hits,
  test_cloth_wound_framed, test_cloth_no_damage_change.
- **C4 loose cloth and pieces**: cut-off by (bin, t), sweep, ClothPiece, caps. test_cloth_loose_cutoff,
  test_cloth_pieces.
- **C5 flaps**. test_cloth_flaps.
- **C6 elements**: ClothFire, soak, frost and shatter, lightning, acid. test_cloth_fire, test_cloth_wet,
  test_cloth_ice.
- **C7 hat and boots**. test_cloth_hat, test_cloth_boots.
- **C8 rune robes** (with the robe equipment design). test_cloth_rune_plates.
- **C9 net, determinism, budget, probe**: ops, hash, re-sync; tests/cloth_probe.gd stills (SCENE=slit, sleeve,
  skirt, burn, wet, frost, hat, boots, rune) and a short movie to the shots folder for Guy.

## 7. Tests (all hits are real: SpellHits.apply / HitQueue / Combat contacts / a real fall / ClothLayer.sweep from a
real moving segment; never state written by hand; seeded; compare numbers)

1. **test_cloth_layout**: every build part has `cl` of its cell count; classes and regions where the robe is (bells,
   skirt shares, hem lip, sash tails, collar, boots); every loose region has anchored low-`t` cells; hat regions.
2. **test_cloth_light_hits**: an air-blade cut at `q` between tear_k and 1 on the chest: cloth cells gone > 0 along the
   line, removed voxels 0, bleed and hp unchanged, no hit_taken difference beyond today's; a stab under the wound
   threshold: a hole; a touch: only wear and colour; repeat touches on one spot open it (wear).
3. **test_cloth_glance**: a sliding cut (`res.slid`) slits the cloth only.
4. **test_cloth_wound_framed**: a wounding cut: every removed voxel's neighbours' cloth within the ring is gone and
   the rim flagged edge.
5. **test_cloth_no_damage_change**: a matrix of hits (cut, stab, blunt, blast, fall, column) on a wizard with the cloth
   layer on and off from the same seed: identical `removed`, `dmg`, `bleed`, `severed`, organs. Cloth reduces nothing.
6. **test_cloth_never_hollow**: after every hit of the matrix, every gone cloth cell's voxel is dead (wound cells
   drawn) or has its linen slot; no cloth inward face draws flesh; through a skirt hole the leg's linen shows from 45
   degrees (the loose reveal).
7. **test_cloth_loose_cutoff**: a missile segment through the bell beside the forearm (sweep): a piece detached, the
   forearm's voxels all alive, no hit_taken, focus unchanged; the sleeve shorter; the forearm's linen shown. A slanted
   cut through the skirt: one side shorter (t per bin), legs in linen below it.
8. **test_cloth_pieces**: a piece falls slower than free fall and lands flat, sleeps within `cloth.rest_s`; the 17th
   piece of a wizard frees his oldest, the 49th in the arena the oldest anywhere; Breakable.pieces unchanged.
9. **test_cloth_flaps**: a long cut leaves a flap that follows the part over 120 steps; the 7th flap tears the oldest
   off; a frozen flap holds its angle; a flap over the wand hand is torn off at once.
10. **test_cloth_fire**: a fire hit on the robe: the hole grows over time, no voxel heat or removal under cloth that is
    still there, `ClothLayer.burning` true while the edge glows; then a Fire spot on the flesh under the burnt
    patch; the hole grows faster than the flesh's burn deepens; a burnt band across a bell drops a burning piece.
11. **test_cloth_wet**: a water hit then a fire hit on the same spot: no burn, steam, it dries, then burns; douse puts a
    front out; a front stops at a wet ring; a soaked wizard is pushed `cloth.wet_push_k` less and falls harder.
12. **test_cloth_ice**: a cold hit then an earth blunt hit: frozen cells shatter into rigid pieces; a cut on frozen
    cloth cracks it with no flap; thawed cloth is wet.
13. **test_cloth_hat**: a stab through the hat leaves a hole and the hat on; a cut through the tip drops the tip; fire
    on the brim; the existing knock-off still works.
14. **test_cloth_boots**: falls scuff the boots (wear only); a fire burns through slowly and then the leg's flesh burns.
15. **test_cloth_rune_plates**: a plate stops a cut under its slit; one touch of fire knocks nothing; cloth all burnt or
    cut round a plate knocks it.
16. **test_cloth_determinism**: the same hit sequence twice gives the same state hash; the host's ops applied to a
    second wizard (a guest) give the same state bytes.
17. **test_cloth_readability**: every cloth-state colour far from the wound reds; embers dimmer than the fire school's
    trail.
18. **test_cloth_budget**: on_hit median and worst, sweep, and a frame with two burning wizards and 6 flaps each, under
    the budget keys; nothing runs a frame for a whole robe.
19. The body suites (test_inner_flesh, test_organs, test_brain, test_arm_cracks, test_torn_off, test_bleed_out,
    test_skin) and test_ordan_spell_never_hollow, test_ordan_spell_hits, test_ordan_wizard_inside stay green; the new
    suites go into tests/GATE.txt and GATE.min is raised.

## 8. Risks

- The C++ core writes fine cells and its source is not here: hence state in the shader by INSTANCE_ID, never in the
  MultiMesh. Any new core path that draws cells in another instance order (as `far_mm` does) needs its own texture.
- data/wizard_body.json grows by one int a cell (~+0.5 MB for three builds); fine.
- Fire.tick's randf is not per-event: cloth fire is deterministic on its own and starts flesh spots by event, but
  flesh fire after that is as deterministic as it is today.
- Other clones touch the same places (blades/bladecut: apply_hit's edge branch and the cut probe; vfxblade: trails
  draw order). The hooks are a few lines each; merge them by hand and run the gate.
- The blades school is named in the design's cut row but is not in phase3/foundations: ClothLayer reads hit kind,
  heat, wet and cold only, never a school, so the school plugs in through its hits and sweeps.

## 9. As built (branch body/clothes)

- **Code**: scripts/body/cloth_layout.gd (bits, buckets, loose strips sorted by bin and t, each strip's band line for
  a cut's plane), cloth_surface.gd (state bytes = the shader's texture, linen under loose cloth), cloth_layer.gd (the
  hook, the ops, elements, the slow step, pieces and flaps, caps), cloth_piece.gd, cloth_flap.gd; hooks in
  Fighter.apply_hit / _land_hard, SpellHits.element_side and push, Matter.douse_part, FineBody (_expose, _cover,
  shown), WizardHat (its cells' transforms), the courtyard; shaders/voxel_body.gdshader reads the state by INSTANCE_ID.
- **Ops** are in the part's frame and replay byte for byte on another wizard (test_cloth_determinism):
  ClothLayer.ops is what NetMsg.CLOTH should carry. The message itself is a contract change for the lead (not made
  here): {t: "cloth", w: wizard slot, s: part index (15 the hat), op, q: sequence, args}.
- **Flaps** hang from the top of their slit (a tongue of cloth) and swing with the part; a bottom-hinged flap lies on
  him and does not read.
- **Elements** meet the cloth where they touched his box nearest (a spell's contact lies outside the robe).
- **Not done**: C8 rune plates (with the robe equipment design); acid; a burning piece lighting straw; the far-LOD
  and severed-limb drawings do not show the cloth state yet (their own instance order: Risks above); the thaw back to
  wet is tested only by its numbers (17 s at cloth.thaw_per_s).
- **Cost** (GDScript, on a machine running many Godots at once; test_cloth_budget prints it with the machine's
  stretch measured): a plain blow's cloth step is a few hundred µs; a blow that cuts off loose cloth or leaves a flap
  about three times cloth.budget_hit_us; the slow step and uploads a few hundred µs a frame with two wizards burning.
  test_cloth_budget is a timing suite and stays out of the gate. (2 Jan 2027: a wounding blow's cloth 3040 us before, about 830 us
  now, the same cells: docs/tech/engine_crash.md 2; tests/cloth_speed.gd.)
