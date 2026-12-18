class_name SpellHits
extends RefCounted
## The only path from a spell that is not a missile (a Burst, a Beam, a Rune, a wall's touch, a falling column a spell
## brought down) to a wizard's body (phase-3 plan, "SpellHits.apply"). A spell never subtracts hit points: it hands
## Wrecksmith's Fighter.apply_hit a blow described as a weapon's (docs/DESIGN.md "מה נלקח כמו שהוא": the spell's momentum,
## mass x speed, sets the damage exactly like a weapon), built the way Throwables._hit builds one (throwables.gd:130), and
## the voxels decide: flesh, bone, organs, never hollow. Then the element's side of it, through the real systems:
##   burn (or heat > 0)  Fire.add_spot "fire" at the contact (Fire.tick, run by Matter, chars the robe, then the flesh, to bone)
##   cold (heat < 0)     VoxelPart.frozen_until + a "frost" spot + Fighter.slow (the sapphire's rule, match.gd:4546)
##   wet, heat, charge   written into Matter on the part (Matter owns what they do together: douse, steam, freeze...)
## Every blow carries a "chip" block: the voxels it takes at the point of impact, by its damage, the element's way (HitChips,
## hooked in Fighter.apply_hit; Guy's order "every hit takes voxels"), and what Wrecksmith let go without a piece falls as one.
## Missiles are not hit here: they are Weapons and Combat computes their blows (task P3-2).
## Area hits (ev.radius_m > 0): ev.point is the centre; `area` gives each part its share as Throwables.blast does, and the
## blows go through HitQueue (at most one Fighter.apply_hit per fighter per physics step).

## A HitEvent's kind as Wrecksmith's blow type.
const TYPE_OF := {"stab": "point", "cut": "edge", "blunt": "blunt", "push": "blunt", "burn": "blunt"}


## How hard a school's matter strikes (data/schools.json element.hardness; spell.hardness_default when it has none).
static func hardness_of(school: String) -> float:
	var e: Dictionary = Grammar.school(school).get("element", {})
	return float(e.get("hardness", Tuning.f("spell.hardness_default")))


## How keen it is for a blow of `type` (element.sharpness, or the default point/edge keenness; a blunt blow has none).
static func sharpness_of(school: String, type: String) -> float:
	if type == "blunt":
		return 0.0
	var e: Dictionary = Grammar.school(school).get("element", {})
	var s := float(e.get("sharpness", 0.0))
	if s > 0.0:
		return s
	return Tuning.f("spell.sharpness_point") if type == "point" else Tuning.f("spell.sharpness_edge")


## The blow's direction: the way the spell was moving, else into the surface.
static func dir_of(ev: HitEvent) -> Vector3:
	if ev.velocity.length() > 0.001:
		return ev.velocity.normalized()
	return -ev.normal.normalized() if ev.normal.length() > 0.001 else Vector3.DOWN


## Wrecksmith's hit dictionary for `ev` on `part` (Fighter.apply_hit's keys). `J` is the blow in N s (< 0: ev.momentum());
## `face` the point on the part (an area hit's; else ev.point).
## `sever` false: it may not sever even if ev.can_sever (HitQueue's merge of a blow that may not with one that may).
static func hit_dict(ev: HitEvent, part: VoxelPart, J := -1.0, face: Variant = null, sever := true) -> Dictionary:
	var type := String(TYPE_OF.get(ev.kind, "blunt"))
	var at: Vector3 = face if face is Vector3 else ev.point
	var dir := dir_of(ev)
	if ev.radius_m > 0.0 and part != null:
		var away := at - ev.point
		dir = away.normalized() if away.length() > 0.001 else dir
	var h := {"impulse": (ev.momentum() if J < 0.0 else J), "type": type, "hardness": hardness_of(ev.school),
		"sharpness": sharpness_of(ev.school, type), "point": at, "dir": dir, "axis": dir, "crush": 0.0, "heavy": 0.0}
	# Every hit takes voxels at the point of impact, by its damage, the element's way (HitChips; Guy's order). Only Ordan's
	# blows carry this block: Wrecksmith's own never do.
	h["chip"] = {"school": ev.school, "kind": ev.kind, "area": ev.radius_m > 0.0}
	if type == "edge":
		# A spell's edge is a blade across its flight (its line square to the way it moves, level), as long as the blow is
		# strong (spell.cut_reach_m each way) and as thin as spell.cut_width_m: the cut opens where it struck. (With its line
		# along the flight the cut's plane fell back on the part's own x, and it ran the length of the limb, far from the hit.)
		var ax := dir.cross(Vector3.UP)
		if ax.length() < 0.1:
			ax = dir.cross(Vector3.RIGHT)
		h["axis"] = ax.normalized()
		var cr: Array = Tuning.arr("spell.cut_reach_m")
		var reach := clampf(float(cr[0]) + float(cr[1]) * float(h.impulse), float(cr[0]), float(cr[2]))
		h["blade"] = Vector3(Tuning.f("spell.cut_width_m"), reach, reach)
	if ev.radius_m > 0.0:
		var power := ev.momentum()
		var crater: Array = Tuning.arr("spell.blast_crater_m")
		h["blast"] = ev.point
		h["blast_r"] = minf(float(crater[0]) + float(crater[1]) * power, Tuning.f("spell.blast_crater_max_m"))
		h["blast_power"] = power
		h["blast_radius"] = ev.radius_m
	if not ev.can_sever or not sever:
		h["nosever"] = true   # (traps break but never sever; one spell severs at most one arm: Fighter.apply_hit)
	return h


## Each part of `f` an area hit reaches, with its share of the blow: [{part, face, J, d}], strongest first. The share falls
## off as (1 - d/r)^1.5 from the centre to the face of the part turned to it, as Throwables.blast's (throwables.gd:166);
## a share under spell.blast_min_J is no blow.
static func area(ev: HitEvent, f: Fighter) -> Array:
	var out := []
	if f == null or not is_instance_valid(f) or ev.radius_m <= 0.0:
		return out
	var power := ev.momentum()
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing:
			continue
		var centre := part.global_position
		var to_p := ev.point - centre
		var dc := to_p.length()
		var face := centre + (to_p.normalized() if dc > 0.0001 else Vector3.UP) * minf(dc, 0.1 * f.S)
		var d := face.distance_to(ev.point)
		if d > ev.radius_m:
			continue
		var J := power * pow(1.0 - d / ev.radius_m, 1.5)
		if J < Tuning.f("spell.blast_min_J"):
			continue
		out.append({"part": part, "face": face, "J": J, "d": d})
	out.sort_custom(func(a, b): return float(a.J) > float(b.J) or (float(a.J) == float(b.J) and f.parts.find(a.part) < f.parts.find(b.part)))
	return out


## The blow lands (Fighter.apply_hit) and then the element's side of it. Returns apply_hit's result, with "side": the
## element effects that took (["burn", "cold", "wet", "heat", "charge"]).
static func apply(ev: HitEvent, f: Fighter, part: VoxelPart, J := -1.0, face: Variant = null, sever := true) -> Dictionary:
	if f == null or not is_instance_valid(f) or part == null or not is_instance_valid(part):
		return {}
	var h := hit_dict(ev, part, J, face, sever)
	var res: Dictionary = {}
	if float(h.impulse) > 0.0:
		Knockback.on_hit(ev, f, part, float(h.impulse), h.point)   # (every hit pushes him: docs/tech/knockback.md; blasts: HitQueue.push_area)
		var made0 := Chunk.made
		res = f.apply_hit(part, h)
		HitChips.rescue(res, h.dir)   # (a lump let go without a piece falls as one: nothing of him vanishes)
		HitChips.finish(res, made0)   # (the pieces come off the element's way: frost shards read as ice, fire crumbs as char)
		if ev.radius_m > 0.0 and f.alive and (part == f.torso or part == f.head) and float(h.impulse) >= Tuning.f("spell.blast_shock_min_J"):
			f.blast_shock(part, float(h.impulse))   # (the shock goes through the trunk and the skull: Throwables.blast)
	var at: Vector3 = h.point
	res["side"] = element_side(ev, f, part, at)
	return res


## The element's side of a hit on `part` at `at` (no blow): what the spell's matter does to the body it touches.
static func element_side(ev: HitEvent, f: Fighter, part: VoxelPart, at: Vector3) -> Array:
	var side := []
	if part.severed or part.missing:   # (as `area`: what is off him or gone takes no element)
		return side
	var m := Matter.current
	var heat := ev.heat
	if ev.kind == "burn" and heat <= 0.0:
		heat = 1.0
	if heat > 0.0:
		if not Fire.add_spot(part, "fire", Tuning.f("matter.burn_spot_s") * heat, at).is_empty():
			side.append("burn")
		if m != null:
			m.add_part(part, "heat", heat)
			side.append("heat")
	elif heat < 0.0:
		var k := -heat
		var t := Tuning.f("matter.chill_s") * k
		part.frozen_until = maxf(part.frozen_until, VoxelPart.clock() + t)
		Fire.add_spot(part, "frost", Tuning.f("matter.frost_spot_s") * k, at)
		if f != null and is_instance_valid(f):
			f.slow(t, Tuning.f("matter.chill_slow"))
		side.append("cold")
		if m != null:
			m.add_part(part, "cold", k)
	if ev.wet > 0.0 and m != null:
		m.wet_part(part, ev.wet)
		side.append("wet")
	if absf(ev.charge_e) > 0.0 and m != null:
		m.add_part(part, "charge", ev.charge_e)
		side.append("charge")
	return side
