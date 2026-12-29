extends "res://scripts/duel/pairs/buried_iron.gd"
## The lodged slug grows a spring and hunts an actual support. If the
## wall falls or the slug comes out, the spring can do no more work.
const VINE := [Color("22583e"),Color("378454"),Color("8ac75e"),Color("f3e887")]
var tied := {}


func _support(at: Vector3) -> Dictionary:
	var limit := Tuning.f("combo.vine_leash.reach_m")
	var best := {}
	if spec.form in ["wall","raise","imbue"]:
		for q: Dictionary in fields:
			var tip: Vector3 = q.at+UP*0.73
			if at.distance_to(tip)<limit and sees(at,tip):
				limit = at.distance_to(tip)
				best = {"at":tip,"site":q}
	var space := get_world_3d().direct_space_state
	for i in 24:
		var dir := flat_aim().rotated(UP,TAU*i/24.0)
		var ray := PhysicsRayQueryParameters3D.create(at,at+dir*limit,MASK)
		var h := space.intersect_ray(ray)
		if h.is_empty() or absf(h.normal.y)>0.56 or not h.collider is StaticBody3D:
			continue
		var wall := h.collider as StaticBody3D
		if not court.is_ancestor_of(wall):
			continue
		var point: Vector3 = h.position+h.normal*0.054
		var span := at.distance_to(point)
		if span<limit and span>0.13 and sees(at,point):
			limit = span
			best = {"at":point,"wall":wall,"local":wall.to_local(point)}
	return best


func seated(q: Dictionary) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if tied.has(id) or not mobile(f):
		return
	var support := _support(q.at)
	if support.is_empty():
		note("no_anchor",q.at)
		return
	tied[id] = q.id
	q["support"] = support
	q["born"] = age
	q["grip"] = null
	q["slack"] = false
	var knot: Vector3 = support.at
	q["length"] = (knot-f.torso.global_position).slide(UP).length()
	note("leashed",knot)
	cue("root_snap",q.at)


func _slacken(q: Dictionary,why: String) -> void:
	if not q.has("support") or q.slack:
		return
	q.slack = true
	if is_instance_valid(q.grip) and not q.grip.done:
		q.grip.release(why)
	if not retired:
		splash(q.at,UP,8,1.36,0.057,VINE,0.48)
		note("slack",why)


func unseat(q: Dictionary) -> void:
	_slacken(q,"loose")


func tick_pin(q: Dictionary,dt: float) -> void:
	if not q.has("support") or q.slack:
		return
	var f: Fighter = q.f
	var link: Dictionary = q.support
	if link.has("wall"):
		if not is_instance_valid(link.wall) or link.wall.is_queued_for_deletion() or link.wall.collision_layer==0 or (link.wall is Breakable and link.wall.broken) or link.wall.to_global(link.local).distance_to(link.at)>0.13:
			_slacken(q,"fallen")
			return
	elif link.site not in fields:
		_slacken(q,"uprooted")
		return
	var knot: Vector3 = link.at
	if not mobile(f) or DuelDodge.passing(f) or not sees(q.at,knot):
		_slacken(q,"torn")
		return
	if q.has("closed"):
		if not is_instance_valid(q.grip) or q.grip.done:
			_slacken(q,"rest")
		return
	if age-float(q.born)<float(cfg.shoot_s):
		return
	var offset := (knot-f.torso.global_position).slide(UP)
	var gap := offset.length()
	if gap>float(q.length)+float(cfg.tear_m):
		_slacken(q,"torn")
		return
	var dir := offset.normalized()
	if gap<=float(cfg.stop_m) or not thing_ahead(f,dir,0.25).is_empty():
		q["closed"] = true
		var span := minf(Tuning.f("combo.vine_leash.hold_s")*float(home.room.dazes(f)),float(q.end)-age)
		if gap<float(cfg.stop_m)+0.48 and span>0.064 and Tuning.i("combo.zone_control_hits")>0:
			q.grip = hold(f,knot,span,{"limbs":[q.p],"colors":VINE,"width_m":0.059,"turns":2.1})
		if is_instance_valid(q.grip):
			note("held",q.id)
		else:
			_slacken(q,"resisted")
		return
	var speed := Tuning.f("combo.vine_leash.speed")*Tuning.f("combo.payload_share")*clampf(sqrt(spec.power),0.64,1.0)
	var gain := clampf(speed-f.torso.linear_velocity.dot(dir),0.0,float(cfg.reel_mps2)*dt)*clampf(float(home.room.yields(f)),0.0,1.0)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(dir*p.mass*gain)
	note("reeled",dir)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for q: Dictionary in changes.values():
		if not q.has("support") or q.slack:
			continue
		var end: Vector3 = q.support.at
		var hit := Geometry3D.get_closest_point_to_segment(a,q.at,end)
		var from := a
		if not a.is_equal_approx(b):
			var pts := Geometry3D.get_closest_points_between_segments(a,b,q.at,end)
			from = pts[0]
			hit = pts[1]
		if from.distance_to(hit)<=r+0.087 and sees(from,hit):
			_slacken(q,why)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_sever(a,b,r,"cut")


func flame(at: Vector3,r: float) -> void:
	_sever(at,at,r,"burnt")


func details(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in changes.values():
		if not q.has("support") or q.slack:
			continue
		var a: Vector3 = q.at
		var progress := clampf((age-float(q.born))/float(cfg.shoot_s),0.0,1.0)
		var b := a.lerp(q.support.at,progress)
		var side := a.direction_to(b).cross(UP).normalized()
		var width := 0.087 if spec.form=="beam" and not jet.is_empty() else 0.055
		for strand in 2:
			var previous := a
			for i in 16:
				var u := (i+1)/16.0
				var angle := u*15.71+strand*PI+t*5.6
				var p := a.lerp(b,u)+(side*sin(angle)+UP*cos(angle))*0.061
				Ink.line(out,previous,p,width,VINE[1+strand],0.53)
				if i%4==2:
					var leaf := side*0.129*(1.0 if strand else -1.0)+UP*0.139
					Ink.line(out,p,p+leaf,0.064,VINE[3],0.87)
				previous = p
		_stud(out,b,0.59,t)
