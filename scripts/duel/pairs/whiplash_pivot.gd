extends Node
## The hand has a fixed anchor on the near joint. Its impulse opposes the
## gust, never reels the victim back. The only control is a single fall.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var f: Fighter
var limb: VoxelPart
var dir := Vector3.ZERO
var anchor := Vector3.ZERO
var from := Vector3.ZERO
var turn := 1.0
var dt_alive := 0.0
var done := false
var dropped := false
var why := ""
var cfg: Dictionary


static func low(body: Fighter) -> bool:
	if body.has_meta(&"ord_brace_gap"):
		return false
	return not body is Creature and (body.kneeling or body.stoop > 0.7 or body.torso.global_position.y-body.ground_level < 0.8*body.torso_y)


## Check at the back and both shoulders. A step, shin-high rubble or a
## column really stops the turn. Rays use only solid geometry.
static func braced(body: Fighter, way: Vector3, reach: float) -> bool:
	if body.has_meta(&"ord_jelly_thread"):
		var jelly: Node = body.get_meta(&"ord_jelly_thread").get_ref()
		if is_instance_valid(jelly) and jelly.unsteady(body):
			return false
	if body is Creature:
		return false
	var side := way.cross(UP)
	var space := body.torso.get_world_3d().direct_space_state
	for x in [0.0,0.21,-0.21]:
		var start := body.torso.global_position+side*float(x)
		for y in [start.y,body.ground_level+0.32]:
			start.y = y
			var ray := PhysicsRayQueryParameters3D.create(start,start+way*reach,MASK)
			ray.hit_from_inside = true
			if not space.intersect_ray(ray).is_empty():
				return true
	return false


func begin(body: Fighter, part: VoxelPart, way: Vector3, row: Dictionary) -> void:
	cfg = row
	f = body
	limb = part
	dir = way
	from = f.torso.global_position
	anchor = limb.global_position
	turn = signf((anchor-from).cross(-way).y)
	if turn == 0.0:
		turn = -1.0 if String(limb.part_name).ends_with("L") else 1.0
	add_to_group("pair_grips")


func release(reason: String) -> void:
	if done:
		return
	done = true
	why = reason
	if is_in_group("pair_grips"):
		remove_from_group("pair_grips")


func _valid() -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and is_instance_valid(limb) and not limb.severed and not limb.missing


## A horizontal couple of equal and opposite impulses into shoulder and
## chest. No tug at all once that limb has stopped following the wind.
func _stay(dt: float) -> void:
	if limb.freeze or limb == f.torso:
		return
	var gap := (limb.global_position-anchor).dot(dir)
	var following := maxf(0.0,limb.linear_velocity.dot(dir))
	var dv := minf(following,maxf(0.0,gap*32.0)+float(cfg.pivot_mps)*dt)
	var J := dir*limb.mass*minf(float(cfg.pivot_mps),dv)
	limb.apply_central_impulse(-J)
	f.torso.apply_central_impulse(J)


## A free ragdoll turns about its own centre of mass. Forward pitch
## tips the face toward the paving. Bound the velocity of every limb.
func _tip() -> void:
	var mid := Knockback.com(f)
	var face := Vector3(sin(f.yaw),0,cos(f.yaw))
	var omega := UP*turn*float(cfg.turn_rad_s)+UP.cross(face)*float(cfg.tip_rad_s)
	var cap := float(cfg.pivot_mps)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
			var spin := omega.cross(p.global_position-mid).limit_length(cap)
			p.apply_central_impulse(spin*p.mass)


func _brake(dt: float) -> void:
	var offset := (f.torso.global_position-from).slide(UP)
	var v := f.torso.linear_velocity.slide(UP)
	if v.is_zero_approx():
		return
	var room := maxf(0.0,float(cfg.max_m)-offset.length())
	var limit := minf(1.15,room/maxf(dt,0.32))
	if offset.dot(v) < 0.0 or v.length() <= limit:
		return
	var dv := (v.limit_length(limit)-v).limit_length(27.0*dt)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
			p.apply_central_impulse(p.mass*dv)


func step(c: Node3D, dt: float) -> void:
	if done:
		return
	if not _valid() or not c.home.can_hit(f) or DuelDodge.passing(f):
		release("gone")
		return
	dt_alive += dt
	if dropped:
		if dt_alive >= float(cfg.yank_s)+float(cfg.settle_s) or f.state != "down":
			release("landed")
		else:
			_brake(dt)
		return
	if f.state != "stand" or Knockback.guarded(f) or low(f):
		release("low")
		return
	if braced(f,dir,float(cfg.brace_m)):
		release("braced")
		return
	if (f.torso.global_position-from).slide(UP).length() > float(cfg.max_m):
		release("torn")
		return
	if f is Creature:
		if dt_alive >= float(cfg.yank_s):
			f.stagger = maxf(f.stagger,float(cfg.down_s)*float(c.home.room.dazes(f)))
			release("stagger")
		return
	if f.has_meta(&"ord_brace_gap"):
		anchor = limb.global_position
		return
	_stay(dt)
	_brake(dt)
	if dt_alive < float(cfg.yank_s):
		return
	f.fall(float(cfg.down_s))
	if f.state != "down":
		release("resisted")
		return
	dropped = true
	remove_from_group("pair_grips")
	_tip()
	c.note("turned",f)
	if limb.fracture == 0:
		f._fracture(limb,UP*limb.half_ext.y*0.74,c.budget*float(cfg.hit_k),{},1)
		c.note("cracked",String(limb.part_name))
	c.cue("hand_out",limb.global_position)
