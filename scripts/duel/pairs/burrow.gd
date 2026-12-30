extends "res://scripts/duel/pairs/root_gate.gd"
## Ignore an obstruction only when a second downward probe still finds
## continuous ground underneath. Never infer a floor from a wall face.
const WHITE := Color("fffef4")
const GOLD := Color("e4b560")
var vents := []
var next_bore := 0.0
var primed_until := -1.0
var braces: Knockback


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[WHITE,Leaf.LEAVES[3]],"light":WHITE,"n":16}


func valid(f: Fighter) -> bool:
	if not super(f) or friend(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func _soil(at: Vector3) -> Dictionary:
	var span := UP*float(cfg.max_rise_m)
	var skip: Array[RID] = []
	var space := get_world_3d().direct_space_state
	for _i in 6:
		var probe := PhysicsRayQueryParameters3D.create(at+span,at-span,VoxelPart.LAYER_WORLD,skip)
		probe.hit_from_inside = true
		var hit := space.intersect_ray(probe)
		if hit.is_empty():
			return {}
		var p: Vector3 = hit.position
		var body: Object = hit.collider
		var b := SolidPieces.breakable_of(body)
		var surface: Vector3 = hit.normal
		if surface.y>=0.71 and body is StaticBody3D:
			var kind: String = b.kind if is_instance_valid(b) else str(body.get_meta(&"kind",""))
			if kind in ["wood","straw","cloth","paper"] or body.has_meta(&"wooden_bridge"):
				note("timber",p)
				return {}
			if p.distance_to(at)<=float(cfg.max_rise_m)+0.001:
				return {"at":p,"covered":not skip.is_empty()}
		skip.append(hit.rid)
	return {}


func _race(a: Vector3,goal: Vector3,k: float,full: bool,restrict := 0) -> void:
	if not a.is_finite() or not goal.is_finite() or races.size()>=7:
		return
	var soil := _soil(a)
	if soil.is_empty():
		note("gap",a)
		return
	var delta := (goal-a).slide(UP).limit_length(float(cfg.beam_m))
	var d := delta.normalized() if delta.length()>0.06 else flat_aim()
	var extent := delta.length()
	if spec.form in ["bolt","beam"]:
		extent = float(cfg.beam_m)
	elif spec.form in ["wall","raise","burst"]:
		var cover := PhysicsRayQueryParameters3D.create(ev.tip,goal+d*0.16,MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(cover)
		if not hit.is_empty() and absf(hit.normal.y)<0.56:
			extent = minf(float(cfg.beam_m),extent+float(cfg.extra_m))
	var path := PackedVector3Array([a])
	races.append({"road":path,"seen":[true],"aim":a+d*extent,"d":d,"run":0.0,"k":k,"full":full,"restrict":restrict,"hidden":false})
	cue("splinter_hum",a)


func wall() -> void:
	var a := feet_point()
	var side := flat_aim().cross(UP)
	for i: int in int(cfg.post_n):
		var off := side*lerpf(-float(cfg.wall_m),float(cfg.wall_m),float(i)/maxi(1,int(cfg.post_n)-1))
		_race(a,ev.lock_point+off,0.8,false)
	next_post = age+float(cfg.arm_s)


func raise() -> void:
	_race(feet_point(),ev.lock_point,0.91,true)


func imbue() -> void:
	super()
	braces = Knockback.current
	if is_instance_valid(braces):
		braces.pushed.connect(_resist)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0:
		primed_until = age+float(cfg.brace_s)
	super(h,p)


func _resist(f: Fighter,info: Dictionary) -> void:
	if retired or f!=source or not f.alive or f.in_air() or not home.live() or (coat<=0.0 and age>primed_until) or info.get("tk",false):
		return
	var soil := _soil(feet_point())
	if soil.is_empty():
		return
	var axis: Vector3 = info.get("dir",Vector3.ZERO)
	var push := axis.slide(UP)*minf(float(info.get("dv",0.0)),float(home.room.limits().dv_mps))
	if push.length()<0.08:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(-push*p.mass)
	note("braced",push)
	primed_until = -1.0


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	match spec.form:
		"imbue":
			_thrust(f,p,flat_aim(),k)
		"rune","wall":
			var a := ground(from,3.2)
			if a.is_finite() and not _soil(a).is_empty():
				_thrust(f,p,flat_aim(),k)
		"beam":
			# The beam also traces a floor line when its visible ray
			# terminates against cover. Both routes use the same cadence.
			if age>=next_bore:
				next_bore = age+float(cfg.pulse_s)
				_race(feet_point(),p.global_position,k,false)


func _run(q: Dictionary,dt: float) -> void:
	q.run += dt*float(cfg.race_mps)
	while float(q.run)>=float(cfg.step_m):
		q.run -= float(cfg.step_m)
		var a: Vector3 = q.road[-1]
		var delta: Vector3 = (q.aim-a).slide(UP)
		if delta.length()<0.04:
			_lift(q)
			return
		var soil := _soil(a+delta.limit_length(float(cfg.step_m)))
		if soil.is_empty():
			note("gap",a)
			races.erase(q)
			return
		var b: Vector3 = soil.at
		var hidden: bool = soil.covered or not sees(a+UP*0.059,b+UP*0.059)
		q.road.append(b)
		q.seen.append(not hidden)
		if hidden:
			q.hidden = true
			continue
		if q.hidden:
			q.hidden = false
			note("emerged",b)
		if _strike_below(q,b,float(cfg.tip_m)*0.66) and spec.form!="beam":
			_lift(q)
			return


func _strike_below(q: Dictionary,a: Vector3,r: float) -> bool:
	var touched := false
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or (int(q.restrict)!=0 and id!=int(q.restrict)) or flat_gap(f,a)>r:
			continue
		var p := _shin(f,a)
		if not is_instance_valid(p) or not sees(a+UP*0.12,p.global_position):
			continue
		touched = true
		if not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)
		if not q.full and spec.form!="beam":
			break
	return touched


func _lift(q: Dictionary) -> void:
	races.erase(q)
	if q.hidden:
		return
	var a: Vector3 = q.road[-1]
	if q.full:
		_strike_below(q,a,float(cfg.burst_m))
	elif spec.form in ["nova","wall"]:
		_strike_below(q,a,float(cfg.tip_m))
	if spec.form=="wall" and posts.size()<int(cfg.post_n):
		posts.append(a)
	if spec.form=="raise":
		vents.append({"at":a,"born":age,"high":2.47})


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	var at := ground(f.torso.global_position)
	var up := (way.slide(UP)+UP*0.86).normalized()
	var k := Tuning.f("spell.arcane_payload_power")
	var v := minf(Tuning.f("combo.max_push"),speed*k*sqrt(clampf(spec.power,0.54,1.22)))
	var dust := Hand.print_of()
	dust.colors = [WHITE,Leaf.LEAVES[2],Leaf.BARK[3]]
	pay_off(f,up,v/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"nature")
	note("pressure",f.get_instance_id())
	note("heave",up)
	if at.is_finite():
		vents.append({"at":at,"born":age,"high":float(cfg.tip_height_m)})
		cue("root_snap",at)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func advance(dt: float) -> void:
	if spec.form=="beam" and held>=0.0 and not jet.is_empty() and age>=next_bore:
		next_bore = age+float(cfg.pulse_s)
		_race(feet_point(),jet.to,0.77,false)
	super(dt)
	vents = vents.filter(func(q):return age-float(q.born)<0.63)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for q: Dictionary in races.duplicate():
		for i in range(1,q.road.size()):
			if not q.seen[i] or not q.seen[i-1]:
				continue
			var p: Vector3 = q.road[i]+UP*0.05
			var close := a if a==b else Geometry3D.get_closest_point_to_segment(p,a,b)
			if p.distance_to(close)<=r+float(cfg.slit_m) and sees(close,p):
				races.erase(q)
				note(why,p)
				break


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if retired or school!="space":
		return
	_sever(at,at,r,"swallowed")
	if coat>0.0 and at.distance_to(source.torso.global_position)<=r+0.61:
		coat = 0.0
		primed_until = -1.0
		note("unbraced",at)


func moving() -> bool:
	return super() or not vents.is_empty() or age<primed_until


func release_all() -> void:
	if is_instance_valid(braces) and braces.pushed.is_connected(_resist):
		braces.pushed.disconnect(_resist)
	vents.clear()
	super()


func paint(out: Array) -> void:
	if retired:
		return
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Keep the live wand path visible above the burrowing trail.
		var bore_start: Vector3 = jet.from
		var bore_end: Vector3 = jet.to
		for strip in 9:
			var bore_a := bore_start.lerp(bore_end,strip/9.0)
			var bore_b := bore_start.lerp(bore_end,(strip+1)/9.0)
			Ink.line(out,bore_a,bore_b,0.086,WHITE,1.02)
			if strip%2==0:
				out.append(VoxelShape.cube(bore_a.lerp(bore_b,fposmod(t*3.4,1.0)),0.118,GOLD,1.01))
	for q: Dictionary in races:
		for i in range(1,q.road.size()):
			if not q.seen[i] or not q.seen[i-1]:
				continue
			var a: Vector3 = q.road[i-1]+UP*0.024
			var d: Vector3 = q.d.cross(UP)*(0.061 if i%2 else -0.061)
			var b: Vector3 = q.road[i]+UP*0.024
			Ink.line(out,a-d,b+d,0.034,WHITE,1.04)
			for n: int in [-1,1]:
				Ink.line(out,a-d+n*d*1.33,b+d+n*d*1.33,0.038,Leaf.BARK[i%4])
			if i%5==0:
				Ink.line(out,b+d,b+d*4.7+q.d*0.14,0.029,GOLD,0.61)
	for marker: Dictionary in vents:
		var a: Vector3 = marker.at
		var u := clampf((age-float(marker.born))/0.63,0.0,1.0)
		var h := float(marker.high)*sin(PI*sqrt(u))
		for j in 6:
			var d := flat_aim().rotated(UP,j*TAU/6.0)
			var mid := a+d*0.22+UP*h*0.46
			var b := a+d*0.084+UP*h
			Ink.line(out,a+d*0.34,mid,0.119,Leaf.BARK[j%4])
			Ink.line(out,mid,b,0.098,Leaf.LEAVES[j%4])
			Ink.line(out,mid+d*0.071,b+d*0.071,0.047,WHITE,1.08)
	var marks := posts.duplicate()
	if not trap.is_empty():
		marks.append(trap.at)
	if coat>0.0:
		marks.append(feet_point())
	for a: Vector3 in marks:
		for j in 6:
			var d := flat_aim().rotated(UP,j*TAU/6.0)
			var tip := a+d*0.47+UP*(0.21+0.056*sin(4.7*t+j))
			Ink.line(out,a+UP*0.052,tip,0.092,Leaf.BARK[j%4])
			Ink.line(out,tip,tip-d*0.14+UP*0.19,0.051,WHITE,0.94)
