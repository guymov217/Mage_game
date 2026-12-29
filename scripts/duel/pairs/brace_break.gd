extends "res://scripts/duel/pairs/fire_front.gd"
## Reuse the collision-tested pressure route only. The trailing air
## applies velocity to the same body, never a second wound or daze.
const Boots := preload("res://scripts/duel/pairs/wind_step.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const GAP := &"ord_brace_gap"
const WHITE := Color("f6ffff")
var waiting := {}
var incoming := Vector3.FORWARD
var earth_points := []
var sails := []


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[MINT,SKY,WHITE],"sparks":[WHITE,MINT],"light":MINT,"n":13}


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	incoming = d.slide(UP).normalized()
	if incoming.is_zero_approx():
		incoming = flat_aim()
	return super(f,p,pt,d,k,false,side_blow)


func _pin(row_: Dictionary,joint: Variant) -> void:
	var pin := joint as PinJoint3D
	if not is_instance_valid(pin) or pin.is_queued_for_deletion():
		return
	var old := pin.get_param(PinJoint3D.PARAM_IMPULSE_CLAMP)
	row_.pins.append({"pin":pin,"old":old})
	pin.set_param(PinJoint3D.PARAM_IMPULSE_CLAMP,0.001)


func _loosen(row_: Dictionary,body: Fighter) -> void:
	if not is_instance_valid(body) or body.holding==null:
		return
	var held: Dictionary = body.holding
	_pin(row_,held.get("joint"))
	if held.get("extra") is Dictionary:
		_pin(row_,held.extra.get("joint"))


func _control(f: Fighter,k: float) -> void:
	if muted or not eligible(f) or f.has_meta(GAP) or Knockback.guarded(f) or f.state in ["down","rising"] or f.torso.freeze:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or float(home.room.yields(f))<=0.0):
		return
	var id := f.get_instance_id()
	var brace := Boots.anchored(self,f) or Pivot.low(f)
	var delay := Tuning.f("combo.brace_break.delay_s")
	var interval := delay+float(cfg.follow_s)
	# An active brace is already under a control clock. Do not reset it.
	if not brace and not RuneTrap.claim_control(f,interval):
		return
	var row_ := {"f":f,"at":f.torso.global_position,"d":incoming,"k":k,"due":age+delay,
		"end":age+interval,"pushed":false,"pins":[],"braced":brace}
	waiting[id] = row_
	f.set_meta(GAP,self)
	_loosen(row_,f)
	if f.grabbed_by is Fighter:
		_loosen(row_,f.grabbed_by)
	note("released_brace",id)
	note("first",age)


func _restore(id: int) -> void:
	var q: Dictionary = waiting[id]
	waiting.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(GAP) and q.f.get_meta(GAP)==self:
		q.f.remove_meta(GAP)
	for p: Dictionary in q.pins:
		var pin: PinJoint3D = p.pin if is_instance_valid(p.pin) else null
		if pin!=null and not pin.is_queued_for_deletion() and is_equal_approx(pin.get_param(PinJoint3D.PARAM_IMPULSE_CLAMP),0.001):
			pin.set_param(PinJoint3D.PARAM_IMPULSE_CLAMP,float(p.old))
	if not retired and not is_queued_for_deletion():
		note("restored",id)


func _push_again(q: Dictionary) -> void:
	var f: Fighter = q.f
	q.pushed = true
	if Knockback.guarded(f) or f.state in ["down","rising"] or f.torso.freeze:
		return
	var d: Vector3 = q.d
	var a := f.torso.global_position
	for e: Dictionary in earth_points:
		if a.distance_to(e.at)<=float(e.r)+0.84:
			note("grounded",a)
			return
	if not sees(q.at,a) or not thing_ahead(f,d,0.43).is_empty() or DuelWard.covers(f,d):
		note("grounded",a)
		return
	var k := clampf(spec.power,0.77,1.2)*float(q.k)*Tuning.f("combo.payload_share")
	var dv := minf(Boots.speed(self),float(cfg.gust_mps)*k)
	if f is Creature:
		dv *= clampf(home.room.yields(f),0.0,1.0)
	if dv<=0.0:
		return
	var way := (d+UP*(0.51 if spec.form in ["rune","raise"] else 0.11)).normalized()
	var mass := Knockback.body_mass(f)
	var impulse := mass*dv/maxf(0.12,Tuning.f("knockback.gain_hit")*Knockback.school_k("air"))
	Knockback.push_only(f,impulse,way,a,"air")
	sails.append({"at":a,"d":d,"born":age})
	note("second",age)
	note("gust_speed",dv)
	cue("snow_wind",a)


func _advance_waves(dt: float,read: bool) -> void:
	super(dt,read)
	sails = sails.filter(func(q):return age-float(q.born)<0.34)
	earth_points = earth_points.filter(func(q):return age<float(q.end))
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso) or not eligible(q.f) or not q.f.has_meta(GAP) or q.f.get_meta(GAP)!=self:
			_restore(id)
			continue
		if not q.pushed and age>=float(q.due):
			_push_again(q)
		if spec.form=="beam" and held>=0.0 and not jet.is_empty():
			var at: Vector3 = q.f.torso.global_position
			if at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<=0.62:
				q.end = maxf(float(q.end),age+0.07)
		if age>=float(q.end):
			_restore(id)


func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass
func _surface(_q: Dictionary,_a: Vector3,_b: Vector3) -> bool: return false
func water(_at: Vector3,_r: float) -> void: pass


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="earth" or retired:
		return
	earth_points.append({"at":at,"r":r,"end":age+0.43})
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if not q.pushed and is_instance_valid(q.f) and is_instance_valid(brushes(q.f,at,r+0.38)):
			note("grounded",at)
			_restore(id)


func gust(at: Vector3,r: float) -> void:
	super(at,r)
	for id: int in waiting.keys():
		var q: Dictionary = waiting[id]
		if is_instance_valid(q.f) and is_instance_valid(brushes(q.f,at,r+0.22)):
			_restore(id)
			note("dispersed",at)


func active() -> bool:
	return super() or not waiting.is_empty() or not sails.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	for id: int in waiting.keys():
		_restore(id)
	sails.clear()


func paint(out: Array) -> void:
	if retired:
		return
	const BeamInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			BeamInk.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.086,Color("fff5ca"),1.02)
	var t := 0.0 if quiet else age
	_details(out,t)
	for q: Dictionary in sites+([] if trap.is_empty() else [trap]):
		var ht := 0.34 if not trap.is_empty() else (2.13 if spec.form=="raise" else 1.32)
		for j in 5:
			var axis := flat_aim().rotated(UP,j*TAU/5.0+t*2.1)
			var a: Vector3 = q.at+axis*0.37+UP*0.039
			Ink.line(out,a,a+axis.cross(UP)*0.31+UP*ht,0.077,MINT if j%2 else SKY)
			Ink.line(out,a+UP*ht,a+UP*(ht+0.27)+axis*0.22,0.051,WHITE)
	for q: Dictionary in waiting.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var pos: Vector3 = q.f.torso.global_position
		var side: Vector3 = q.d.cross(UP)
		for i: int in [-1,1]:
			var base := pos+side*i*0.41-UP*0.62
			Ink.line(out,base,base+side*i*0.26+UP*0.22,0.069,WHITE)
			Ink.line(out,base+UP*0.29,base+side*i*0.32+UP*0.41,0.071,SKY)
	for q: Dictionary in sails:
		var u := clampf((age-float(q.born))/0.34,0.0,1.0)
		for i in 8:
			var head: Vector3 = q.at+q.d*u*1.16+q.d.cross(UP)*(i-4)*0.17+UP*0.18*sin(i*1.64)
			Ink.line(out,head,head-q.d*0.62+UP*0.16,0.056,WHITE)
	if coat>0.0 and is_instance_valid(source):
		_bell(out,source.torso.global_position+flat_aim().cross(UP)*0.39,t)
