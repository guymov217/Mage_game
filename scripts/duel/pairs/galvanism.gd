extends "res://scripts/duel/pairs/loom_wisp.gd"
## A spear conducts only as far as it travels. Dead flesh starts a
## hunter from its own rigid body. Without flesh, the point itself
## releases the stored jolt. The two outcomes never stack a limp.
const Charge := preload("res://scripts/duel/pairs/galvanic_limb.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
var limbs := []
var raised_n := 0
var numb := {}
var grounded := false
var next_search := 0.0


func charged_dead() -> Array:
	return Charge.nodes(self)


func busy() -> bool:
	return super() or not limbs.is_empty()


func release_look() -> Dictionary:
	return {"chunks":[Rib.Hands.BONE,Charge.MINT],"sparks":[Charge.GOLD],"light":Charge.MINT,"n":9}


func bolt() -> void:
	_javelin(ev.aim_dir,1.0)


func burst() -> void:
	for i: int in [0,-1,1]:
		_javelin(ev.aim_dir.rotated(UP,i*0.24),0.48)


func _javelin(d: Vector3,k: float) -> void:
	var p := throw_body("necromancy",budget*minf(1.0,k),_arrived.bind(k),_lance,ev.tip,d,by_size("wisp_mps"))
	if p!=null:
		p.hits = p.bounces+1
		p.can_sever = false
		p.g = 0.0
		p.g_after = 0.0


func _lance(t: float,_speed: float) -> Array:
	var out := []
	var root := Vector3.FORWARD*0.31
	var tail := Vector3.BACK*0.61
	Rib.bone(out,root,tail,0.105)
	for sign_: float in [-1.0,1.0]:
		var point := Vector3.RIGHT*sign_*0.16+Vector3.BACK*0.19
		Rib.bone(out,root,point,0.081,Charge.MINT)
		var turn := 0.0 if _quiet else t*3.0
		for i in 9:
			var tip := root.lerp(tail,i/8.0)+Vector3.UP.rotated(Vector3.BACK,turn+i*0.79)*sign_*0.11
			out.append(VoxelShape.cube(tip,0.061,Rib.Hands.JOINT if grounded else Charge.GOLD,0.31))
	return out


func plume(q: Dictionary) -> void:
	if q.kind in ["nova","floor"]:
		q.end = age+0.41
	_search(q.at,q.r)


func _search(at: Vector3,reach: float,single := 0) -> bool:
	if grounded or retired or spec.form=="imbue" or raised_n>=2:
		return false
	var found := false
	for item: Dictionary in Charge.stock(self,at,reach):
		if Charge.awaken(self,item.remnant,single):
			found = true
			if spec.form in ["bolt","rune","beam"]:
				break
	return found


func touch_body(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze or p.stone:
		return
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,at,"necromancy"):
		return
	var h := blow(f,p,at,d,budget*float(cfg.impact)*k,"necromancy","stab")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	_watch_wisp(h,f,p,{"at":h.point,"dir":d,"k":k})


func _deliver_wisp(f: Fighter,p: VoxelPart,h: HitEvent,at: Vector3,d: Vector3,k: float) -> void:
	var live := not grounded and (spec.form=="imbue" or (limbs.is_empty() and not _search(at,float(cfg.flesh_m))))
	if live:
		h.charge_e = float(cfg.charge)*Tuning.f("combo.payload_share")
		SpellHits.element_side(h,f,p,at)
		Charge.stun(self,f,float(cfg.flinch_s))
		note("spark_tip",f.get_instance_id())
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var dv := float(cfg.shove_mps)*clampf(sqrt(spec.power*k),0.59,1.0)
	note("pressure",f.get_instance_id())
	pay_off_at(f,flat,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),Rib.print_of(),"necromancy",p,at)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("bone_click",at)


func on_ground(at: Vector3,_k: float) -> void:
	_search(at,float(cfg.flesh_m))


func _upkeep(q: Dictionary) -> void:
	if q.kind=="raise" and age>=next_search:
		next_search = age+0.18
		_search(q.at,float(q.r))


func work(dt: float) -> void:
	super(dt)
	if not retired:
		Charge.update(self,dt)


func lit_segment(_a: Vector3,_b: Vector3,_width: float,_skin: Fighter) -> void:
	pass


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["earth","life"]:
		return
	var heal := school=="life"
	Charge.clear(self,at,r,"dust" if heal else "grounded")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			if heal:
				p.state = SolidPieces.GONE
				note("dust",at)
			else:
				grounded = true
				note("grounded",at)
	for q: Dictionary in mounts:
		if q.alive and (q.at as Vector3).distance_to(at)<=r+0.81 and sees(at,q.at):
			q.alive = false
			posts.erase(q.foot)
			if q.kind=="raise":
				rise = Vector3.INF
			if q.kind=="coat":
				coat = 0.0
			note("dust" if heal else "grounded",q.at)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at)<=r+0.21:
		trap.clear()
		note("dust" if heal else "grounded",at)


func retire() -> void:
	Charge.clear(self)
	super()


func _exit_tree() -> void:
	Charge.clear(self)
	super()


func paint(out: Array) -> void:
	var side := flat_aim().cross(UP)
	for q: Dictionary in mounts:
		if not q.alive:
			continue
		var base: Vector3 = q.foot
		var high := 0.54
		if q.kind=="wall":
			high = 1.04
		if q.kind=="raise":
			high = 1.44
		if q.kind=="coat":
			base = q.at-UP*0.21
		var cap := base+UP*high
		Rib.bone(out,base,cap,0.097)
		var flex := 0.62 if _quiet else 0.54+0.28*sin(age*4.3)
		Rib.Hands.hand(out,cap,UP,flat_aim(),1.15,flex)
		for s: float in [-1.0,1.0]:
			var elbow := base+UP*high*0.45+side*s*0.38
			Rib.bone(out,base+UP*0.11,elbow,0.073,Charge.MINT)
			Rib.bone(out,elbow,cap,0.073,Charge.MINT)
			out.append(VoxelShape.cube(elbow,0.118,Charge.GOLD,0.38))
	if not ray.is_empty():
		var a: Vector3 = ray.from
		var b: Vector3 = ray.to
		var n := clampi(ceili(a.distance_to(b)*2.6),2,42)
		for i: int in n:
			var here := a.lerp(b,float(i)/n)
			Rib.bone(out,here,a.lerp(b,(i+1.0)/n),0.062,Charge.MINT)
			out.append(VoxelShape.cube(here,0.091,Charge.GOLD,0.33))
	if not trap.is_empty():
		Skull.draw(out,trap.at+UP*0.083,flat_aim(),0.53,0.0,1.0,Charge.GOLD)
	for actor: Charge in limbs:
		if is_instance_valid(actor):
			actor.paint(out)
