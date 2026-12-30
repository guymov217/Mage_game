extends "res://scripts/duel/pairs/amber_contact.gd"
## Cancel only part of the existing weight. No positive launch, new
## horizontal direction or change to global gravity. Releasing a push
## on a slick floor preserves some travel, never additional speed.
const LILAC := Color("e6d8ff")
const ASH := Color("766199")
const OWN := &"feather_cast"
const GROUP := &"feather_fields"
var light := {}
var grounded := {}


func start() -> void:
	super()
	if not retired:
		add_to_group(GROUP)


func release_look() -> Dictionary:
	return {"chunks":[ASH,LILAC],"light":LILAC,"sparks":[PEARL,HONEY],"n":13}


func fall_rate(at: Vector3) -> float:
	if not retired and spec.form in ["wall","beam","raise"]:
		for q: Dictionary in pockets:
			var mid := closest(q,at)
			if at.distance_to(mid)<float(q.r) and sees(mid,at):
				return Tuning.f("combo.time_levitation.gravity_mult")
	return 1.0


func _allowed_weight(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or grounded.has(f.get_instance_id()) or Knockback.guarded(f) or DuelDodge.passing(f) or f.state!="stand" or f.holding!=null or is_instance_valid(f.grabbed_by):
		return false
	if f.has_meta(OWN) and f.get_meta(OWN)!=get_instance_id():
		return false
	return (f==source and spec.form=="imbue" and coat>0.0) or clock_target(f)


func _mark(f: Fighter) -> void:
	if not _allowed_weight(f):
		return
	var id := f.get_instance_id()
	if not light.has(id):
		f.set_meta(OWN,get_instance_id())
		light[id] = {"f":f,"last":Vector3.ZERO}
		note("feather",id)
	var feather_load := preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
	if feather_load<=0.0:
		_drop(id)
		return
	light[id]["end"] = age+Tuning.f("combo.time_levitation.linger_s")*feather_load


func _drop(id: int) -> void:
	if not light.has(id):
		return
	var q: Dictionary = light[id]
	if is_instance_valid(q.f) and q.f.get_meta(OWN,0)==get_instance_id():
		q.f.remove_meta(OWN)
	light.erase(id)
	note("weight",id)


func _feather(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	var scale := Tuning.f("combo.time_levitation.gravity_mult")
	var flat := f.torso.linear_velocity.slide(UP)
	var old: Vector3 = q.last
	q.last = flat
	# A low stance plants the feet. Ignore input-driven acceleration.
	if not f.in_air() and not f is Creature and f.torso.global_position.y-f.ground_level<f.torso_y*0.78:
		return
	var save := Vector3.ZERO
	if not f.in_air() and old.length()>float(cfg.skid_mps) and flat.length()>0.43 and flat.normalized().dot(old.normalized())>0.91:
		var lost := maxf(0.0,old.length()-flat.length())
		save = flat.normalized()*minf(lost*(1.0-scale),float(cfg.skid_mps2)*dt)
	for p: VoxelPart in f.parts:
		if not _live(p) or p.freeze or p.gravity_scale<=0.0:
			continue
		var compensation := maxf(0.0,f.gravity)*p.gravity_scale*(1.0-scale)*dt
		if get_meta(&"rolled_receipt","")=="chaos+levitation":
			compensation *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)*1.46
		p.apply_central_impulse((UP*compensation+save)*p.mass)


func advance(dt: float) -> void:
	super(dt)
	if spec.form=="imbue" and coat>0.0:
		_mark(source)
	for f: Fighter in others():
		if clockwork.speed(f)<1.0:
			_mark(f)
	for id: int in light.keys():
		var q: Dictionary = light[id]
		if not is_instance_valid(q.f) or not _allowed_weight(q.f) or age>=float(q.end):
			_drop(id)
		else:
			_feather(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["gravity","chaos"]:
		return
	for id: int in light.keys():
		var q: Dictionary = light[id]
		if not is_instance_valid(q.f):
			continue
		if (school=="chaos" and q.f!=source and clockwork.speed(q.f)>=1.0) or (is_instance_valid(brushes(q.f,at,r)) and sees(at,q.f.torso.global_position)):
			grounded[id] = true
			_drop(id)


func active() -> bool:
	return super() or not light.is_empty()


func clear_objects() -> void:
	for id: int in light.keys():
		_drop(id)
	if is_in_group(GROUP):
		remove_from_group(GROUP)
	super()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired:
		# Upturned vanes lift off the clock teeth, in the same direction as the rising feathers.
		var across := flat_aim().cross(UP)
		for i in sites.size():
			var base: Vector3 = sites[i].at+UP*(0.27+0.09*sin(t*3.0+i*0.76))
			var wing := across*(-1.0 if i*2<sites.size()-1 else 1.0)
			var shaft := wing*0.48+UP*(1.27 if i%2 else 1.88)
			Ink.line(out,base,base+shaft,0.089,HONEY,0.95)
			for j in 5:
				var joint := base+shaft*(j*0.145+0.11)
				var spread := 0.27-absf(j-2.0)*0.039
				for sign_: float in [-1.0,1.0]:
					var tip := joint+shaft*0.183+wing*(sign_*spread)
					Ink.line(out,joint,tip,0.121 if sign_>0.0 else 0.086,LILAC if sign_>0.0 else ASH,0.81)
	for q: Dictionary in light.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var base: Vector3 = q.f.torso.global_position-UP*0.71
		for i in 7:
			var u := fposmod(t*0.46+i/7.0,1.0)
			var d := flat_aim().rotated(UP,i*TAU/7.0+u*0.68)
			var tip := base+UP*u*1.36+d*(0.46+0.082*sin(i+t*4.3))
			var side := d.cross(UP)
			Ink.line(out,tip,tip+UP*0.22+side*0.083,0.038,HONEY,0.74)
			for s: int in [-1,1]:
				Ink.line(out,tip+UP*0.064,tip+UP*0.19+side*(s*0.12+0.051),0.055,LILAC,0.82)
