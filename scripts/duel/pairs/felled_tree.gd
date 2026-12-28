extends "res://scripts/duel/pairs/size_current.gd"
## Lightning first. Only the root gains mass. The toppling silhouette
## warns bystanders on one side, then checks that side again on landing.
const LANE_HALF := 0.61
var discharge := false
var lost_power := false


func bolt() -> void:
	discharge = true
	cue("prism_ray",ev.tip)


func burst() -> void:
	discharge = true
	cue("prism_split",ev.tip)


func _cast_arc(origin: Vector3, way: Vector3, reach: float, seek: bool) -> void:
	var options := []
	if seek:
		for q: Dictionary in PathArc.conductors(self,origin):
			if not q.has("f") or eligible(q.f):
				options.append(q)
	var pick := PathArc.nearest(self,options,origin,reach,way)
	var to: Vector3 = pick.at if not pick.is_empty() else origin + way*reach
	var hit := PathArc.segment(self,origin,to,{},pick)
	_line(origin,hit.at,false,1.36)
	if is_instance_valid(hit.f):
		_impact(hit.f,hit.part,hit.at,origin.direction_to(hit.at),0.83 if spec.form == "burst" else 1.0,false)
	elif hit.kind in ["pool","metal"]:
		_fork(hit,1.0)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if not jet.is_empty() and age >= beam_due and not lost_power:
		beam_due = age + 0.073
		_cast_arc(jet.from,jet.dir,float(cfg.beam_m),true)


func react_to_arc(f: Fighter, p: VoxelPart, flat: Vector3, _linked: bool, _k: float) -> void:
	var duration := float(cfg.slump_s if reverse else cfg.drop_s)
	var q := BodyStep.begin(self,f,p,step_k(),duration)
	if q.is_empty():
		return
	q["born"] = age
	q["land"] = age + minf(float(cfg.crash_s), (float(q.end)-age)*0.77)
	q["axis"] = flat if spec.form == "nova" else flat.cross(UP).normalized() * (-1 if (cast_id+f.slot)%2 else 1)
	q["origin"] = f.torso.global_position
	q["span"] = (1.89 if not f is Creature else 1.36) * float(q.k)
	# Only a free fall has a lane. A mantle answers its own attacker,
	# never a second body or the floor beneath an uninvolved target.
	q["done"] = reverse or spec.form == "imbue"
	if not q.done:
		q["floor_at"] = ground(q.origin,1.77)
		if not q.floor_at.is_finite():
			q.done = true
		else:
			_clip_fall(q)
	q["mass"] = Knockback.body_mass(f)
	q["step"] = 1.0
	if spec.form == "beam" and not reverse:
		_growth(q,0.41)
	changes[q.id] = q
	if f is Creature:
		f.stagger = maxf(f.stagger,float(q.end)-age)
	else:
		f.fall(float(q.end)-age)
	if not reverse:
		var d: Vector3 = q.axis
		if is_instance_valid(f.head) and not f.head.missing and not f.head.severed and not f.head.freeze:
			f.head.apply_central_impulse(d*f.head.mass*1.62)
		note("giant",q.id)
	else:
		note("crumple",q.id)
	note("limp",q.id)


func _growth(q: Dictionary, factor: float) -> void:
	var ratio_step := factor/float(q.step)
	for row_: Array in q.parts:
		var limb: VoxelPart = row_[0] if is_instance_valid(row_[0]) else null
		if limb == null or limb.get_meta(BodyStep.PART_OWNER,0) != get_instance_id():
			continue
		var delta := float(row_[1])
		limb.mass += delta * (ratio_step - 1.0)
		row_[1] = delta * ratio_step
		limb.set_meta(BodyStep.BULK,lerpf(1.0,float(q.k),factor))
	q.step = factor
	q.mass = Knockback.body_mass(q.f)
	note("growth",factor)


# Mark and strike the same strip. A new wall can shorten the warning.
# Removing it cannot expose an unmarked extension at the last moment.
func _clip_fall(q: Dictionary) -> void:
	var base: Vector3 = q.floor_at + UP * 0.45
	var tip: Vector3 = base + q.axis * q.span
	var solid := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(base,tip,MASK))
	if not solid.is_empty():
		q.span = minf(float(q.span),base.distance_to(solid.position))
	if float(q.span) < 0.05:
		q.done = true


func on_size(q: Dictionary, _dt: float) -> void:
	if q.done:
		return
	if float(q.step) < 1.0 and held >= 0.0 and jet.get("hit",{}).get("fighter") == q.f:
		_growth(q,minf(1.0,0.41 + (age - float(q.born))*2.5))
	_clip_fall(q)
	if q.done or age < float(q.land):
		return
	q.done = true
	var f: Fighter = q.f
	if not is_instance_valid(f.torso) or f.torso.freeze or is_instance_valid(f.grabbed_by) or f.torso.global_position.distance_to(q.origin) > 2.75:
		return
	if not f is Creature and f.state != "down":
		return
	var lower: Vector3 = q.floor_at
	var support := ground(q.origin,1.77)
	var base := lower + UP*0.45
	if not support.is_finite() or support.distance_to(lower) > 0.18 or not sees(base,f.torso.global_position):
		return
	var tip: Vector3 = base + q.axis*q.span
	_line(base,tip,true,1.36)
	var best := INF
	var collision := {}
	for victim: Fighter in others():
		if victim == f or not eligible(victim) or struck.has(victim.get_instance_id()):
			continue
		# A large creature's nearest limb to the tip can miss a second
		# limb lying across the middle of the painted strip.
		var parts: Array = victim.parts if victim is Creature else [leg(victim)]
		for p: VoxelPart in parts:
			if not is_instance_valid(p) or p.missing or p.severed or p.fighter != victim:
				continue
			var at := p.global_position
			if victim is Creature:
				var near := Geometry3D.get_closest_point_to_segment(at,base,tip)
				at = p.to_global(p.to_local(near).clamp(-p.half_ext,p.half_ext))
			var along := (at - base).dot(q.axis)
			if along < 0.0 or along > float(q.span) or along >= best:
				continue
			var foot: Vector3 = base + q.axis * along
			if foot.distance_to(at) > LANE_HALF or not sees(base,at):
				continue
			best = along
			collision = {"p":p,"f":victim,"at":at}
	if not collision.is_empty() and not warded(collision.f,q.axis,collision.at,"lightning"):
		var cells: int = (collision.f as Creature).visual.cell_count() if collision.f is Creature and trial_id <= 0 else 0
		var h := blow(collision.f,collision.p,collision.at,q.axis,budget*float(cfg.crash_k),"earth","blunt")
		if h != null:
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"school_trial",true)
			eats(h,float(cfg.pit_m)*0.65)
			_watch_section(h,collision.f,collision.p,cells,{"crash":true,"axis":q.axis})
	_floor_blow(lower,float(q.mass))
	note("landed_mass",q.id)


func _floor_blow(at: Vector3, mass: float) -> void:
	if mass < Tuning.f("combo.lt_size.break_mass"):
		return
	var probe := PhysicsRayQueryParameters3D.create(at + UP * 0.17,at-UP*0.21,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	if hit.is_empty() or hit.normal.y < 0.75:
		return
	var b := SolidPieces.breakable_of(hit.collider)
	if b == null or b.broken or b.kind not in ["wood","ice"] or b._assembled or not is_instance_valid(b.whole_shape):
		return
	if b.whole_shape.shape is BoxShape3D and (b.whole_shape.shape as BoxShape3D).size.y <= 0.32:
		b.struck(hit.position,float(cfg.floor_j),Vector3.DOWN)
		note("thin_floor",b)


func upkeep(_dt: float) -> void:
	if not discharge or lost_power:
		return
	discharge = false
	if spec.form == "bolt":
		_cast_arc(ev.tip,ev.aim_dir,float(cfg.flight_m),true)
	else:
		_cast_arc(ev.tip,ev.aim_dir,float(cfg.burst_m),true)
		for s: int in [-1,1]:
			_cast_arc(ev.tip,ev.aim_dir.rotated(UP,s*deg_to_rad(float(cfg.burst_deg))),float(cfg.burst_m),false)


func felt(school: String, at: Vector3, r: float, energy: float, start_: Vector3) -> void:
	if school == "earth":
		if discharge and Geometry3D.get_closest_point_to_segment(at,ev.tip,ev.tip+ev.aim_dir*float(cfg.flight_m)).distance_to(at) <= r:
			discharge = false
			lost_power = true
		for q: Dictionary in changes.values():
			if is_instance_valid(q.f) and is_instance_valid(q.f.torso) and q.f.torso.global_position.distance_to(at) <= r+0.61:
				shrink_back(q)
	super(school,at,r,energy,start_)


func hazard(at: Vector3) -> Vector3:
	var other := super(at)
	if other.is_finite():
		return other
	for q: Dictionary in changes.values():
		if q.done:
			continue
		var origin: Vector3 = q.floor_at
		var along := (at - origin).dot(q.axis)
		if along < 0.0 or along > float(q.span):
			continue
		var line: Vector3 = origin + q.axis * along
		if (at - line).slide(UP).length() <= LANE_HALF:
			return line
	return Vector3.INF


func details(out: Array) -> void:
	for q: Dictionary in changes.values():
		if q.done or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var foot: Vector3 = q.floor_at + UP * 0.08
		var edge: Vector3 = q.axis.cross(UP) * LANE_HALF
		var t := clampf((age - float(q.born))/maxf(0.01,float(q.land)-float(q.born)),0.0,1.0)
		var head: Vector3 = foot + (q.axis*sin(t*PI*0.5) + UP*cos(t*PI*0.5))*q.span
		Gauge.flash(out,foot,head,Gauge.GOLD,1.36)
		for i in 7:
			var a: Vector3 = foot + q.axis*q.span*i/6.0
			out.append(VoxelShape.cube(a,0.127,Gauge.GOLD,1.23))
			out.append(VoxelShape.cube(a-edge,0.078,Gauge.PALE,0.86))
			out.append(VoxelShape.cube(a+edge,0.078,Gauge.PALE,0.86))
		DrawGauge.clamps(out,q.f.torso.global_position,0.49,Gauge.GOLD)
