extends "res://scripts/duel/pairs/buried_iron.gd"
## A worn fitting outlives the spell. A hostile slug earns a leg knot
## only after a real successful lodge, never on a shield or a glance.
const Knot := preload("res://scripts/duel/pairs/suture_knot.gd")
const Pin := preload("res://scripts/duel/pairs/surgical_pin.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
var mended := {}
var bound := {}
var glints := []


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(f) or not super(f,single) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _patient(f: Fighter) -> bool:
	return not retired and Suture.friendly(self,f) and is_instance_valid(f.torso) and home.can_hit(f) and not DuelDodge.passing(f)


func _fractures(f: Fighter,at: Vector3) -> Array:
	var candidates := []
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p==f.torso or p==f.head or p.missing or p.severed or p.freeze or p.hp<=0.0 or p.prosthetic!="" or p.has_meta(Pin.TAG):
			continue
		if (p.fractured or p.fracture>0) and sees(at,p.global_position):
			candidates.append(p)
	candidates.sort_custom(func(a: VoxelPart,b: VoxelPart):return a.global_position.distance_squared_to(at)<b.global_position.distance_squared_to(at))
	return candidates


func _set_limb(f: Fighter,at: Vector3) -> bool:
	if not _patient(f):
		return false
	var id := f.get_instance_id()
	var limit := 3 if spec.form=="burst" else (f.parts.size() if spec.form in ["nova","imbue"] else 1)
	var count := int(mended.get(id,0))
	if count>=limit:
		return false
	var added := false
	for p: VoxelPart in _fractures(f,at):
		f._unbreak(p)
		p.hide_bone()
		var fitting := Pin.new()
		fitting.fit(f,p,at)
		glints.append({"p":p,"born":age})
		cue("bone_click",p.global_position)
		count += 1
		mended[id] = count
		added = true
		note("set_limb",p.part_name)
		if spec.form!="nova" or count>=limit:
			break
	return added


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return false
	if f!=source and _patient(f):
		return _set_limb(f,at)
	return super(f,p,at,d,k,frozen)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty():
		return
	for f: Fighter in Growth.bodies():
		if f==source or not _patient(f):
			continue
		var at := f.torso.global_position
		var close := Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to)
		if at.distance_to(close)<=float(cfg.beam_width) and sees(jet.from,at):
			_set_limb(f,close)


func _sweep(q: Dictionary) -> void:
	super(q)
	if spec.form not in ["wall","raise","nova"]:
		return
	var stem: Vector3 = q.at+UP*0.89
	for f: Fighter in Growth.bodies():
		if not _patient(f) or flat_gap(f,q.at)>float(q.r) or absf(f.torso.global_position.y-stem.y)>1.54:
			continue
		if sees(stem,f.torso.global_position):
			_set_limb(f,stem)


func setup_site(_q: Dictionary) -> void: pass


func _stepper() -> void:
	super()
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in Growth.bodies():
		if f==source or not _patient(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r):
			continue
		var stem: Vector3 = trap.at+UP*0.17
		if sees(stem,f.torso.global_position) and _set_limb(f,stem):
			note("sprung",f)
			trap.clear()
			return


func after(dt: float) -> void:
	if not retired:
		for p: SolidPieces.Piece in thrown:
			if not p.in_flight() or p.ward_hit or p.caster!=source or p.has_meta(&"catcher_hold") or p.has_meta(&"lightning_bent"):
				continue
			if sees(p.pos,p.pos+p.vel*dt*2.5):
				var hit := meet_friend(p)
				if not hit.is_empty():
					_arrive(p,hit)
	super(dt)


func seated(q: Dictionary) -> void:
	var id := int(q.f.get_instance_id())
	if bound.has(id):
		return
	bound[id] = true
	q["tie"] = Knot.bind(self,q.f,1.0)


func unseat(q: Dictionary) -> void:
	if is_instance_valid(q.get("tie")) and not q.tie.done:
		q.tie.release("unseated")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in changes.values():
		if is_instance_valid(q.get("tie")):
			Knot.cut(self,q.tie,a,b,r,"severed")


func flame(at: Vector3,r: float) -> void:
	for q: Dictionary in changes.values():
		if is_instance_valid(q.get("tie")):
			Knot.cut(self,q.tie,at,at,r,"burnt")


func upkeep(dt: float) -> void:
	super(dt)
	glints = glints.filter(func(q):return age-float(q.born)<0.34)
	if spec.form=="imbue" and coat>0.0:
		_set_limb(source,source.torso.global_position)
	if spec.form not in ["bolt","burst"]:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.caster!=source or p.has_meta(&"catcher_hold") or p.has_meta(&"lightning_bent"):
			continue
		var options := []
		for f: Fighter in Growth.bodies():
			if f==source or not _patient(f) or p.pos.distance_to(f.torso.global_position)>Tuning.f("metal.home_range")+1.0:
				continue
			for limb: VoxelPart in _fractures(f,p.pos):
				options.append({"at":limb.global_position,"f":f})
		if not options.is_empty() and Iron.steer(self,p,options,dt,float(cfg.bone_deg_s)):
			note("patient",p.id)


func extra() -> bool:
	return super() or not glints.is_empty()


func stop_all() -> void:
	super()
	glints.clear()


func details(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var rib_axis := flat_aim().cross(UP)
		for pin: Dictionary in fields:
			var gauge := clampf(float(pin.get("measure",1.0)),0.0,1.0)
			for rung in 3:
				var joint: Vector3 = pin.at+UP*(0.59+rung*0.42)
				for flank: float in [-1.0,1.0]:
					var collar := joint+rib_axis*flank*(0.28-0.047*rung)*gauge+UP*0.11
					Ink.line(out,joint,collar,0.082,Color("fff2c7"),0.81)
					Ink.line(out,collar,collar+UP*0.119,0.089,accents,1.12)
	super(out)
	for q: Dictionary in glints:
		if not is_instance_valid(q.p):
			continue
		var at: Vector3 = q.p.global_position
		for i: int in [-1,1]:
			var a := at+UP*i*0.19
			var side := flat_aim().cross(UP)
			Ink.line(out,a-side*0.16,at+side*0.089,0.048,accents,1.19)
			Ink.line(out,a+side*0.16,at-side*0.089,0.048,STEEL,0.92)
	for q: Dictionary in changes.values():
		if not is_instance_valid(q.get("tie")) or q.tie.done:
			continue
		var low: Vector3 = q.tie.anchor+UP*0.21
		var mid: Vector3 = q.at.lerp(low,0.62)+flat_aim().cross(UP)*0.19
		Ink.line(out,q.at,mid,0.054,accents,0.92)
		Ink.line(out,mid,low,0.068,Knot.LEAVES[0],0.84)
