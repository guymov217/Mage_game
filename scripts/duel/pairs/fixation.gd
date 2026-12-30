extends "res://scripts/duel/pairs/relay_light.gd"
## Read an effective ray without writing yaw, pitch, masks, camera
## ownership or the pen. Releasing the pin restores the free ray.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Haze := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const TAG := &"ord_fixation"
const WHITE := Color("fffbe0")
const ROSE := Color("ff68cb")
var pins := {}
var reply := {}
var quiet := false
var relay_at := Vector3.INF


func pay_off(f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	# Keep the incident light below knockdown. Existing guards still block the gaze pin.
	var speed := minf(dv, 1.42) if school == "light" and not f is Creature else dv
	return super(f, way, speed, look, school)


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_bump)
	super()


func release_look() -> Dictionary:
	return {"chunks":[ROSE,WHITE],"light":ROSE,"sparks":[WHITE],"n":14}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func _camera(f: Fighter) -> MagisterCam:
	if is_instance_valid(duel) and f.slot>=0 and f.slot<duel.inputs.size():
		var ci: CasterInput = duel.inputs[f.slot]
		if is_instance_valid(ci) and is_instance_valid(ci.cam) and is_instance_valid(ci.wizard) and ci.wizard.f==f and ci.cam.wizard==ci.wizard:
			return ci.cam
	if is_instance_valid(court.caster) and is_instance_valid(court.caster.cam) and is_instance_valid(court.caster.wizard) and court.caster.wizard.f==f and court.caster.cam.wizard==court.caster.wizard:
		return court.caster.cam
	return null


func view_for(cam: MagisterCam,f: Fighter,origin: Vector3,free_dir: Vector3) -> Vector3:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or not f.has_meta(TAG) or f.get_meta(TAG)!=self:
		return free_dir
	if f.has_meta(&"ord_clear_mind") or f.has_meta(&"ord_swapped_eyes") or f.has_meta(&"stale_viewer") or cam!=_camera(f):
		return free_dir
	var q: Dictionary = pins.get(f.get_instance_id(),{})
	if q.is_empty() or age>=q.end or q.cam!=cam:
		return free_dir
	var d := origin.direction_to(q.point)
	if d.slide(UP).length_squared()<0.0002 or free_dir.dot(d)<-0.98:
		return free_dir
	var cap := float(cfg.calm_cap if quiet else cfg.view_cap)
	var blend := clampf(minf(age-float(q.born),float(q.end)-age)/float(cfg.ease_s),0,1)
	return free_dir.slerp(d,blend*minf(1.0,cap/maxf(0.001,free_dir.angle_to(d)))).normalized()


func relay(f: Fighter,from: Vector3,low: bool,k := 1.0) -> void:
	relay_at = from
	super(f,from,low,k)
	relay_at = Vector3.INF


func _clouded(a: Vector3,b: Vector3) -> bool:
	if Haze._smoke(self,a,b):
		return true
	if is_instance_valid(home.scar):
		for q: Dictionary in home.scar.plumes:
			if home.scar.age-float(q.t0)>=float(q.life):
				continue
			var nearest := Geometry3D.get_closest_point_to_segment(q.at,a,b)
			if q.at.distance_to(nearest)<=q.r:
				return true
	return false


func _pin(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	if f.has_meta(TAG) or f.has_meta(&"ord_clear_mind") or f.has_meta(&"ord_swapped_eyes") or f.has_meta(&"stale_viewer") or Knockback.guarded(f) or f.state!="stand" or Tuning.i("combo.zone_control_hits")<1:
		return
	var eye := Garden.Sight.point(f)
	var cam := _camera(f)
	if not eye.is_finite() or not is_instance_valid(source.torso) or _clouded(eye,source.torso.global_position):
		return
	if f is Creature:
		if f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0:
			return
	elif not is_instance_valid(cam):
		return
	var dot_at := at
	var axis := source.torso.global_position
	if spec.form in ["nova","imbue"]:
		dot_at = ev.caster.tip()
		axis = dot_at
	elif spec.form in ["wall","rune","raise"]:
		dot_at = relay_at
		axis = relay_at
	if not dot_at.is_finite() or not Garden.Sight.sees(self,f,axis,spec.form=="rune"):
		return
	var span := Tuning.f("combo.fixation.hold_s")*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	pins[id] = {"f":f,"p":p,"lp":p.to_local(at),"point":dot_at,"cam":cam,"born":age,"end":age+span,"crest":Garden.Sight.brow(f)}
	f.set_meta(TAG,self)
	note("pin",id)
	cue("orb_seat",dot_at)


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if spec.form=="beam" and not hit.is_empty() and not hit.get("ward",false):
		for q: Dictionary in pins.values():
			var eye := Garden.Sight.point(q.f)
			if eye.is_finite() and eye.distance_to(at)<float(cfg.drag_m) and sees(eye,at):
				q.point = at
				note("drag",at)
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,ROSE)
	if h==null:
		return
	h.heat = 0.2
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_pin(f,p,at)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if not _light_target(f):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	return null


func lamp_light(f: Fighter,_dt: float) -> void:
	if age>=_optic_next and _light_target(f) and not struck.has(f.get_instance_id()):
		_optic_next = age+float(cfg.beat_s)
		relay(f,lamp,false)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func _release_pin(id: int,reason: String) -> void:
	var f: Fighter = pins[id].f
	pins.erase(id)
	if is_instance_valid(f) and f.has_meta(TAG) and f.get_meta(TAG)==self:
		f.remove_meta(TAG)
	note(reason,id)


func _bump(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if not retired and is_instance_valid(f) and p==f.head and h.kind=="blunt" and h.momentum()>0.0 and not result.is_empty() and not result.get("blocked",false) and pins.has(f.get_instance_id()):
		_release_pin(f.get_instance_id(),"bump")


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for id: int in pins.keys():
		var q: Dictionary = pins[id]
		var p: Vector3 = q.point
		var n := a if a==b else Geometry3D.get_closest_point_to_segment(p,a,b)
		if skin==q.f or (n.distance_to(p)<=r+0.38 and sees(n,p)):
			_release_pin(id,"cleared")


func felt(school: String,at: Vector3,r: float,_j: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at+UP*0.83,r,null)


func _update_pin(id: int,dt: float) -> void:
	var q: Dictionary = pins[id]
	var f: Fighter = q.f
	if age>=float(q.end) or not _light_target(f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or not f.has_meta(TAG) or f.get_meta(TAG)!=self or f.has_meta(&"ord_clear_mind") or not is_instance_valid(source.torso):
		_release_pin(id,"released")
		return
	var eye := Garden.Sight.point(f)
	if spec.form in ["nova","imbue"] and is_instance_valid(ev.caster):
		q.point = ev.caster.tip()
	elif spec.form in ["bolt","burst"]:
		q.point = q.p.to_global(q.lp)
	if not eye.is_finite() or not sees(eye,q.point) or not sees(eye,source.torso.global_position) or _clouded(eye,source.torso.global_position):
		_release_pin(id,"hidden")
		return
	if f is Creature:
		if not Garden.Sight.sees(self,f,source.torso.global_position):
			_release_pin(id,"turned")
			return
		var brow := Garden.Sight.brow(f)
		if is_instance_valid(brow) and brow!=f.torso:
			var axis := eye.direction_to(q.point)
			brow.apply_torque_impulse(UP.cross(axis)*float(cfg.head_k)*dt*brow.mass)
		f.stagger = maxf(f.stagger,minf(0.084,float(q.end)-age))
		return
	var cam := _camera(f)
	if not is_instance_valid(cam) or cam!=q.cam or f.has_meta(&"ord_swapped_eyes") or f.has_meta(&"stale_viewer"):
		_release_pin(id,"released")
		return
	var side := "L" if cam.wizard.wand_side()=="R" else "R"
	if DuelWard.held(cam.wizard) and CastBody.hand_there(cam.wizard,side):
		_release_pin(id,"smothered")
		return
	var axis := (source.torso.global_position-eye).slide(UP).normalized()
	if not axis.is_zero_approx() and Vector3(sin(cam.yaw),0,cos(cam.yaw)).dot(axis)<cos(deg_to_rad(float(cfg.break_deg))):
		_release_pin(id,"turned")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	_answer()
	for id: int in pins.keys():
		_update_pin(id,dt)


func busy() -> bool:
	return super() or not reply.is_empty() or not pins.is_empty()


func retire() -> void:
	for id: int in pins.keys():
		_release_pin(id,"released")
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func _iris(out: Array,a: Vector3,r: float,t: float) -> void:
	var x := flat_aim().cross(UP)
	for i in 18:
		var ang := TAU*i/18.0
		var lip := x*cos(ang)*r+UP*sin(ang)*r*(0.51+0.11*cos(4.17*t))
		out.append(VoxelShape.cube(a+lip,0.077,ROSE if i%3 else WHITE,1.3))
	out.append(VoxelShape.cube(a,0.136+0.018*sin(7.9*t),WHITE,1.78))


func paint(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not streaks.is_empty():
		var pulse_stamp: float = streaks.back().born
		var pulse_t := 0.0 if quiet else age
		for trace_leg: Dictionary in streaks:
			if float(trace_leg.born)!=pulse_stamp:
				continue
			var ray_in: Vector3 = trace_leg.a
			var ray_out: Vector3 = trace_leg.b
			var ray_len := ray_in.distance_to(ray_out)
			if ray_len<0.01:
				continue
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.104),1,172)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.107,ROSE,0.95))
				if ray_i%15==6:
					var lens_rise := ray_side.cross(ray_axis).normalized()
					var pulse_open := 0.087+0.017*sin(pulse_t*3.2+ray_i)
					for rim_sign: int in [-1,1]:
						var rim_tip := ray_pt+ray_side*rim_sign*0.172
						Ink.line(out,rim_tip,ray_pt+lens_rise*pulse_open,0.068,WHITE,1.08)
						Ink.line(out,rim_tip,ray_pt-lens_rise*pulse_open,0.068,ROSE,0.81)
	paint_light(out,ROSE)
	var t := 0.0 if quiet else age
	for q: Dictionary in pins.values():
		var at: Vector3 = q.point
		var eye := Garden.Sight.point(q.f)
		_iris(out,at,0.251,t)
		if not eye.is_finite():
			continue
		for i in 9:
			var u := fposmod(i/9.0+t*0.57,1.0)
			out.append(VoxelShape.cube(eye.lerp(at,u),0.038,ROSE if i%2 else WHITE,0.83))
	if lamp.is_finite():
		_iris(out,lamp,0.38,t)
	for p: Vector3 in posts:
		Ink.line(out,p,p+UP*1.59,0.081,ROSE,0.63)
		_iris(out,p+UP*1.56,0.39,t)
	if not trap.is_empty():
		for i in 19:
			var ang := TAU*i/19.0
			var d := flat_aim()*sin(ang)*0.49+flat_aim().cross(UP)*cos(ang)
			out.append(VoxelShape.cube(trap.at+d*trap.r+UP*0.093,0.139,ROSE,0.91))
		_iris(out,trap.at+UP*0.24,0.247,t)
	if halo.is_finite():
		for i in 6:
			var d := flat_aim().rotated(UP,i*TAU/6.0)
			_iris(out,halo+d*spec.radius_m*clampf(age/float(cfg.ring_s),0,1),0.179,t)
