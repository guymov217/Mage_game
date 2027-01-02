class_name FineBody
extends RefCounted
## The new look's body (Physique "human"; drawing only): a man as he is built, in voxels half the
## size of the body's own (tools/gen_fine_body.py -> data/fine_body.json), drawn over the game's
## own parts and joints: the deltoid round the shoulder, the chest over a narrower waist, the
## muscles of the arms and legs, a fist, a foot. Three builds (the hero, the champion, the brute).
## The parts, their colliders and every voxel that is hit, cut and bled are the game's: each fine
## voxel lies over one of the part's own and is drawn while that one is alive, in the man's skin
## (or the colour that one has, his loincloth, a strap; or blood, a burn, a scar when that one is
## marked after the look was made). The part's own voxels under the skin are not drawn; those
## wholly inside him are, and a wound opens on them. Each voxel a wound bares is drawn as its
## eight half-size cells, as deep in him as they are: the skin, the fat under it, then the
## voxel's own flesh, organ or bone. A bone broken through bends the skin with the limb.

const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
const BlowAhead := preload("res://scripts/fighter/blow_ahead.gd")
const FILE := "res://data/fine_body.json"
const CELL := 9   # a cell's numbers: ix, iy, iz (from the grid's corner), its voxel's x, y, z, shade, ao, paint
## A sculpted beast's fine voxel (tools/gen_fine_beasts.py) carries its own colour and kind in its
## paint: this bit, the kind in bits 24..29, the colour 0xRRGGBB.
const OWN_COLOUR := 1 << 30
const DEEP := 0xFFFF   # a voxel's eight cells all deep in him (drawn as it is, under the skin)
const SKIN_K := 0.86   # the skin's light (as the body's own skin voxels are lit, on average)
const FAT := Color(0.92, 0.72, 0.46)       # (yellower, and the flesh redder: a cut reads skin, fat,
const MUSCLE := Color(0.72, 0.08, 0.065)   # flesh, where it read as one brown: user)
## The lips of a cut: fresh blood along them, darker in spots where it has begun to clot.
const FRESH := Color(0.78, 0.04, 0.035)
const CLOT := Color(0.36, 0.015, 0.02)
## How wet what a wound bares looks (the shader's gloss, -status.x), by its depth: the skin's torn
## edge, the fat, the flesh and the organs; a bone less.
const WET := [0.0, 0.55, 0.7, 0.9]
const WET_BONE := 0.45
## Fresh blood on the skin: as glossy as there is blood on it.
const WET_SMEAR := 0.6
const BONE := Color(0.93, 0.89, 0.8)
const BARE_GLOW := 0.5    # how much of its own colour a beast's bared flesh gives off in the shade of its wound (it was 0.22: the muscle, the bone and the organs of a deep cut were there, and dark in the shade
                          # of its rim, a black cavity to the eye: user, the gorilla and the boar look hollow, not full of bone, muscle and organs)
## A man's wound that bares this many voxels is a crater (an anvil's, a giant's blow), and what it bares gives off CRATER_GLOW of its own colour in the shade of it, as a beast's wound does all the
## time: the floor of a crater that faces away from the sun was a black hole to look into (user, the anvil: "he looks hollow inside"). Cuts and stabs, which bare a few dozen, are as they were.
const CRATER_VOXELS := 150
const CRATER_GLOW := 0.5
## And every wound of a man, a stab or a cut too, gives off this much in the shade of it, as a beast's does (user, a gladiator stabbed in the nape: "he looks really hollow inside": the walls
## of a stab's channel in the shade of his head were black).
const MAN_BARE_GLOW := 0.7
## A beast's wound that has grown to a crater (the anvil's, a blast's, a dozen heavy blows') gives off more than its small wounds do, as a man's does (user: the gorilla looks hollow after a hit in the
## shoulder: the far wall of a deep cavity in the shade of its own rim was black).
const CRATER_GLOW_BEAST := 0.8
const CRATER_VOXELS_BEAST := 60   # (a beast's: a zweihander's three blows are that, and its cavity is as deep as a crater's)
## Blood as the new look draws it, over the skin and in a cut: a brighter red than the body's own
## mark (VoxelPart.SMEAR), which the fine voxels' shading took down to a brown that read as shadow
## on the new men's muscles (user: the damage did not show on the new gladiators as it had).
const BLOOD := Color(0.6, 0.04, 0.035)
const BUILDS := ["hero", "champion", "brute"]
## The giants' builds: their skin smooth and their limbs' joints run on as a man's are (user: what
## was done for the gladiators on every monster and beast).
const GIANTS := ["cyclops", "polyphemus", "minotaur", "troll", "titan"]

static var _tpl := {}
static var _full_catalog := false
static var _parsed := {}
static var _mesh := {}

## Explicit template() still returns the entire catalog. A room that
## started with wizards may already have custom palettes and parsed
## parts. Reuse those builds by reference when a gladiator first joins.
static func template() -> Dictionary:
	if not _full_catalog and FileAccess.file_exists(FILE):
		var fl := FileAccess.open(FILE, FileAccess.READ)
		if fl:
			var d = JSON.parse_string(fl.get_as_text())
			if d is Dictionary:
				var wizards := _read_wizards() if _tpl.is_empty() else _tpl
				if _same_grid(wizards, d):
					var builds: Dictionary = d.get("builds", {})
					builds.merge(wizards.builds, true)
					d.builds = builds
				_tpl = d
				_full_catalog = true
	return _tpl

const WIZARD_FILE := "res://data/wizard_body.json"

static func _read_wizards() -> Dictionary:
	if not FileAccess.file_exists(WIZARD_FILE):
		return {}
	var fl := FileAccess.open(WIZARD_FILE, FileAccess.READ)
	var d = JSON.parse_string(fl.get_as_text()) if fl else null
	return d if d is Dictionary and d.get("builds") is Dictionary else {}

## Both body generators use the same resolution, margin and angular grid.
## If the wizard export changes, consult the original catalog before use.
static func _same_grid(wizards: Dictionary, reference: Dictionary) -> bool:
	return int(wizards.get("res", 0)) == int(reference.get("res", 2)) \
		and int(wizards.get("margin", -1)) == int(reference.get("margin", 10)) \
		and int(wizards.get("na", 0)) == int(reference.get("na", 32))

## A wizard peer needs the full robe, head scale and wound data in
## wizard_body.json. Defer fine_body.json until a build actually needs it.
static func for_build(bn: String) -> Dictionary:
	if _tpl.is_empty():
		var wizards := _read_wizards()
		if _same_grid(wizards, {}):
			_tpl = wizards
	if _full_catalog or (_tpl.get("builds", {}) as Dictionary).has(bn):
		return _tpl
	return template()

## Wounds and armour on a body already built use its loaded grid.
static func dimensions() -> Dictionary:
	return _tpl if not _tpl.is_empty() else template()

## A man's build drawn with a man's smooth skin: the gladiators' three, the giants', and Ordan's wizards (and any
## wizard drawn in colours of his own, variant).
static func is_man(bn: String) -> bool:
	return BUILDS.has(bn) or GIANTS.has(bn) or is_wizard(bn)

static func is_wizard(bn: String) -> bool:
	if bn.is_empty():
		return false
	var b = for_build(bn).get("builds", {}).get(bn)
	return b is Dictionary and bool(b.get("wizard", false))

## A wizard's build in colours of his own (Ordan, WizardLook): the build `bn` with palette entries `pal` (index ->
## [r, g, b, kind, of the skin]) put in place of its own; the same parts (shared, never changed). Its name, drawn as
## any build is: bn~<the colours>. Made once for each set of colours.
static func variant(bn: String, pal: Dictionary) -> String:
	var tpl := for_build(bn)
	var b = tpl.get("builds", {}).get(bn)
	if not (b is Dictionary):
		return bn
	var p: Array = (b.get("palette", []) as Array).duplicate(true)
	for i in pal:
		if int(i) >= 0 and int(i) < p.size():
			p[int(i)] = pal[i]
	var key := "%s~%s" % [bn, str(hash(JSON.stringify(p)))]
	var builds: Dictionary = tpl.builds
	if not builds.has(key):
		var nb: Dictionary = b.duplicate(false)
		nb["palette"] = p
		builds[key] = nb
	return key

## The build's part as packed arrays (worked out once): cells, sub (each voxel's eight cells, two
## bits each: 0 not his, 1 skin, 2 fat, 3 deep), k (how the part's box is drawn mapped onto him,
## by fine row and way round its line: a voxel at radius r drawn at r * k).
static func part_data(bn: String, part: String) -> Dictionary:
	var key := bn + "|" + part
	if _parsed.has(key):
		return _parsed[key]
	var out := {}
	var tpl := for_build(bn)
	var b = tpl.get("builds", {}).get(bn)
	if b is Dictionary:
		var pd = b.get("parts", {}).get(part)
		if pd is Dictionary:
			var k := PackedFloat32Array()
			for row in pd.k:
				for v in row:
					k.append(float(v))
			out = {"cells": PackedInt32Array(pd.cells), "sub": PackedInt32Array(pd.sub), "k": k, "rows": (pd.k as Array).size(), "na": int(tpl.get("na", 32)),
				"palette": b.get("palette", []), "cloth": b.get("cloth", []), "lines": PackedInt32Array(pd.get("lines", [])),
				"fit": PackedInt32Array(pd.get("fit", [])), "cl": PackedInt32Array(pd.get("cl", []))}
			if pd.has("shell_max"):
				out["shell_max"] = float(pd.shell_max)   # (Ordan: a wide sleeve's loose cloth, _shell_map)
	_parsed[key] = out
	return out

## A beast's part (tools/gen_fine_beasts.py -> data/fine_beasts/<species>.json): the beast as it
## is sculpted, laid on its own voxels, read the first time one of its kind is drawn (a beast not yet
## sculpted is drawn as its voxels).
const BEAST_DIR := "res://data/fine_beasts/"
static var _beasts := {}
static func beast_data(species: String, part: String) -> Dictionary:
	species = String(Data.beasts.get(species, {}).get("as", species))   # (a kind that wears another's body is drawn of its art)
	var key := "beast:" + species + "|" + part
	if _parsed.has(key):
		return _parsed[key]
	if not _beasts.has(species):
		var tpl := {}
		var path := BEAST_DIR + species + ".json"
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				tpl = d
		_beasts[species] = tpl
	var out := {}
	var pd = (_beasts[species] as Dictionary).get("parts", {}).get(part)
	if pd is Dictionary:
		out = {"cells": PackedInt32Array(pd.cells), "sub": PackedInt32Array(pd.sub), "beast": true}
		# (Its smooth skin, worked out with its sculpt: tools/gen_fine_beasts.py, _beast_smooth.)
		if pd.get("sw") is String and pd.get("sn") is String and pd.get("sv") is String:
			out["sw"] = Marshalls.base64_to_raw(pd.sw)
			out["sn"] = Marshalls.base64_to_raw(pd.sn)
			out["sv"] = Marshalls.base64_to_raw(pd.sv)
			# (And its shape drawn on its hide under it, a tone a fine voxel: form_tones there.)
			if pd.get("st") is String:
				out["st"] = Marshalls.base64_to_raw(pd.st)
		# (What its sculpt says of how the part is drawn: its joints not as one skin, "stiff":
		# Beast._bend_drawing.)
		if pd.has("stiff"):
			out["stiff"] = true
	_parsed[key] = out
	return out

const UNTINTED_KINDS := [7, 12]   # (BeastStyle's kinds the tint leaves be: the mouth and nose, and the eyes that glow)

## The colours a beast's body is tinted with (data/beasts_myth.json "tint"), white when it has none.
static func _beast_tint(bn: String) -> Color:
	var t = Data.beasts.get(bn.substr(6), {}).get("tint")
	if t is Array and (t as Array).size() == 3:
		return Color(float(t[0]), float(t[1]), float(t[2]))
	return Color.WHITE

## A beast drawn in the new look (`on`), or as its own voxels again.
## `staged`: a part a frame (Beast.build_beast, a beast brought in while a fight goes on).
static func dress_beast(b, on := true, staged := false) -> void:
	for p in b.parts:
		if on:
			if staged:
				await build(b, p, "beast:" + String(b.species), true, true)
				if not await Physique._frame(b):
					return
			else:
				build(b, p, "beast:" + String(b.species))
		else:
			clear(p)

## How much smaller than the game's head the build's fine head is drawn.
static func head_scale(bn: String) -> float:
	var b = for_build(bn).get("builds", {}).get(bn)
	return float(b.get("head", 1.0)) if b is Dictionary else 1.0

static func _box(fsz: float) -> BoxMesh:
	var key := snappedf(fsz, 0.00001)
	if not _mesh.has(key):
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * fsz * 1.04
		bm.material = FineHead.material()
		_mesh[key] = bm
	return _mesh[key]

static func _drawing() -> bool:
	return DisplayServer.get_name() != "headless"

## A drawing about to be given its voxels whole (`buffer`) is kept in memory as well, from the
## start: one voxel of it set by itself first (the engine then keeps its own copy, and the buffer
## given after with it). Given whole to a drawing never set voxel by voxel, the first voxel
## changed later (the first wound of a part, the first plate knocked off a piece) had the engine
## read the whole drawing back from the graphics card, and wait for every frame in hand to do
## it: a stall at the first blow on each part of each man (user: the frame rate drops in a fight).
static func _keep_in_memory(mm: MultiMesh) -> void:
	if mm.instance_count > 0:
		mm.set_instance_transform(0, Transform3D())

## The map's factor at a point of the part's box (part-local): bilinear in the fine row (by its
## height) and the way round the part's line, as tools/gen_fine_body.py _k_at.
static func k_at(p: VoxelPart, d: Dictionary, q: Vector3) -> float:
	if not d.has("k"):
		return 1.0   # (a beast's: drawn where its voxels are)
	var kt: PackedFloat32Array = d.k
	var rows: int = d.rows
	var na: int = d.na
	var vox := p.vf * p.part_scale
	var grid := dimensions()
	var fsz := vox / float(int(grid.get("res", 2)))
	var ylo := -float(p.grid.y) * vox * 0.5 - float(int(grid.get("margin", 10))) * fsz
	var fr := clampf((q.y - ylo) / fsz - 0.5, 0.0, float(rows - 1))
	var r0 := int(floorf(fr))
	var r1 := mini(r0 + 1, rows - 1)
	var wr := fr - float(r0)
	var fa := (atan2(q.z, q.x) + PI) / TAU * float(na) - 0.5
	var a0f := floorf(fa)
	var wa := fa - a0f
	var a0 := posmod(int(a0f), na)
	var a1 := (a0 + 1) % na
	var k0 := kt[r0 * na + a0] * (1.0 - wa) + kt[r0 * na + a1] * wa
	var k1 := kt[r1 * na + a0] * (1.0 - wa) + kt[r1 * na + a1] * wa
	return k0 * (1.0 - wr) + k1 * wr

## Where a box `size` big at `q` of the part's box (part-local) is drawn on him.
static func mapped(p: VoxelPart, d: Dictionary, q: Vector3, size := 1.0) -> Transform3D:
	var k := k_at(p, d, q)
	return Transform3D(Basis.from_scale(Vector3(k, 1.0, k) * size), Vector3(q.x * k, q.y, q.z * k))

## Drawn on `p` (any of his parts but the head) in build `bn`, or taken off (`on` false).
## Built over a few frames with `staged` (a man built while the fight goes on, Match.spawn_fighter_
## staged: his trunk's thousands of fine voxels in one frame were a hitch of their own).
const STAGE_CELLS := 3000
static func build(f, p: VoxelPart, bn: String, on := true, staged := false) -> void:
	clear(p)
	if not on or p.missing or p.prosthetic != "" or String(p.part_name) == "head":
		return
	var beast := bn.begins_with("beast:")
	var d := beast_data(bn.substr(6), String(p.part_name)) if beast else part_data(bn, String(p.part_name))
	if d.is_empty():
		return
	var g := p.grid
	var sub: PackedInt32Array = d.sub
	if sub.size() != g.x * g.y * g.z:
		return
	var vox := p.vf * p.part_scale
	# (A man's skin smooth, FineSmooth: a layout of its own; a giant's as a man's.)
	# (And a beast's, which comes with its sculpt: _beast_smooth.)
	var man := is_man(bn) or (beast and d.has("sw") and (d.sw as PackedByteArray).size() == (d.cells as PackedInt32Array).size() / CELL * 2)
	var L := _layout(p, d, bn + "|" + String(p.part_name) + "|" + str(snappedf(vox, 0.00001)) + ("|smooth" if man and FineSmooth.live() else "") + ("|geo" if man and FineSmooth.skinned() else ""), beast)
	var cells: PackedInt32Array = d.cells
	var fsz: float = L.fsz
	var n: int = L.n
	var par: PackedInt32Array = L.par
	var shade: PackedFloat32Array = L.shade
	var of: Dictionary = L.of
	# The part's own voxels: those wholly inside him drawn mapped onto him, under the skin; the rest
	# not (a copy: a wound changes them, man by man).
	p.set_shape((L.vxf as Array).duplicate())
	var sk_lin: Color = (f.skin as Color).srgb_to_linear() if f is Fighter else Color(0.4, 0.2, 0.12)
	var na: PackedFloat32Array = L.na
	# (His fine voxels' own colours and the drawing they are given, by the C++ core in one call
	# where there is one: user, the frame rate drops as a foe comes into a fight; every fine voxel
	# of a man gone over twice here was a fifth of the stop.)
	var core = Greedy.core()
	var made: Array = core.fine_own(p.colors, p.kinds, p.alive, par, shade, cells, d.get("palette", []), d.get("cloth", []), sk_lin, beast, L.buf if _drawing() else PackedFloat32Array(), na) if core != null and core.has_method("fine_own") else []
	var own := PackedColorArray()
	if made.size() == 2 and (made[0] as PackedColorArray).size() == n:
		own = made[0]
	else:
		made = []
		own.resize(n)
		for s in n:
			var j := par[s]
			if j >= 0:
				own[s] = _own(p, j, shade[s], sk_lin, beast, cells[s * CELL + 8], d)
			if staged and s % STAGE_CELLS == STAGE_CELLS - 1:
				if not await Physique._frame(p):
					return
	# (A kind that wears another's body in colours of its own, the Nemean Lion's gold and the Phoenix's flame, data/beasts_myth.json "tint": the sculpt's painted cells
	# carry the art's colours, and a tint laid only on the voxels under them showed on none of it; so it is laid over what is drawn, all of him but his eyes and his mouth.)
	var tint := _beast_tint(bn) if beast else Color.WHITE
	var tinted := tint != Color.WHITE
	if tinted:
		for s in n:
			var j := par[s]
			if j >= 0 and not UNTINTED_KINDS.has(int(p.kinds[j])):
				var c := own[s]
				own[s] = Color(minf(1.0, c.r * tint.r), minf(1.0, c.g * tint.g), minf(1.0, c.b * tint.b), c.a)
	var base := {}
	for j in of:
		base[j] = p.colors[j]
	var fine := {"body": true, "build": bn, "par": par, "own": own, "shade": shade, "xf": L.xf, "of": of, "base": base, "na": na,
		"hid": L.hid, "code": L.code, "sub": d.sub, "fsz": fsz, "sk": sk_lin, "wound": {}, "wfree": [], "wn": 0, "cells": cells, "d": d, "beast": beast,
		"smooth": L.skin != null, "jaw_corners": L.jaw_corners, "over": L.get("over", PackedInt32Array())}
	p.fine = fine
	if _drawing():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _box(fsz)
		mm.instance_count = n
		# One buffer for all of them (the places and the kinds the build's; the colours his own).
		var buf := PackedFloat32Array()
		if made.size() == 2 and (made[1] as PackedFloat32Array).size() == n * 20:
			buf = made[1]
			if tinted:
				for s in n:
					var j := par[s]
					if j >= 0 and not UNTINTED_KINDS.has(int(p.kinds[j])):
						buf[s * 20 + 12] = own[s].r
						buf[s * 20 + 13] = own[s].g
						buf[s * 20 + 14] = own[s].b
		else:
			buf = (L.buf as PackedFloat32Array).duplicate()
			for s in n:
				var j := par[s]
				var o := s * 20
				if j < 0 or p.alive[j] == 0:
					for q in 12:
						buf[o + q] = 0.0
				var c := _color(p, s, j)
				buf[o + 12] = c.r
				buf[o + 13] = c.g
				buf[o + 14] = c.b
				buf[o + 15] = na[s] if na.size() == n else 1.0
				if staged and s % STAGE_CELLS == STAGE_CELLS - 1:
					if not await Physique._frame(p) or not is_same(p.fine, fine):
						return
		_keep_in_memory(mm)
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.top_level = true
		# (As far round the part as its fine voxels lie: drawn further off its box than a fixed
		# band round it, they went out of sight when the box itself was out of the view.)
		var ext := Vector3(p.grid) * vox * 0.5 + Vector3.ONE * fsz * maxf(12.0, float(L.get("far_out", 0)) + 2.0)
		mi.custom_aabb = AABB(-ext, ext * 2.0)
		mm.custom_aabb = mi.custom_aabb
		p.add_child(mi)
		fine.mm = mm
		fine.mi = mi
		for j in p.glowing:
			status(p, j, p.glowing[j])   # (burning, or eaten by acid, as he was drawn)
		p.draw_with.append(mi)
		mi.global_transform = p.global_transform
		mi.transparency = p.see_through
		if L.skin != null:
			mi.material_override = L.skin
		# The part's own voxels are not drawn at all under the fine ones (what a wound bares is drawn
		# as the wound's cells): half the boxes a man is drawn with.
		if p.mmi:
			p.mmi.visible = false
	if p.jaw_pivot != null and not p.jaw_slot.is_empty() and fine.has("mm"):
		_jaw_on(p)
	# (What a blow changes of the look is done in the C++ core where it reads this look: _core.)
	var nc = Greedy.core()
	fine["nat"] = nc != null and nc.has_method("fine_ready") and nc.fine_ready(p)
	# The wounds he came in with (old ones healed into dents, Body): bared as any other.
	var bare := PackedInt32Array()
	# (None of him gone, none bared: every voxel of a whole part asked was a tenth of the stop a
	# man coming into a fight was.)
	if p.alive_count < p.fx.size():
		for i in p.fx.size():
			if p.alive[i] == 1 and _open(p, i):
				bare.append(i)
	for i in bare:
		_expose(p, i, false)
	_wounds(p, bare, 0)
	if not fine.get("beast", false) and (fine.d as Dictionary).has("k"):
		_fill_rows(p)
		var look := _fill_look(p)
		if not look.has("at"):
			look["at"] = 0
			BlowAhead.want(_fill_ahead.bind(look))
			if not (fine.get("over", PackedInt32Array()) as PackedInt32Array).is_empty():
				BlowAhead.want(_loose_ahead.bind(weakref(p)))
	if p.alive_count < p.fx.size():
		_fill(p, [], true)
	if p.dangle_mm != null:
		dangle_on(p)
		if p.dangle_mesh:
			p.dangle_mesh.visible = false
	# (Drawn anew with wounds on him or a limb gone: what is gone of the parts beside this one
	# takes this one's skin over it, and what is gone of this one theirs: guests.)
	guests_anew(p)
	shells_make(p)

## The parts `p` was built jointed to: the one it hangs from and those that hang from it, cut off
## since or not.
static func _beside(p: VoxelPart) -> Array:
	var out := []
	if p.parent_part != null and is_instance_valid(p.parent_part):
		out.append(p.parent_part)
	for c in p.child_parts:
		if c != null and is_instance_valid(c):
			out.append(c)
	return out

## Whether two parts built jointed still are: the one that hangs from the other not cut off it
## (nor lost in an earlier fight).
static func _joined(a: VoxelPart, b: VoxelPart) -> bool:
	var child: VoxelPart = b if b.parent_part == a else a
	return child.joint != null

## The fine voxels a part draws out of its own box (its skin run on over a joint, a bulge of its
## sculpt): kept with its layout; a giant's own head's (FineHead) worked out here, once a head.
static var _head_over := {}
static func _over(a: VoxelPart) -> PackedInt32Array:
	var fa: Dictionary = a.fine
	if fa.has("over"):
		return fa.over
	var out := PackedInt32Array()
	if not fa.has("xf") or String(fa.get("giant", "")) == "":
		return out   # (a man's own head ends at his jaw: nothing of it lies on the parts beside it)
	var va := a.vf * a.part_scale
	var key := "%s|%s|%s" % [String(fa.giant), str(snappedf(float(fa.get("hs", 1.0)), 0.0001)), str(snappedf(va, 0.00001))]
	if _head_over.has(key):
		out = _head_over[key]
	else:
		var ha := Vector3(a.grid) * va * 0.5
		var xf: Array = fa.xf
		for s in xf.size():
			var o: Vector3 = (xf[s] as Transform3D).origin
			if absf(o.x) > ha.x or absf(o.y) > ha.y or absf(o.z) > ha.z:
				out.append(s)
		_head_over[key] = out
	fa.over = out
	return out

## The fine voxels part `a` draws on the parts built jointed to it, by the voxel of that part each
## lies on with the joint at rest: {the part's name: {voxel of it: [fine voxels of a]}}. A fine
## voxel out of its own part's box lies on the part beside it if it is inside that part's box, or
## nearer to it than to its own (the neck a man's trunk draws up into the foot of his head, the
## slope of his shoulder round it, the cap of his shoulder over the top of his arm, his hips over
## the tops of his thighs, both sides of an elbow and a knee; a beast's mane over its shoulders),
## on the voxel of it nearest. Worked out once a build, a part and a size, when the first voxel of a
## part beside it goes.
static var _host_maps := {}
static func _hosts(a: VoxelPart) -> Dictionary:
	var fa: Dictionary = a.fine
	if fa.has("hosts"):
		return fa.hosts
	var over := _over(a)
	if over.is_empty():
		fa.hosts = {}
		return fa.hosts
	var va := a.vf * a.part_scale
	var key := "%s|%s|%s|%s" % [String(fa.get("build", "head:" + String(fa.get("giant", "")) + str(snappedf(float(fa.get("hs", 1.0)), 0.0001)))), String(a.part_name), str(snappedf(va, 0.00001)), str(a.grid)]
	if _host_maps.has(key):
		fa.hosts = _host_maps[key]
		return fa.hosts
	var ha := Vector3(a.grid) * va * 0.5
	var x0: Array = fa.get("xf0", fa.xf)
	# Where each part beside it lies, at rest: the hanging part's own frame in the frame of the part
	# it hangs from, its joint's two points one (a beast's parts are turned on one another at rest:
	# rest_on).
	var nb := []
	for b: VoxelPart in _beside(a):
		var child: VoxelPart = b if b.parent_part == a else a
		var turn: Basis = child.get_meta("rest_on") if child.has_meta("rest_on") else Basis.IDENTITY
		var hung := Transform3D(turn, child.pa - turn * child.ca)
		var vb := b.vf * b.part_scale
		nb.append([b, hung.affine_inverse() if child == b else hung, vb, Vector3(b.grid) * vb * 0.5, {}])
	var out := {}
	for s in over:
		var o: Vector3 = (x0[s] as Transform3D).origin
		var best := -1
		var host := -1
		var least := Vector3(maxf(0.0, absf(o.x) - ha.x), maxf(0.0, absf(o.y) - ha.y), maxf(0.0, absf(o.z) - ha.z)).length()   # (how far out of its own box)
		for k in nb.size():
			var b: VoxelPart = nb[k][0]
			var vb: float = nb[k][2]
			var hb: Vector3 = nb[k][3]
			var q: Vector3 = (nb[k][1] as Transform3D) * o
			var d := Vector3(maxf(0.0, absf(q.x) - hb.x), maxf(0.0, absf(q.y) - hb.y), maxf(0.0, absf(q.z) - hb.z)).length()
			if d >= least - 1e-5:
				continue
			# The voxel of it there: the one whose place the fine voxel is in (the nearest of its box,
			# from outside it), or, a sculpted part not filling its box, the nearest within two of that.
			var gb := b.grid
			var c: Vector3 = ((q + hb) / vb).floor()
			var ci := Vector3i(clampi(int(c.x), 0, gb.x - 1), clampi(int(c.y), 0, gb.y - 1), clampi(int(c.z), 0, gb.z - 1))
			var j := b._cell(ci.x, ci.y, ci.z)
			if j < 0:
				var near := INF
				for dx in range(-2, 3):
					for dy in range(-2, 3):
						for dz in range(-2, 3):
							var k2 := b._cell(ci.x + dx, ci.y + dy, ci.z + dz)
							if k2 < 0:
								continue
							var away := ((Vector3(ci.x + dx, ci.y + dy, ci.z + dz) + Vector3(0.5, 0.5, 0.5)) * vb - hb).distance_to(q)
							if away < near:
								near = away
								j = k2
				if j < 0:
					continue   # (none of its flesh near: its box is empty there)
				d = maxf(d, near - vb * 0.5)
				if d >= least - 1e-5:
					continue
			least = d
			best = k
			host = j
		if best < 0:
			continue
		var m: Dictionary = nb[best][4]
		if not m.has(host):
			m[host] = []
		(m[host] as Array).append(s)
	for e in nb:
		if not (e[4] as Dictionary).is_empty():
			out[String((e[0] as VoxelPart).part_name)] = e[4]
	_host_maps[key] = out
	fa.hosts = out
	return out

## A part's own copy of where its fine voxels are drawn (the build's are every man's of it): for a
## bruise's swelling (swell), and for what the parts beside it took of its skin (guests).
static func _own_places(fine: Dictionary) -> void:
	if not fine.has("xf0"):
		fine.xf0 = fine.xf
		fine.xf = (fine.xf as Array).duplicate()
		fine.swell = {}
	if not fine.has("gone"):
		fine.gone = {}

## Fine voxels `cells` of part `a` drawn (`there`) or not: those that lie on a part beside it
## (_hosts), with the flesh of that part they lie on. A fine voxel not drawn so stays not drawn
## whatever is done to its own part (a bruise's swelling, a voxel shown again) till it is drawn again.
static func _guest_set(a: VoxelPart, cells: Array, there: bool) -> void:
	var fine: Dictionary = a.fine
	var gone: Dictionary = fine.get("gone", {})
	var touched := false
	var par: PackedInt32Array = fine.par
	var drawn: bool = fine.get("mm") != null
	var xf: Array
	var xf0: Array
	var swell: Dictionary
	var away := Basis.from_scale(Vector3.ZERO)
	for s: int in cells:
		if there == not gone.has(s):
			continue
		if not fine.has("body"):
			# (A giant's own head: FineHead.shown leaves what is in `gone` not drawn.)
			if not fine.has("gone"):
				fine.gone = gone
			if there:
				gone.erase(s)
			else:
				gone[s] = true
			var hm: MultiMesh = fine.get("mm")
			if hm != null:
				var t: Transform3D = (fine.xf as Array)[s]
				var hj: int = par[s]
				hm.set_instance_transform(s, t if there and hj >= 0 and a.alive[hj] == 1 and not (fine.get("tucked", {}) as Dictionary).has(s) else Transform3D(Basis().scaled(Vector3.ZERO), t.origin))
			continue
		if not touched:
			touched = true
			_own_places(fine)
			gone = fine.gone
			xf = fine.xf
			xf0 = fine.xf0
			swell = fine.swell
		var x0: Transform3D = xf0[s]
		if there:
			gone.erase(s)
			swell.erase(s)
			xf[s] = x0
		else:
			gone[s] = true
			xf[s] = Transform3D(away, x0.origin)
		if drawn:
			var j: int = par[s]
			var at := _slot(fine, s)
			(at[0] as MultiMesh).set_instance_transform(at[1], at[2] if there and j >= 0 and a.alive[j] == 1 else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if touched and fine.has("far_mm"):
		fine.band_was = INF

## What is drawn where a blow took a voxel is gone, whichever part drew it (user: every part of the
## body of every gladiator, every figure and foe, can be destroyed, from every side, at every point).
## A part's skin runs on over its joints onto the parts beside it (_hosts): the neck is the trunk's,
## drawn up into the foot of the head, and it stood whole while the head's foot was hacked away
## inside it; so with the hips over a thigh's top, a shoulder, an elbow, a knee. The fine voxels the
## parts beside `p` draw on its voxels `indices` are not drawn while those voxels are gone, and are
## drawn again with them. Only the drawing: every voxel, every blow and every wound is as it was.
## (Not what a cut leaves on him as the limb's stump, VoxelPart.leave_on_stump: that is drawn on
## him still, the skin over it with it.)
static func guests(p: VoxelPart, indices: Array) -> void:
	if p.has_meta("stump_end"):
		return
	var whole: bool = p.alive_count >= p.fx.size()
	for a: VoxelPart in _beside(p):
		var fine: Dictionary = a.fine
		if fine.is_empty() or not fine.has("xf"):
			continue
		# (All of it there and none of that part's skin taken: nothing to do, as whenever a whole
		# man is drawn or dressed.)
		if whole and (fine.get("gone", {}) as Dictionary).is_empty():
			continue
		var m: Dictionary = _hosts(a).get(String(p.part_name), {})
		if m.is_empty():
			continue
		var joined := _joined(a, p)
		var al := p.alive
		var run := []   # (those drawn, or not, one after another, in one go)
		var there := false
		for i in indices:
			if not m.has(i):
				continue
			var now: bool = joined and al[i] == 1
			if now != there and not run.is_empty():
				_guest_set(a, run, there)
				run = []
			there = now
			run.append_array(m[i])
		if not run.is_empty():
			_guest_set(a, run, there)

## A limb cut off (or lost in an earlier fight): the skin the part it hung from drew on it goes
## with it, and the skin it drew on that part (user: voxels of a man hung in the air where his arm
## was cut off; none may, for any figure and any part cut off). Not the skin over what the cut left
## on him as the limb's stump (sever): those voxels are gone from the limb already.
static func parted(c: VoxelPart) -> void:
	inner_flesh_on(c)
	var q: VoxelPart = c.parent_part
	if q == null or not is_instance_valid(q):
		return
	inner_flesh_on(q)
	if not q.fine.is_empty() and q.fine.has("xf"):
		var m: Dictionary = _hosts(q).get(String(c.part_name), {})
		var off := []
		for j: int in m:
			if c.alive[j] == 1:
				off.append_array(m[j])
		_guest_set(q, off, false)
	if not c.fine.is_empty() and c.fine.has("xf"):
		var m2: Dictionary = _hosts(c).get(String(q.part_name), {})
		var off := []
		for j: int in m2:
			off.append_array(m2[j])
		_guest_set(c, off, false)
	shells_due(c)

## (Ordan) A leg cut off a robed wizard: the loose skirt it drew (cloth further than its build's shell_max off its box,
## FineBody._shell_map) is not carried off with it as a rigid block of robe - the skirt tears there, its share on the
## leg left behind (not drawn); the fitted cloth round the leg goes with the leg. Drawing only (CLAUDE.md: cloth damage
## never reads as a wound; the skirt is cloth, not a box). Returns how many fine voxels were let go.
static func skirt_tears(c: VoxelPart) -> int:
	var loose := loose_cloth(c)
	if not loose.is_empty():
		_guest_set(c, loose, false)
	return loose.size()

## (Ordan) The fine voxels of part `c`'s drawing that hang further than `out_m` (m; < 0: its build's shell_max) off its
## box: a wizard's loose cloth (his skirt, a wide sleeve), not skin on flesh. Empty where the build has no shell_max.
static func loose_cloth(c: VoxelPart, out_m := -1.0) -> Array:
	var fa: Dictionary = c.fine
	var loose := []
	if fa.is_empty() or not fa.has("xf"):
		return loose
	var mx := _loose_max(c, out_m)
	if mx == INF:
		return loose
	return (_loose_map(c, mx, 0) as Array).duplicate()
static func _loose_max(c: VoxelPart, out_m: float) -> float:
	return out_m * c.part_scale if out_m >= 0.0 else float((c.fine.get("d", {}) as Dictionary).get("shell_max", INF)) * c.part_scale

## Which they are, `mx` and more off its box; till `end` (us; 0: to the last of them), then null, and on from there when asked again.
static func _loose_map(c: VoxelPart, mx: float, end: int) -> Variant:
	var fa: Dictionary = c.fine
	if mx == INF or fa.is_empty() or not fa.has("xf"):
		return []
	# (The same cells for every man of this build and size: looked for once, BlowAhead.)
	var key := "%s|%s|%s|%s|%s" % [String(fa.get("build", "")).get_slice("~", 0), String(c.part_name), c.vf * c.part_scale, c.half_ext, mx]
	if not _loose_maps.has(key):
		var over: PackedInt32Array = fa.get("over", PackedInt32Array())
		var x0: Array = fa.get("xf0", fa.xf)
		var he := c.half_ext
		var half: Array = _loose_half.get(key, [0, []])
		var loose: Array = half[1]
		for k in range(int(half[0]), over.size()):
			if end > 0 and k & 63 == 63 and Time.get_ticks_usec() >= end:
				_loose_half[key] = [k, loose]
				return null
			if _box_away((x0[over[k]] as Transform3D).origin, he) > mx:
				loose.append(over[k])
		_loose_half.erase(key)
		_loose_maps[key] = loose
	return _loose_maps[key]
static var _loose_maps := {}
static var _loose_half := {}   # (begun ahead of the blows and not done: [how far, which so far])

## (Ordan) Fine voxels `cells` of part `a` drawn (`there`) or not: the show probes' stills put a wizard's robe out of the
## way of a cut face for a photo, and back (the drawing only).
static func show_cells(a: VoxelPart, cells: Array, there: bool) -> void:
	_guest_set(a, cells, there)

## --- Shells: colliders where the skin is --------------------------------------------------------------
## A man's sculpt stands out of the boxes his parts are made of: the deltoids and the trapezius, the
## slope from his neck to his shoulder, are drawn four to nine centimetres outside every collider he
## has, so a blade slashed across his shoulders went through them untouched and a blow from above
## landed on the head's box or the arm's, never on what was drawn (user: the trapezius is not
## destroyed by sword blows; it is very important that every voxel a gladiator is made of can be
## destroyed). Skin that far out of every collider of his is covered by shells, boxes of their own on
## the part that draws it (VoxelPart.skin_set), laid over it in bins of the part's fine voxel and
## kept to the skin still drawn: they go with it as the flesh it lies on is cut away. A blow on one
## is a blow on the part whose flesh the skin lies on (_hosts; VoxelPart.host_part), which is where
## it is cut, and the part's own box, its weight and its joints are as they were.
const SHELL_OUT := 0.02    # skin this far (m, at a man's size) or more from every collider of his
const SHELL_TRIM := 0.007  # a shell lies a little inside the skin, as a part's box (0.95) does
const SHELL_REACH := 4     # bins: how far from the skin the flesh it lies over is looked for
static var _shell_maps := {}

static func _box_away(o: Vector3, he: Vector3) -> float:
	return Vector3(maxf(0.0, absf(o.x) - he.x), maxf(0.0, absf(o.y) - he.y), maxf(0.0, absf(o.z) - he.z)).length()

## Where the skin of part `a` that no collider of his reaches lies, with the joints at rest (as
## _hosts reads them), in bins of the part's fine voxel: {at: the bins, host: each one's host part
## ("" its own), cells: the fine voxels in each, bsz}. Worked out once a build, a part and a size.
static func _shell_map(a: VoxelPart) -> Dictionary:
	var fa: Dictionary = a.fine
	var over: PackedInt32Array = fa.get("over", PackedInt32Array())
	if over.is_empty() or not fa.has("xf"):
		return {}
	var nbs := []
	var sig := ""
	for b: VoxelPart in _beside(a):
		var child: VoxelPart = b if b.parent_part == a else a
		var turn: Basis = child.get_meta("rest_on") if child.has_meta("rest_on") else Basis.IDENTITY
		var hung := Transform3D(turn, child.pa - turn * child.ca)
		nbs.append([hung.affine_inverse() if child == b else hung, b.half_ext])
		sig += "%s%s|" % [str(b.grid), str(b.half_ext)]
	var va := a.vf * a.part_scale
	var key := "%s|%s|%s|%s|%s" % [String(fa.get("build", "")), String(a.part_name), str(snappedf(va, 0.00001)), str(a.grid), sig]
	if _shell_maps.has(key):
		return _shell_maps[key]
	var host_of := {}
	var hosts: Dictionary = _hosts(a)
	for pn in hosts:
		for j in (hosts[pn] as Dictionary):
			for s in (hosts[pn][j] as Array):
				host_of[s] = String(pn)
	var x0: Array = fa.get("xf0", fa.xf)
	var out_d := SHELL_OUT * a.part_scale
	# (Ordan, a wizard's wide sleeve: cloth hanging further than this off every collider of his is loose cloth,
	# not skin on flesh; shelled, its boxes swung with the forearm into his own hips and the arm could not be
	# held up. A blade passes through it and is struck where it meets the arm. None set: every skin is shelled.)
	var out_max := float((fa.get("d", {}) as Dictionary).get("shell_max", INF)) * a.part_scale
	var at := []
	var host := PackedStringArray()
	var bin_cells := []
	var index := {}
	for s in over:
		var o: Vector3 = (x0[s] as Transform3D).origin
		var d := _box_away(o, a.half_ext)
		if d < out_d:
			continue
		for nb in nbs:
			d = minf(d, _box_away((nb[0] as Transform3D) * o, nb[1]))
			if d < out_d:
				break
		if d < out_d or d > out_max:
			continue
		var hn := String(host_of.get(s, ""))
		var bin := Vector3i(floori(o.x / va), floori(o.y / va), floori(o.z / va))
		var k := "%s|%d,%d,%d" % [hn, bin.x, bin.y, bin.z]
		if not index.has(k):
			index[k] = at.size()
			at.append(bin)
			host.append(hn)
			bin_cells.append([])
		(bin_cells[index[k]] as Array).append(s)
	var m := {"at": at, "host": host, "cells": bin_cells, "bsz": va}
	if not at.is_empty():
		# The bins that lie in a collider of his already, over the bounds of the skin's bins and a few
		# more (a wall), and for each bin of skin the bins between it and the nearest wall along one of
		# the three ways (what is laid between the skin and the flesh under it: a blade must not pass
		# between them): its fill.
		var lo: Vector3i = at[0]
		var hi: Vector3i = at[0]
		for b: Vector3i in at:
			lo = lo.min(b)
			hi = hi.max(b)
		lo -= Vector3i.ONE * (SHELL_REACH + 1)
		hi += Vector3i.ONE * (SHELL_REACH + 1)
		var dim := hi - lo + Vector3i.ONE
		var wall := PackedByteArray()
		wall.resize(dim.x * dim.y * dim.z)
		for z in dim.z:
			for y in dim.y:
				for x in dim.x:
					var c := (Vector3(lo + Vector3i(x, y, z)) + Vector3(0.5, 0.5, 0.5)) * va
					var d := _box_away(c, a.half_ext)
					if d > 0.5 * va:
						for nb in nbs:
							d = minf(d, _box_away((nb[0] as Transform3D) * c, nb[1]))
							if d <= 0.5 * va:
								break
					if d <= 0.5 * va:
						wall[x + dim.x * (y + dim.y * z)] = 1
		var at_gi := PackedInt32Array()
		var fill := []
		for b: Vector3i in at:
			var g := b - lo
			at_gi.append(g.x + dim.x * (g.y + dim.y * g.z))
			var best := []
			var best_n := SHELL_REACH + 1
			for dir in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var run := []
				var q := g
				var hit := false
				for step in SHELL_REACH:
					q += dir
					if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= dim.x or q.y >= dim.y or q.z >= dim.z:
						break
					var gi := q.x + dim.x * (q.y + dim.y * q.z)
					if wall[gi] == 1:
						hit = true
						break
					run.append(gi)
				if hit and run.size() < best_n:
					best = run
					best_n = run.size()
			fill.append(best)
		m["lo"] = lo
		m["dim"] = dim
		m["wall"] = wall
		m["gi"] = at_gi
		m["fill"] = fill
	_shell_maps[key] = m
	return m

## A man's part drawn: its shells laid over the skin it draws out of his colliders.
static func shells_make(p: VoxelPart) -> void:
	var fa: Dictionary = p.fine
	if not is_man(String(fa.get("build", ""))):
		return
	var m := _shell_map(p)
	if (m.get("at", []) as Array).is_empty():
		return
	fa.shell_map = m
	fa.shell_sig = -1
	shells_refresh(p)

## The shells as the skin still drawn over them leaves them: a bin stands while a fine voxel in it
## is drawn (its voxel there and the flesh it lies on, if that is another part's), the bins of a
## host laid in boxes. Nothing is done while the bins left are the ones there were.
static func shells_refresh(a: VoxelPart) -> void:
	var fa: Dictionary = a.fine
	var m: Dictionary = fa.get("shell_map", {})
	if m.is_empty():
		return
	var at: Array = m.at
	var host: PackedStringArray = m.host
	var cells: Array = m.cells
	var par: PackedInt32Array = fa.par
	var gone: Dictionary = fa.get("gone", {})
	var live := PackedByteArray()
	live.resize(at.size())
	for k in at.size():
		for s: int in (cells[k] as Array):
			var j := par[s]
			if j >= 0 and a.alive[j] == 1 and not gone.has(s):
				live[k] = 1
				break
	var sig: int = hash(live)
	if sig == int(fa.get("shell_sig", -1)):
		return
	fa.shell_sig = sig
	var by_host := {}
	for k in at.size():
		if live[k] == 1:
			if not by_host.has(host[k]):
				by_host[host[k]] = []
			(by_host[host[k]] as Array).append(k)
	var list := []
	var bsz: float = m.bsz
	var trim := SHELL_TRIM * a.part_scale
	var glo: Vector3i = m.lo
	var gdim: Vector3i = m.dim
	var gi_of: PackedInt32Array = m.gi
	var fill: Array = m.fill
	for hn in by_host:
		# This host's skin bins and the fill under each, laid in boxes.
		var sel: Array = by_host[hn]
		var grid := PackedByteArray()
		grid.resize(gdim.x * gdim.y * gdim.z)
		var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
		var hi := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
		for k: int in sel:
			var run: Array = [gi_of[k]] + (fill[k] as Array)
			for gi: int in run:
				grid[gi] = 1
				var gx := gi % gdim.x
				var gy := (gi / gdim.x) % gdim.y
				var gz := gi / (gdim.x * gdim.y)
				lo = Vector3i(mini(lo.x, gx), mini(lo.y, gy), mini(lo.z, gz))
				hi = Vector3i(maxi(hi.x, gx), maxi(hi.y, gy), maxi(hi.z, gz))
		var w := hi.x - lo.x + 1
		var h := hi.y - lo.y + 1
		var d := hi.z - lo.z + 1
		var solid := PackedByteArray()
		solid.resize(w * h * d)
		for z in d:
			for y in h:
				for x in w:
					if grid[(x + lo.x) + gdim.x * ((y + lo.y) + gdim.y * (z + lo.z))] == 1:
						solid[x + w * (y + h * z)] = 1
		var base := glo + lo
		for bx in Greedy.boxes(w, h, d, solid):
			# (A face is drawn in only where nothing of the shell is beyond it: boxes laid side by side
			# stay side by side.)
			var lo_f := Vector3(_shell_open(solid, w, h, d, bx, 0, -1), _shell_open(solid, w, h, d, bx, 1, -1), _shell_open(solid, w, h, d, bx, 2, -1)) * trim
			var hi_f := Vector3(_shell_open(solid, w, h, d, bx, 0, 1), _shell_open(solid, w, h, d, bx, 1, 1), _shell_open(solid, w, h, d, bx, 2, 1)) * trim
			var from := Vector3(base.x + bx[0], base.y + bx[1], base.z + bx[2]) * bsz + lo_f
			var size := Vector3(bx[3] - bx[0] + 1, bx[4] - bx[1] + 1, bx[5] - bx[2] + 1) * bsz - lo_f - hi_f
			list.append([AABB(from, size.max(Vector3.ONE * 0.004)), hn])
	a.skin_set(list)

## 1.0 if a face of box `bx` (axis 0..2, side -1 or 1) has a bin beside it that is not of the
## shell, else 0.0.
static func _shell_open(solid: PackedByteArray, w: int, h: int, d: int, bx, axis: int, side: int) -> float:
	var lo := [int(bx[0]), int(bx[1]), int(bx[2])]
	var hi := [int(bx[3]), int(bx[4]), int(bx[5])]
	var at: int = (lo[axis] - 1) if side < 0 else (hi[axis] + 1)
	var dims := [w, h, d]
	if at < 0 or at >= int(dims[axis]):
		return 1.0
	var a1 := (axis + 1) % 3
	var a2 := (axis + 2) % 3
	for u in range(lo[a1], hi[a1] + 1):
		for v in range(lo[a2], hi[a2] + 1):
			var c := [0, 0, 0]
			c[axis] = at
			c[a1] = u
			c[a2] = v
			if solid[c[0] + w * (c[1] + h * c[2])] == 0:
				return 1.0
	return 0.0

## Drawn skin changed over part `p` or the parts beside it (their skin lies on its flesh): their
## shells follow.
static func shells_due(p: VoxelPart) -> void:
	if p.fine.has("shell_map"):
		p.shells_due()
	for q: VoxelPart in _beside(p):
		if q.fine.has("shell_map"):
			q.shells_due()

## A part drawn anew, with wounds on him or a limb gone: its skin on the parts beside it, and
## theirs on it, as what is there of each now.
static func guests_anew(p: VoxelPart) -> void:
	for b: VoxelPart in _beside(p):
		var joined := _joined(p, b)
		if not joined or b.alive_count < b.fx.size():
			var m: Dictionary = _hosts(p).get(String(b.part_name), {})
			for j: int in m:
				if not joined or b.alive[j] == 0:
					_guest_set(p, m[j], false)
		if b.fine.is_empty() or not b.fine.has("xf"):
			continue
		if not joined or p.alive_count < p.fx.size() or not (b.fine.get("gone", {}) as Dictionary).is_empty():
			var m2: Dictionary = _hosts(b).get(String(p.part_name), {})
			for j: int in m2:
				_guest_set(b, m2[j], joined and p.alive[j] == 1)

## The fine voxels over voxels `voxels` of `p` that the parts beside it took (guests) stay not drawn
## after what moved or redrew them (a bruise's swelling works from where the build drew them).
static func _keep_gone(p: VoxelPart, voxels) -> void:
	var fine: Dictionary = p.fine
	var gone: Dictionary = fine.get("gone", {})
	if gone.is_empty():
		return
	var of: Dictionary = fine.of
	for i in voxels:
		if not of.has(i):
			continue
		for s: int in (of[i] as Array):
			if not gone.has(s):
				continue
			(fine.xf as Array)[s] = Transform3D(Basis.from_scale(Vector3.ZERO), ((fine.xf0 as Array)[s] as Transform3D).origin)
			if fine.get("mm") != null:
				var at := _slot(fine, s)
				(at[0] as MultiMesh).set_instance_transform(at[1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

## A giant of myth is drawn slimmer than his boxes (his build's sculpt): each part's collider is
## kept to it (VoxelPart.fit_to), layer by layer along the part, so that what strikes and is struck
## is what is drawn (user: a giant knocked a man down with nothing on screen touching him). In any
## look: the same fight in every look (the classic giant drawn as his voxels, a little fuller).
static func fit_giant(f) -> void:
	var bn := Physique.body_of(Physique.giant_of(f))
	if bn == "":
		return
	for p: VoxelPart in f.parts:
		if p == f.head or p.missing or p.prosthetic != "":
			continue
		var d := part_data(bn, String(p.part_name))
		if d.is_empty() or (d.sub as PackedInt32Array).size() != p.grid.x * p.grid.y * p.grid.z:
			continue
		var vox := p.vf * p.part_scale
		# (By the fit kept in his build, tools/gen_fine_body.py "fit": the boxes of the giant as he
		# was first sculpted. His skin sculpted anew since, smooth, a fighter's feet, is drawing
		# only: he strikes and is struck by the boxes he always had, to the last bit.)
		var kept := slabs_kept(p, d.get("fit", PackedInt32Array()), vox)
		p.fit_to(kept if not kept.is_empty() else slabs(p, _layout(p, d, bn + "|" + String(p.part_name) + "|" + str(snappedf(vox, 0.00001)), false)))

## A man's shins are cut to what his build draws, as a giant's limbs are (user, #444: "do for every character the check you do for the giant: that the hits on the enemies match where they are
## drawn"): the new look's men are drawn slimmer than the blocks they are made of, a calf most (a shin's box a hand wider than the calf on screen: 49% and 51% of the blows on a recruit's shins
## were struck where nothing was drawn, one in eight of all the blows on a man). Read off the build's sculpt, not off what is drawn, as the fight reads his outline (Fighter._outline): the same in
## every look, with a screen or without. The weight, the inertia and the joints stay the box's. A giant has his own fit (fit_giant), a beast its own (fit_beast). What is left alone is left for
## what a fight does with it, each measured by the suites that read it (the failing ones run again with the shin cut to every drawn inch, the foot too, and with the forearms cut as well):
##   - the foot (the lowest layer of the shin) keeps the block's width and depth: cut to the drawn foot (9.6 cm of the block's 21), kicks did 17 of harm each where 12 is the limit, a push
##     kick landed at none of four distances on a boar, the spikes of a trap hit none of his feet, a colossus took no hold of a man lying, a warhammer missed a man lying on the sand and a
##     lean was not learnt (tests/test_materials, test_push_kick, test_spectacle, test_stoop, test_fight, test_lean);
##   - his forearms, drawn slimmer than their blocks too (4 to 7% of the blows on them in the air), are not cut: with them cut a push kick landed on his thigh and not his belly, and kicks did
##     15 to 16 of harm each (tests/test_push_kick, test_materials);
##   - the thighs, the trunk, the head and the upper arms are drawn as they are made (nine tenths of their blocks), and the boxes stay.
const FIT_MAN_PARTS := ["shinL", "shinR"]
static func fit_man(f) -> void:
	if f is Beast or Physique.giant_of(f) != "" or not fit_on:
		return
	var bn := Physique.build_of(f)
	if not BUILDS.has(bn):
		return
	for p: VoxelPart in f.parts:
		if p.missing or p.prosthetic != "" or not FIT_MAN_PARTS.has(String(p.part_name)):
			continue
		var d := part_data(bn, String(p.part_name))
		if d.is_empty() or (d.sub as PackedInt32Array).size() != p.grid.x * p.grid.y * p.grid.z:
			continue
		var slabs := _keep_foot(p, slabs_of(p, d, SLAB_SAME_FIT))
		var vol := 0.0
		for sl: AABB in slabs:
			vol += sl.size.x * sl.size.y * sl.size.z
		if vol >= FIT_MAN_BELOW * p.half_ext.x * p.half_ext.y * p.half_ext.z * 8.0:
			continue   # (a build whose shin is drawn near its block keeps the block)
		p.fit_to(slabs)

## The slabs of a shin with its foot layer (the lowest along its line) at the block's width and depth.
static func _keep_foot(p: VoxelPart, slabs: Array) -> Array:
	var ax: int = p._root_axis()[0]
	var he := p.half_ext
	var out := slabs.duplicate()
	if out.is_empty():
		return out
	var low := 0
	for i in out.size():
		if (out[i] as AABB).position[ax] < (out[low] as AABB).position[ax]:
			low = i
	var sl: AABB = out[low]
	var pos := sl.position
	var size := sl.size
	for a in 3:
		if a != ax:
			pos[a] = -he[a]
			size[a] = he[a] * 2.0
	out[low] = AABB(pos, size)
	return out

## A beast's colliders are kept to the body its sculpt draws (user, #444): its hull stands out of its drawn body by a third in a boar, a bear, an elephant, and a third of the blows on
## the boar struck where nothing was drawn. A cell of a part's collider is solid where its sculpt draws and the flesh there is whole, or where it draws with no flesh under it
## (VoxelPart.fit_mask); only a part whose collider is not the body it draws is fitted, the others keep their boxes (a box costs a step). Read off the sculpt whichever look is drawn, as
## Beast._fit_insides reads it. Skin standing proud of the hide (fur, plates, plumes, a crest) is not struck: only the body is. The tail of one that flies is left whole: a dragon whose tail is
## cut to its sculpt does not take off to come at a man (0 of 8 starts closed 4 m of 10 in nine seconds, 4 of 8 with it whole: tests/test_gait), where every other part of it, and of all the
## others (four starts of each of the 27: the distance they closed within a metre of what they closed before, but for one start of a manticore's, which does not come at him in the same two of twelve
## starts with the fits and without), is as it was.
static func fit_beast(b) -> void:
	if not fit_on:
		return
	var species_ := String(b.species)
	var flies: bool = bool((Data.beasts.get(species_, {}) as Dictionary).get("flies", false))
	for p: VoxelPart in b.parts:
		if p.missing or p.prosthetic != "" or (flies and String(p.part_name).begins_with("tail")):
			continue
		var d := beast_data(species_, String(p.part_name))
		if d.is_empty() or not d.has("sub") or (d.sub as PackedInt32Array).size() != p.grid.x * p.grid.y * p.grid.z:
			continue
		var mask := mask_of(p, d)
		if differ(p, mask) >= FIT_DIFFER:
			p.fit_to([], mask)

static var fit_on := true   # (probes: off, to see what the colliders were)
## Two layers of a part's slabs are one box when their edges lie within this much of one another (m at a man's size): a giant's, as he was made; a man's, which are many more, a little
## coarser (49 boxes became 13 of them: the boxes cost a step each, and 2 cm lies within the cells a man is drawn in).
const SLAB_SAME := 0.012
const SLAB_SAME_FIT := 0.02
## A man's part is fitted when its slabs hold less than this share of its box.
const FIT_MAN_BELOW := 0.7
## A beast's part is fitted when this share of the cells of its collider lies where its sculpt draws nothing.
const FIT_DIFFER := 0.1

## The cells of a part's collider (VoxelPart.dims, as fit_collider indexes them) that its sculpt draws in: any voxel the sculpt draws something over (skin cells, or a voxel drawn whole), and any
## fine cell it lays, even past the part's own voxels.
static func mask_of(p: VoxelPart, d: Dictionary) -> PackedByteArray:
	var dims := p.dims
	var mask := PackedByteArray()
	mask.resize(dims.x * dims.y * dims.z)
	var res := Data.body_res
	var g := p.grid
	var sub: PackedInt32Array = d.sub
	for x in g.x:
		for y in g.y:
			for z in g.z:
				if sub[(x * g.y + y) * g.z + z] != 0:
					var c := x / res + dims.x * (y / res + dims.y * (z / res))
					if c >= 0 and c < mask.size():
						mask[c] = 1
	var cells: PackedInt32Array = d.cells
	var fr := 2 * res   # (a fine cell is half a voxel: four to a cell of the collider)
	for s in cells.size() / CELL:
		var o := s * CELL
		var cx := floori(float(cells[o]) / fr)
		var cy := floori(float(cells[o + 1]) / fr)
		var cz := floori(float(cells[o + 2]) / fr)
		if cx < 0 or cy < 0 or cz < 0 or cx >= dims.x or cy >= dims.y or cz >= dims.z:
			continue
		mask[cx + dims.x * (cy + dims.y * cz)] = 1
	return mask

## How much of a part's collider lies where its sculpt draws nothing: the cells of the collider that the sculpt does not draw in, over the cells of the collider (0 none, 1 all).
static func differ(p: VoxelPart, mask: PackedByteArray) -> float:
	var dims := p.dims
	var he := p.half_ext
	var sz := he * 2.0 / Vector3(dims)
	var boxes: Array = []
	if p.split:
		for cs in p.boxes:
			var bs: BoxShape3D = (cs as CollisionShape3D).shape
			boxes.append(AABB((cs as CollisionShape3D).position - bs.size * 0.5, bs.size))
	else:
		boxes.append(AABB(-he, he * 2.0))
	var cover := 0
	var air := 0
	for z in dims.z:
		for y in dims.y:
			for x in dims.x:
				var c := Vector3(x + 0.5, y + 0.5, z + 0.5) * sz - he
				for b: AABB in boxes:
					if b.has_point(c):
						cover += 1
						if mask[x + dims.x * (y + dims.y * z)] == 0:
							air += 1
						break
	return float(air) / float(maxi(1, cover))

## The slabs of a part (as `slabs`) straight from its sculpt's data, no layout built: each fine voxel's place is the corner it was sculpted at, and it counts where it lies over a voxel of the part.
static func slabs_of(p: VoxelPart, d: Dictionary, same := SLAB_SAME) -> Array:
	var ax: int = p._root_axis()[0]
	var n: int = p.dims[ax]
	var he := p.half_ext
	var cell: float = he[ax] * 2.0 / float(n)
	var vox := p.vf * p.part_scale
	var fsz := vox / 2.0
	var lo_p := -Vector3(p.grid) * vox * 0.5
	var cells: PackedInt32Array = d.cells
	var lo := []
	var hi := []
	for k in n:
		lo.append(Vector3.INF)
		hi.append(-Vector3.INF)
	var h := Vector3.ONE * fsz * 0.5
	for s in cells.size() / CELL:
		var o := s * CELL
		if p._cell(cells[o + 3], cells[o + 4], cells[o + 5]) < 0:
			continue
		var c := lo_p + (Vector3(cells[o], cells[o + 1], cells[o + 2]) + Vector3(0.5, 0.5, 0.5)) * fsz
		if absf(c[ax]) > he[ax]:
			continue   # (over the joint, on the part beside it)
		var k := clampi(int(floor((c[ax] + he[ax]) / cell)), 0, n - 1)
		lo[k] = (lo[k] as Vector3).min(c - h)
		hi[k] = (hi[k] as Vector3).max(c + h)
	return _slab_boxes(p, lo, hi, same)

## What is drawn of a part (its fine voxels that lie over a voxel of it), as boxes laid along it
## (own frame): one to each layer of its box along the line it hangs by, round what is drawn in
## that layer and never past the box, layers alike taken as one.
static func slabs(p: VoxelPart, L: Dictionary, same := SLAB_SAME) -> Array:
	var ax: int = p._root_axis()[0]
	var n: int = p.dims[ax]
	var he := p.half_ext
	var cell: float = he[ax] * 2.0 / float(n)
	var lo := []
	var hi := []
	for k in n:
		lo.append(Vector3.INF)
		hi.append(-Vector3.INF)
	var par: PackedInt32Array = L.par
	var xf: Array = L.xf
	var h := Vector3.ONE * float(L.fsz) * 0.5
	for s in par.size():
		if par[s] < 0:
			continue
		var c: Vector3 = (xf[s] as Transform3D).origin
		if absf(c[ax]) > he[ax]:
			continue   # (over the joint, on the part beside it: drawn with that one)
		var k := clampi(int(floor((c[ax] + he[ax]) / cell)), 0, n - 1)
		lo[k] = (lo[k] as Vector3).min(c - h)
		hi[k] = (hi[k] as Vector3).max(c + h)
	return _slab_boxes(p, lo, hi, same)

## The same boxes from a build's kept fit (`fit`: the axis of the part's line, then for each row
## of fine voxels along it its place and the least and the greatest places, the other two ways,
## of the fine voxels the giant was first sculpted in): each place made as _layout makes a fine
## voxel's and laid in its layer as slabs() lays it, so the boxes are the ones slabs() made of
## those fine voxels, to the last bit. Empty if the build keeps none (or for another line).
static func slabs_kept(p: VoxelPart, fit: PackedInt32Array, vox: float) -> Array:
	var ax: int = p._root_axis()[0]
	var n: int = p.dims[ax]
	if fit.size() < 6 or (fit.size() - 1) % 5 != 0 or fit[0] != ax:
		return []
	var he := p.half_ext
	var cell: float = he[ax] * 2.0 / float(n)
	var fsz := vox / 2.0
	var lo_p := -Vector3(p.grid) * vox * 0.5
	var h := Vector3.ONE * float(fsz) * 0.5
	var oa := 1 if ax == 0 else 0
	var ob := 1 if ax == 2 else 2
	var lo := []
	var hi := []
	for k in n:
		lo.append(Vector3.INF)
		hi.append(-Vector3.INF)
	for r in range(1, fit.size(), 5):
		var q0 := Vector3.ZERO
		var q1 := Vector3.ZERO
		q0[ax] = fit[r]
		q1[ax] = fit[r]
		q0[oa] = fit[r + 1]
		q0[ob] = fit[r + 2]
		q1[oa] = fit[r + 3]
		q1[ob] = fit[r + 4]
		var c0 := lo_p + (q0 + Vector3(0.5, 0.5, 0.5)) * fsz
		var c1 := lo_p + (q1 + Vector3(0.5, 0.5, 0.5)) * fsz
		if absf(c0[ax]) > he[ax]:
			continue   # (over the joint, on the part beside it)
		var k := clampi(int(floor((c0[ax] + he[ax]) / cell)), 0, n - 1)
		lo[k] = (lo[k] as Vector3).min(c0 - h)
		hi[k] = (hi[k] as Vector3).max(c1 + h)
	return _slab_boxes(p, lo, hi)

static func _slab_boxes(p: VoxelPart, lo: Array, hi: Array, same_within := SLAB_SAME) -> Array:
	var ax: int = p._root_axis()[0]
	var n: int = p.dims[ax]
	var he := p.half_ext
	var cell: float = he[ax] * 2.0 / float(n)
	var whole := AABB(-he, he * 2.0)
	var out := []
	for k in n:
		var layer := whole
		layer.position[ax] = -he[ax] + cell * k
		layer.size[ax] = cell
		var b := layer
		if (lo[k] as Vector3).x <= (hi[k] as Vector3).x:
			var cut := layer.intersection(AABB(lo[k], hi[k] - lo[k]))
			if cut.has_volume():
				cut.position[ax] = layer.position[ax]
				cut.size[ax] = cell
				b = cut
		# (The layer before it as good as the same across: the two one box.)
		if not out.is_empty():
			var last: AABB = out[out.size() - 1]
			var same := true
			for a in 3:
				if a != ax and (absf(last.position[a] - b.position[a]) > same_within * p.part_scale or absf(last.end[a] - b.end[a]) > same_within * p.part_scale):
					same = false
			if same:
				out[out.size() - 1] = last.merge(b)
				continue
		out.append(b)
	return out

## What a part of a build (or of a beast) is drawn with that is the same for every man of it,
## worked out once a build, a part and a size: each fine voxel's place, the voxel it lies over,
## its shade, the voxels' own map and which are drawn, and the drawing's buffer (the places and
## the kinds; the colours are each man's own). A man spawned in a tenth of the time.
static var _layouts := {}
static func _layout(p: VoxelPart, d: Dictionary, key: String, beast: bool) -> Dictionary:
	if _layouts.has(key):
		return _layouts[key]
	var g := p.grid
	var sub: PackedInt32Array = d.sub
	var res := 2
	var vox := p.vf * p.part_scale
	var fsz := vox / float(res)
	var lo := -Vector3(g) * vox * 0.5
	var cells: PackedInt32Array = d.cells
	var n := cells.size() / CELL
	var lps := p.local_positions()
	var hid := PackedByteArray()
	hid.resize(p.fx.size())
	var vxf := []
	vxf.resize(p.fx.size())
	var code := PackedInt32Array()
	code.resize(p.fx.size())
	for i in p.fx.size():
		var c := sub[(p.fx[i] * g.y + p.fy[i]) * g.z + p.fz[i]]
		code[i] = c
		if c == DEEP:
			vxf[i] = mapped(p, d, lps[i])
		else:
			hid[i] = 1
			vxf[i] = Transform3D(Basis().scaled(Vector3.ZERO), lps[i])
	var par := PackedInt32Array()
	par.resize(n)
	var shade := PackedFloat32Array()
	shade.resize(n)
	var cxf: Array = []
	cxf.resize(n)
	var of := {}
	var buf := PackedFloat32Array()
	buf.resize(n * 20)
	var far_out := 0    # how far out of the part's own grid its fine voxels lie, the furthest of them
	var over := PackedInt32Array()   # and which of them lie out of it at all (its skin run on over a joint: _over_map)
	for s in n:
		var out_of := 0
		for a in 3:
			var c := cells[s * CELL + a]
			out_of = maxi(out_of, maxi(-c, c - g[a] * res + 1))
		if out_of > 0:
			over.append(s)
		far_out = maxi(far_out, out_of)
	var pal: Array = d.get("palette", [])
	var cloth: Array = d.get("cloth", [])
	var cl: PackedInt32Array = d.get("cl", PackedInt32Array())
	var smooth := key.contains("|smooth")
	var skinned := key.contains("|geo")
	var grain_k := FineSmooth.GRAIN if skinned else 1.0
	for s in n:
		var o := s * CELL
		var j := p._cell(cells[o + 3], cells[o + 4], cells[o + 5])
		par[s] = j
		var lp := lo + (Vector3(cells[o], cells[o + 1], cells[o + 2]) + Vector3(0.5, 0.5, 0.5)) * fsz
		cxf[s] = Transform3D(Basis(), lp)
		var grain := 1.0 + (float(absi(hash(Vector3i(cells[o], cells[o + 1], cells[o + 2]))) % 1000) / 1000.0 - 0.5) * 0.05 * grain_k
		shade[s] = float(cells[o + 6]) / 200.0 * grain
		# (An Array, not a packed one: a packed array read out of the dictionary is a copy, and
		# what was appended to it never reached the dictionary.)
		if j >= 0:
			if not of.has(j):
				of[j] = []
			(of[j] as Array).append(s)
		var b := s * 20
		buf[b] = 1.0
		buf[b + 3] = lp.x
		buf[b + 5] = 1.0
		buf[b + 7] = lp.y
		buf[b + 10] = 1.0
		buf[b + 11] = lp.z
		# Its kind: the voxel's, or what the build paints there (VoxelPart.kind_data).
		var k: int = p.kinds[j] if j >= 0 else 0
		var paint := cells[o + 8]
		if paint & OWN_COLOUR:
			k = (paint >> 24) & 63
		elif paint > 0 and paint <= pal.size():
			k = int(pal[paint - 1][3])
		elif k == 1 and cloth.size() >= 4:
			k = int(cloth[3])
		elif not beast and k >= 6:
			k = 0
		if k == 2 and s < cl.size() and _skirts_floor(cl[s]):
			k = 8
		var cu := VoxelPart.kind_data(0 if k == 1 else k, cells[o + 7], 0)
		buf[b + 16] = cu.r
		buf[b + 17] = cu.g
		buf[b + 18] = cu.b
		buf[b + 19] = cu.a
	# The way a man's body faces at each fine voxel (FineSmooth: the smooth light), its ends at a
	# joint taken to run on: an upper arm's and a thigh's low end, the trunk's (the hips), a
	# forearm's, a shin's and a thigh's high one.
	var na := PackedFloat32Array()
	var skin: ShaderMaterial = null
	var jaw_corners := PackedFloat32Array()
	if smooth and beast:
		var made := _beast_smooth(d, cells, n, skinned)
		na = made[0]
		# Under the smooth skin its shape is drawn on its hide (as a man's body's lines are, below):
		# each fine voxel a tile of the tone the sculpt gave it, where it gave it one.
		var st: PackedByteArray = d.get("st", PackedByteArray())
		if skinned and st.size() == n:
			for s in n:
				if st[s] != 0:
					var grain := 1.0 + (float(absi(hash(Vector3i(cells[s * CELL], cells[s * CELL + 1], cells[s * CELL + 2]))) % 1000) / 1000.0 - 0.5) * 0.05 * grain_k
					shade[s] = maxf(0.3, 1.0 + (float(st[s]) / 200.0 - 1.0) * FineSmooth.LINES) * grain
		if skinned and not (made[1] as PackedFloat32Array).is_empty():
			skin = FineSmooth.skin(made[1], FineHead.material())
			# (A head's jaw is a drawing of its own, _jaw_on: its corners are picked out of these.)
			if not p.jaw_slot.is_empty():
				jaw_corners = made[1]
	elif smooth:
		var at := _fine_at(cells)
		# Under the smooth skin his body's lines are drawn on it (tools/gen_fine_body.py _details:
		# [fine voxel, its shade] by turns), each fine voxel a tile a shade darker or lighter.
		if skinned:
			var lines: PackedInt32Array = d.get("lines", PackedInt32Array())
			for li in range(0, lines.size() - 1, 2):
				var s: int = lines[li]
				if s >= 0 and s < n:
					var grain := 1.0 + (float(absi(hash(Vector3i(cells[s * CELL], cells[s * CELL + 1], cells[s * CELL + 2]))) % 1000) / 1000.0 - 0.5) * 0.05 * grain_k
					shade[s] = maxf(0.3, 1.0 + (float(lines[li + 1]) / 200.0 - 1.0) * FineSmooth.LINES) * grain
		var bn := key.get_slice("|", 0)
		var own := _smooth_solid(p, d, bn, vox)
		var sol := _smooth_joined(p, d, bn, vox)
		var reach := FineSmooth.REACH_TRUNK if String(p.part_name) == "torso" else FineSmooth.REACH
		var light := FineSmooth.blurred(sol, reach)
		# (The part's own ends, under the parts beside it, by its own shape: FineSmooth.corners.)
		var alone := is_same(own, sol)
		var own_light := light if alone else FineSmooth.blurred(own, reach)
		na = FineSmooth.ways(at, light, sol, own_light)
		if skinned:
			var shape := FineSmooth.blurred(sol, FineSmooth.GEO_REACH)
			skin = FineSmooth.skin(FineSmooth.corners(at, sol, shape, light, own, shape if alone else FineSmooth.blurred(own, FineSmooth.GEO_REACH), own_light), FineHead.material())
	var L := {"n": n, "fsz": fsz, "par": par, "shade": shade, "xf": cxf, "of": of, "buf": buf, "hid": hid, "vxf": vxf, "code": code, "na": na, "skin": skin, "jaw_corners": jaw_corners, "far_out": far_out, "over": over}
	_layouts[key] = L
	return L

## A beast's smooth skin (user: the gladiators' smooth skin on every monster and beast), which is
## worked out with its sculpt on the whole beast at rest (tools/gen_fine_beasts.py smooth_skin: a
## beast's parts are its skin shared out among them, no shut solids to work it out from here, and
## its skin has to run on across its joints): [the way each fine voxel faces (FineSmooth.ways), its
## corners' moves and ways (FineSmooth.corners; none unless `skinned`)]. `sw`: two bytes a fine
## voxel, its way (0xFFFF none). The corners of its fine voxels, each once in the order of their
## places: `sn` a bit each, whether it is on the skin; `sv` five bytes for each that is, its move's
## three (steps of 1/160 of a fine voxel about 128), its way's low eight bits, the high two (128:
## none). A corner under the skin is drawn where it is, lit as its cube.
static func _beast_smooth(d: Dictionary, cells: PackedInt32Array, n: int, skinned: bool) -> Array:
	var sw: PackedByteArray = d.sw
	var na := PackedFloat32Array()
	na.resize(n)
	for s in n:
		var c := sw[s * 2] | (sw[s * 2 + 1] << 8)
		na[s] = FineSmooth.NONE if c == 0xFFFF else 2.0 + float(c)
	var cd := PackedFloat32Array()
	if not skinned:
		return [na, cd]
	var keys := PackedInt64Array()
	keys.resize(n * 8)
	for s in n:
		var base := ((cells[s * CELL] + 64) * 1024 + cells[s * CELL + 1] + 64) * 1024 + cells[s * CELL + 2] + 64
		for c in 8:
			keys[s * 8 + c] = base + (c & 1) * 1048576 + ((c >> 1) & 1) * 1024 + ((c >> 2) & 1)
	var sorted := keys.duplicate()
	sorted.sort()
	var sn: PackedByteArray = d.sn
	var sv: PackedByteArray = d.sv
	# Each corner once, and where the five bytes of those on the skin are (-1: under it).
	var uniq := PackedInt64Array()
	var slot := PackedInt32Array()
	var last := -1
	var lit := 0
	for k in sorted:
		if k == last:
			continue
		last = k
		var i := uniq.size()
		uniq.append(k)
		if (i >> 3) < sn.size() and (sn[i >> 3] & (1 << (i & 7))) != 0:
			slot.append(lit)
			lit += 1
		else:
			slot.append(-1)
	if lit * 5 != sv.size():
		return [na, cd]   # (not this sculpt's: drawn as cubes, lit smooth)
	cd.resize(n * 32)
	for q in n * 8:
		var j := slot[uniq.bsearch(keys[q])]
		var o := q * 4
		if j < 0:
			cd[o + 3] = FineSmooth.NONE
			continue
		var b := j * 5
		cd[o] = float(sv[b] - 128) / 160.0
		cd[o + 1] = float(sv[b + 1] - 128) / 160.0
		cd[o + 2] = float(sv[b + 2] - 128) / 160.0
		cd[o + 3] = FineSmooth.NONE if (sv[b + 4] & 128) != 0 else 2.0 + float(sv[b + 3] | ((sv[b + 4] & 3) << 8))
	return [na, cd]

## A part's fine voxels (its cells' places), x y z by turns, as FineSmooth takes them.
static func _fine_at(cells: PackedInt32Array) -> PackedInt32Array:
	var n := cells.size() / CELL
	var at := PackedInt32Array()
	at.resize(n * 3)
	for s in n:
		at[s * 3] = cells[s * CELL]
		at[s * 3 + 1] = cells[s * CELL + 1]
		at[s * 3 + 2] = cells[s * CELL + 2]
	return at

## A part's own solid for the smooth skin (FineSmooth.solid: its fine voxels and what they close
## in), worked out once a build, a part and a size; and that with what is jointed onto the part
## beside it, by the joint (its thighs' tops under the trunk, the trunk over a thigh: FineSmooth.
## joined), each where it hangs at rest.
static var _solids := {}
static func _smooth_solid(p: VoxelPart, d: Dictionary, bn: String, vox: float) -> Dictionary:
	var key := "%s|%s|%s" % [bn, p.part_name, snappedf(vox, 0.00001)]
	if _solids.has(key):
		return _solids[key]
	var g := p.grid
	var sub: PackedInt32Array = d.sub
	var inner := PackedInt32Array()
	for i in p.fx.size():
		if sub[(p.fx[i] * g.y + p.fy[i]) * g.z + p.fz[i]] == DEEP:
			inner.append(p.fx[i])
			inner.append(p.fy[i])
			inner.append(p.fz[i])
	var pn := String(p.part_name)
	var sol := FineSmooth.solid(_fine_at(d.cells), inner, 2, pn.begins_with("upperArm") or pn.begins_with("thigh") or pn == "torso", pn.begins_with("forearm") or pn.begins_with("shin") or pn.begins_with("thigh"))
	_solids[key] = sol
	return sol

static func _smooth_joined(p: VoxelPart, d: Dictionary, bn: String, vox: float) -> Dictionary:
	var own := _smooth_solid(p, d, bn, vox)
	var f = p.fighter
	if f == null or not ("parts" in f):
		return own
	var fsz := vox / 2.0
	var lo_p := -Vector3(p.grid) * vox * 0.5
	var beside := []
	for q: VoxelPart in f.parts:
		if q == p or String(q.part_name) == "head":
			continue
		var child := q.parent_part == p
		if not child and p.parent_part != q:
			continue
		if not is_equal_approx(q.vf * q.part_scale, vox):
			continue
		var qd := part_data(bn, String(q.part_name))
		if qd.is_empty() or (qd.sub as PackedInt32Array).size() != q.grid.x * q.grid.y * q.grid.z:
			continue
		# (Where the other's own frame lies in this part's, at rest: its joint's two points one.)
		var off: Vector3 = (q.pa - q.ca) if child else (p.ca - p.pa)
		var joint: Vector3 = q.pa if child else p.ca
		var sh: Vector3 = (-Vector3(q.grid) * vox * 0.5 + off - lo_p) / fsz
		var limb: VoxelPart = q if child else p
		var r := maxf(limb.half_ext.x, limb.half_ext.z) / fsz * 1.3 + 3.0
		beside.append([_smooth_solid(q, qd, bn, vox), Vector3i(roundi(sh.x), roundi(sh.y), roundi(sh.z)), (joint - lo_p) / fsz, r])
	return FineSmooth.joined(own, beside)

## A biting head's lower jaw (VoxelPart.build_jaw): the fine voxels over its voxels drawn with it,
## turning on its hinge as it opens; its own voxels not drawn.
static func _jaw_on(p: VoxelPart) -> void:
	var fine: Dictionary = p.fine
	var mm: MultiMesh = fine.mm
	var par: PackedInt32Array = fine.par
	var cxf: Array = fine.xf
	var n := par.size()
	var jc := PackedInt32Array()
	jc.resize(n)
	var idx := []
	for s in n:
		jc[s] = -1
		if par[s] >= 0 and p.jaw_slot.has(par[s]):
			jc[s] = idx.size()
			idx.append(s)
	if idx.is_empty():
		# (No fine voxel over the jaw's own voxels: they are still not drawn in this look. Left
		# shown, they were a box of the classic head under a slender snout.)
		if p.jaw_mesh:
			p.jaw_mesh.visible = false
		return
	var off: Vector3 = p.jaw_pivot.position
	var jm := MultiMesh.new()
	jm.transform_format = MultiMesh.TRANSFORM_3D
	jm.use_colors = true
	jm.use_custom_data = true
	jm.mesh = mm.mesh
	jm.instance_count = idx.size()
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	for k in idx.size():
		var s: int = idx[k]
		var j := par[s]
		var t: Transform3D = cxf[s]
		jm.set_instance_transform(k, Transform3D(t.basis, t.origin - off) if p.alive[j] == 1 else none)
		jm.set_instance_color(k, mm.get_instance_color(s))
		jm.set_instance_custom_data(k, mm.get_instance_custom_data(s))
		mm.set_instance_transform(s, none)
	jm.custom_aabb = mm.custom_aabb
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = jm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	mi.custom_aabb = mm.custom_aabb
	mi.transparency = p.see_through
	p.add_child(mi)
	# Under the smooth skin the jaw's fine voxels have their corners as the head's have (a skin of
	# their own: the corners are read by each fine voxel's place in its drawing).
	var hc: PackedFloat32Array = fine.get("jaw_corners", PackedFloat32Array())
	if hc.size() == n * 32:
		var jcd := PackedFloat32Array()
		jcd.resize(idx.size() * 32)
		for k in idx.size():
			var s: int = idx[k]
			for q in 32:
				jcd[k * 32 + q] = hc[s * 32 + q]
		mi.material_override = FineSmooth.skin(jcd, FineHead.material())
	fine.jaw_mm = jm
	fine.jaw_mi = mi
	fine.jaw_cell = jc
	fine.jaw_off = off
	if p.jaw_mesh:
		p.jaw_mesh.visible = false

## Where fine voxel `s` is drawn: [its multimesh, its slot there, its place in it when shown].
static func _slot(fine: Dictionary, s: int) -> Array:
	var cxf: Array = fine.xf
	var jc: PackedInt32Array = fine.get("jaw_cell", PackedInt32Array())
	if jc.size() > s and jc[s] >= 0:
		var t: Transform3D = cxf[s]
		return [fine.jaw_mm, jc[s], Transform3D(t.basis, t.origin - (fine.jaw_off as Vector3))]
	var fs: PackedInt32Array = fine.get("far_slot", PackedInt32Array())
	if fs.size() > s and fs[s] >= 0:
		return [fine.far_mm, fs[s], cxf[s]]
	return [fine.mm, s, cxf[s]]

## Taken off (the look that drew it puts the part's own voxels back: Physique.dress).
static func clear(p: VoxelPart) -> void:
	if p.fine.is_empty() or not p.fine.has("body"):
		return
	dangle_off(p)
	if p.mmi:
		p.mmi.visible = true
	if p.dangle_mesh:
		p.dangle_mesh.visible = true
	if p.jaw_mesh:
		p.jaw_mesh.visible = true
	# (What was not written to its own boxes while they were out of sight under this look.)
	p.boxes_back()
	if not p.skin_shapes.is_empty():
		p.skin_set([])
	for k in ["mi", "wmi", "fmi", "jaw_mi"]:
		var mi = p.fine.get(k)
		if mi != null and is_instance_valid(mi):
			p.draw_with.erase(mi)
			mi.queue_free()
	p.fine = {}

## A fine voxel's colour in the look: his skin (lit as the muscles under it shade it), or the
## colour of the voxel it lies on where that is not skin (his loincloth, a strap).
static func _own(p: VoxelPart, j: int, k: float, sk_lin: Color, beast := false, paint := 0, d := {}) -> Color:
	var kd: int = p.kinds[j]
	# (A man's skin his own, lit the same all over; a beast's hide, scales or shell as it is
	# marked, voxel by voxel, BeastStyle; what a giant has on him his build's, Physique.)
	var c := sk_lin * SKIN_K if not beast and (kd == 0 or kd >= 6) else p.colors[j].srgb_to_linear()
	var pal: Array = d.get("palette", [])
	var cloth: Array = d.get("cloth", [])
	if paint & OWN_COLOUR:
		c = Color8((paint >> 16) & 255, (paint >> 8) & 255, paint & 255).srgb_to_linear()
	elif paint > 0 and paint <= pal.size():
		var e: Array = pal[paint - 1]
		var rgb := Color(float(e[0]), float(e[1]), float(e[2]))
		c = Color(sk_lin.r * rgb.r, sk_lin.g * rgb.g, sk_lin.b * rgb.b) * SKIN_K if int(e[4]) == 1 else rgb.srgb_to_linear()
	elif kd == 1 and cloth.size() >= 4:
		c = Color(float(cloth[0]), float(cloth[1]), float(cloth[2])).srgb_to_linear()
	return Color(c.r * k, c.g * k, c.b * k).linear_to_srgb()

## As it is drawn now: marked since the look was made (blood, a burn, a scar, the sand), the mark.
static func _color(p: VoxelPart, s: int, j: int) -> Color:
	var fine: Dictionary = p.fine
	if j < 0:
		return (fine.own as PackedColorArray)[s]
	var base: Dictionary = fine.base
	if base.has(j) and p.colors[j] != base[j]:
		var k: float = (fine.shade as PackedFloat32Array)[s]
		# Blood and nothing else on it: his own skin under the blood, as much of it as there is.
		var b0: Color = base[j]
		var t := _toward(b0, p.colors[j], VoxelPart.SMEAR)
		if t > 0.0 and _near(b0.lerp(VoxelPart.SMEAR, t), p.colors[j]):
			var bl := BLOOD.srgb_to_linear()
			var own: Color = (fine.own as PackedColorArray)[s]
			# (Ordan: a wizard's robe over the voxel soaks dark, it is not dyed blood red - a cut sleeve lay on the floor as a
			# ring of red. CLAUDE.md: cloth damage never reads as a wound.)
			if p.cloth_soak_reach > 0.0 and _cloth_cell(p, s):
				# (Its own hue kept, only darker: lerped toward the blood, a blue sleeve soaked read as a brown leather cuff.)
				return own.darkened(0.5 * t).lerp(Color(bl.r * k, bl.g * k, bl.b * k).linear_to_srgb(), 0.04 * t)
			return own.lerp(Color(bl.r * k, bl.g * k, bl.b * k).linear_to_srgb(), t)
		# (Ordan: a bruise is in the flesh. The robe over it kept the bruised skin's brown, and a struck sleeve was a brown bulb.)
		if p.cloth_soak_reach > 0.0 and _cloth_cell(p, s):
			var soaked := _bruised(b0, p.colors[j])
			if soaked >= 0.0 or _hangs(p, s) and (fine.get("tint", {}) as Dictionary).has(j):   # (nor does a sleeve that hangs free take the rim of the wound under it: HitChips._mark)
				return ((fine.own as PackedColorArray)[s]).darkened(0.5 * maxf(0.0, soaked))
		var c := p.colors[j].srgb_to_linear()
		return Color(c.r * k, c.g * k, c.b * k).linear_to_srgb()
	return (fine.own as PackedColorArray)[s]

## (Ordan) Whether fine voxel `s` is cloth that hangs off him, the skirt or a wide sleeve.
static func _hangs(p: VoxelPart, s: int) -> bool:
	var cl: PackedInt32Array = (p.fine.get("d", {}) as Dictionary).get("cl", PackedInt32Array())
	return s < cl.size() and (ClothLayout.cls(cl[s]) == ClothLayout.LOOSE or ClothLayout.cls(cl[s]) == ClothLayout.TRIM and ClothLayout.region(cl[s]) in [ClothLayout.R_BELL_R, ClothLayout.R_BELL_L])   # (its cuff with it)

## (Ordan) How much blood is in paint `c` laid over `b0` when it is nothing but bruise and blood in any order (-1: something else is).
static func _bruised(b0: Color, c: Color) -> float:
	var at := func(q: Color) -> Vector3: return Vector3(q.r - b0.r, q.g - b0.g, q.b - b0.b)
	var bruise: Vector3 = at.call(VoxelPart.BRUISE)
	var blood: Vector3 = at.call(VoxelPart.SMEAR)
	var d: Vector3 = at.call(c)
	var n := bruise.cross(blood)
	var nn := n.length_squared()
	if nn < 1e-6 or absf(d.dot(n)) / sqrt(nn) > 0.02:
		return -1.0
	var u := d.cross(blood).dot(n) / nn
	var t := bruise.cross(d).dot(n) / nn
	return clampf(t, 0.0, 1.0) if u > -0.02 and t > -0.02 and u + t < 1.02 else -1.0

## (Ordan) Whether part `p` is a wizard's limb, whose loose robe (sleeve, skirt) shows its lining from inside.
static func lined(p: VoxelPart) -> bool:
	return p.cloth_soak_reach > 0.0 and p.parent_part != null and not String(p.part_name).to_lower().ends_with("head")

## (Ordan) The flat underside of a wizard's skirt round his boot is painted as the boot is, and far off the leg. It is drawn as the robe's
## cloth, so the air he falls through takes it along with the hem: as leather it stayed behind, a striped disc round each ankle.
static func _skirts_floor(v: int) -> bool:
	return ClothLayout.region(v) == ClothLayout.R_SHAFT and ClothLayout.gap(v) >= ClothLayout.UNDERSIDE_GAP


## (Ordan) Whether fine voxel `s` of part `p` is painted as cloth (its build palette's kind 8: a wizard's robe).
static func _cloth_cell(p: VoxelPart, s: int) -> bool:
	var paint: int = (p.fine.cells as PackedInt32Array)[s * CELL + 8]
	if paint & OWN_COLOUR:
		return ((paint >> 24) & 63) == 8
	var pal: Array = (p.fine.get("d", {}) as Dictionary).get("palette", [])
	return paint > 0 and paint <= pal.size() and int(pal[paint - 1][3]) == 8

static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.03

static func _custom(p: VoxelPart, s: int, j: int, g: Vector2) -> Color:
	var cells: PackedInt32Array = p.fine.cells
	var k: int = p.kinds[j] if j >= 0 else 0
	var d: Dictionary = p.fine.get("d", {})
	var paint := cells[s * CELL + 8]
	var pal: Array = d.get("palette", [])
	var cloth: Array = d.get("cloth", [])
	if paint & OWN_COLOUR:
		k = (paint >> 24) & 63
	elif paint > 0 and paint <= pal.size():
		k = int(pal[paint - 1][3])
	elif k == 1 and cloth.size() >= 4:
		k = int(cloth[3])
	elif not p.fine.get("beast", false) and k >= 6:
		k = 0   # (a man's skin, over a voxel inside him)
	var cl: PackedInt32Array = d.get("cl", PackedInt32Array())
	if k == 2 and s < cl.size() and _skirts_floor(cl[s]):
		k = 8
	var c := VoxelPart.kind_data(0 if k == 1 else k, cells[s * CELL + 7], 0)
	c.g = g.x
	c.b = g.y
	# Fresh blood on it (and nothing else): wet, as much as there is blood, unless it burns.
	if g.x <= 0.0 and j >= 0:
		var b0 = (p.fine.base as Dictionary).get(j)
		if b0 != null and p.colors[j] != b0:
			var t := _toward(b0, p.colors[j], VoxelPart.SMEAR)
			if t > 0.12 and _near((b0 as Color).lerp(VoxelPart.SMEAR, t), p.colors[j]):
				c.g = -WET_SMEAR * t
	# Skin darkened by a blow (a bruise, blood dried on it), not poisoned: how much darker than it was (custom .b below nought,
	# `voxel_body.gdshader`'s BRUISE_GLOW): in the shade of his own shoulders a bruised back was drawn black, a square of it,
	# and read as a hole into him (the owner's video, #129).
	if g.y <= 0.0 and j >= 0 and k == 0:
		var b1 = (p.fine.base as Dictionary).get(j)
		if b1 != null and p.colors[j] != b1:
			c.b = -_darker(b1, p.colors[j])
	return c

## How much darker `b` is than `a` (0..1), by their light.
static func _darker(a: Color, b: Color) -> float:
	var la := a.r * 0.2126 + a.g * 0.7152 + a.b * 0.0722
	var lb := b.r * 0.2126 + b.g * 0.7152 + b.b * 0.0722
	return clampf(1.0 - lb / maxf(0.001, la), 0.0, 1.0)

## `xf` (the part's voxels as a look draws them) with those under the skin not drawn, nor those a
## wound bared (drawn as their eight cells).
static func masked(p: VoxelPart, xf: Array) -> Array:
	var hid: PackedByteArray = p.fine.get("hid", PackedByteArray())
	if xf.size() != hid.size():
		return xf
	var out := xf.duplicate()
	var wound: Dictionary = p.fine.wound
	for i in hid.size():
		if hid[i] == 1 or wound.has(i):
			out[i] = Transform3D(Basis().scaled(Vector3.ZERO), (out[i] as Transform3D).origin)
	return out

## The part's voxels shown or hidden (a blow knocking some out, one put back): the fine voxels over
## them with them, and the wound's cells round them.
static func shown(p: VoxelPart, indices: Array, on: bool) -> void:
	var fine: Dictionary = p.fine
	if cloth_sync.is_valid():
		cloth_sync.call(p)
	var nc = _core(fine)
	if nc != null:
		# (In the C++ core: the fine voxels put away or back, and which voxels to look at.)
		var looked: PackedInt32Array = nc.fine_show(p, PackedInt32Array(indices), on, true)
		if fine.has("far_mm"):
			fine.band_was = INF
		var wounds: Dictionary = fine.wound
		var bare := PackedInt32Array()
		var now := PackedInt32Array()
		for q in looked.size() / 2:
			var i := looked[q * 2]
			if looked[q * 2 + 1] == 1:
				if not wounds.has(i):
					now.append(i)
			elif wounds.has(i):
				# (In the order they were met: a cell's place left by one is the next one's.)
				if not now.is_empty():
					_expose_all(p, now)
					bare.append_array(now)
					now.clear()
				_cover(p, i)
		if not now.is_empty():
			_expose_all(p, now)
			bare.append_array(now)
		_wounds(p, bare, 0)
		_fill(p, indices, on)
		_crater_glow(p)
		return
	var of: Dictionary = fine.of
	var mm: MultiMesh = fine.get("mm")
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	var near := {}
	for i in indices:
		if i < 0 or i >= p.fx.size():
			continue
		near[i] = true
		for dd in VoxelPart.AO_FACES:
			var q: Vector3i = Vector3i(p.fx[i], p.fy[i], p.fz[i]) + (dd[0] as Vector3i)
			var k := p._cell(q.x, q.y, q.z)
			if k >= 0:
				near[k] = true
		if mm == null or not of.has(i):
			continue
		var up: bool = on and p.alive[i] == 1
		for s in (of[i] as Array):
			var at := _slot(fine, s)
			(at[0] as MultiMesh).set_instance_transform(at[1], at[2] if up else none)
	if fine.has("far_mm"):
		fine.band_was = INF
	# What a wound bares (or a voxel put back covers again).
	# (Bared, a voxel wholly inside him is drawn as its cells, as any other.)
	for i in near:
		if p.alive[i] == 1 and _open(p, i):
			_expose(p, i)
		elif fine.wound.has(i):
			_cover(p, i)
	_fill(p, indices, on)
	_crater_glow(p)

## A cell as a MultiMesh holds it (its place, its colour, its data: 20 numbers), onto `buf`.
static func put_cell(buf: PackedFloat32Array, t: Transform3D, col: Color, cu: Color) -> void:
	var b := t.basis
	buf.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, col.r, col.g, col.b, col.a, cu.r, cu.g, cu.b, cu.a])

## What the fine look drew of voxels `idx` of the part, cut off it as one piece (VoxelPart.
## piece_cells): the skin's fine voxels over each as they are drawn (his own colours, the blood
## and the dirt on them), and where the cut bares a voxel (a voxel of the part beside it is not of
## the piece) its eight half cells as deep in him as they lie, fat, flesh, an organ, bone, as a
## wound in him is drawn (_write_wound). {buf, mesh}.
static func taken(p: VoxelPart, idx: PackedInt32Array) -> Dictionary:
	var fine: Dictionary = p.fine
	var nc = _core(fine)
	if nc != null:
		var tp := dimensions()
		var cut: PackedFloat32Array = nc.fine_taken(p, idx, int(tp.get("res", 2)), int(tp.get("margin", 10)))
		cut = _bone_flesh_buf(p, cut)
		return {"buf": cut, "mesh": _box(fine.fsz)} if not cut.is_empty() else {}
	var of: Dictionary = fine.of
	var cxf: Array = fine.xf
	var par: PackedInt32Array = fine.par
	var na: PackedFloat32Array = fine.get("na", PackedFloat32Array())
	var code: PackedInt32Array = fine.code
	var fsz: float = fine.fsz
	var drawn: bool = fine.get("mm") != null
	var lps := p.local_positions()
	var n := p.fx.size()
	var mine := PackedByteArray()   # the piece's own voxels
	mine.resize(n)
	for i in idx:
		if i >= 0 and i < n:
			mine[i] = 1
	var cm := p.cell_map()
	var gx := p.grid.x
	var gy := p.grid.y
	var gz := p.grid.z
	var buf := PackedFloat32Array()
	for i in idx:
		if i < 0 or i >= n:
			continue
		var skin := 0
		for s in (of.get(i, []) as Array):
			var col: Color
			var cu: Color
			if drawn:
				var at := _slot(fine, s)
				col = (at[0] as MultiMesh).get_instance_color(at[1])
				cu = (at[0] as MultiMesh).get_instance_custom_data(at[1])
			else:
				col = _color(p, s, par[s])
				col.a = na[s] if na.size() == cxf.size() else 1.0
				cu = _custom(p, s, par[s], p.glowing.get(i, Vector2.ZERO))
			put_cell(buf, cxf[s], col, cu)
			skin += 1
		# Bared by the cut: a voxel of the part beside it that is not of the piece (left on him,
		# or gone before: an older wound).
		var x := p.fx[i]
		var y := p.fy[i]
		var z := p.fz[i]
		var bared := skin == 0
		if not bared:
			var at := (x * gy + y) * gz + z
			bared = (x > 0 and cm[at - gy * gz] > 0 and mine[cm[at - gy * gz] - 1] == 0) \
				or (x < gx - 1 and cm[at + gy * gz] > 0 and mine[cm[at + gy * gz] - 1] == 0) \
				or (y > 0 and cm[at - gz] > 0 and mine[cm[at - gz] - 1] == 0) \
				or (y < gy - 1 and cm[at + gz] > 0 and mine[cm[at + gz] - 1] == 0) \
				or (z > 0 and cm[at - 1] > 0 and mine[cm[at - 1] - 1] == 0) \
				or (z < gz - 1 and cm[at + 1] > 0 and mine[cm[at + 1] - 1] == 0)
		if not bared:
			continue
		var cd := code[i]
		if cd == 0:
			continue
		var kk := k_at(p, fine.d, lps[i])
		var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
		var healed := p.scarred.has(i)
		for k in 8:
			var cc := (cd >> (2 * k)) & 3
			# (His skin there is drawn already, as it was on him.)
			if cc == 0 or (cc == 1 and skin > 0):
				continue
			var at := lps[i] + (Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)) * fsz
			var kd := 0 if cc == 1 else (6 if neck_spine(p, i, k) else (9 if cc == 2 or p.kinds[i] <= 2 or bone_flesh(p, i, k) else int(p.kinds[i])))
			var cu := VoxelPart.kind_data(kd, 0, 0)
			cu.g = g.x if g.x > 0.0 or healed else -(WET_BONE if kd == 6 else float(WET[cc]))
			cu.b = g.y
			put_cell(buf, Transform3D(Basis.from_scale(Vector3(kk, 1.0, kk)), Vector3(at.x * kk, at.y, at.z * kk)), wound_color(p, i, k, cc), cu)
	return {"buf": buf, "mesh": _box(fsz)} if not buf.is_empty() else {}

## A wound that has grown to a crater lights what it bares (CRATER_VOXELS): the wound's cells are drawn with the shader's bare_glow (a beast's always are, a little: BARE_GLOW; more in a crater).
static func _crater_glow(p: VoxelPart) -> void:
	var fine: Dictionary = p.fine
	if (fine.wound as Dictionary).size() < (CRATER_VOXELS_BEAST if fine.get("beast", false) else CRATER_VOXELS):
		return
	var mi = fine.get("wmi")
	if mi == null or not is_instance_valid(mi) or fine.get("crater") == mi:
		return
	fine.crater = mi   # (the wound's drawing it was set on: a drawing made anew is lit anew)
	(mi as GeometryInstance3D).set_instance_shader_parameter("bare_glow", CRATER_GLOW_BEAST if fine.get("beast", false) else CRATER_GLOW)

## --- The flesh behind a wound -------------------------------------------------------------------------
## (Ordan: bodies are never hollow.) A wound bares the voxels face to face with those it took, each drawn where the map of his
## slender body has it (`mapped`). That map draws them closer to his middle than the robe over them, and not all alike: between the
## bared cells and the robe's torn edge, and in slits between the cells themselves, one saw past them into the empty shell, the
## inside of his robe or clean through him, though every voxel there lived. So the living voxels round what is gone are drawn as
## well, each as one box of its fat and flesh (never its skin: it stays under the robe), a little large, so that no slit is left
## between them. Only the drawing. In a limb drawn bent at a break it goes round the bend as the bared cells do (_lay_fill).
const FILL_NEAR := 1      # voxels: this far from a voxel gone, every one
const FILL_SKIN := 4      # and this far those just under his skin (seen past the robe's edge, along him)
const FILL_BIG := 1.14
const FILL_DARK := 0.3    # darker than what a wound bares: it lies deeper

## Where the flesh of living voxel `i` behind a wound is drawn: the box round its cells that are not skin (none: an empty one).
static func fill_at(p: VoxelPart, i: int) -> Transform3D:
	var code: int = (p.fine.code as PackedInt32Array)[i]
	var fsz: float = p.fine.fsz
	var c := p.local_positions()[i]
	var size := Vector3.ONE * 2.0
	if code != DEEP:
		var lo := Vector3.ONE * 2.0
		var hi := Vector3.ZERO
		for k in 8:
			if (code >> (2 * k)) & 3 >= 2:
				var q := Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1))
				lo = lo.min(q)
				hi = hi.max(q + Vector3.ONE)
		if hi.x <= lo.x:
			return Transform3D(Basis.from_scale(Vector3.ZERO), c)
		size = hi - lo
		c += ((lo + hi) * 0.5 - Vector3.ONE) * fsz
	var look := _fill_look(p)
	var k: float = look.k[i] if look.said[i] == 1 and float(look.vox) == p.vf * p.part_scale else k_at(p, p.fine.d, c)   # (worked out when it was asked: _shut_in)
	var t := Transform3D(Basis.from_scale(Vector3(k, 1.0, k) * (FILL_BIG if code == DEEP else 1.0)), Vector3(c.x * k, c.y, c.z * k))
	t.basis = t.basis * Basis.from_scale(size)
	return t

## What `_may_fill` reads of a part, made once a build, a part and a size (as he is built, not in the first blow): its skin and robe as
## a grid of fine voxels, the rows where his skin is bare, and what was answered so far.
const FILL_PAD := 16
static var _fill_looks := {}
static func _fill_look(p: VoxelPart) -> Dictionary:
	var fine: Dictionary = p.fine
	if fine.has("flook"):
		return fine.flook
	var key := "%s|%s|%s" % [String(fine.build).get_slice("~", 0), p.part_name, snappedf(p.vf * p.part_scale, 0.00001)]
	if not _fill_looks.has(key):
		var cells: PackedInt32Array = fine.cells
		var dim := p.grid * 2 + Vector3i.ONE * FILL_PAD * 2
		var skin := PackedByteArray()
		skin.resize(dim.x * dim.y * dim.z)
		var bare_rows := {}
		for s in range(0, cells.size(), CELL):
			var x := cells[s] + FILL_PAD
			var y := cells[s + 1] + FILL_PAD
			var z := cells[s + 2] + FILL_PAD
			if x >= 0 and y >= 0 and z >= 0 and x < dim.x and y < dim.y and z < dim.z:
				skin[(x * dim.y + y) * dim.z + z] = 1
			if cells[s + 8] == 1:
				bare_rows[cells[s + 1]] = true
		var said := PackedByteArray()
		said.resize(p.fx.size())
		said.fill(2)
		# (All `_shut_in` reads, so that it is asked ahead of the blows with no part at hand: _fill_ahead. Shared, never changed.)
		var ks := PackedFloat64Array()
		ks.resize(p.fx.size())
		_fill_looks[key] = {"skin": skin, "dim": dim, "bare_rows": bare_rows, "said": said, "k": ks, "d": fine.d, "code": fine.code, "fx": p.fx, "fy": p.fy, "fz": p.fz,
			"lps": p.local_positions(), "cm": p.cellmap, "grid": p.grid, "fsz": float(fine.fsz), "vox": p.vf * p.part_scale}
	fine.flook = _fill_looks[key]
	return fine.flook

## Whether living voxel `i` may be drawn behind a wound (asked of each once): only where his own skin or robe closes it in, outward
## from his middle, and at the part's ends along it. At a shoulder the trunk's own voxels lie under the sleeve of the arm, mapped
## anywhere: drawn, they stood out through it.
static func _may_fill(p: VoxelPart, i: int) -> bool:
	var look := _fill_look(p)
	var said: int = look.said[i]
	if said == 2:
		said = int(_shut_in(i, look))
		look.said[i] = said
	return said == 1

static func _loose_ahead(end: int, of: WeakRef) -> bool:
	var p = of.get_ref()
	if p == null:
		return true
	return _loose_map(p, _loose_max(p, -1.0), end) != null

## All of a look's voxels asked ahead of the blows, those under his skin first (they are asked about from further off): until `end`
## (us), on from where it stood. Whether all are.
static func _fill_ahead(end: int, look: Dictionary) -> bool:
	var at: int = look.get("at", 0)
	var said: PackedByteArray = look.said   # (read only: written through `look`, so that it stays one array)
	var code: PackedInt32Array = look.code
	var n := code.size()
	while at < 2 * n:
		var i := at % n
		if (code[i] == DEEP) == (at >= n) and said[i] == 2:
			look.said[i] = int(_shut_in(i, look))
			if Time.get_ticks_usec() >= end:
				look["at"] = at + 1
				return false
		at += 1
	look["at"] = at
	return true

## The box round the cells of a voxel that are not skin, by the voxel's code: [its size, its middle from the voxel's, in fine voxels]; empty for none.
static var _flesh_boxes := {}
static func _flesh_box(code: int) -> Array:
	if not _flesh_boxes.has(code):
		var lo := Vector3.ONE * 2.0
		var hi := Vector3.ZERO
		for k in 8:
			if (code >> (2 * k)) & 3 >= 2:
				var q := Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1))
				lo = lo.min(q)
				hi = hi.max(q + Vector3.ONE)
		_flesh_boxes[code] = [] if hi.x <= lo.x else [hi - lo, (lo + hi) * 0.5 - Vector3.ONE]
	return _flesh_boxes[code]

## k_at (the same sum) of a look.
static func _look_k(look: Dictionary, q: Vector3) -> float:
	var d: Dictionary = look.d
	var kt: PackedFloat32Array = d.k
	var rows: int = d.rows
	var na: int = d.na
	var vox: float = look.vox
	var grid := dimensions()
	var fsz := vox / float(int(grid.get("res", 2)))
	var ylo := -float((look.grid as Vector3i).y) * vox * 0.5 - float(int(grid.get("margin", 10))) * fsz
	var fr := clampf((q.y - ylo) / fsz - 0.5, 0.0, float(rows - 1))
	var r0 := int(floorf(fr))
	var r1 := mini(r0 + 1, rows - 1)
	var wr := fr - float(r0)
	var fa := (atan2(q.z, q.x) + PI) / TAU * float(na) - 0.5
	var a0f := floorf(fa)
	var wa := fa - a0f
	var a0 := posmod(int(a0f), na)
	var a1 := (a0 + 1) % na
	var k0 := kt[r0 * na + a0] * (1.0 - wa) + kt[r0 * na + a1] * wa
	var k1 := kt[r1 * na + a0] * (1.0 - wa) + kt[r1 * na + a1] * wa
	return k0 * (1.0 - wr) + k1 * wr

static func _shut_in(i: int, look: Dictionary) -> bool:
	var code: int = (look.code as PackedInt32Array)[i]
	# (The quick questions first: each one's no is the answer. None of its cells flesh: nothing to draw.)
	var box := Vector3.ONE * 2.0
	var fsz: float = look.fsz
	var lp: Vector3 = (look.lps as PackedVector3Array)[i]
	var c := lp
	if code != DEEP:
		var fb := _flesh_box(code)
		if fb.is_empty():
			return false
		box = fb[0]
		c += (fb[1] as Vector3) * fsz
	var g: Vector3i = look.grid
	# (Where his own skin is bare, a wrist or the neck, no robe stands off him: the wound's own cells are enough.)
	var row := floori((Vector3(0.0, c.y, 0.0) / fsz + Vector3(g)).y)   # (in fine voxels)
	var bare_rows: Dictionary = look.bare_rows
	if bare_rows.has(row) or bare_rows.has(row + 1) or bare_rows.has(row - 1):
		return false
	# The ways out of him: outward from his middle (below), and where the part has no voxel beside this one.
	var cm: PackedInt32Array = look.cm
	var x := (look.fx as PackedInt32Array)[i]
	var y := (look.fy as PackedInt32Array)[i]
	var z := (look.fz as PackedInt32Array)[i]
	var ways := [Vector3.ZERO]
	for dd in VoxelPart.AO_FACES:
		var q: Vector3i = dd[0]
		var qx := x + q.x
		var qy := y + q.y
		var qz := z + q.z
		if qx < 0 or qy < 0 or qz < 0 or qx >= g.x or qy >= g.y or qz >= g.z or cm[(qx * g.y + qy) * g.z + qz] <= 0:
			if code == DEEP:
				return false   # (the face the next part is jointed on: no skin of this one over it)
			ways.append(Vector3(q))
	# (Where the map draws him wider than his voxels, at the shoulders, they overlap: no slit, and no room under the sleeve.)
	var k := _look_k(look, lp)
	if k > 1.0:
		return false
	if code != DEEP:
		k = _look_k(look, c)
	var wide := Vector3(k, 1.0, k) * (FILL_BIG if code == DEEP else 1.0) * box
	if wide.x <= 0.0:
		return false
	look.k[i] = k
	var to := Vector3(c.x * k, c.y, c.z * k)
	var at := to / fsz + Vector3(g)   # (in fine voxels)
	ways[0] = Vector3(to.x, 0.0, to.z).normalized()
	var skin: PackedByteArray = look.skin
	var dim: Vector3i = look.dim
	var half := maxf(wide.x, wide.z) * 0.5
	for w: Vector3 in ways:
		var met := false
		for n in 30:
			var f := (at + w * (n * 0.5 + half)).floor()
			var cx := int(f.x) + FILL_PAD
			var cy := int(f.y) + FILL_PAD
			var cz := int(f.z) + FILL_PAD
			if cx < 0 or cy < 0 or cz < 0 or cx >= dim.x or cy >= dim.y or cz >= dim.z:
				break
			if skin[(cx * dim.y + cy) * dim.z + cz] == 1:
				met = true
				break
		if not met:
			return false
	return true

## Where a part has a voxel that is not wholly deep in him: a number for each row along z (x, then y), a bit a place. Kept with what
## `_may_fill` reads of the part: made once a build, a part and a size.
static func _fill_rows(p: VoxelPart) -> PackedInt64Array:
	var look := _fill_look(p)
	if not look.has("rows"):
		var code: PackedInt32Array = p.fine.code
		var out := PackedInt64Array()
		out.resize(p.grid.x * p.grid.y)
		for i in p.fx.size():
			if code[i] != DEEP:
				out[p.fx[i] * p.grid.y + p.fy[i]] |= 1 << p.fz[i]
		look["rows"] = out
	return look.rows

## The flesh behind his wounds follows voxels `indices` gone (or come back, `anew`: all of it worked out again).
static func _fill(p: VoxelPart, indices, anew: bool) -> void:
	var fine: Dictionary = p.fine
	if fine.get("beast", false) or not (fine.d as Dictionary).has("k"):
		return
	if not fine.has("fill"):
		fine.fill = {}
		fine.ffree = []
		fine.fn = 0
	var fill: Dictionary = fine.fill
	var wound: Dictionary = fine.wound
	if anew:
		for i in fill.keys():
			_fill_off(p, i)
		indices = range(p.fx.size())
	var code: PackedInt32Array = fine.code
	var cm := p.cell_map()
	var g := p.grid
	var done := {}
	var fresh := []
	var al := p.alive
	var n := p.fx.size()
	var pfx := p.fx
	var pfy := p.fy
	var pfz := p.fz
	# (Each place is looked at once a blow, however many of the voxels gone it lies near, in the order it was met: the rows along z
	# are bits of one number. Looked at anew for each of them, a fist's width of voxels gone was ten milliseconds of this.)
	var rows := g.y <= 62 and g.z <= 62
	var said: PackedByteArray = _fill_look(p).said   # (0 never, 1 may be drawn, 2 not asked yet: _may_fill)
	var shallow: PackedInt64Array = _fill_rows(p) if rows else PackedInt64Array()
	var nbz := (g.z >> 1) + 1
	var was := PackedInt64Array()    # row -> the places along it met so far
	var was_mid := PackedInt64Array()
	var did := PackedInt64Array()    # (x, the block's z) -> the rows gone over for it, a bit a y
	var did_mid := PackedInt64Array()
	if rows:
		was.resize(g.x * g.y)
		was_mid.resize(g.x * g.y)
		did.resize(g.x * nbz)
		did_mid.resize(g.x * nbz)
	for i in indices:
		if i < 0 or i >= n or al[i] == 1:
			continue
		# (Taken two by two: what one of the eight has near it the others have.)
		var bx := pfx[i] >> 1
		var by := pfy[i] >> 1
		var bz := pfz[i] >> 1
		var b := (bx << 40) | (by << 20) | bz
		if done.has(b):
			continue
		done[b] = true
		var x0 := maxi(0, bx * 2 - FILL_SKIN)
		var y0 := maxi(0, by * 2 - FILL_SKIN)
		var z0 := maxi(0, bz * 2 - FILL_SKIN)
		var x1 := mini(g.x - 1, bx * 2 + FILL_SKIN + 1)
		var y1 := mini(g.y - 1, by * 2 + FILL_SKIN + 1)
		var z1 := mini(g.z - 1, bz * 2 + FILL_SKIN + 1)
		var mx0 := bx * 2 - FILL_NEAR
		var mx1 := bx * 2 + FILL_NEAR + 1
		var my0 := by * 2 - FILL_NEAR
		var my1 := by * 2 + FILL_NEAR + 1
		var mz0 := bz * 2 - FILL_NEAR
		var mz1 := bz * 2 + FILL_NEAR + 1
		if rows:
			var ways := ((1 << (y1 - y0 + 1)) - 1) << y0
			var ways_mid := ((1 << (mini(my1, y1) - maxi(my0, y0) + 1)) - 1) << maxi(my0, y0)
			var along := ((1 << (z1 - z0 + 1)) - 1) << z0
			var along_mid := ((1 << (mini(mz1, z1) - maxi(mz0, z0) + 1)) - 1) << maxi(mz0, z0)
			for x in range(x0, x1 + 1):
				var at := x * nbz + bz
				var ys := ways & ~did[at]
				did[at] |= ways
				var ys_mid := 0
				if x >= mx0 and x <= mx1:
					ys_mid = ways_mid & ~did_mid[at]
					did_mid[at] |= ways_mid
				var todo := ys | ys_mid
				if todo == 0:
					continue
				for y in range(y0, y1 + 1):
					if (todo >> y) & 1 == 0:
						continue
					var r := x * g.y + y
					var bits := 0
					if (ys >> y) & 1:
						bits = along & shallow[r] & ~was[r]
						was[r] |= along
					if (ys_mid >> y) & 1:
						bits |= along_mid & ~was_mid[r]
						was_mid[r] |= along_mid
					if bits == 0:
						continue
					var row := r * g.z
					for z in range(z0, z1 + 1):
						if (bits >> z) & 1 == 0:
							continue
						var k := cm[row + z] - 1
						if k < 0 or al[k] == 0 or said[k] == 0 or fill.has(k) or wound.has(k) or (said[k] == 2 and not _may_fill(p, k)):
							continue
						fill[k] = -1
						fresh.append(k)
			continue
		for x in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				var row := (x * g.y + y) * g.z
				var mid: bool = x >= mx0 and x <= mx1 and y >= my0 and y <= my1
				for z in range(z0, z1 + 1):
					var k := cm[row + z] - 1
					if k < 0 or al[k] == 0 or fill.has(k) or wound.has(k):
						continue
					if code[k] == DEEP and not (mid and z >= mz0 and z <= mz1) or not _may_fill(p, k):
						continue
					fill[k] = -1
					fresh.append(k)
	for i in indices:
		if fill.has(i) and p.alive[i] == 0:
			_fill_off(p, i)
	if fine.get("fmm") == null and not _drawing():
		# (_fill_on with nothing to draw on: which place each has, and no more.)
		var free: Array = fine.ffree
		var top := int(fine.fn)
		for k: int in fresh:
			if free.is_empty():
				fill[k] = top
				top += 1
			else:
				fill[k] = free.pop_back()
		fine.fn = top
		if not fresh.is_empty():
			fine.erase("fpack")
	else:
		for k: int in fresh:
			_fill_on(p, k)
	if fine.has("far_mm"):
		_lay_fill(p, p._bend_geom(), Greedy.core())

## The flesh past the break, round the bend with the limb (as _lay_wound its bared cells: packed once a change, set in one call).
static func _lay_fill(p: VoxelPart, g: Array, nc) -> void:
	var fine: Dictionary = p.fine
	var fm = fine.get("fmm")
	if fm == null or (fine.fill as Dictionary).is_empty():
		return
	if not fine.has("fpack"):
		var slots := PackedInt32Array()
		var rows := PackedFloat32Array()
		var pv := p._dangle_pivot()
		var tip: Vector3 = p._across()[2]
		var lps := p.local_positions()
		for i: int in fine.fill:
			var lp: Vector3 = lps[i]
			if int(fine.fill[i]) < 0 or (lp - pv).dot(tip) <= 0.0:
				continue
			var t := fill_at(p, i)
			var bx := t.basis
			slots.append(int(fine.fill[i]))
			rows.append_array([bx.x.x, bx.y.x, bx.z.x, t.origin.x, bx.x.y, bx.y.y, bx.z.y, t.origin.y, bx.x.z, bx.y.z, bx.z.z, t.origin.z, lp.x, lp.y, lp.z])
		fine.fpack = {"slots": slots, "rows": rows}
	var at: PackedInt32Array = fine.fpack.slots
	if at.is_empty():
		return
	var r: PackedFloat32Array = fine.fpack.rows
	if nc != null and nc.has_method("lay_cells"):
		nc.lay_cells(fm, r, at, g[0], g[2], g[1], g[6], g[7], g[5], g[3], g[4], p._bend_x)
		return
	var layers := {}
	for q in at.size():
		var o := q * 15
		var lp := Vector3(r[o + 12], r[o + 13], r[o + 14])
		(fm as MultiMesh).set_instance_transform(at[q], p._bent(Transform3D(Basis(), lp), g, layers) * Transform3D(Basis(), -lp)
			* Transform3D(Basis(Vector3(r[o], r[o + 4], r[o + 8]), Vector3(r[o + 1], r[o + 5], r[o + 9]), Vector3(r[o + 2], r[o + 6], r[o + 10])), Vector3(r[o + 3], r[o + 7], r[o + 11])))

static func _fill_off(p: VoxelPart, i: int) -> void:
	var fine: Dictionary = p.fine
	var slot: int = fine.fill[i]
	(fine.fill as Dictionary).erase(i)
	fine.erase("fpack")
	if slot < 0:
		return
	(fine.ffree as Array).append(slot)
	var fm = fine.get("fmm")
	if fm != null:
		(fm as MultiMesh).set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

static func _fill_on(p: VoxelPart, i: int) -> void:
	var fine: Dictionary = p.fine
	var slot: int = (fine.ffree as Array).pop_back() if not (fine.ffree as Array).is_empty() else int(fine.fn)
	fine.fn = maxi(int(fine.fn), slot + 1)
	fine.fill[i] = slot
	fine.erase("fpack")
	var fm := _fill_mm(p)
	if fm == null:
		return
	if slot >= fm.instance_count:
		var was := fm.buffer
		fm.instance_count = fm.instance_count * 2
		was.resize(fm.instance_count * 20)
		fm.buffer = was
	fm.visible_instance_count = int(fine.fn)
	fm.set_instance_transform(slot, fill_at(p, i))
	var h := float(absi(hash(i)) % 1000) / 1000.0
	var bone: bool = p.kinds[i] == 6 and not bone_flesh(p, i, 0)
	fm.set_instance_color(slot, _layer(p, i, 0, 3, h).lerp(CLOT, FILL_DARK))
	var cu := VoxelPart.kind_data(6 if bone else 9, 0, 0)
	cu.g = -(WET_BONE if bone else float(WET[3]))
	fm.set_instance_custom_data(slot, cu)

static func _fill_mm(p: VoxelPart) -> MultiMesh:
	var fine: Dictionary = p.fine
	var fm = fine.get("fmm")
	if fm != null or not _drawing():
		return fm
	fm = MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_colors = true
	fm.use_custom_data = true
	fm.mesh = _box(fine.fsz)
	fm.instance_count = 512
	fm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = fm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = (fine.mi as MultiMeshInstance3D).custom_aabb if fine.has("mi") else AABB()
	fm.custom_aabb = mi.custom_aabb
	p.add_child(mi)
	p.draw_with.append(mi)
	mi.global_transform = p.global_transform
	mi.transparency = p.see_through
	# (Lit no more than what the wound bares: HitChips._dim sets both.)
	var wmi = fine.get("wmi")
	var lit = (wmi as GeometryInstance3D).get_instance_shader_parameter("bare_glow") if wmi != null else null
	mi.set_instance_shader_parameter("bare_glow", lit if lit != null else MAN_BARE_GLOW)
	fine.fmm = fm
	fine.fmi = mi
	return fm

## An alive voxel with a dead one of the part beside it (a face open on the wound).
static func _open(p: VoxelPart, i: int) -> bool:
	if int((p.fine.code as PackedInt32Array)[i]) == 0:
		return false
	var c := Vector3i(p.fx[i], p.fy[i], p.fz[i])
	for dd in VoxelPart.AO_FACES:
		var q: Vector3i = c + (dd[0] as Vector3i)
		var k := p._cell(q.x, q.y, q.z)
		if k >= 0 and p.alive[k] == 0:
			return true
	return false

## The wound's own drawing: each voxel it bares as its eight half-size cells (their slots in it).
static func _wound_mm(p: VoxelPart) -> MultiMesh:
	var fine: Dictionary = p.fine
	var wm = fine.get("wmm")
	if wm != null:
		return wm
	if not _drawing():
		return null
	wm = MultiMesh.new()
	wm.transform_format = MultiMesh.TRANSFORM_3D
	wm.use_colors = true
	wm.use_custom_data = true
	wm.mesh = _box(fine.fsz)
	wm.instance_count = 8 * clampi(p.fx.size() / 4, 16, 600)
	wm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = wm
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	mi.custom_aabb = (fine.mi as MultiMeshInstance3D).custom_aabb if fine.has("mi") else AABB()
	wm.custom_aabb = mi.custom_aabb
	p.add_child(mi)
	p.draw_with.append(mi)
	mi.global_transform = p.global_transform
	mi.transparency = p.see_through
	# (A wound is never a black hole: the shader's bare_glow.)
	mi.set_instance_shader_parameter("bare_glow", BARE_GLOW if fine.get("beast", false) else MAN_BARE_GLOW)
	fine.wmm = wm
	fine.wmi = mi
	return wm

## A part wounded, or parted from the one it hung from (or that hung from it): its skin seen from
## inside it is drawn as the flesh (the shader's inner_flesh). Only then: a whole man's joints, as
## they bend, may show a sliver of the underside of his skin, which is skin.
const INNER_FLESH := 0.7
static func inner_flesh_on(p: VoxelPart) -> void:
	if p.fine.is_empty() or p.fine.get("inner_on", false):
		return
	p.fine.inner_on = true
	# (A head's fine look: its neck where the trunk's neck stands round it, FineHead.flesh_inside.)
	if not p.fine.has("body") and p.fine.has("mm") and p.parent_part != null:
		FineHead.flesh_inside(p, p.parent_part)
	for k in ["mi", "far_mi", "jaw_mi"]:
		var o = p.fine.get(k)
		if o != null and is_instance_valid(o):
			# (Ordan, a wizard's limb: his loose sleeve's and skirt's cloth seen from inside is its lining, voxel_body.gdshader: 2
			# added. Not his trunk's: the robe there is fitted over him, the collar round his neck - cut through, it opens onto
			# the flesh under it; with the lining his neck's stump read as a black trench, hollow.)
			(o as GeometryInstance3D).set_instance_shader_parameter("inner_flesh", INNER_FLESH + (2.0 if lined(p) else 0.0))
	# (A trunk wounded: up its neck what is seen is the underside of the head's skin as well.)
	if p.parent_part == null and p.get_parent() != null:
		for q in p.get_parent().get_children():
			if q is VoxelPart and (q as VoxelPart).parent_part == p and String((q as VoxelPart).part_name).to_lower().ends_with("head"):
				inner_flesh_on(q)

## Voxel `i` bared by a wound: drawn as its cells as deep in him as they lie (skin, fat, flesh,
## organ or bone), the box it is drawn as (if any) put away.
## Ordan's clothes: the linen drawn under cut-off loose cloth follows a voxel bared, covered or gone (ClothLayer._sync).
static var cloth_sync := Callable()
static func _expose(p: VoxelPart, i: int, write := true) -> void:
	var fine: Dictionary = p.fine
	var wound: Dictionary = fine.wound
	if wound.has(i):
		return
	if cloth_sync.is_valid():
		cloth_sync.call(p)
	inner_flesh_on(p)
	var slot := -1
	var free: Array = fine.wfree
	if not free.is_empty():
		slot = free.pop_back()
	else:
		slot = int(fine.wn)
		fine.wn = slot + 1
	wound[i] = slot
	if fine.has("fill") and (fine.fill as Dictionary).has(i):
		_fill_off(p, i)
	if int((fine.hid as PackedByteArray)[i]) == 0:
		# A voxel drawn as it is (wholly inside him): drawn as its cells now.
		if p.shape_xf.size() > i:
			p.shape_xf[i] = Transform3D(Basis().scaled(Vector3.ZERO), (p.shape_xf[i] as Transform3D).origin)
		if p.mm != null and p._boxes():
			p.mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	# (`write` false: its cells are written with the others the blow bared, _wounds.)
	if write:
		_write_wound(p, i)

## _expose for all a blow bared, none of them bared before, their cells not written (_wounds writes them).
static func _expose_all(p: VoxelPart, voxels: PackedInt32Array) -> void:
	var fine: Dictionary = p.fine
	var wound: Dictionary = fine.wound
	if cloth_sync.is_valid():
		cloth_sync.call(p)
	inner_flesh_on(p)
	var free: Array = fine.wfree
	var top := int(fine.wn)
	var fill: Dictionary = fine.get("fill", {})
	var hid: PackedByteArray = fine.hid
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	var boxes: bool = p.mm != null and p._boxes()
	var ns := p.shape_xf.size()
	for i in voxels:
		if free.is_empty():
			wound[i] = top
			top += 1
		else:
			wound[i] = free.pop_back()
		if fill.has(i):
			_fill_off(p, i)
		if hid[i] == 0:
			if ns > i:
				p.shape_xf[i] = Transform3D(none.basis, (p.shape_xf[i] as Transform3D).origin)
			if boxes:
				p.mm.set_instance_transform(i, none)
	fine.wn = top

## (Ordan) Voxels `voxels` of part `p` drawn bared, though none of them is gone (a wizard's neck's stump on his trunk,
## Fighter._neck_stump): their cells as deep in him as they lie, as a wound's.
static func bare(p: VoxelPart, voxels: PackedInt32Array) -> void:
	if p.fine.is_empty() or not p.fine.has("wound") or not p.fine.has("code"):
		return
	var code: PackedInt32Array = p.fine.code
	var out := PackedInt32Array()
	var had := PackedInt32Array()
	for i in voxels:
		if (p.fine.wound as Dictionary).has(i):
			had.append(i)
		elif code[i] != 0:
			_expose(p, i, false)
			out.append(i)
	_wounds(p, out, 0)
	# (Those the cut had bared already drawn again, in their new colours: the top of his spine in them, neck_spine - left as
	# they were, the cells of flesh over the middle of it drew it speckled.)
	if p.fine.get("wmm") != null:
		for i in had:
			_write_wound_glow(p, i, true)
	_crater_glow(p)

## Voxel `i` no longer bared (put back, or gone itself): its cells taken away, its box as before.
static func _cover(p: VoxelPart, i: int) -> void:
	var fine: Dictionary = p.fine
	var wound: Dictionary = fine.wound
	if not wound.has(i):
		return
	var slot: int = wound[i]
	wound.erase(i)
	if cloth_sync.is_valid():
		cloth_sync.call(p)
	(fine.wfree as Array).append(slot)
	if fine.has("wt"):
		(fine.wt as Dictionary).erase(i)
	fine.erase("wpack")
	var wm: MultiMesh = fine.get("wmm")
	if wm != null and slot * 8 + 8 <= wm.instance_count:
		var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
		for k in 8:
			wm.set_instance_transform(slot * 8 + k, none)
	if int((fine.hid as PackedByteArray)[i]) == 0 and p.shape_xf.size() > i:
		p.shape_xf[i] = mapped(p, fine.d, p.local_positions()[i])
		if p.mm != null and p.alive[i] == 1 and p._boxes():
			p.mm.set_instance_transform(i, p.drawn_xf(i))

## The colour of a bared voxel's cell `k` (0..7), `code` deep: the skin as the skin is drawn, the
## fat under it, then what the voxel is (flesh in fibres, an organ, bone), each cell a shade of its own.
static func wound_color(p: VoxelPart, i: int, k: int, code: int) -> Color:
	var fine: Dictionary = p.fine
	var h := float(absi(hash(Vector2i(i, k))) % 1000) / 1000.0
	# An old wound's rim, healed: the dent in the pink of the scar, no flesh open in it.
	if p.scarred.has(i):
		return p.colors[i].lightened(0.12).darkened(0.05 * h)   # (pale, shiny: healed long since)
	# Blood over the wound: on the skin as on the voxel, on the flesh cut open a little less (the
	# layers still show through it).
	var blood := 0.0
	var base = (fine.base as Dictionary).get(i)
	if base != null and p.colors[i] != base:
		blood = _toward(base, p.colors[i], VoxelPart.SMEAR)
	var c := _layer(p, i, k, code, h)
	# (Ordan: the element that opened it marks it - char, frost, a dark lip: HitChips._mark writes fine.tint; Wrecksmith never does.)
	var tn = fine.get("tint")
	if tn != null and (tn as Dictionary).has(i):
		var tc: Color = tn[i]
		c = c.lerp(Color(tc.r, tc.g, tc.b), tc.a)
	# (Bone keeps its ivory under the blood: it shows in the cut.)
	c = c.lerp(BLOOD, blood * (1.0 if code == 1 else (0.2 if (p.kinds[i] == 6 and not bone_flesh(p, i, k)) or (code >= 2 and neck_spine(p, i, k)) else 0.5)))
	# The lips of the cut (the skin it opened): fresh blood along them, darker in spots.
	if code == 1:
		c = c.lerp(FRESH if h > 0.3 else CLOT, 0.7 + 0.2 * h)
	return c

## How far colour `b` has gone from `a` toward `t` (0..1).
static func _toward(a: Color, b: Color, t: Color) -> float:
	var d := Vector3(t.r - a.r, t.g - a.g, t.b - a.b)
	var m := Vector3(b.r - a.r, b.g - a.g, b.b - a.b)
	var l2 := d.length_squared()
	return clampf(m.dot(d) / l2, 0.0, 1.0) if l2 > 0.0001 else 0.0

static func _layer(p: VoxelPart, i: int, k: int, code: int, h: float) -> Color:
	var fine: Dictionary = p.fine
	if code >= 2 and neck_spine(p, i, k):
		return BONE.darkened(0.08 * h)   # (Ordan: the top of his spine in his neck's stump, whatever the voxel is: neck_spine)
	match code:
		1:
			var sk: Color = fine.sk
			var c := sk * SKIN_K * (0.94 + 0.06 * h) if p.kinds[i] == 0 and not fine.get("beast", false) else ((fine.base as Dictionary).get(i, p.colors[i]) as Color).srgb_to_linear()
			return c.linear_to_srgb()
		2:
			return FAT.darkened(0.12 * h)
	var kind: int = p.kinds[i]
	# (A beast's own flesh, deep in it, is muscle as well: drawn in the voxel's dark red, with the
	# blood run over it, a wound in a boar was a black hole with a rib in it, and the boar read as
	# hollow: user. Its organs keep their own colours, below.)
	var meat: bool = kind == 9 and fine.get("beast", false) and not (p.organ.size() > i and p.organ[i] != 0)
	if kind == 0 or kind == 1 or kind == 2 or kind == 8 or kind == 10 or kind == 11 or meat:
		# Under the skin (a hide, scales, a shell) of a voxel that is skin: the muscle, in its fibres.
		var stripe := 0.86 if ((k & 1) + ((k >> 2) & 1)) % 2 == 0 else 1.05
		return Color(MUSCLE.r * stripe * (0.92 + 0.16 * h), MUSCLE.g * stripe * (0.9 + 0.2 * h), MUSCLE.b * stripe * (0.9 + 0.2 * h))
	var own := p.colors[i]
	if kind == 6 and bone_flesh(p, i, k):
		# (Ordan: the flesh round a wizard's limb's bones, bone_flesh.)
		var st6 := 0.86 if ((k & 1) + ((k >> 2) & 1)) % 2 == 0 else 1.05
		return Color(MUSCLE.r * st6 * (0.92 + 0.16 * h), MUSCLE.g * st6 * (0.9 + 0.2 * h), MUSCLE.b * st6 * (0.9 + 0.2 * h))
	if kind == 6:
		return BONE.darkened(0.08 * h)   # bone: ivory, whatever blood ran over the voxel
	if p.organ.size() > i and p.organ[i] != 0:
		return own.lightened(0.05 * h) if h > 0.5 else own.darkened(0.08 * h)
	var st := 0.88 if ((k & 1) + ((k >> 2) & 1)) % 2 == 0 else 1.04
	return Color(own.r * st * (0.92 + 0.12 * h), own.g * st * (0.92 + 0.12 * h), own.b * st * (0.92 + 0.12 * h), 1.0)

## The C++ core where it does what a blow changes of this look (VoxelCore's fine_*: asked when the
## look was made, build), or null: the script does it, as it did.
static func _core(fine: Dictionary):
	if not fine.get("nat", false):
		return null
	return Greedy.core()

## The cells of the bared voxels `voxels` written: whole (`mode` 0: _write_wound), or as the fire
## or the poison on them changes (1), or that and their colours (2: _write_wound_glow). All of
## them in one call of the C++ core where it reads this look (user: the frame rate drops in a
## fight; a blow that bared a hundred voxels was 15 ms of this, cell by cell in the script). On a
## limb drawn bent at a break the core gives the cells and sets what they are; where the bend
## has each is set here.
static func _wounds(p: VoxelPart, voxels: PackedInt32Array, mode: int) -> void:
	if voxels.is_empty():
		return
	var fine: Dictionary = p.fine
	var nc = _core(fine)
	var bent: bool = p.dangle_mm != null and not p.kink.is_empty()
	var wm = fine.get("wmm") if mode != 0 else _wound_mm(p)
	if nc == null or wm == null:
		for i in voxels:
			if mode == 0:
				_write_wound(p, i)
			else:
				_write_wound_glow(p, i, mode == 2)
		return
	var wound: Dictionary = fine.wound
	var top := 0
	for i in voxels:
		top = maxi(top, int(wound[i]))
	if mode == 0:
		# (Made larger, all its cells are written again: _grow.)
		var grown := false
		while top * 8 + 8 > (wm as MultiMesh).instance_count:
			(wm as MultiMesh).instance_count = (wm as MultiMesh).instance_count * 2
			grown = true
		if grown:
			(wm as MultiMesh).visible_instance_count = mini((wm as MultiMesh).instance_count, int(fine.wn) * 8)
			voxels = PackedInt32Array(wound.keys())
		(wm as MultiMesh).visible_instance_count = maxi((wm as MultiMesh).visible_instance_count, mini((wm as MultiMesh).instance_count, int(fine.wn) * 8))
	elif top * 8 + 8 > (wm as MultiMesh).instance_count:
		for i in voxels:
			_write_wound_glow(p, i, mode == 2)
		return
	var tp := dimensions()
	var rows: PackedFloat32Array = nc.fine_wound(p, voxels, mode, true, not bent, int(tp.get("res", 2)), int(tp.get("margin", 10)))
	# (Their colours too, whatever the mode: the core's statuses' pass, mode 1, may write them as the voxel's own.)
	_bone_flesh_cells(p, voxels, wm, true)
	if mode != 0:
		return
	# (Where each cell lies on the limb unbent, kept: _lay_wound.)
	if not fine.has("wt"):
		fine.wt = {}
	var wt: Dictionary = fine.wt
	for q in voxels.size():
		wt[voxels[q]] = rows.slice(q * 160, q * 160 + 160)
	fine.erase("wpack")
	if bent:
		# (A limb drawn bent at a break: each cell set where the bend has its voxel, as _write_wound
		# sets it; its colour and what it is are the core's.)
		for q in voxels.size():
			var i := voxels[q]
			var at := _bent_of(p, i)
			var slot := int(wound[i])
			var cd: int = (fine.code as PackedInt32Array)[i]
			for k in 8:
				var o := q * 160 + k * 20
				var t := Transform3D(Basis(Vector3(rows[o], rows[o + 4], rows[o + 8]), Vector3(rows[o + 1], rows[o + 5], rows[o + 9]), Vector3(rows[o + 2], rows[o + 6], rows[o + 10])), Vector3(rows[o + 3], rows[o + 7], rows[o + 11]))
				(wm as MultiMesh).set_instance_transform(slot * 8 + k, (at * t) if (cd >> (2 * k)) & 3 != 0 else t)

static func _write_wound(p: VoxelPart, i: int) -> void:
	var fine: Dictionary = p.fine
	var slot: int = fine.wound[i]
	var wm := _wound_mm(p)
	if wm == null:
		return
	if slot * 8 + 8 > wm.instance_count:
		_grow(p)
		wm = fine.wmm
	wm.visible_instance_count = maxi(wm.visible_instance_count, mini(wm.instance_count, int(fine.wn) * 8))
	var code: int = (fine.code as PackedInt32Array)[i]
	var fsz: float = fine.fsz
	var c := p.local_positions()[i]
	var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
	var bent := _bent_of(p, i)
	var healed := p.scarred.has(i)
	# (Where each cell lies on the limb unbent, kept: a limb bent at a break draws them anew every
	# frame it swings, _lay_wound.)
	var own := []
	own.resize(8)
	if not fine.has("wt"):
		fine.wt = {}
	(fine.wt as Dictionary)[i] = own
	fine.erase("wpack")
	for k in 8:
		var cc := (code >> (2 * k)) & 3
		var at := c + (Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)) * fsz
		var t := mapped(p, fine.d, at, 0.97 if cc == 1 else 1.0)
		if cc != 0:
			own[k] = t
		wm.set_instance_transform(slot * 8 + k, (bent * t) if cc != 0 else Transform3D(Basis().scaled(Vector3.ZERO), t.origin))
		wm.set_instance_color(slot * 8 + k, wound_color(p, i, k, cc))
		var kd := 0 if cc == 1 else (6 if neck_spine(p, i, k) else (9 if cc == 2 or p.kinds[i] <= 2 or bone_flesh(p, i, k) else int(p.kinds[i])))
		var cu := VoxelPart.kind_data(kd, 0, 0)
		# Wet (unless it burns, or healed long since).
		cu.g = g.x if g.x > 0.0 or healed else -(WET_BONE if kd == 6 else float(WET[cc]))
		cu.b = g.y
		wm.set_instance_custom_data(slot * 8 + k, cu)

## The wound's drawing made larger (its cells written again).
static func _grow(p: VoxelPart) -> void:
	var fine: Dictionary = p.fine
	var wm: MultiMesh = fine.wmm
	var want := wm.instance_count * 2
	wm.instance_count = want
	wm.visible_instance_count = mini(want, int(fine.wn) * 8)
	for j in fine.wound:
		_write_wound_slot_only(p, j)

static func _write_wound_slot_only(p: VoxelPart, j: int) -> void:
	var fine: Dictionary = p.fine
	var wm: MultiMesh = fine.wmm
	if int(fine.wound[j]) * 8 + 8 <= wm.instance_count:
		_write_wound(p, j)

## Where a bared voxel's cells are drawn while the limb is bent at a break (part-local).
static func _bent_of(p: VoxelPart, i: int) -> Transform3D:
	if p.dangle_mm == null or p.kink.is_empty():
		return Transform3D()
	var lp := p.local_positions()[i]
	return p._bent(Transform3D(Basis(), lp), p._bend_geom()) * Transform3D(Basis(), -lp)

## The part's voxels coloured again (blood, a burn, the look): the fine voxels over them follow a
## change that is not the look's own, and the wound's cells too.
static func colored(p: VoxelPart, indices: Array) -> void:
	var fine: Dictionary = p.fine
	var mm: MultiMesh = fine.get("mm")
	if mm == null:
		return
	var nc = _core(fine)
	if nc != null:
		# (In the C++ core: the blood a blow soaked into a few hundred voxels was milliseconds of
		# this, fine voxel by fine voxel, a dozen times a blow.)
		var tp := dimensions()
		var list := PackedInt32Array(indices)
		nc.fine_colored(p, list, true, int(tp.get("res", 2)), int(tp.get("margin", 10)), true)
		var wounds: Dictionary = fine.wound
		if not wounds.is_empty():
			var bared := PackedInt32Array()
			for i in list:
				if wounds.has(i):
					bared.append(i)
			_wounds(p, bared, 2)
		return
	var of: Dictionary = fine.of
	var wound: Dictionary = fine.wound
	var na: PackedFloat32Array = fine.get("na", PackedFloat32Array())
	for i in indices:
		if of.has(i):
			var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
			for s in (of[i] as Array):
				var at := _slot(fine, s)
				var col := _color(p, s, i)
				if s < na.size():
					col.a = na[s]   # (the way it faces: FineSmooth)
				(at[0] as MultiMesh).set_instance_color(at[1], col)
				(at[0] as MultiMesh).set_instance_custom_data(at[1], _custom(p, s, i, g))   # (wet with blood)
		if wound.has(i):
			_write_wound_glow(p, i, true)

## A bruising blow swells: the skin over it raised, out from the bone toward where the blow fell,
## and its fine voxels a little larger, as much as the blow was hard (`k`, of a voxel), up to a
## limit. Only how the skin is drawn: what is struck and what is cut is the part's voxels, as they
## were (a swollen thigh is cut off as easily as any other).
const SWELL_MAX := 1.1
static func swell(p: VoxelPart, lp: Vector3, r: float, k: float) -> void:
	var fine: Dictionary = p.fine
	if fine.get("mm") == null or fine.get("beast", false) or r <= 0.0:
		return
	if p.bent_drawn():
		return   # (a limb drawn bent at a break: its skin is laid round the bend, not here)
	# (The layout's places are shared by every man of the build: his own copy, to swell.)
	_own_places(fine)
	var g := p.grid
	var ax := 0 if g.x >= g.y and g.x >= g.z else (1 if g.y >= g.z else 2)
	var n := lp
	n[ax] = 0.0
	if n.length_squared() < 1e-8:
		return
	n = n.normalized()
	var vox := p.vf * p.part_scale
	var nc = _core(fine)
	if nc != null and nc.has_method("fine_swell"):
		# (In the C++ core: a bruise's few hundred fine voxels were 5 ms of the blow here.)
		var under := p.voxels_within(lp, r)
		nc.fine_swell(p, under, lp, r, k, n, vox, SWELL_MAX)
		_keep_gone(p, under)
		return
	var x0s: Array = fine.xf0
	var xs: Array = fine.xf
	var sw: Dictionary = fine.swell
	var of: Dictionary = fine.of
	for i in p.voxels_within(lp, r):
		if not of.has(i):
			continue
		for s in (of[i] as Array):
			var x0: Transform3D = x0s[s]
			var f := clampf(1.0 - x0.origin.distance_to(lp) / r, 0.0, 1.0)
			if f <= 0.0:
				continue
			f = f * f * (3.0 - 2.0 * f)
			var w := minf(SWELL_MAX, float(sw.get(s, 0.0)) + k * f)
			sw[s] = w
			if (fine.gone as Dictionary).has(s):
				continue   # (taken with the voxel of the part beside it that lay under it: guests)
			xs[s] = Transform3D(x0.basis.scaled(Vector3.ONE * (1.0 + 0.3 * w)), x0.origin + n * w * vox)
			if p.alive[i] == 1:
				var at := _slot(fine, s)
				(at[0] as MultiMesh).set_instance_transform(at[1], at[2])

## Fire or poison working on voxel `i` (VoxelPart._set_status): the fine voxels over it glow too.
static func status(p: VoxelPart, i: int, g: Vector2) -> void:
	var fine: Dictionary = p.fine
	var mm: MultiMesh = fine.get("mm")
	if mm == null:
		return
	var of: Dictionary = fine.of
	if of.has(i):
		for s in (of[i] as Array):
			var at := _slot(fine, s)
			(at[0] as MultiMesh).set_instance_custom_data(at[1], _custom(p, s, i, g))
	if fine.wound.has(i):
		_write_wound_glow(p, i)

## `status` for many voxels at once, each glowing as it does (p.glowing): their shading changed
## (VoxelPart._reshade round a cut). In one call of the C++ core where it reads this look.
static func statuses(p: VoxelPart, voxels: PackedInt32Array) -> void:
	if voxels.is_empty():
		return
	var fine: Dictionary = p.fine
	if fine.get("mm") == null:
		return
	var nc = _core(fine)
	if nc == null:
		for i in voxels:
			status(p, i, p.glowing.get(i, Vector2.ZERO))
		return
	var tp := dimensions()
	nc.fine_colored(p, voxels, true, int(tp.get("res", 2)), int(tp.get("margin", 10)), false)
	var wounds: Dictionary = fine.wound
	if not wounds.is_empty():
		var bared := PackedInt32Array()
		for i in voxels:
			if wounds.has(i):
				bared.append(i)
		_wounds(p, bared, 1)

## A wound's cells as the fire or the poison on it changes (`paint` false), or the colour of the
## voxel it bares (blood on it, a burn charring it: `paint`): their shading, and their colours with
## `paint`; where they lie as it was. (Written whole, each burning voxel's wound as the fire went
## out over a limb was a frame's hitch: user, the game stuttered with the fire.)
static func _write_wound_glow(p: VoxelPart, i: int, paint := false) -> void:
	var fine: Dictionary = p.fine
	var wm = fine.get("wmm")
	var slot: int = fine.wound[i]
	if wm == null or slot * 8 + 8 > (wm as MultiMesh).instance_count:
		_write_wound(p, i)
		return
	var code: int = (fine.code as PackedInt32Array)[i]
	var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
	var healed := p.scarred.has(i)
	for k in 8:
		var cc := (code >> (2 * k)) & 3
		if paint:
			(wm as MultiMesh).set_instance_color(slot * 8 + k, wound_color(p, i, k, cc))
		var kd := 0 if cc == 1 else (6 if neck_spine(p, i, k) else (9 if cc == 2 or p.kinds[i] <= 2 or bone_flesh(p, i, k) else int(p.kinds[i])))
		var cu := VoxelPart.kind_data(kd, 0, 0)
		cu.g = g.x if g.x > 0.0 or healed else -(WET_BONE if kd == 6 else float(WET[cc]))
		cu.b = g.y
		(wm as MultiMesh).set_instance_custom_data(slot * 8 + k, cu)

# ---------- A bone broken through: the skin bent with the limb ----------

## The limb is drawn bent at its break (VoxelPart._start_dangle): the fine voxels past the break
## drawn with the piece that swings, those over the bend laid round it as its own voxels are.
static func dangle_on(p: VoxelPart) -> void:
	var fine: Dictionary = p.fine
	var mm: MultiMesh = fine.get("mm")
	if mm == null or p.kink.is_empty() or fine.has("far_mm"):
		return
	var pv := p._dangle_pivot()
	var tip: Vector3 = p._across()[2]
	var cxf: Array = fine.xf
	var par: PackedInt32Array = fine.par
	var n := par.size()
	var fslot := PackedInt32Array()
	fslot.resize(n)
	var idx := []
	for s in n:
		fslot[s] = -1
		if ((cxf[s] as Transform3D).origin - pv).dot(tip) > 0.0:
			fslot[s] = idx.size()
			idx.append(s)
	if idx.is_empty():
		return
	var far := MultiMesh.new()
	far.transform_format = MultiMesh.TRANSFORM_3D
	far.use_colors = true
	far.use_custom_data = true
	far.mesh = mm.mesh
	far.instance_count = idx.size()
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	var rows := PackedFloat32Array()
	var ix := PackedInt32Array()
	for k in idx.size():
		var s: int = idx[k]
		var j: int = par[s]
		var t: Transform3D = cxf[s]
		far.set_instance_transform(k, t if j >= 0 and p.alive[j] == 1 else none)
		far.set_instance_color(k, mm.get_instance_color(s))
		far.set_instance_custom_data(k, mm.get_instance_custom_data(s))
		mm.set_instance_transform(s, none)
		var sb := (t.origin - pv).dot(tip)
		var off := t.origin - pv - tip * sb
		var cr := off.cross(tip)
		var bx := t.basis
		rows.append_array([bx.x.x, bx.y.x, bx.z.x, t.origin.x, bx.x.y, bx.y.y, bx.z.y, t.origin.y, bx.x.z, bx.y.z, bx.z.z, t.origin.z, sb, off.x, off.y, off.z, cr.x, cr.y, cr.z])
		ix.append_array([k, j])
	far.custom_aabb = mm.custom_aabb
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = far
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.top_level = true
	mi.custom_aabb = mm.custom_aabb
	mi.transparency = p.see_through
	p.add_child(mi)
	fine.far_mm = far
	fine.far_mi = mi
	if fine.get("inner_on", false):
		mi.set_instance_shader_parameter("inner_flesh", INNER_FLESH + (2.0 if lined(p) else 0.0))
	fine.far_slot = fslot
	fine.rows = rows
	fine.ix = ix
	fine.band_was = INF
	fine.erase("wpack")   # (the wound's cells past this break: packed anew, _lay_wound)
	fine.erase("fpack")
	if p.has_meta("cloth"):
		p.get_meta("cloth").bent(true)

## Laid round the bend as the swing has it (VoxelPart._lay_bend): `g` the bend, `inv` the far
## piece's place undone, `nc` the C++ core (or null).
static func lay(p: VoxelPart, g: Array, inv: Transform3D, b: float, nc) -> void:
	var fine: Dictionary = p.fine
	var far: MultiMesh = fine.get("far_mm")
	if far == null:
		return
	var rows: PackedFloat32Array = fine.rows
	var ix: PackedInt32Array = fine.ix
	var was: float = fine.band_was
	if nc != null:
		nc.lay_band(far, rows, ix, p.alive, p.veil, g[0], g[2], g[1], b, was, g[7], g[5], g[3], g[4], inv)
	else:
		var layers := {}
		var cxf: Array = fine.xf
		var par: PackedInt32Array = fine.par
		var fslot: PackedInt32Array = fine.far_slot
		for s in par.size():
			var k := fslot[s]
			if k < 0:
				continue
			var j := par[s]
			if j < 0 or p.alive[j] == 0:
				continue
			var sb := rows[k * 19 + 12]
			if sb >= b and sb >= was:
				continue
			far.set_instance_transform(k, cxf[s] if sb >= b else inv * p._bent(cxf[s], g, layers))
	fine.band_was = b
	_lay_wound(p, g, nc)
	_lay_fill(p, g, nc)
	if p.has_meta("cloth"):
		p.get_meta("cloth").lay_linen(g, nc)

## The wound's cells past the break, bent with the limb: each set where the bend has its voxel
## (VoxelPart._bent), as _write_wound draws it. Only where they lie: written whole every frame the
## limb swung (their shapes worked out again, their colours, their wetness), the cells of one
## broken arm's wounds were three and a half milliseconds of every frame (user: the frame rate
## drops sharply in a fight). What they are is kept as it was written (fine.wt), and packed once
## a change of the wound (fine.wpack) for the C++ core (VoxelCore.lay_cells), which sets them all
## in one call; without it, cell by cell here.
static func _lay_wound(p: VoxelPart, g: Array, nc) -> void:
	var fine: Dictionary = p.fine
	var wm = fine.get("wmm")
	if wm == null or (fine.wound as Dictionary).is_empty():
		return
	if not fine.has("wpack"):
		fine.wpack = _wound_pack(p)
	var pack: Dictionary = fine.wpack
	var slots: PackedInt32Array = pack.slots
	if slots.is_empty():
		return
	if nc != null and nc.has_method("lay_cells"):
		nc.lay_cells(wm, pack.rows, slots, g[0], g[2], g[1], g[6], g[7], g[5], g[3], g[4], p._bend_x)
		return
	var lps: PackedVector3Array = pack.lps
	var ts: Array = pack.ts
	var layers := {}
	var at := Vector3(INF, INF, INF)
	var bent := Transform3D()
	for r in slots.size():
		if lps[r] != at:
			at = lps[r]
			bent = p._bent(Transform3D(Basis(), at), g, layers) * Transform3D(Basis(), -at)
		(wm as MultiMesh).set_instance_transform(slots[r], bent * (ts[r] as Transform3D))

## The wound's cells that the bend moves (those of the voxels past the break), as _lay_wound sets
## them: {slots: where each is in the wound's mesh, ts: its place unbent, lps: the middle of its
## voxel; rows: the same for the C++ core, 15 floats a cell (its place as a MultiMesh holds it,
## then its voxel's middle)}.
static func _wound_pack(p: VoxelPart) -> Dictionary:
	var fine: Dictionary = p.fine
	var wt: Dictionary = fine.get("wt", {})
	var wound: Dictionary = fine.wound
	var slots := PackedInt32Array()
	var lps := PackedVector3Array()
	var rows := PackedFloat32Array()
	var ts := []
	if p.kink.is_empty():
		return {"slots": slots, "ts": ts, "lps": lps, "rows": rows}
	var pv := p._dangle_pivot()
	var tip: Vector3 = p._across()[2]
	var lpos := p.local_positions()
	for i in wound:
		var lp: Vector3 = lpos[i]
		var own = wt.get(i)
		if own == null or (lp - pv).dot(tip) <= 0.0:
			continue   # (before the break: drawn where it was written)
		var slot: int = wound[i]
		if own is PackedFloat32Array:
			# (As the C++ core wrote them, _wounds: twenty numbers a cell, its place first.)
			var cd: int = (fine.code as PackedInt32Array)[i]
			var fl: PackedFloat32Array = own
			for k in 8:
				if (cd >> (2 * k)) & 3 == 0:
					continue
				var o := k * 20
				slots.append(slot * 8 + k)
				ts.append(Transform3D(Basis(Vector3(fl[o], fl[o + 4], fl[o + 8]), Vector3(fl[o + 1], fl[o + 5], fl[o + 9]), Vector3(fl[o + 2], fl[o + 6], fl[o + 10])), Vector3(fl[o + 3], fl[o + 7], fl[o + 11])))
				lps.append(lp)
				rows.append_array(fl.slice(o, o + 12))
				rows.append_array([lp.x, lp.y, lp.z])
			continue
		for k in 8:
			if own[k] == null:
				continue
			var t: Transform3D = own[k]
			var bx := t.basis
			slots.append(slot * 8 + k)
			ts.append(t)
			lps.append(lp)
			rows.append_array([bx.x.x, bx.y.x, bx.z.x, t.origin.x, bx.x.y, bx.y.y, bx.z.y, t.origin.y, bx.x.z, bx.y.z, bx.z.z, t.origin.z, lp.x, lp.y, lp.z])
	return {"slots": slots, "ts": ts, "lps": lps, "rows": rows}

## The limb straight again (VoxelPart._stop_dangle): the fine voxels back in the part's own drawing.
static func dangle_off(p: VoxelPart) -> void:
	var fine: Dictionary = p.fine
	if not fine.has("far_mm"):
		return
	var mm: MultiMesh = fine.get("mm")
	var par: PackedInt32Array = fine.par
	var cxf: Array = fine.xf
	var fslot: PackedInt32Array = fine.far_slot
	var far: MultiMesh = fine.far_mm
	if mm != null:
		for s in par.size():
			if fslot[s] >= 0:
				var j := par[s]
				mm.set_instance_transform(s, cxf[s] if j >= 0 and p.alive[j] == 1 else Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
				# (As it came to look while it swung: the blood and the bruises of the blows since
				# the break were drawn on the piece that swung only, and were gone from him when
				# the limb was bent further or set.)
				if far != null and fslot[s] < far.instance_count:
					mm.set_instance_color(s, far.get_instance_color(fslot[s]))
					mm.set_instance_custom_data(s, far.get_instance_custom_data(fslot[s]))
	var mi = fine.get("far_mi")
	if mi != null and is_instance_valid(mi):
		mi.queue_free()
	for k in ["far_mm", "far_mi", "far_slot", "rows", "ix", "band_was", "wpack", "fpack"]:
		fine.erase(k)
	for i in fine.wound:
		_write_wound(p, i)
	if fine.get("fmm") != null:
		for i: int in fine.fill:
			if int(fine.fill[i]) >= 0:
				(fine.fmm as MultiMesh).set_instance_transform(int(fine.fill[i]), fill_at(p, i))
	if p.has_meta("cloth"):
		p.get_meta("cloth").bent(false)

# ---------- Armour on him ----------

## Where a plate laid at `at` on the part's box (part-local) is drawn on the man of the build: the
## box under it mapped onto him (k_at), the plate turned to lie flat on him there, a tile as thick
## as armour (`thick` of a cube), as far off him as it was off the box. A cube cell of armour laid
## round a man of rounded muscle drew him a box of plates; tiles lie on him as a cuirass does.
const PLATE_THICK := 0.45
static func plate_at(p: VoxelPart, at: Vector3) -> Transform3D:
	var d: Dictionary = p.fine.get("d", {})
	var r := Vector2(at.x, at.z).length()
	if d.is_empty():
		return Transform3D(Basis(), at)
	var cell := p.vf * p.part_scale * float(Data.body_res)   # an armour plate's cube
	var h := Vector3(p.grid) * p.vf * p.part_scale * 0.5
	var ang := atan2(at.z, at.x)
	var cs := absf(cos(ang))
	var sn := absf(sin(ang))
	var rb := minf(h.x / cs if cs > 0.0001 else INF, h.z / sn if sn > 0.0001 else INF)
	var k := k_at(p, d, at)
	var tang := clampf(k * 1.12, 0.75, 1.5)
	# On the top of the part (the shoulders, the top of a limb) or under it: a tile lying flat on
	# it, over where he is there (turned round his line, plates on his shoulders stood up like teeth).
	var over := at.y - h.y
	var under := -h.y - at.y
	if (over > -cell * 0.25 or under > -cell * 0.25) and r < rb + maxf(over, under):
		var y := at.y - signf(at.y) * cell * (1.0 - PLATE_THICK) * 0.5
		return Transform3D(Basis.from_scale(Vector3(tang, PLATE_THICK, tang)), Vector3(at.x * k, y, at.z * k))
	if r < 0.0001:
		return Transform3D(Basis(), at)
	var dir := Vector3(at.x, 0.0, at.z) / r
	var b := Basis(Vector3.UP, atan2(dir.x, dir.z))
	if r <= rb - cell * 0.25:
		return Transform3D(b * Basis.from_scale(Vector3(tang, 1.04, PLATE_THICK)), Vector3(dir.x * r * k, at.y, dir.z * r * k))
	# (A plate a cube off the box: its inner face on the box; a layer further out stays further.)
	var off := maxf(0.0, r - rb - cell * 0.5)
	# Turned to his slope there: where he narrows (his shoulders up to his neck, his waist, a
	# forearm to the wrist) a tile stood straight up stood out of him like a tooth.
	var dy := cell * 0.5
	var s := rb * (k_at(p, d, at + Vector3(0.0, dy, 0.0)) - k_at(p, d, at - Vector3(0.0, dy, 0.0))) / (2.0 * dy)
	var al := clampf(atan(-s), -1.1, 1.1)
	var n := Vector3(dir.x * cos(al), sin(al), dir.z * cos(al))
	var on := Vector3(dir.x * rb * k, at.y, dir.z * rb * k) + n * (cell * PLATE_THICK * 0.5 + off)
	return Transform3D(b * Basis(Vector3.RIGHT, -al) * Basis.from_scale(Vector3(tang, 1.04 / cos(al), PLATE_THICK)), on)

# ---------- (Ordan) A wizard's limbs: their bones as a man's ----------
# His coarse voxels have one square block of bone voxels down each limb, half the width of a thigh: a wizard's forearm and
# shin are drawn with two bones (radius and ulna, tibia and fibula), his upper arm and thigh with one round bone, about a
# quarter of the limb across; the half cells of the block outside them are drawn as the flesh round them (the critic: a
# level cut at the wrist or the ankle read as a flat cream cap, bone over most of it; the oblique forearm stump, two small
# bones in red flesh, was the look). Drawing only: the voxels stay bone, and crack, break and sever as Wrecksmith's.

## Which of a wizard's limbs `p` is ("forearm", "shin", "upper", "thigh"; "" none: drawn as it is), the middle of its bone
## block kept.
static func _limb_bones(p: VoxelPart) -> String:
	var fine: Dictionary = p.fine
	if not fine.has("two"):
		var nm := String(p.part_name)
		var two := ""
		if p.cloth_soak_reach > 0.0 and p.parent_part != null and p._root_axis()[0] == 1:
			for pre: String in ["forearm", "shin", "thigh"]:
				if nm.begins_with(pre):
					two = pre
			if nm.begins_with("upperArm"):
				two = "upper"
		var c := Vector3.ZERO
		var n := 0
		if two != "":
			var lps := p.local_positions()
			for i in p.fx.size():
				if p.bone[i]:
					c += lps[i]
					n += 1
		fine["two"] = two if n > 0 else ""
		fine["bc"] = c / maxf(1.0, float(n))
		fine["lat"] = -1.0 if nm.ends_with("R") else 1.0
	return fine.two

## Whether part-local point `at` (a half cell's middle, in a bone voxel) is the flesh round a limb's bones (true) or bone.
## Across the limb in half cells from the middle of its bone block: u front to back, v toward his outer side. Forearm
## (block 4 x 4): a bone of 1 x 2 at each of its front and back edges, two cells of flesh between. Shin (8 x 8): the tibia
## 3 x 3 in front, the fibula 1 x 2 behind on the outer side, two cells of flesh between. Upper arm (4 x 4): a round bone,
## the block less its corners. Thigh (8 x 8): a round bone 4 cells across in its middle.
static func _flesh_at(p: VoxelPart, at: Vector3) -> bool:
	var two := _limb_bones(p)
	if two == "":
		return false
	var d := (at - (p.fine.bc as Vector3)) / float(p.fine.fsz)
	var u := d.z
	var v := d.x * float(p.fine.lat)
	if two == "forearm":
		return not (absf(absf(u) - 1.5) < 0.25 and absf(v) < 0.75)
	if two == "upper":
		return u * u + v * v > 2.6
	if two == "thigh":
		return u * u + v * v > 4.6
	return not ((u > 0.0 and u < 2.75 and v > -1.75 and v < 0.75) or (absf(u + 2.5) < 0.25 and v > 0.0 and v < 1.75))

## Whether half cell `k` of voxel `i` of `p` is a bone voxel's drawn as the flesh round the bone (_flesh_at).
static func bone_flesh(p: VoxelPart, i: int, k: int) -> bool:
	if p.kinds[i] != 6 or p.cloth_soak_reach <= 0.0 or not p.fine.has("fsz"):
		return false
	var at := p.local_positions()[i] + (Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)) * float(p.fine.fsz)
	return _flesh_at(p, at)

## The wound's cells the C++ core wrote for `voxels` (wound multimesh `wm`) that are the flesh round the bones (bone_flesh):
## drawn as flesh, their colour too with `paint`.
static func _bone_flesh_cells(p: VoxelPart, voxels: PackedInt32Array, wm, paint: bool) -> void:
	if wm == null:
		return
	if p.fine.has("neck_spine"):
		_neck_spine_cells(p, voxels, wm, paint)
	if _limb_bones(p) == "":
		return
	var fine: Dictionary = p.fine
	var wound: Dictionary = fine.wound
	var code: PackedInt32Array = fine.code
	for i in voxels:
		if p.kinds[i] != 6 or not wound.has(i):
			continue
		var slot := int(wound[i])
		if slot * 8 + 8 > (wm as MultiMesh).instance_count:
			continue
		var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
		var healed := p.scarred.has(i)
		for k in 8:
			var cc := (code[i] >> (2 * k)) & 3
			if cc != 3 or not bone_flesh(p, i, k):
				continue
			if paint:
				(wm as MultiMesh).set_instance_color(slot * 8 + k, wound_color(p, i, k, cc))
			_set_kind(wm as MultiMesh, slot * 8 + k, 9, g.x if g.x > 0.0 or healed else -float(WET[cc]), g.y)

## A piece's cells the C++ core gave (`buf`: transform, colour, custom data a cell; across the limb scaled by its k) that
## are the flesh round the bones (_flesh_at): drawn as flesh (the buffer returned: packed arrays are copied).
static func _bone_flesh_buf(p: VoxelPart, buf: PackedFloat32Array) -> PackedFloat32Array:
	if buf.is_empty() or _limb_bones(p) == "":
		return buf
	var bone6 := 6.0 / 16.0
	for o in range(0, buf.size() - 19, 20):
		if absf(buf[o + 16] - bone6) > 0.000625:
			continue
		var kk := buf[o]
		if absf(kk) < 1e-4 or not _flesh_at(p, Vector3(buf[o + 3] / kk, buf[o + 7], buf[o + 11] / kk)):
			continue
		var h := float(absi(hash(Vector3i(roundi(buf[o + 3] * 1000.0), roundi(buf[o + 7] * 1000.0), roundi(buf[o + 11] * 1000.0)))) % 1000) / 1000.0
		var c := Color(MUSCLE.r * (0.92 + 0.16 * h), MUSCLE.g * (0.9 + 0.2 * h), MUSCLE.b * (0.9 + 0.2 * h))
		buf[o + 12] = c.r
		buf[o + 13] = c.g
		buf[o + 14] = c.b
		buf[o + 16] = 9.0 / 16.0
		if buf[o + 17] <= 0.0:
			buf[o + 17] = -float(WET[3])
	return buf

## (Ordan) Whether half cell `k` of voxel `i` of his trunk is the top of his spine in his neck's stump (Fighter._neck_stump
## sets fine "neck_spine": [the spine's line's point, its radius, the stump's floor], trunk-local): a cell of the voxels it
## bared, within the radius of that line, drawn as bone (the trunk's own spine runs at his back, behind the neck).
static func neck_spine(p: VoxelPart, i: int, k: int) -> bool:
	var ns = p.fine.get("neck_spine")
	# (Any cell in him, fat-coded as well: the top rows at the root of his neck are near his skin, and their fat cells over
	# the spine drew it speckled red, the bone under them.)
	if ns == null or int((p.fine.code as PackedInt32Array)[i] >> (2 * k)) & 3 < 2:
		return false
	var at := p.local_positions()[i] + (Vector3(float(k & 1), float((k >> 1) & 1), float((k >> 2) & 1)) - Vector3(0.5, 0.5, 0.5)) * float(p.fine.fsz)
	var q: Vector3 = at - (ns[0] as Vector3)
	return at.y >= float(ns[2]) and Vector2(q.x, q.z).length() <= float(ns[1])

## The wound's cells the C++ core wrote for `voxels` that are the top of his spine in his neck's stump (neck_spine): drawn
## as bone, their colour too with `paint`.
static func _neck_spine_cells(p: VoxelPart, voxels: PackedInt32Array, wm, paint: bool) -> void:
	var wound: Dictionary = p.fine.wound
	for i in voxels:
		if not wound.has(i):
			continue
		var slot := int(wound[i])
		if slot * 8 + 8 > (wm as MultiMesh).instance_count:
			continue
		var g: Vector2 = p.glowing.get(i, Vector2.ZERO)
		for k in 8:
			if not neck_spine(p, i, k):
				continue
			if paint:
				(wm as MultiMesh).set_instance_color(slot * 8 + k, wound_color(p, i, k, 3))
			_set_kind(wm as MultiMesh, slot * 8 + k, 6, g.x if g.x > 0.0 or p.scarred.has(i) else -WET_BONE, g.y)

## Cell `j` of wound drawing `wm` drawn as kind `kd`, wet or glowing `g`, `b`: the rest of what the C++ core wrote for it
## kept (its shading in the custom data's alpha: set anew as none, the cells of the flesh and the spine drew black).
static func _set_kind(wm: MultiMesh, j: int, kd: int, g: float, b: float) -> void:
	var cu := wm.get_instance_custom_data(j)
	cu.r = float(kd) / 16.0
	cu.g = g
	cu.b = b
	wm.set_instance_custom_data(j, cu)
