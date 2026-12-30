extends "res://scripts/duel/pairs/plate_arc.gd"
## Electricity buys the entry burn. A second wound is possible only
## after a real, unbroken passage and a landing on a supported surface.
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
var mouths := []
var falls := []
var spent := 0


func after_burn(f: Fighter,_p: VoxelPart,linked: bool) -> void:
	if linked or not eligible(f):
		return
	var cap := 3 if spec.form=="burst" else int(cfg.doors) if spec.form=="nova" else 1
	if spent>=cap or not home.live():
		return
	if spec.form=="imbue" and source.grabbed_by==f and f.holding!=null:
		var grip: Variant = f.holding.get("target")
		if grip is Dictionary and grip.get("f")==source:
			Social.new(court).let_go(f)
			note("pried",f.get_instance_id())
	if not Trip.allowed(self,f):
		return
	var at := ground(f.torso.global_position)
	if not at.is_finite() or not Path.clear(self,f,at,at,Tuning.f("space.drop_height_m")):
		note("roof",f.get_instance_id())
		return
	spent += 1
	mouths.append({"f":f,"at":at,"exit":at+UP*Tuning.f("space.drop_height_m"),"due":age+float(cfg.tell_s)})
	cue("charge_hum_rise",at)
	note("mouth",at)


func fold_mouths() -> Array:
	var out := []
	for q: Dictionary in mouths:
		out.append(q.at+UP*0.12)
		out.append(q.exit)
	return out


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in mouths.duplicate():
		for p: Vector3 in [q.at+UP*0.12,q.exit]:
			if at.distance_to(p)<=r+0.54 and sees(p,at):
				mouths.erase(q)
				note("sealed",p)
				break


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="earth":
		return
	for q: Dictionary in mouths.duplicate():
		if at.distance_to(q.at)<=r+float(cfg.mouth_m) and sees(q.at+UP*0.12,at+UP*0.09):
			mouths.erase(q)
			note("grounded",at)
	for q: Dictionary in falls:
		if at.distance_to(q.at)<=r+float(cfg.mouth_m) and sees(q.at+UP*0.12,at+UP*0.09):
			q.soft = true
			note("earthed",at)


func _pass(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not eligible(q.f) or flat_gap(q.f,q.at)>float(cfg.mouth_m):
		note("escaped")
		return
	var trip := Trip.begin(self,q.f,q.at,float(cfg.mouth_m))
	if trip.is_empty():
		note("denied")
		return
	falls.append(trip)
	note("limp",q.f.get_instance_id())


func _floor_jolt(a: Dictionary) -> void:
	# A coat keeps its one-actor reply through landing. Other endings
	# retain the grounded splash even when the opening arc spent its links.
	if spec.form=="imbue":
		return
	var origin: Vector3 = a.foot+UP*0.19
	var radius := Tuning.f("combo.lt_space.earth_m")
	for f: Fighter in others():
		if not eligible(f) or f==a.f or struck.has(f.get_instance_id()) or f.in_air() or flat_gap(f,a.foot)>radius:
			continue
		var sole := ground(f.torso.global_position)
		if not sole.is_finite() or absf(sole.y-a.foot.y)>0.19 or not sees(origin,sole+UP*0.19):
			continue
		var p := brushes(f,origin,radius+0.42) if f is Creature else leg(f)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var goal := {"f":f,"at":p.global_position,"kind":"body"}
		var arc := {"a":origin,"b":goal.at,"linked":true,"k":float(cfg.earth_k)}
		var receipt := route(arc,{"f":a.f},goal,true)
		if receipt.get("f")==f:
			note("earth_jolt",f.get_instance_id())


func _land(a: Dictionary) -> void:
	if not is_instance_valid(a.f) or not eligible(a.f):
		return
	var f: Fighter = a.f
	var p := brushes(f,a.foot+UP*0.26,1.74) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	var cap := float(cfg.fall_k)*Tuning.f("combo.lt_space.limp_fall_mult")
	var h := blow(f,p,p.global_position,Vector3.DOWN,Trip.fall_J(self,a,cap),"space")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,0.037)
	note("landing",f.get_instance_id())
	cue("impact_floor",a.foot)
	splash(a.foot+UP*0.18,UP,18,2.55,0.066,[Lip.JADE,WHITE,GOLD])
	if not a.soft:
		# The passage owns the entire control window, including recovery.
		if not f is Creature and f.state=="stand" and not Knockback.guarded(f):
			var left := float(a.cfg.limit_s)-(age-float(a.start))
			if left>0.14:
				f.fall(minf(float(cfg.down_s),left),true)
				note("crumpled",f.get_instance_id())
		_floor_jolt(a)


func tick_images(dt: float) -> void:
	if not home.live():
		retire()
		return
	for q: Dictionary in mouths.duplicate():
		if age>=float(q.due):
			mouths.erase(q)
			_pass(q)
	for a: Dictionary in falls.duplicate():
		var state := Trip.step(self,a,dt)
		if not state.is_empty():
			falls.erase(a)
			if state=="landed":
				_land(a)
		elif not a.soft and is_instance_valid(a.f):
			a.f.stagger = maxf(float(a.f.stagger),dt*1.72)


func lingering() -> bool:
	return not mouths.is_empty() or not falls.is_empty()


func end_images() -> void:
	for a: Dictionary in falls:
		Trip.end(self,a)
	mouths.clear()
	falls.clear()


func _exit_tree() -> void:
	end_images()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in mouths+falls:
		Lip.lip(out,q.at+UP*0.066,UP,0.58,t,1.0)
		Lip.lip(out,q.exit,-UP,0.56,t,1.0)
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP,t*1.42+i*TAU/5.0)
			var a: Vector3 = q.at+d*0.58+UP*0.083
			var b: Vector3 = q.exit+d*0.58
			Ink.line(out,a,a-0.19*d+UP*0.23,0.069,SKY,0.98)
			flash(out,b,b.lerp(a,0.38+0.13*sin(t*6.0+i)),GOLD,0.71,9+i)
		if q.has("speed") and is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			flash(out,q.f.torso.global_position,q.at+UP*0.15,WHITE,0.82,17)
