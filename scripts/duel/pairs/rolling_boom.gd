extends "res://scripts/duel/pairs/spectral_current.gd"
## Lightning gets there now. Each rolling low note must cross the
## actual space from the strike before it can rattle another body.
const CYAN := Color("68eedf")
const PALE := Color("d9fbff")
var first := Vector3.INF
var waves := []
var answered := {}
var voices := {}
var broken := {}


func conduct_order(q: Dictionary) -> void:
	first = Vector3.INF
	var target := {}
	if spec.form in ["bolt","beam","burst"]:
		var pool := []
		for site: Dictionary in Wire.conductors(self,q.a):
			if not site.has("f") or eligible(site.f):
				pool.append(site)
		var origin: Vector3 = q.a
		target = Wire.nearest(self,pool,origin,origin.distance_to(q.b),origin.direction_to(q.b))
		if not target.is_empty():
			q.b = target.at
			note("bent",q.b)
	fork(route(q,{},target))


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	var fresh := is_instance_valid(f) and not struck.has(f.get_instance_id())
	if not super(f,p,a,d,k,linked):
		return false
	if not fresh:
		return true
	var origin := a
	if spec.form=="nova":
		if not waves.is_empty():
			return true
		origin = feet_point()+UP*0.87
	if not first.is_finite():
		first = origin
	var speed := Tuning.f("combo.thunder.speed_mps")
	var wait := Tuning.f("combo.thunder.warning_s")+origin.distance_to(first)/speed
	var k_ := (Tuning.f("combo.chain_link_share") if linked else Tuning.f("combo.payload_share"))*clampf(spec.power,0.46,1.0)
	var reach := float(cfg.nova_m) if spec.form=="nova" else float(cfg.roll_m)
	waves.append({"at":origin,"axis":d.normalized(),"ready":age+wait,"r":0.0,"far":reach,
		"k":k_,"f":f,"next":0.0,"live":false})
	note("warning",origin)
	return true


func _voice_done(id: int) -> void:
	var flags: Dictionary = RuneTrap._status.get(id,{})
	if flags.get("silenced",-1.0)==voices[id]:
		flags.erase("silenced")
	voices.erase(id)


func _reach_fighter(q: Dictionary,f: Fighter,where: Vector3) -> void:
	var id := f.get_instance_id()
	var dir: Vector3 = (where-q.at).slide(UP).normalized()
	if q.f==f and spec.form!="nova" or dir.is_zero_approx():
		dir = (q.axis as Vector3).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f,dir,where,"sound"):
		answered[id] = true
		note("braced",id)
		return
	answered[id] = true
	var k := float(q.k)*clampf(float(home.room.yields(f)),0.0,1.0)
	if not Knockback.guarded(f) and not (f is Creature and f.boss):
		var push: Vector3 = dir*float(cfg.thump_mps)*k
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
				p.apply_central_impulse(push*p.mass)
	note("boom_hit",id)
	splash(where,UP+dir,9,1.81,0.048,[CYAN,SKY,PALE],0.96)
	if Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	var mute := spec.form=="nova" and not f is Creature
	if mute and RuneTrap.has_status(f,"silenced"):
		return
	var duration := (Tuning.f("sound.nova_silence_s") if mute else float(cfg.stagger_s))*float(q.k)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if duration<0.042 or not RuneTrap.claim_control(f,duration):
		return
	if mute:
		var deadline := RuneTrap.clock()+duration
		if not RuneTrap._status.has(id):
			RuneTrap._status[id] = {}
		RuneTrap._status[id]["silenced"] = deadline
		voices[id] = deadline
		note("silenced",id)
	else:
		f.stagger = maxf(f.stagger,duration)
		note("dazed",id)


func _brittle(a: Vector3,inside: float,outside: float) -> void:
	if broken.size()>=int(cfg.shatter_n):
		return
	for wall: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(wall) or wall.is_queued_for_deletion() or wall.broken or wall.kind not in ["glass","ice","crystal"] or not court.is_ancestor_of(wall) or broken.has(wall.get_instance_id()):
			continue
		var box := Growth.box_of(wall)
		var pt := a.clamp(box.position,box.end)
		var r := a.distance_to(pt)
		if r<inside or r>outside or box.size[box.size.min_axis_index()]>0.35:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,box.get_center(),MASK))
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=wall:
			continue
		broken[wall.get_instance_id()] = true
		var axis := a.direction_to(box.get_center())
		wall.burst_now(pt,flat_aim() if axis.is_zero_approx() else axis,budget*0.081)
		note("shattered",pt)
		if broken.size()>=int(cfg.shatter_n):
			return
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for pt: Vector3 in c.ice_points():
			var gap := pt.distance_to(a)
			if broken.has(pt) or gap<inside or gap>outside or not sees(a,pt-a.direction_to(pt)*minf(0.16,gap)):
				continue
			broken[pt] = true
			c.shatter(pt,0.47)
			note("shattered",pt)
			if broken.size()>=int(cfg.shatter_n):
				return


func tick_images(dt: float) -> void:
	for id: int in voices.keys():
		if RuneTrap.clock()>=float(voices[id]):
			_voice_done(id)
	for q: Dictionary in waves.duplicate():
		if age<float(q.ready):
			continue
		if not q.live:
			q.live = true
			note("boom",q.at)
			cue("splinter_burst",q.at)
		var old := float(q.r)
		q.r = minf(float(q.far),old+dt*Tuning.f("combo.thunder.speed_mps"))
		var a: Vector3 = q.at
		for f: Fighter in others():
			if not eligible(f) or answered.has(f.get_instance_id()) or not is_instance_valid(f.torso):
				continue
			var point := skin_at(f,a)
			var dist := a.distance_to(point)
			if dist<old-0.29 or dist>float(q.r)+0.23 or not sees(a,point):
				continue
			_reach_fighter(q,f,point)
		if age>=float(q.next) or float(q.r)>=float(q.far):
			_brittle(a,maxf(0.0,old-0.47),float(q.r)+0.13)
			q.next = age+0.061
		if float(q.r)>=float(q.far):
			waves.erase(q)


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in waves.duplicate():
		var a: Vector3 = q.at
		if absf(a.distance_to(at)-float(q.r))<=r+0.29 and sees(a,at):
			waves.erase(q)
			note("thinned",at)


func lingering() -> bool:
	return not waves.is_empty() or not voices.is_empty()


func _exit_tree() -> void:
	end_images()
	super()


func end_images() -> void:
	for id: int in voices.keys():
		_voice_done(id)
	waves.clear()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in waves:
		var a: Vector3 = q.at
		var r := maxf(0.13,float(q.r))
		if not q.live:
			var wait := clampf(float(q.ready)-age,0.0,0.24)
			for j in 5:
				var n := flat_aim().rotated(UP,TAU*j/5.0+t*3.1)
				var cap := a+n*(0.18+wait*0.91)
				Ink.line(out,cap,cap-UP*0.19-n*0.087,0.044,CYAN,0.99)
			continue
		for i in 18:
			var n := flat_aim().rotated(UP,i*TAU/18.0)
			var pt := a+n*r
			var side := n.cross(UP)*minf(0.239,r*0.164)
			var high := UP*(0.182+0.096*sin(i*2.71+t*3.1))
			Ink.line(out,pt-side,pt+high,0.062,CYAN,1.18)
			Ink.line(out,pt+high,pt+side,0.053,PALE,0.93)
			if i%2==0:
				out.append(VoxelShape.cube(pt-high*0.67-n*0.19,0.108,SKY,1.31))
