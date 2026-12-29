extends "res://scripts/duel/pairs/shade_body.gd"
## Leaf cover has two independent tests. Wood needs a continuous floor
## to reach the patch. Sight needs a head or trace inside the crown.
const Night := preload("res://scripts/duel/pairs/night_filament.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const LEAVES := [Color("22232f"),Color("171823"),Color("443653"),Color("282435")]
const BARK := Color("594234")
const TIP := Color("719f59")
var roots := []
var crowns := []
var shaded := {}
var entered := {}
var _quiet := false
var _next := 0.0
var _beam_goal := Vector3.INF
var _robe_lit := false


func start() -> void:
	_quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	add_to_group(&"pair_conceals_trace")
	super()


func busy() -> bool:
	return super() or not roots.is_empty() or not crowns.is_empty() or not shaded.is_empty()


func release_look() -> Dictionary:
	return {"chunks":[BARK,TIP,LEAVES[0]],"sparks":[],"light":Color.BLACK,"n":9}


func targetable(f: Fighter) -> bool:
	return super(f) and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func _send(goal: Vector3,kind: String,r: float,k: float,seat := 0) -> void:
	var from := ground(source.torso.global_position)
	if not from.is_finite() or not goal.is_finite() or roots.size()>=10:
		return
	var edge := (goal-from).slide(UP).limit_length(float(cfg.span_m))
	roots.append({"at":from,"goal":from+edge,"way":edge.normalized() if edge.length()>0.03 else flat_aim(),
		"kind":kind,"r":r,"k":k,"seat":seat,"trail":[from],"due":1.45})
	if not told.has("root"):
		note("root",from)
		cue("root_creep",from)


func bolt() -> void:
	_send(ev.lock_point,"bolt",Tuning.f("combo.nature_shadow.radius_m"),1.0)


func burst() -> void:
	var base := feet_point()
	var gap := clampf((ev.lock_point-base).slide(UP).length(),1.55,float(cfg.fan_m))
	_send(base+flat_aim()*gap,"burst",float(cfg.bank_m)*1.34,0.84)


func nova() -> void:
	var at := feet_point()
	_plant(at,"centre",float(cfg.bank_m),0.71)
	for spot: Vector3 in ring(9,float(cfg.nova_m)*0.675):
		_send(spot,"nova",float(cfg.bank_m),0.79)


func wall() -> void:
	var n := int(cfg.wall_n)
	var spots := row(n,maxf(2.01,spec.radius_m))
	for i: int in spots.size():
		_send(spots[i],"wall",float(cfg.wall_hit_m),0.82,i)


func raise() -> void:
	_send(spot_ahead(),"raise",float(cfg.raise_reach_m),0.86)


func stream_path(line: Dictionary) -> void:
	var goal: Vector3 = line.to
	if _beam_goal.distance_to(goal)<1.48 or not roots.is_empty() or crowns.size()>=10:
		return
	_beam_goal = goal
	_send(goal,"beam",1.12,0.76)


func stepped(f: Fighter,at: Vector3) -> void:
	if _thrust(f,at,flat_aim(),0.86):
		_plant(at,"rune",float(cfg.rune_m)+0.15,0.86)


func answer(f: Fighter,_p: VoxelPart,from: Vector3) -> void:
	var at := ground(f.torso.global_position)
	if at.is_finite() and sees(from,at+UP*0.24) and _thrust(f,at,(at-from).slide(UP).normalized(),0.74):
		note("returned",f.get_instance_id())


func _thrust(f: Fighter,at: Vector3,way: Vector3,k: float) -> bool:
	if not targetable(f) or (not f is Creature and f.in_air()):
		return false
	var p := brushes(f,at+UP*0.19,2.6) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.missing or p.severed or p.global_position.y-p.half_ext.y>at.y+0.76:
		return false
	if not sees(at+UP*0.14,p.global_position):
		return false
	if way.is_zero_approx():
		way = flat_aim()
	if warded(f,way,p.global_position,"nature"):
		return false
	var axis := (way+UP*0.43).normalized()
	var h := blow(f,p,p.global_position,axis,budget*float(cfg.impact)*k,"nature")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	var speed := float(cfg.shove_mps)*clampf(sqrt(spec.power*k),0.63,1.0)
	note("pressure",f.get_instance_id())
	pay_off(f,axis,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),Night.powder("nature"),"nature")
	return true


func _plant(at: Vector3,kind: String,r: float,k: float,seat := 0) -> void:
	if not at.is_finite() or crowns.size()>=12 or not ground(at+UP*0.05,0.19).is_finite():
		return
	if kind=="beam" and crowns.any(func(q):return (q.at as Vector3).distance_to(at)<0.85):
		return
	var wait := float(cfg.arm_s) if kind in ["wall","raise"] else 0.0
	crowns.append({"at":at,"kind":kind,"seat":seat,"k":k,"r":r,"born":age,"armed":age+wait,
		"end":age+Tuning.f("combo.nature_shadow.s"),"lit":false})
	home.scar.mark(at,0.41,"soil")
	if not told.has("planted"):
		cue("root_burst",at)
	note("planted",at)


func _crawl(q: Dictionary,dt: float,bodies: Array) -> bool:
	var left := float(cfg.root_mps)*dt
	var head: Vector3 = q.at
	while left>0.0001:
		var gap := (q.goal as Vector3).distance_to(Vector3(head.x,q.goal.y,head.z))
		if gap<=0.015:
			_plant(head,q.kind,q.r,q.k,q.seat)
			return false
		var step := minf(0.15,minf(left,gap))
		var tip := ground(head+q.way*step,0.31)
		if not tip.is_finite() or absf(tip.y-head.y)>float(cfg.rise_m) or not sees(head+UP*0.119,tip+UP*0.119):
			note("stopped",head)
			return false
		head = tip
		q.at = head
		left -= step
		if (q.trail.back() as Vector3).distance_to(head)>0.117:
			q.trail.append(head)
		if q.kind=="beam" and float(q.due)<=0.0:
			_plant(head,"beam",q.r,q.k)
			q.due = 1.56
		q.due -= step
		if q.kind!="bolt":
			continue
		for f: Fighter in bodies:
			if not targetable(f) or flat_gap(f,head)>float(cfg.stick_m) or not sees(head+UP*0.23,skin_at(f,head+UP*0.23)):
				continue
			if _thrust(f,head,q.way,q.k):
				_plant(head,"bolt",q.r,q.k)
				return false
			if blocked.has(f.get_instance_id()):
				return false
	return true


func _inside(q: Dictionary,at: Vector3) -> bool:
	var delta: Vector3 = at-q.at
	return delta.y>=-0.08 and delta.y<=2.07 and delta.slide(UP).length()<=float(q.r) and sees(q.at+UP*0.53,at)


func _hidden(at: Vector3) -> bool:
	for q: Dictionary in crowns:
		if not q.lit and age>=float(q.armed) and _inside(q,at):
			return true
	return false


func obscures(a: Vector3,b: Vector3) -> bool:
	if retired or not a.is_finite() or not b.is_finite():
		return false
	for q: Dictionary in crowns:
		if q.lit or age<float(q.armed):
			continue
		if _inside(q,b):
			return true
		var middle: Vector3 = q.at+UP*1.09
		var point := Geometry3D.get_closest_point_to_segment(middle,a,b)
		if not _inside(q,a) and _inside(q,point):
			return true
	return false


func hides_trace(viewer: Wizard,author: Wizard) -> bool:
	if retired or viewer==author or not is_instance_valid(viewer) or not is_instance_valid(author):
		return false
	if not is_instance_valid(author.f) or not is_instance_valid(author.f.torso) or Reveal.marked(author.f):
		return false
	if author.f==source and coat>0.0 and not _robe_lit:
		return true
	return _hidden(author.f.torso.global_position) and not blocked.has(author.f.get_instance_id())


func _eyes(f: Fighter) -> void:
	var id := f.get_instance_id()
	if Tuning.i("combo.zone_control_hits")<1 or (f is Creature and (f.boss or int(f.memory.get("summoner",-1))==source.slot)):
		return
	if not f is Creature and f!=source and friend(f):
		return
	if entered.has(id) or blocked.has(id) or Knockback.guarded(f) or DuelDodge.passing(f):
		return
	entered[id] = true
	var span := minf(Tuning.f("rune.control_max_s"),float(cfg.dazzle_s)*float(home.room.dazes(f))*Tuning.f("combo.payload_share"))
	if span<=0.04 or home.blinded(f) or not RuneTrap.claim_control(f,span):
		return
	home.blind(f,span)
	var face := {"id":id,"f":f,"end":age+span,"stamp":f.get_meta(&"pair_blind"),"veil":null}
	if f is Creature:
		f.stagger = maxf(f.stagger,minf(span*0.29,0.17))
	elif home.room.mine(f) and DisplayServer.get_name()!="headless":
		var v := Veil.over(home,home.room,f,Tuning.value("light.glare"),span,_quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",LEAVES[0])
		face.veil = v
	shaded[id] = face
	note("bough",id)


func _clear(q: Dictionary) -> void:
	if is_instance_valid(q.veil):
		q.veil.hide()
		q.veil.queue_free()
	if is_instance_valid(q.f) and q.f.get_meta(&"pair_blind",-1.0)==q.stamp:
		q.f.remove_meta(&"pair_blind")
	shaded.erase(q.id)


func _check_view() -> void:
	for q: Dictionary in shaded.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.f.torso) or q.f.get_meta(&"pair_blind",-1.0)!=q.stamp or not _hidden(q.f.torso.global_position):
			_clear(q)


func work(dt: float) -> void:
	if retired:
		return
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		_answer = coat_grab(source.grabbed_by,source.torso.global_position)
		note("shed",source.torso.global_position)
	super(dt)
	var scan := age>=_next
	if roots.is_empty() and not scan:
		return
	var bodies := others()
	for q: Dictionary in roots.duplicate():
		if not _crawl(q,dt,bodies):
			roots.erase(q)
	if not scan:
		return
	_next = age+0.033
	for q: Dictionary in crowns.duplicate():
		var support := ground(q.at+UP*0.05,0.18)
		if age>=float(q.end) or not support.is_finite() or absf(support.y-q.at.y)>0.17:
			crowns.erase(q)
			continue
		if age<float(q.armed):
			continue
		for f: Fighter in bodies:
			if not targetable(f) or flat_gap(f,q.at)>float(q.r):
				continue
			var axis: Vector3 = (f.torso.global_position-q.at).slide(UP).normalized() if q.kind in ["centre","nova","raise"] else flat_aim()
			_thrust(f,q.at,axis,q.k)
	_check_view()
	if not crowns.is_empty():
		for f: Fighter in bodies+[source]:
			if is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and _hidden(f.torso.global_position):
				_eyes(f)


func _crossed(a: Vector3,b: Vector3,pt: Vector3,r: float) -> bool:
	var on := Geometry3D.get_closest_point_to_segment(pt,a,b)
	return on.distance_to(pt)<=r and sees(on+UP*0.032,pt)


func _part(a: Vector3,b: Vector3,r: float,kind: String) -> void:
	if retired:
		return
	if kind!="lit":
		for q: Dictionary in roots.duplicate():
			for pt: Vector3 in q.trail:
				if _crossed(a,b,pt+UP*0.073,r+0.14):
					roots.erase(q)
					note(kind,pt)
					break
		if not trap.is_empty() and _crossed(a,b,trap.at+UP*0.06,r+0.18):
			trap.clear()
			note(kind,a)
	for q: Dictionary in crowns.duplicate():
		var pt: Vector3 = q.at+UP*0.86
		if not _crossed(a,b,pt,r+float(q.r)):
			continue
		if kind=="lit":
			if q.lit:
				continue
			q.lit = true
		else:
			crowns.erase(q)
			splash(pt,UP,11,1.6,0.109,[LEAVES[2],BARK],0.0)
		note(kind,q.at)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso) and _crossed(a,b,source.torso.global_position,r+0.37):
		if kind=="lit":
			_robe_lit = true
		else:
			coat = 0.0
		note(kind,source.torso.global_position)
	_check_view()


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	_part(a,b,width,"lit")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		_part(at,at,r,"lit")


func flame(at: Vector3,r: float) -> void:
	_part(at,at,r,"singed")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_part(a,b,r,"pruned")


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in crowns:
		if _inside(q,at):
			return q.at
	return Vector3.INF


func retire() -> void:
	for q: Dictionary in shaded.values():
		_clear(q)
	roots.clear()
	crowns.clear()
	super()


func _exit_tree() -> void:
	for q: Dictionary in shaded.values():
		_clear(q)
	super()


func paint(out: Array) -> void:
	var side := flat_aim().cross(UP)
	for q: Dictionary in roots:
		for i: int in q.trail.size():
			out.append(VoxelShape.cube(q.trail[i]+UP*0.06,0.139,TIP if i%3==0 else BARK,0.04))
		out.append(VoxelShape.cube(q.at+UP*0.12,0.21,TIP,0.11))
	if not trap.is_empty():
		for i in 8:
			out.append(VoxelShape.cube(trap.at+side.rotated(UP,TAU*i/8.0)*0.31+UP*0.051,0.083,LEAVES[i%4],0.0))
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		for i in 12:
			var offset := side.rotated(UP,TAU*i/12.0)*0.273-UP*(0.29 if i%2 else 0.18)
			out.append(VoxelShape.cube(source.torso.global_position+offset,0.143,TIP if _robe_lit else LEAVES[i%4],0.0))
	for q: Dictionary in crowns:
		var grow := smoothstep(0.0,0.27,age-float(q.born))
		var trunk: bool = q.kind=="raise"
		var h := (2.38 if trunk else 1.32)*lerpf(0.12,1.0,grow)
		var r := float(q.r)
		for i in 9:
			out.append(VoxelShape.cube(q.at+UP*h*i/8.0,0.31 if trunk else 0.19,BARK,0.0))
		# Low, wide mushrooms of leaves with an amber fork under each.
		for j in 14:
			var dir := side.rotated(UP,TAU*j/14.0)
			var stem: Vector3 = q.at+dir*r*0.76
			var cap := h*(0.92+0.13*cos(j*2.7))
			for u in 4:
				out.append(VoxelShape.cube(q.at.lerp(stem,u/3.0)+UP*cap*(0.42+u*0.157),0.204,BARK,0.0))
			if q.lit:
				out.append(VoxelShape.cube(stem+UP*cap,0.161,TIP,0.07))
				continue
			for leaf in 5:
				var point := stem+UP*cap*(0.21+leaf*0.224)
				var size := minf(0.67,r*0.45)*lerpf(0.29,1.0,grow)
				out.append(VoxelShape.cube(point,size,LEAVES[(leaf+j)%4],0.009))
			out.append(VoxelShape.cube(stem-dir*r*0.39+UP*cap*1.13,0.41,LEAVES[(j+2)%4],0.021))
