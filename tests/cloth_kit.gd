extends RefCounted
## What the cloth suites share (tests/test_cloth_*.gd): the courtyard with its two wizards, and real blows through the real
## hit path (SpellHits.apply: a HitEvent as a spell lands it, Fighter.apply_hit, the cloth hook), aimed at a part from
## outside him, toward the first wizard (the side a spell comes from). Nothing here writes cloth state by hand.


## A HitEvent of `kind` from `school` at `at`, moving `v`, of `kg`, with its element (heat, wet, charge) as the school's.
static func ev(kind: String, school: String, at: Vector3, v: Vector3, kg: float) -> HitEvent:
	var e := HitEvent.new()
	e.kind = kind
	e.school = school
	e.point = at
	e.velocity = v
	e.mass_kg = kg
	var el: Dictionary = Grammar.element(school)
	e.heat = float(el.heat)
	e.wet = float(el.wet)
	e.charge_e = float(el.charge)
	return e


## A point on the outside of `p`'s box, `up` m above its middle, on the side toward `from` (level).
static func face(p: VoxelPart, from: Vector3, up := 0.0) -> Vector3:
	var d := from - p.global_position
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)
	return p.global_position + d * (maxf(p.half_ext.x, p.half_ext.z) + 0.01) + Vector3(0, up, 0)


## A blow of `kind`/`school` landed on `part` of `f` from `from`, of `J` N s (moving at `speed` m/s), at `up` m above the
## part's middle. Returns SpellHits.apply's result.
static func strike(f: Fighter, part: VoxelPart, from: Vector3, kind: String, school: String, J: float, up := 0.0, speed := 20.0) -> Dictionary:
	var at := face(part, from, up)
	var dir := (part.global_position + Vector3(0, up, 0) - at).normalized()
	var e := ev(kind, school, at, dir * speed, J / speed)
	return SpellHits.apply(e, f, part, J, at)


## The J of a LIGHT cut of `school` as the clothes suites were written (air's own hardness 0.05): a cutting spell now strikes
## at least spell.cut_hardness_min hard (body/sever-anything: "no school may forbid a part from coming off"), so a light air
## cut is J x 0.05 / 0.75 to stay as light: the cloth's q (J x hardness x sharpness) and the skin's threshold see the same
## blow as before.
static func light_cut_J(school: String, J: float) -> float:
	var h := SpellHits.hardness_of(school)
	return J * h / maxf(h, Tuning.f("spell.cut_hardness_min"))


## How many cells of `part`'s cloth are open now (none: no surface yet).
static func opened(part: VoxelPart) -> int:
	var s := ClothLayer.surface(part, false)
	return 0 if s == null else s.gone_count()


static func removed_n(res: Dictionary) -> int:
	var n := 0
	for r in res.get("removed", []):
		n += (r.indices as Array).size()
	return n


## The body's own numbers, to compare with the cloth on and off: each part's live voxels, hp, bleed, severed.
static func body_state(f: Fighter) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		out.append([String(p.part_name), p.alive_count, snappedf(p.hp, 0.01), snappedf(p.bleed, 0.0001), p.severed])
	return out


## The blows of the hit matrix (docs/tech/clothes.md 7.5, 7.6): [label, part getter, kind, school, J, up m].
static func matrix(f: Fighter) -> Array:
	var shin: VoxelPart = null
	var thigh: VoxelPart = null
	for p: VoxelPart in f.parts:
		if String(p.part_name).begins_with("shin") and shin == null:
			shin = p
		if String(p.part_name).begins_with("thigh") and thigh == null:
			thigh = p
	return [
		["air cut, chest", f.torso, "cut", "air", 15.0, 0.12],
		["ice cut, forearm", f.arm.L.fore, "cut", "ice", 10.0, 0.0],
		["ice stab, thigh", thigh, "stab", "ice", 12.0, 0.0],
		["earth blunt, belly", f.torso, "blunt", "earth", 20.0, -0.1],
		["earth blunt hard, shin", shin, "blunt", "earth", 60.0, 0.0],
		["air cut, upper arm", f.arm.R.upper, "cut", "air", 30.0, 0.0],
	]


## What the cloth may never do (never hollow, docs/tech/clothes.md 2.3): a tight cell opened shows linen, never nothing;
## a loose cell gone over a live voxel asks for the linen under it. Returns the faults found (none: []).
static func hollow_faults(f: Fighter) -> Array:
	var out := []
	for p: VoxelPart in f.parts:
		var s := ClothLayer.surface(p, false)
		if s == null:
			continue
		for c in s.n:
			if not s.has(c, ClothSurface.GONE):
				continue
			if not s.lay.is_loose(c) and s.over_live(c):
				out.append("%s: tight cell %d gone over a live voxel" % [p.part_name, c])
			elif s.lay.is_loose(c) and s.lay.par[c] >= 0 and s.over_live(c) and not s.lin_want.has(s.lay.par[c]):
				out.append("%s: loose cell %d gone with no linen asked under it" % [p.part_name, c])
			if out.size() > 6:
				return out
	return out


## The middle (part frame) of `part`'s loose cloth of region `r` (any loose region: -1).
static func loose_mid(part: VoxelPart, r := -1) -> Vector3:
	var L := ClothLayout.of_part(part)
	var mid := Vector3.ZERO
	var k := 0
	for s in L.n:
		if L.is_loose(s) and (r < 0 or ClothLayout.region(L.cl[s]) == r):
			mid += L.pos[s]
			k += 1
	return mid / float(maxi(1, k))


## A blade's arc through `part`'s loose cloth at `at` (part frame): a segment `len` m long along `way` (part frame), the
## edge `edge_m` long across it, square to the limb (ClothLayer.sweep, as a blade spell passing him calls it).
static func blade_through(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, edge_way: Vector3, len: float, edge_m: float) -> int:
	var g := part.global_transform
	var a := g * (at - way.normalized() * len * 0.5)
	var b := g * (at + way.normalized() * len * 0.5)
	var e := g.basis.orthonormalized() * edge_way.normalized() * edge_m
	return ClothLayer.sweep(f, a, b, 0.01, "cut", 0.0, e)


static func part_named(f: Fighter, prefix: String) -> VoxelPart:
	for p: VoxelPart in f.parts:
		if String(p.part_name).begins_with(prefix):
			return p
	return null


## The loose cells of `part` gone now.
static func loose_gone(part: VoxelPart) -> int:
	var s := ClothLayer.surface(part, false)
	if s == null:
		return 0
	var k := 0
	for c in s.n:
		if s.lay.is_loose(c) and s.has(c, ClothSurface.GONE):
			k += 1
	return k
