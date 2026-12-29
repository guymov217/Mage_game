extends "res://scripts/duel/pairs/land_cast.gd"
## The paper hound chooses an axis only at rest. The swept body lays
## the slick behind its blades. A wall stops the hit and the strip.
const BONE := Color("ede8cf")
const BLADE := Color("79f2ff")
const FRAME := Color("29588a")
var stops := []
var cuts := []
var skating_until := 0.0
var skating_dir := Vector3.ZERO
var last_heel := Vector3.INF


func created(body: Runner) -> void:
	body.direction = body.face
	body.mode = "ready"
	if spec.form=="wall":
		body.ready_at = age+float(cfg.arm_s)


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	for sign_: float in [-1.0,1.0]:
		var a := ground(at+across*sign_*float(cfg.half_m))
		if a.is_finite() and sees(ev.tip,a+UP*0.24):
			stops.append(a)
	if stops.size()==2:
		send(stops[0],across,float(cfg.run_s))


func nova() -> void:
	for sign_: float in [1.0,-1.0]:
		var d := flat_aim()*sign_
		send(start_at+d*0.71,d,float(cfg.run_s),true)


func _edge(a: Vector3) -> void:
	if not a.is_finite():
		return
	for hole: Dictionary in cuts:
		if a.distance_to(hole.a)<hole.r:
			return
	if ice==null:
		make_ice(float(cfg.lane_s),11.2)
	ice.pour(a,float(cfg.width_m))


func _stride(body: Runner) -> void:
	var a := body.global_position
	var guard := spec.form=="raise"
	var q := body.target(float(cfg.guard_m) if guard else float(cfg.seek_m),true)
	var end := a+body.face*float(cfg.lane_m)
	if spec.form=="wall":
		end = stops[1-body.steps%2]
	elif spec.form=="nova" and body.steps==0:
		end = a+body.direction*float(cfg.radial_m)
	elif not q.is_empty():
		var offset := ((q.at as Vector3)-a).slide(UP)
		var aim := offset.normalized()
		if not aim.is_zero_approx():
			end = a+aim*minf(float(cfg.lane_m),offset.length()+1.17)
	elif guard:
		end = start_at+flat_aim()*0.86+across*(1.84 if body.steps%2==0 else -1.84)
	var delta := (end-a).slide(UP)
	if delta.length()<0.06:
		body.ready_at = age+float(cfg.turn_s)
		return
	body.face = delta.normalized()
	body.route = {"a":a,"end":end,"left":delta.length(),"last":a}
	body.mode = "run"
	body.steps += 1
	note("axis",body.face)
	note("starts",body.steps)
	cue("shard_out",a)


func _lock(body: Runner,q: Dictionary) -> void:
	if body.strikes!=1 or Tuning.i("combo.summon_control_hits")<1:
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or frozen(f)!=null:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or float(home.room.yields(f))<=0.0):
		return
	if not f is Creature and p not in RuneTrap.shins_of(f):
		return
	var span := float(cfg.lock_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span>0.071 and RuneTrap.claim_control(f,span):
		freeze(f,[p],span,q.at,0.74)
		note("ankle",p)
		cue("ice_grow",q.at)


func _bite(body: Runner) -> bool:
	var q := body.target(float(cfg.bite_m),true)
	if q.is_empty() or q.f.in_air():
		return false
	var delta := ((q.at as Vector3)-body.global_position).slide(UP)
	if delta.dot(body.face)<-0.151 or absf(delta.dot(body.face.cross(UP)))>float(cfg.catch_m):
		return false
	var momentum := Tuning.f("combo.skater.speed")*float(cfg.beast_kg)*(0.64 if body.small else 1.0)
	if not impact(body,q,minf(momentum*0.19,budget*float(cfg.hit_k)),clampf(momentum*0.017,0.71,float(cfg.kick_mps))):
		return body.dead
	_lock(body,q)
	body.retire("spent")
	return true


func _stop(body: Runner,blocked_: bool) -> void:
	note("braked",body.global_position)
	splash(body.global_position,UP,11,2.3,0.069,Rock.COLD,0.67)
	if spec.form!="raise" and (blocked_ or body.steps>=int(cfg.runs_n) or spec.form in ["burst","nova","imbue"]):
		body.retire("blocked" if blocked_ else "spent")
		return
	body.ready_at = age+float(cfg.turn_s)
	body.mode = "ready"
	body.wake.clear()


func advance(pet: Fold,dt: float) -> void:
	if not trap.is_empty():
		return
	var body := pet as Runner
	if body.mode=="ready":
		_stride(body)
		if body.mode!="run":
			return
	if _bite(body):
		return
	var a := body.global_position
	var run := minf(float(body.route.left),dt*Tuning.f("combo.skater.speed"))
	var end := body.floor_at(a+body.face*run)
	if not end.is_finite() or absf(a.y-end.y)>0.123 or not body.clear_line(a+UP*0.164,end+UP*0.164):
		_stop(body,true)
		return
	var collision := body.move_and_collide(end-a)
	var b := body.global_position
	var distance := (b-a).slide(UP).length()
	if distance>0.015:
		for j: int in maxi(1,ceili(distance/0.156)):
			_edge(a+body.face*float(j)*0.156)
		body.trace(0.132)
		body.path += distance
		body.route.left -= distance
		note("swept",b)
	if _bite(body):
		return
	if collision!=null or distance<0.015 or body.route.left<=0.031:
		_stop(body,collision!=null)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	var before := coat
	super(h,p)
	if before>0.0 and coat<=0.0:
		skating_until = age+float(cfg.glide_s)
		skating_dir = h.velocity.slide(UP).normalized()
		if skating_dir.is_zero_approx():
			skating_dir = flat_aim()
		note("skating",source)


func before_step(dt: float) -> void:
	cuts = cuts.filter(func(q):return age<float(q.until))
	if age>=skating_until or source.in_air() or source.state!="stand":
		return
	var a := feet_point()
	if not last_heel.is_finite() or a.distance_to(last_heel)>0.144:
		last_heel = a
		_edge(a)
	if sees(a+UP*0.48,a+UP*0.48+skating_dir*0.57):
		carry(source,skating_dir*float(cfg.glide_mps),float(cfg.glide_mps2),dt)


func _clear(at: Vector3,r: float) -> void:
	if ice==null:
		return
	if ice.melt(at,r):
		cuts.append({"a":at,"r":r,"until":age+0.48})
		# A queued rim must not refill a freshly broken patch.
		for pour: Dictionary in ice.pours:
			var keep := []
			for row: Array in pour.todo:
				var k: Vector2i = row[1]
				var delta := Vector2((k.x+0.5)*Zone.CELL-at.x,(k.y+0.5)*Zone.CELL-at.z)
				if delta.length()>r:
					keep.append(row)
			pour.todo = keep
		note("split",at)
		splash(at,UP,9,2.56,0.072,Rock.COLD,0.56)


func crack_track(at: Vector3,r: float,_energy: float) -> void:
	if not retired:
		_clear(at,r)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	_clear(at,r+0.24)
	melt(at,r)
	for body: Runner in pets.duplicate():
		if at.distance_to(body.global_position+UP*0.23)<r:
			body.retire("thawed_runner")


func busy() -> bool:
	return super() or age<skating_until


func retire() -> void:
	skating_until = 0.0
	for shell: Rime in rimes.duplicate():
		shell.thaw()
	rimes.clear()
	super()


func _hound(out: Array,body: Runner) -> void:
	var at := body.global_position
	var d := body.face
	var side := d.cross(UP)
	var k := 0.81 if body.small else 1.0
	var lean := 0.52 if body.mode=="run" else 0.0
	var chest := at+(UP*0.41+d*lean*0.22)*k
	var head := chest+(d*0.39+UP*0.069)*k
	Ink.line(out,chest-d*0.38*k,head,0.116*k,FRAME)
	out.append(VoxelShape.cube(head,0.225*k,BONE,0.0))
	out.append(VoxelShape.cube(head+d*0.13*k-UP*0.054*k,0.137*k,FRAME,0.0))
	for sign_: float in [-1.0,1.0]:
		var eye := head+(side*sign_*0.104+d*0.074)*k
		out.append(VoxelShape.cube(eye,0.067*k,BLADE,1.41))
		Ink.line(out,eye,eye+UP*0.167*k-d*0.129*k,0.073*k,FRAME)
		Ink.line(out,eye+d*0.064*k,eye+(d*0.156-UP*0.179)*k,0.05*k,BONE)
		var skate := at+(side*sign_*0.197+UP*0.089)*k
		Ink.line(out,skate-d*0.45*k,skate+d*0.38*k,0.072*k,BLADE,1.21)
		Ink.line(out,skate+d*0.38*k,skate+(d*0.53+UP*0.124)*k,0.071*k,Ink.WHITE,0.98)
		for i in 5:
			var root := chest-d*i*0.09*k
			var arc := root+(side*sign_*(0.14+0.044*sin(i*0.83))+UP*0.032)*k
			Ink.line(out,root,arc,0.061*k,BONE)
			Ink.line(out,arc,arc+(d*0.056-UP*0.163)*k,0.049*k,BONE)
			if i==0 or i==4:
				var foot := skate+d*(0.242-i*0.13)*k
				Ink.line(out,arc,foot,0.085*k,FRAME)
				out.append(VoxelShape.cube(foot+UP*0.073*k,0.096*k,BONE,0.0))
		for j: int in body.wake.size():
			var old: Vector3 = body.wake[j]+side*sign_*0.195
			if ice!=null and ice.has(old):
				out.append(VoxelShape.cube(old+UP*0.054,0.043+0.036*j/12.0,BLADE,0.89))


func paint(out: Array) -> void:
	super(out)
	for body: Runner in pets:
		if body.exposed:
			_hound(out,body)
	for zone: Vector3 in stops:
		Ink.line(out,zone+UP*0.032,zone+UP*0.47,0.089,BLADE,0.81)
