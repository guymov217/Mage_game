extends "res://scripts/duel/pairs/amber_contact.gd"
## The toes disappear under a rising golden lip. No limb passes
## through the floor. Only a grounded rival still inside can fall.
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
var mouths := {}
var falls := []


func release_look() -> Dictionary:
	return {"chunks":[Lip.JADE,HONEY],"light":HONEY,"sparks":[PEARL,Lip.SALT],"n":12}


func attached(q: Dictionary,f: Fighter) -> void:
	if not Trip.allowed(self,f):
		return
	var at := ground(f.torso.global_position)
	if not at.is_finite() or not Trip.Path._stand(self,at):
		return
	var due := age+Tuning.f("combo.time_space.sink_s")
	mouths[f.get_instance_id()] = {"at":at,"born":age,"due":due,"f":f,"pocket":q.id,"spent":false}
	cue("charge_hum_rise",at)
	note("sinking",at)


func _holds(q: Dictionary) -> bool:
	var f: Fighter = q.f if is_instance_valid(q.f) else null
	return clock_target(f) and Trip.allowed(self,f) and clockwork.speed(f)<1.0 and flat_gap(f,q.at)<=float(cfg.mouth_m) and sees(q.at+UP*0.14,f.torso.global_position) and pockets.any(func(zone):return zone.id==q.pocket)


func consume_clock_seal(f: Fighter,q: Dictionary) -> bool:
	if not is_same(mouths.get(f.get_instance_id()),q) or q.spent or age<float(q.due) or not _holds(q):
		return false
	q.spent = true
	return true


func _land(trip: Dictionary) -> void:
	if not is_instance_valid(trip.f) or not _allowed(trip.f):
		return
	var f: Fighter = trip.f
	var p := leg(f) if not f is Creature else brushes(f,trip.foot+UP*0.36,1.67)
	if not _live(p):
		return
	var amount := Trip.fall_J(self,trip,float(cfg.fall_k))
	var h := blow(f,p,p.global_position,Vector3.DOWN,amount,"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,0.034)
	splash(trip.foot+UP*0.13,UP,16,2.16,0.068,[HONEY,Lip.JADE])
	note("landing",f.get_instance_id())


func advance(dt: float) -> void:
	super(dt)
	for id: int in mouths.keys():
		var q: Dictionary = mouths[id]
		if not _holds(q):
			mouths.erase(id)
			note("escaped",id)
		elif age>=float(q.due):
			var trip := Trip.begin(self,q.f,q.at,float(cfg.mouth_m),q)
			if not trip.is_empty():
				falls.append(trip)
			mouths.erase(id)
	for trip: Dictionary in falls.duplicate():
		var status := Trip.step(self,trip,dt)
		if status!="":
			falls.erase(trip)
			if status=="landed":
				_land(trip)


func arcane(at: Vector3,r: float) -> void:
	for id: int in mouths.keys():
		var q: Dictionary = mouths[id]
		var mid: Vector3 = q.at+UP*0.18
		if at.distance_to(mid)<r+float(cfg.mouth_m) and sees(mid,at):
			mouths.erase(id)
			note("sealed",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="arcane":
		arcane(at,r)
	super(school,at,r,energy,from)


func active() -> bool:
	return super() or not mouths.is_empty() or not falls.is_empty()


func clear_objects() -> void:
	for trip: Dictionary in falls:
		Trip.end(self,trip)
	falls.clear()
	mouths.clear()
	super()


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired:
		# Descending chevrons point into each live chute.
		var across := flat_aim().cross(UP)
		for site: Dictionary in sites:
			var base: Vector3 = site.at+UP*0.18
			var drift := 0.065*sin(t*4.0)
			for tier in 3:
				var tip := base+UP*(0.36*tier+drift)
				var span := 0.25+0.109*tier
				for side: float in [-1.0,1.0]:
					Ink.line(out,tip,tip+across*side*span+UP*0.32,0.121,Lip.JADE,0.62)
				out.append(VoxelShape.cube(tip,0.15,HONEY,0.86))
	for q: Dictionary in mouths.values():
		var u := clampf((age-float(q.born))/Tuning.f("combo.time_space.sink_s"),0.0,1.0)
		var at: Vector3 = q.at+UP*0.08
		Lip.lip(out,at,UP,0.61,t,u)
		for i in 12:
			var d := flat_aim().rotated(UP,i*TAU/12.0)
			var foot := at+d*0.49
			var edge := foot+UP*(0.1+0.45*u)
			Ink.line(out,foot,edge,0.065,Lip.ABYSS)
			out.append(VoxelShape.cube(edge,0.108,HONEY if i%3 else PEARL,1.05))
		Lip.lip(out,at+UP*Tuning.f("space.drop_height_m"),UP,0.62,t,u)
	for trip: Dictionary in falls:
		Lip.lip(out,trip.exit,UP,0.54,t,0.95)
