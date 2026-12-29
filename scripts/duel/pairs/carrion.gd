extends "res://scripts/duel/pairs/pale_guard.gd"
## A bird guards a specific corpse without consuming or moving it.
## A cast that found no body gets a single short pursuit instead.
const Rook := preload("res://scripts/duel/pairs/carrion_rook.gd")
var birds := []


func shoulder() -> Vector3:
	return source.torso.global_position+UP*0.58+flat_aim().cross(UP)*0.47


func _picture(t: float,_v: float,_lens: Dictionary) -> Array:
	var out := []
	Anatomy.bone(out,Vector3.FORWARD*0.52,Vector3.BACK*0.46,0.113)
	Rook.draw(out,Vector3.FORWARD*0.23,Vector3.FORWARD,Vector3.FORWARD,0.0 if quiet else t,true,0.59)
	return out


func _land(at: Vector3,p: VoxelPart,prey: int,heel := false) -> bool:
	if not _space_for_bone() or retired:
		return false
	var bird := Rook.new()
	if not bird.wake(self,at,p,prey,heel):
		bird.free()
		return false
	birds.append(bird)
	spent += 1
	return true


func _flock(at: Vector3,single := 0) -> void:
	if spent>0 or not at.is_finite() or retired or told.has("ward") or not is_instance_valid(source) or not source.alive:
		return
	if not _space_for_bone():
		note("full")
		return
	var radius := float(cfg.nova_m) if spec.form=="nova" else float(cfg.bone_m)
	var bodies := Growth.bodies()
	if duel==null:
		for dead: Creature in home.room.d.fallen:
			if is_instance_valid(dead) and dead not in bodies:
				bodies.append(dead)
	var nests := []
	for f: Fighter in bodies:
		if not is_instance_valid(f):
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or not court.is_ancestor_of(p) or p.has_meta(Rook.NEST) or p.has_meta(&"carried_bone"):
				continue
			if not p.severed and (f.alive or p!=f.torso):
				continue
			var pt := Fingers.position({"part":p})
			if not pt.is_finite() or pt.distance_to(at)>radius or Fingers.buried(self,pt) or not sees(at+UP*0.14,pt+UP*0.39):
				continue
			nests.append({"pt":pt,"p":p,"gap":pt.distance_squared_to(at)})
	nests.sort_custom(func(a,b):return a.gap<b.gap)
	for q: Dictionary in nests:
		if _land(q.pt+UP*0.39,q.p,0):
			if spec.form!="nova" or not _space_for_bone():
				break
	if spent==0:
		var base := ground(at+UP*0.17)
		if not base.is_finite():
			base = at
		for d: Vector3 in [Vector3.ZERO,-flat_aim()*0.55,flat_aim().cross(UP)*0.53]:
			var perch := base+UP*1.05+d
			if sees(at+UP*0.12,perch) and _land(perch,null,single):
				note("wild")
				return


func imbue() -> void:
	super()
	if not _land(shoulder(),null,0,true):
		coat = 0.0
		note("full")


func _open(q: Dictionary) -> void:
	if spec.form=="raise":
		_flock(q.at)
		return
	super(q)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["nova","rune","wall"]:
		_flock(q.at,int(q.get("single",0)))


func on_surface(hit: Dictionary,_k: float) -> void:
	if spec.form=="bolt":
		_flock(hit.at+hit.normal*0.13)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		_reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	for f: Fighter in others():
		if not _live_foe(f) or not coat_from(f,_reply) or not is_instance_valid(brushes(f,_reply.at,float(cfg.coat_m))):
			continue
		for bird: Rook in birds:
			bird.heel = false
			bird.prey = f.get_instance_id()
			bird.ready_at = age
			bird.until = age+float(cfg.wild_s)
		break
	_reply.clear()


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	_flock(at,f.get_instance_id())


func peck(bird: Rook,f: Fighter,p: VoxelPart,point: Vector3) -> void:
	if not _live_foe(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or not bird.clear_to(point):
		return
	var dir := bird.global_position.direction_to(p.global_position)
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f,dir,point,"beasts"):
		bird.retire("repelled")
		return
	var amount := float(cfg.peck_k)*budget*(0.64 if p==f.head else 1.0)
	if not bird.bound:
		amount *= 1.37
	var h := blow(f,p,point,dir,amount,"beasts","cut")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(float(cfg.beak_k)*clampf(spec.power,0.39,1.37)))
	var flat := dir.slide(UP).normalized()
	var shove := float(cfg.peck_mps)*(1.0 if bird.dives==0 else 0.57)
	pay_off(f,flat if not flat.is_zero_approx() else bird.face,shove/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"beasts")
	note("peck",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	note("pressure",f.get_instance_id())
	cue("bone_click",point)


func _maintain(dt: float) -> void:
	for bird: Rook in birds.duplicate():
		if not is_instance_valid(bird):
			birds.erase(bird)
			continue
		if bird.heel and coat<=0.0 and not _measure_hits.waiting.is_empty():
			continue
		bird.advance(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if not retired and school in ["life","psychic","fire"]:
		if school!="fire":
			_cancel_receipts(at,r)
		for bird: Rook in birds.duplicate():
			if not is_instance_valid(bird):
				continue
			var near_bird := bird.global_position.distance_to(at)<=r+0.17 and bird.clear_to(at)
			var at_bone := bird.bound and is_instance_valid(bird.nest) and bird.nest.global_position.distance_to(at)<=r
			if (school=="life" and (near_bird or at_bone)) or (school=="fire" and at_bone) or (school=="psychic" and near_bird):
				bird.retire("scared" if school=="psychic" else ("burnt_nest" if school=="fire" else "dust"))
				if spec.form=="imbue":
					coat = 0.0
	super(school,at,r,energy,from_)


func extra() -> bool:
	return not birds.is_empty() or super()


func _leave() -> void:
	for bird: Rook in birds.duplicate():
		if is_instance_valid(bird):
			bird.retire()
	birds.clear()
	super()


func _site_art(out: Array,at: Vector3,_r: float,t: float,primed: bool) -> void:
	var front := flat_aim()
	var side := front.cross(UP)
	var high := 1.27 if spec.form=="wall" and not primed else 0.19
	for flip: float in [-1.0,1.0]:
		var nest := at+side*flip*0.41
		Anatomy.bone(out,nest,at+UP*high,0.081)
		for j in 5:
			var pt := nest.lerp(at+UP*high,j*0.168)
			Anatomy.bone(out,pt,pt+side*flip*0.137-front*(0.21+j*0.036),0.067,Rook.WING[j%4])
	Rook.draw(out,at+UP*(high+0.11),front,front,t,false,0.67 if primed else 0.44)


func _extras(out: Array) -> void:
	for bird: Rook in birds:
		if is_instance_valid(bird):
			bird.paint(out,0.0 if quiet else age)
