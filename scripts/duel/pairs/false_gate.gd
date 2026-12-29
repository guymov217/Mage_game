extends "res://scripts/duel/pairs/door_cast.gd"
## Only the burst of air at a real exit can strike. The figure walking
## through it is the owner's visible equipment, with no collision layer,
## breathing, footsteps, wand hum or second spell actor.
const Double := preload("res://scripts/duel/pairs/silent_twin.gd")
const Silk := preload("res://scripts/duel/pairs/wing_etch.gd")
const DAWN := Color("e8a9ff")
const PEARL := Color("fef7ce")
const TEAL := Color("76edca")
const INK := Color("584c88")
var across := 0.0
var revealed := false
var masks := []


func release_look() -> Dictionary:
	return {"chunks":[INK,DAWN],"sparks":[PEARL,TEAL],"light":DAWN,"n":11}


func exit_vector(at: Vector3) -> Vector3:
	var d := -flat_aim()
	if spec.form=="nova":
		d = (at-feet_point()).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
	return d.rotated(UP,across if spec.form=="burst" else float(cfg.angle_rad))*float(cfg.offset_m)+UP*float(cfg.height_m)


func burst() -> void:
	var to := ground(ev.lock_point)
	if not to.is_finite():
		return
	var start := feet_point()
	var foot := ground(start+(to-start).slide(UP).limit_length(float(cfg.blast_m))+UP*0.41)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.63):
		return
	for s: float in [-1.0,1.0]:
		across = s*1.34
		_point(foot,float(cfg.burst_m),0.87)


func unfold(q: Dictionary) -> void:
	var life := float(cfg.image_s)*Tuning.f("combo.payload_share")
	q["end"] = age+life
	q["hit_end"] = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	q["step"] = q.exit
	q["ghost"] = null
	if not revealed and masks.size()<int(cfg.images):
		var image := Double.new()
		add_child(image)
		image.place(source,q.exit,life)
		q.ghost = image
		masks.append(image)
		note("phantom",int(told.get("phantom",0))+1)
	splash(q.exit,q.dir,10,1.33,0.066,[INK,TEAL,DAWN])
	note("opened",q.exit)


func _pressure(q: Dictionary,f: Fighter) -> void:
	if not is_instance_valid(f) or not eligible(f,q.single) or flat_gap(f,q.at)>float(q.r):
		return
	var id := f.get_instance_id()
	if struck.has(id) or q.seen.has(id):
		return
	var exit: Vector3 = q.exit
	var p := brushes(f,exit,float(cfg.range_m))
	if p==null or p.fighter!=f or p.severed or p.missing or p.freeze:
		return
	var face := skin_at(f,exit) if f is Creature else p.global_position
	if absf(face.y-q.at.y)>2.64 or exit.distance_to(face)>float(cfg.range_m) or not sees(exit,face):
		return
	var d := exit.direction_to(face)
	if d.is_zero_approx() or d.dot(q.dir)<0.31:
		return
	q.seen[id] = true
	if Mouth.guarded(self,f,q.gate,face,"space"):
		return
	var h := blow(f,p,face,d,budget*float(cfg.hit_k)*float(q.k),"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",exit)
	eats(h,float(cfg.pit_m))
	var recoil := d.slide(UP).normalized()
	if recoil.is_zero_approx():
		recoil = q.dir
	pay_off(f,recoil,float(cfg.push_mps)*sqrt(float(q.k)),Silk.pay(true),"space")
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	splash(h.point,-d,8,1.76,0.042,[DAWN,PEARL,TEAL])


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if age<=float(q.hit_end) and (read or not q.has("sampled")):
		q["sampled"] = true
		for f: Fighter in others():
			_pressure(q,f)
	if not is_instance_valid(q.ghost):
		return
	var t := age-float(q.t)
	var u := smoothstep(0.0,float(cfg.step_s),t)
	var foot: Vector3 = q.exit+q.dir*u*float(cfg.step_m)-UP*float(cfg.height_m)
	var floor_at := ground(foot+UP*0.16)
	if not floor_at.is_finite() or absf(floor_at.y-foot.y)>0.47:
		q.ghost.hide()
		return
	var height := clampf(source.torso.global_position.y-source.ground_level,0.68,1.48)
	var centre := floor_at+UP*(height+0.042*absf(sin(u*TAU)))
	if not sees(q.exit,centre):
		q.ghost.hide()
		return
	q.step = centre
	q.ghost.visible = true
	q.ghost.global_position = centre
	q.ghost.track(float(q.end)-age)


func _release_picture(q: Dictionary) -> void:
	if not is_instance_valid(q.get("ghost")):
		return
	var image: Node3D = q.ghost
	masks.erase(image)
	image.hide()
	image.queue_free()
	q.ghost = null


func closed(q: Dictionary) -> void:
	_release_picture(q)


func _reveal(at: Vector3) -> void:
	if revealed:
		return
	revealed = true
	for q: Dictionary in fields:
		_release_picture(q)
	note("revealed",at)
	splash(at,UP,14,1.6,0.059,[PEARL,TEAL],0.81)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if retired or revealed:
		return
	for q: Dictionary in fields:
		var at: Vector3 = q.step
		var nearest := Geometry3D.get_closest_point_to_segment(at,a,b) if a!=b else a
		if at.distance_to(nearest)<=width+0.68 and sees(nearest,at):
			_reveal(at)
			return


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func details(out: Array) -> void:
	if held>=0.0 and not jet.is_empty():
		var stem_a: Vector3 = jet.from
		var stem_b: Vector3 = jet.to
		for link: int in 9:
			Silk.line(out,stem_a.lerp(stem_b,link/9.0),stem_a.lerp(stem_b,(link+1)/9.0),0.083,TEAL,1.13)
	for q: Dictionary in fields:
		var u := clampf((age-float(q.t))/float(cfg.step_s),0.0,1.0)
		if u<1.0 or age<float(q.hit_end):
			Lip.lip(out,q.exit,q.dir,0.49,age,1.0-0.67*u,true)
		if not is_instance_valid(q.ghost) or not q.ghost.visible:
			continue
		var front: Vector3 = q.dir
		var side := front.cross(UP)
		var base: Vector3 = q.step+front*0.49+UP*0.11
		var caster: Wizard = ev.caster
		if is_instance_valid(caster):
			base = q.step+(caster.tip()-source.torso.global_position)
		var progress := smoothstep(0.03,0.9,age-float(q.t))
		var prev := base
		# One translucent false glyph traced from the copied wand.
		for i in 24:
			var f := (i+1.0)/24.0
			if f>progress:
				break
			var point := base+front*f*0.33+side*(f*0.47)+UP*(0.21*sin(f*TAU)-0.074*sin(f*TAU*2.0))
			if i%2==0:
				Silk.line(out,prev,point,0.045,DAWN if i%4 else TEAL,0.59)
			prev = point
		out.append(VoxelShape.cube(prev,0.064,PEARL,1.21))
