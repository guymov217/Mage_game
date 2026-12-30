extends "res://scripts/duel/pairs/bench_drive.gd"
## This is a bounded straight shove after the furniture makes
## contact. There is no warp to a wall and no slam without masonry.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const TOW := &"ord_ram_nose"
const MINT := Color("b0fff7")
var nose := {}
var waiting_drive := {}
var fragments := []


func raise() -> void:
	# This repeat site spends the same real prop as every other Ram
	# form. Registering an extra Post would evict a living summon.
	base = spot_ahead()
	if base.is_finite():
		lasting = true
		cue("chunk_rise",base)
		note("post",base)


func _fire() -> void:
	var n := thrown.size()
	super()
	if thrown.size()>n:
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if Garden.opponent(self,f) and not f.has_meta(TOW):
		super(f,p,at,d,k)


func _break(at: Vector3,d: Vector3) -> void:
	if nose.is_empty() and waiting_drive.is_empty():
		super(at,d)


func _repeat() -> void:
	if nose.is_empty() and waiting_drive.is_empty():
		super()


func blow(f: Fighter,part: VoxelPart,at: Vector3,way: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var h := super(f,part,at,way,J,school,kind,heat)
	if h!=null and nose.is_empty():
		h.set_meta(&"ord_ram_entry",get_instance_id())
		if not f is Creature and waiting_drive.is_empty():
			waiting_drive = {"f":f,"p":part,"at":h.point,"d":way,"end":age+0.21}
	return h


func on_arrival(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	# BenchDrive has already verified this exact body, limb and result.
	if not nose.is_empty():
		return
	if f is Creature:
		_begin_carry(f,p,at,d,k)
		return
	if waiting_drive.is_empty() or waiting_drive.f!=f or waiting_drive.p!=p:
		return
	var pending := waiting_drive
	waiting_drive = {}
	if age<float(pending.end):
		_begin_carry(f,p,at,d,k)
	if nose.is_empty():
		_break(at,d)


func _begin_carry(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not nose.is_empty() or not Garden.opponent(self,f) or f.has_meta(TOW) or is_instance_valid(f.grabbed_by) or Knockback.guarded(f) or RuneTrap.has_status(f,"rooted") or f.state!="stand":
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var secs := minf(float(cfg.pin_s),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if secs<0.1 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,secs):
		return
	var speed := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps)*Tuning.f("knockback.gain_hit"))
	var cap := Tuning.f("combo.ram.max_m")
	if spec.form=="burst":
		cap = minf(cap,float(cfg.short_m))
	var at0 := f.torso.global_position
	nose = {"f":f,"p":p,"v":speed*clampf(sqrt(k),0.67,1.0),"d":dir,"a":at0,"last":at0,
		"at":at,"end":age+secs,"born":age,"limit":cap,"k":k,"path":0.0}
	f.set_meta(TOW,self)
	note("carried",f.get_instance_id())
	note("axis",dir)
	note("nose",prop.id)
	cue("hand_close",at)


func _wall(f: Fighter,d: Vector3,step: float) -> Dictionary:
	var a := f.torso.global_position
	var radius := maxf(0.35,float(cfg.head_m))
	var exclude: Array[RID] = []
	if is_instance_valid(gate):
		exclude.append(gate.get_rid())
	var world := get_world_3d().direct_space_state
	for h: float in [0.0,-0.41,0.31]:
		var from := a+UP*h
		var ray := PhysicsRayQueryParameters3D.create(from,from+d*(radius+step),VoxelPart.LAYER_WORLD,exclude)
		var hit := world.intersect_ray(ray)
		if hit.is_empty() or hit.normal.dot(d)>-0.54 or absf(hit.normal.y)>0.49 or not hit.collider is StaticBody3D:
			continue
		return hit
	return {}


func _release_nose(why: String) -> void:
	if nose.is_empty():
		return
	var f: Fighter = nose.f if is_instance_valid(nose.f) else null
	var a: Vector3 = nose.last
	var d: Vector3 = nose.d
	var path := float(nose.path)
	if is_instance_valid(f) and f.has_meta(TOW) and f.get_meta(TOW)==self:
		f.remove_meta(TOW)
		if not f is Creature and f.reel_t<=get_physics_process_delta_time()*2.05 and f.reel_v.dot(d)>0.0:
			f.reel_t = 0.0
			f.reel_s = 0.0
	nose.clear()
	note("travel",path)
	note(why,a)
	if not retired and is_inside_tree():
		_break(a-d*0.26,-d)


func _crash(f: Fighter,d: Vector3,hit: Dictionary) -> void:
	var p := f.torso
	if not is_instance_valid(p) or p.missing or p.severed:
		_release_nose("slipped")
		return
	var amount := minf(left_for(f),budget*float(cfg.slam_k)*clampf(float(nose.k),0.26,1.0))
	var at := p.global_position+d*minf(0.154,p.half_ext.z)
	var h := blow(f,p,at,-d,amount,"arcane","blunt")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"force_ram_wall",prop.id)
		eats(h,float(cfg.bust_m)*sqrt(maxf(0.16,float(nose.k))))
		fragments.append({"at":hit.position,"born":age,"normal":hit.normal})
		note("stone",hit.position)
		note("slam_budget",amount)
		cue("impact_stone",hit.position)
	_release_nose("stopped")


func tick_extra(dt: float) -> void:
	if not waiting_drive.is_empty() and age>=float(waiting_drive.end):
		var pending := waiting_drive
		waiting_drive = {}
		_break(pending.at,pending.d)
	fragments = fragments.filter(func(q):return age-float(q.born)<0.39)
	if nose.is_empty():
		return
	var f: Fighter = nose.f if is_instance_valid(nose.f) else null
	if not home.live() or not Garden.opponent(self,f) or not is_instance_valid(f.torso) or not f.has_meta(TOW) or f.get_meta(TOW)!=self or Knockback.guarded(f) or RuneTrap.has_status(f,"rooted") or f.state!="stand" or is_instance_valid(f.grabbed_by):
		_release_nose("slipped")
		return
	var a := f.torso.global_position
	var d: Vector3 = nose.d
	var delta: Vector3 = a-nose.last
	nose.last = a
	nose.path += maxf(0.0,delta.dot(d))
	var left := float(nose.limit)-float(nose.path)
	if left<=0.008 or age>=float(nose.end):
		_release_nose("ran_out")
		return
	if absf((a-nose.a).dot(d.cross(UP)))>0.51 or delta.length()>1.43:
		_release_nose("slipped")
		return
	var step := minf(left,float(nose.v)*dt)
	var masonry := _wall(f,d,step)
	if not masonry.is_empty():
		_crash(f,d,masonry)
		return
	if not carry(f,d*step/maxf(dt,0.00001),float(cfg.accel_mps2),dt):
		# A low obstacle can take the feet, but it is not a wall slam.
		_release_nose("low_cover")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if not waiting_drive.is_empty() and school in ["space","necromancy"]:
		var center: Vector3 = waiting_drive.at
		if at.distance_to(center)<=r+0.51 and sees(at,center):
			waiting_drive.clear()
			note("unbound" if school=="space" else "seized",center)
			if school=="necromancy":
				retire()
			return
	if not nose.is_empty() and school in ["space","necromancy"] and at.distance_to(nose.last)<=r+0.51 and sees(at,nose.last):
		_release_nose("unbound" if school=="space" else "seized")
		if school=="necromancy":
			retire()
		return
	super(school,at,r,energy,from)


func ongoing() -> bool:
	return not waiting_drive.is_empty() or not nose.is_empty() or not fragments.is_empty()


func finish_extra() -> void:
	waiting_drive.clear()
	_release_nose("released")
	fragments.clear()


func detail(out: Array) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_prop(p):
			var d := p.vel.normalized()
			for j: int in [-1,1]:
				var a := p.pos+d.cross(UP)*0.22*j
				Ink.line(out,a-d*0.53,a+d*0.17,0.082,STAR,1.07)
	if not nose.is_empty() and is_instance_valid(nose.f) and is_instance_valid(nose.f.torso):
		var d: Vector3 = nose.d
		var side := d.cross(UP)
		var a: Vector3 = nose.f.torso.global_position-d*0.48
		_draw_chair(out,a,side,1.31,0.0 if rest else age)
		for i: int in [-1,1]:
			var b := a+side*0.31*i
			Ink.line(out,b-d*0.47,b+d*0.64,0.092,MINT,1.08)
			Ink.line(out,b+d*0.64,b+d*0.61-side*0.181*i,0.086,STAR,0.87)
			Ink.line(out,b+UP*0.23,b-UP*0.28,0.072,STAR,0.99)
	for q: Dictionary in fragments:
		_slam_picture(out,q)


# Only the paid masonry contact has a fragment record. A broken chair in
# open ground keeps the short, unlit wood breakup from BenchDrive.
func _slam_picture(out: Array,q: Dictionary) -> void:
	var seconds := clampf(age-float(q.born),0.0,0.39)
	var fade := 1.0-seconds/0.39
	var normal: Vector3 = q.normal
	var across := normal.cross(UP).normalized()
	var vertical := across.cross(normal)
	var origin: Vector3 = q.at+normal*0.071
	var wood := Color("799195") if prop.get("kind","") in ["iron","bronze"] else OAK
	var amber := Color("ff8135")
	# An open, orange-white pressure crown blooms in the struck plane.
	var burst := maxf(0.0,1.0-seconds/0.146)
	if burst>0.0:
		var rim := 0.45 if rest else 0.14+0.88*(1.0-burst*burst)
		var hot := 0.63 if rest else 2.7*burst
		out.append(VoxelShape.cube(origin+normal*0.09,0.13+0.23*burst,STAR,hot))
		for i: int in 12:
			var angle := TAU*float(i)/12.0
			var spoke := across*cos(angle)+vertical*sin(angle)
			var corner := across*cos(angle+0.41)+vertical*sin(angle+0.41)
			Ink.line(out,origin+spoke*rim,origin+corner*rim,0.053+burst*0.055,amber,hot)
			if i%2==0:
				Ink.line(out,origin+spoke*rim*0.64,origin+spoke*(rim+0.16),0.075,STAR,hot)
	# Short split boards tumble back into the room with a bright torn edge.
	# These are draw-list cubes only. They never enter SolidPieces.
	var flight := 0.081 if rest else seconds
	for i: int in 15:
		var angle := 2.399963*float(i)
		var spoke := across*cos(angle)+vertical*sin(angle)
		var speed := 2.65+float((i*7)%11)*0.215
		var velocity := spoke*speed+normal*(1.22+0.42*float(i%5))+vertical*1.36
		var center := origin+spoke*0.17+velocity*flight-UP*(4.905*flight*flight)
		var axis := spoke.rotated(normal,(9.4 if i%2 else -7.6)*flight)
		var length := (0.078+float(i%4)*0.044)*fade
		var width := 0.024+0.055*fade
		Ink.line(out,center-axis*length,center+axis*length,width,wood if i%3 else BRASS,0.28+0.5*burst)
		out.append(VoxelShape.cube(center+axis*length,width,GRAIN if i%3 else MINT,0.35+0.84*fade))
