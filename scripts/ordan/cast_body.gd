class_name CastBody
extends RefCounted
## What a wizard's body does to his casting, read from Wrecksmith's real body state (docs/DESIGN.md "פציעות משנות את
## ההטלה", "ידיים: יד אחת ממשיכה, בלי ידיים מפסידים", "הטלה מעבר לשרביט": עמידה). Static and read-only: the Caster asks it
## every physics step and at the release.
##   cracked bone in the casting arm (VoxelPart.fracture 1)   -> a light tremor in the line (injury.cracked_tremor_frac)
##   broken bone (fracture >= 2, Fighter.arm_broken)           -> a strong tremor (injury.broken_tremor_frac); the hand keeps
##                                                               the wand (Fighter.grip_when_broken) and J moves it over
##   cut-off hand (severed / hanging / missing)                -> that hand casts nothing; the other takes the wand
##   both hands gone                                           -> he cannot cast: the round is lost
##   a blow to the head                                        -> the reading is stricter for injury.head_hit_s (Caster)
##   bleeding (parts' bleed + artery > injury.bleeding_min)    -> focus refills slower (ManaPool.bleeding)
##   burning (a fire spot on him, Fire.is_burning)             -> non-water/ice spells cost more focus (Grammar, ctx.burning)
##   a medium cut on the casting arm (muscle and tendon)      -> a light tremor like a cracked bone until it clots
##                                                               (medium_cut: injury.medium_cut_min of the flesh depth, still
##                                                               bleeding over injury.cut_clot_bleed); to the bone it is a broken bone
##   a medium cut on a leg (thigh, shin)                      -> a limp: walk_k = injury.leg_cut_walk until it clots (the duel's
##                                                               DuelDodge writes it into CasterInput.walk_mods["limp"])
##   a leg off (thigh, shin or foot)                          -> he falls and does not rise, casting from the floor (Fighter:
##                                                               sever_rules.legs_drop, can_stand)
## Stance at the release (the "עמידה" channel): airborne (feet off the ground casting.airborne_min_s), running (moving
## faster than casting.moving_min_mps, his speed smoothed over casting.velocity_avg_s: the missile takes his momentum) or standing (+15% power). No crouch or water yet
## (the wizard has no crouch key in the MVP build; the courtyard has no deep water).


## "R" or "L" for a Stroke.Hand.
static func side_of(hand: int) -> String:
	return "L" if hand == Stroke.Hand.LEFT else "R"


static func hand_of(side: String) -> int:
	return Stroke.Hand.LEFT if side == "L" else Stroke.Hand.RIGHT


static func other(side: String) -> String:
	return "L" if side == "R" else "R"


## Whether the hand on `side` is there at all: not cut off, hanging by a flap or missing ("יד כרותה").
static func hand_there(w: Wizard, side: String) -> bool:
	if w == null or w.f == null or not w.f.arm.has(side):
		return false
	var a: Dictionary = w.f.arm[side]
	var fore: VoxelPart = a.fore
	var upper: VoxelPart = a.upper
	return not (fore.severed or fore.hanging or fore.missing or upper.severed or upper.hanging or upper.missing)


## How many of his hands are left (0, 1, 2).
static func hands_left(w: Wizard) -> int:
	return int(hand_there(w, "L")) + int(hand_there(w, "R"))


## The worst bone of that arm: 0 sound, 1 cracked, 2 broken under the skin, 3 broken out of it.
static func arm_fracture(w: Wizard, side: String) -> int:
	if w == null or w.f == null or not w.f.arm.has(side):
		return 0
	var a: Dictionary = w.f.arm[side]
	return maxi(0 if a.upper.has_meta(&"ord_fracture_support") else (a.upper as VoxelPart).fracture, 0 if a.fore.has_meta(&"ord_fracture_support") else (a.fore as VoxelPart).fracture)


## The tremor the arm's bones add to the line drawn with that hand, in screen heights (before the recognizer's filter); a
## medium cut on that arm shakes it like a cracked bone until it clots ("חתך בינוני בזרוע המטילה: כמו עצם סדוקה").
static func beetle_load(w: Wizard, side: String) -> Dictionary:
	if not is_instance_valid(w) or not is_instance_valid(w.f) or not w.f.alive or not w.f.has_meta(&"ord_iron_clamp"):
		return {}
	var q: Dictionary = w.f.get_meta(&"ord_iron_clamp")
	if q.side!=side or not is_instance_valid(q.pet) or q.pet.dead or not is_instance_valid(q.p) or q.p.severed or q.p.missing or w.f.arm[side].fore!=q.p:
		return {}
	if not is_instance_valid(w._wand) or w._wand.holder!=w.f or w.f.weapons.get(side)!=w._wand:
		return {}
	return q


static func injury_tremor(w: Wizard, side: String) -> float:
	var extra := Tuning.f("combo.iron_beetle.accuracy_drop") if not beetle_load(w,side).is_empty() else 0.0
	if is_instance_valid(w) and is_instance_valid(w.f) and w.f.has_meta(&"ord_calm_hand"):
		return extra
	var fr := arm_fracture(w, side)
	if fr >= 2:
		return Tuning.f("injury.broken_tremor_frac")
	if fr == 1 or arm_cut(w, side):
		return minf(Tuning.f("injury.broken_tremor_frac"),Tuning.f("injury.cracked_tremor_frac")+extra)
	return extra


## How deep a wound that took `indices` of `part` reached: 0 at the skin .. 1 at the bone, as a share of the flesh between
## the part's skin and its bone, across the limb (its long axis is the largest of its half extents). A wound that took bone
## voxels reads 1.
static func cut_depth(part: VoxelPart, indices: Array) -> float:
	if part == null or indices.is_empty():
		return 0.0
	var he := part.half_ext
	var ax := 0 if he.x >= he.y and he.x >= he.z else (1 if he.y >= he.z else 2)
	var a := 1 if ax == 0 else 0
	var b := 2 if ax != 2 else 1
	var R := minf(he[a], he[b])
	var bone_r := 0.0
	var deepest := INF
	for i: int in indices:
		if i < 0 or i >= part.bone.size():
			continue
		if part.bone[i]:
			return 1.0
		var lp := part.local_of(i)
		deepest = minf(deepest, Vector2(lp[a], lp[b]).length())
	if deepest == INF or R <= 0.0:
		return 0.0
	# (the bone's own reach across, from the part's marked bone voxels: the flesh runs from it to the skin)
	for i in part.bone.size():
		if part.bone[i]:
			var lp := part.local_of(i)
			bone_r = maxf(bone_r, Vector2(lp[a], lp[b]).length())
	bone_r = minf(bone_r, R * 0.9)
	return clampf((R - deepest) / maxf(R - bone_r, 1e-4), 0.0, 1.0)


## Whether `part_name` carries an open medium cut: one that reached injury.medium_cut_min of the flesh's depth (short of the
## bone: that is a fracture, Wrecksmith's), the part still on him and still bleeding over injury.cut_clot_bleed ("עד שהחתך
## נקרש": Wrecksmith's clotting takes the part's bleed down).
static func medium_cut(w: Wizard, part_name: String) -> bool:
	if w == null or w.f == null or not w.cuts.has(part_name):
		return false
	var p: VoxelPart = w.f.by_name.get(part_name)
	if p == null or not is_instance_valid(p) or p.severed or p.missing or p.fractured:
		return false
	return float(w.cuts[part_name].depth) >= Tuning.f("injury.medium_cut_min") and p.bleed + p.artery > Tuning.f("injury.cut_clot_bleed")


## A medium cut on that arm (upper arm or forearm).
static func arm_cut(w: Wizard, side: String) -> bool:
	if w == null or w.f == null or not w.f.arm.has(side):
		return false
	var a: Dictionary = w.f.arm[side]
	return medium_cut(w, (a.upper as VoxelPart).part_name) or medium_cut(w, (a.fore as VoxelPart).part_name)


## The limp: injury.leg_cut_walk while a leg (thigh or shin, either side) carries a medium cut, else 1 ("חתך בינוני ברגל:
## צליעה, הליכה ב-85% עד שהחתך נקרש").
static func walk_k(w: Wizard) -> float:
	if w == null or w.f == null:
		return 1.0
	for n: String in ["thighL", "thighR", "shinL", "shinR"]:
		if medium_cut(w, n):
			return Tuning.f("injury.leg_cut_walk")
	return 1.0


static func bleeding(w: Wizard) -> bool:
	if w == null or w.f == null:
		return false
	var b := 0.0
	for p: VoxelPart in w.f.parts:
		if is_instance_valid(p) and not p.severed:
			b += maxf(p.bleed, 0.0) + maxf(p.artery, 0.0)
	return b > Tuning.f("injury.bleeding_min")


static func burning(w: Wizard) -> bool:
	return w != null and w.f != null and Fire.is_burning(w.f)


## The "עמידה" channel at this moment: CastContext.AIRBORNE / RUNNING / STANDING.
## `vel`: his velocity along the floor, smoothed over his gait (Caster.velocity_avg); the trunk's own when not given.
static func stance(w: Wizard, vel: Variant = null) -> String:
	if w == null or w.f == null or w.f.torso == null:
		return CastContext.STANDING
	if not w.f.on_ground and w.f.air_time >= Tuning.f("casting.airborne_min_s"):
		return CastContext.AIRBORNE
	var v: Vector3 = vel if vel is Vector3 else w.f.torso.linear_velocity
	if Vector2(v.x, v.z).length() > Tuning.f("casting.moving_min_mps"):
		return CastContext.RUNNING
	return CastContext.STANDING


## His trunk's velocity along the floor (what a running cast hands its missile).
static func velocity(w: Wizard) -> Vector3:
	if w == null or w.f == null or w.f.torso == null:
		return Vector3.ZERO
	var v: Vector3 = w.f.torso.linear_velocity
	return Vector3(v.x, 0.0, v.z) if v.is_finite() else Vector3.ZERO
