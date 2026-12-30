extends RefCounted
## A green stitch takes a leg only once. The actual grip owns the
## control claim. A missed floor, dodge, boss or grabbed target is free.
const LEAVES := [Color("244d30"),Color("59bd65"),Color("c9ff79")]


static func bind(c: Node,f: Fighter,k: float,base_s := -1.0) -> Node:
	if not c.eligible(f) or f.in_air() or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f) or Tuning.i("combo.zone_control_hits")<1:
		return null
	if f is Creature and (f.boss or f.reactor().guarded() or c.home.room.yields(f)<=0.0):
		return null
	var shoe: VoxelPart = c.leg(f)
	if not is_instance_valid(shoe) or shoe.missing or shoe.severed or shoe.freeze:
		return null
	var foot: Vector3 = c.ground(shoe.global_position,1.41)
	var span := (float(c.cfg.grip_s) if base_s<0.0 else base_s)*clampf(c.home.room.dazes(f),0.0,1.0)*k
	if span<0.08 or not foot.is_finite() or not c.sees(foot+Vector3.UP*0.12,shoe.global_position):
		return null
	var tie: Node = c.hold(f,foot,span,{"colors":LEAVES,"width_m":0.062,"turns":2.45})
	if is_instance_valid(tie):
		c.note("stitched",f.get_instance_id())
		c.cue("root_creep",foot)
	return tie


static func cut(c: Node,tie: Node,a: Vector3,b: Vector3,r: float,why: String) -> void:
	if not is_instance_valid(tie) or tie.done:
		return
	var bud: Vector3 = tie.anchor+Vector3.UP*0.19
	var point := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(bud,a,b)
	if point.distance_to(bud)<=r+0.32 and c.sees(point,bud):
		tie.release(why)
		c.note(why,bud)
