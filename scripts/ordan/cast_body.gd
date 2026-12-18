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
	return maxi((a.upper as VoxelPart).fracture, (a.fore as VoxelPart).fracture)


## The tremor the arm's bones add to the line drawn with that hand, in screen heights (before the recognizer's filter).
static func injury_tremor(w: Wizard, side: String) -> float:
	var fr := arm_fracture(w, side)
	if fr >= 2:
		return Tuning.f("injury.broken_tremor_frac")
	if fr == 1:
		return Tuning.f("injury.cracked_tremor_frac")
	return 0.0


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
