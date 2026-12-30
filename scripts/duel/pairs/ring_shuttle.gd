extends RefCounted
## A single rigid translation of all surviving limbs, held weapons
## included. The source keeps its camera and its own position.
const Exit := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Transit := preload("res://scripts/duel/pairs/portal_transit.gd")
const OWNER := &"ord_shuttle_cast"


static func eligible(c: Node,f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not c.eligible(f):
		return false
	if f.holding!=null or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) or f.has_meta(Transit.OWNER) or f.has_meta(OWNER):
		return false
	if f is Creature:
		return not f.boss and c.home.room.yields(f)>0.0 and not f.reactor().guarded()
	return f.state=="stand" and not bool(f.mods.get("unstoppable",false)) and "step" not in RuneTrap.takes(f)


static func passable(c: Node,f: Fighter,here: Vector3,there: Vector3,rise: float) -> bool:
	if not here.is_finite() or not there.is_finite() or c.retired or here.distance_to(there)>float(Tuning.value("lab.snatch").range_m):
		return false
	if int(Tuning.value("lab.snatch").pass_limit)<1:
		return false
	return Exit.clear(c,f,here,there,rise)


static func move(f: Fighter,by: Vector3) -> void:
	# The gait solver keeps its planted points in world coordinates.
	# Carry them by the same offset as the two real shins.
	if not f is Creature:
		for ft: Variant in f.feet.values():
			if ft!=null:
				for key: String in ["from","anchor","land"]:
					ft[key] += by
	for limb: RigidBody3D in Exit.limbs(f):
		var v := limb.linear_velocity
		var spin := limb.angular_velocity
		limb.global_position += by
		limb.linear_velocity = v
		limb.angular_velocity = spin
		limb.snap_drawing()
