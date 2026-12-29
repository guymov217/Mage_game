extends "res://scripts/duel/pairs/amber_pack.gd"
## Magnetic pincers, never a disarm. Weight and tremor belong to the
## same physical beetle and the arm it actually bit.
const Shell := preload("res://scripts/duel/pairs/shell_art.gd")
const Wear := preload("res://scripts/duel/pairs/iron_shadow.gd")
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const CLAMP := &"ord_iron_clamp"
const LOOSE := &"ord_beetle_ballast"
var loads := []
var wound := {}
var patrol := {}
var attracts := {}
var next_metal := 0.0


func release_look() -> Dictionary:
	return {"chunks":[Shell.STEEL,Shell.NIGHT,Shell.COBALT],"sparks":[Shell.SPARK],"light":Shell.SPARK,"n":11}


func start() -> void:
	court.solid.contacted.connect(_spark_hit)
	super()


func _spark_hit(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.school!="lightning" or not hit.get("first",false) or p.ward_hit or p.caster==source:
		return
	var b: Variant = hit.get("collider")
	if b in pets:
		b.retire("demagnetised")
		_check()


# The two short-range pincers snap onto a limb. Transfer the momentum
# of the one that actually struck, capped by the existing shove limit.
func _bite_speed(pet: Pet, part: VoxelPart, momentum: float) -> float:
	if spec.form!="burst":
		return super(pet,part,momentum)
	return minf(float(cfg.shove_mps),momentum/maxf(0.01,pet.mass_kg+part.mass))


func burst() -> void:
	for s: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,s*0.43)
		introduce(start_at+d*0.93,d,float(cfg.pet_s)*0.71,true)


func nova() -> void:
	var front := flat_aim()
	introduce(start_at+front*0.81,front,float(cfg.pet_s))
	introduce(start_at-front*0.76,-front,float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.83,flat_aim(),INF)


func _wrist(f: Fighter) -> Dictionary:
	if f is Creature:
		return {}
	var wiz := Pin.wizard_of(self,f)
	if wiz==null:
		return {}
	var rod := wiz.held_wand()
	var side := wiz.wand_side()
	if not is_instance_valid(rod) or rod!=wiz._wand or rod.holder!=f or f.weapons.get(side)!=rod or wiz.hauled.has(side):
		return {}
	var wrist: VoxelPart = f.arm[side].fore
	if not is_instance_valid(wrist) or wrist.fighter!=f or wrist.missing or wrist.severed or wrist.hanging or wrist.freeze:
		return {}
	return {"f":f,"p":wrist,"w":rod,"side":side}


func _target(pet: Pet) -> Dictionary:
	var a := pet.global_position+pet.hull.position
	var best := float(cfg.seek_m)
	var chosen := {}
	for f: Fighter in others():
		if not can_bite(f,pet.prey) or wound.has(f.get_instance_id()):
			continue
		if spec.form=="wall":
			var dist := (f.torso.global_position-center).slide(UP)
			if absf(dist.dot(flat_aim()))>1.37 or absf(dist.dot(across))>float(cfg.half_m)+0.91:
				continue
		if spec.form=="raise" and flat_gap(f,source.torso.global_position)>float(cfg.guard_m):
			continue
		if spec.form=="burst":
			var ds := (f.torso.global_position-start_at).slide(UP)
			if ds.length()>float(cfg.fan_m) or ds.normalized().dot(flat_aim())<0.27:
				continue
		var arm := _wrist(f)
		var plate := Wear.plate(f,a) if spec.form=="nova" else {}
		var p: VoxelPart = plate.p if not plate.is_empty() else (arm.p if not arm.is_empty() else brushes(f,a,best))
		if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
			continue
		var b := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := a.distance_to(b)
		if gap>float(cfg.seek_m) or not pet.clear_line(a,b):
			continue
		var cost := gap
		if spec.form=="beam" and target_point.is_finite():
			cost = b.distance_to(target_point)+gap*0.18
		if not plate.is_empty():
			cost *= 0.59
		if cost<best:
			best = cost
			chosen = {"at":b,"p":p,"f":f,"gap":gap,"plate":plate}
	return chosen


func _to(pet: Pet,point: Vector3,dt: float) -> void:
	var jaw := pet.global_position+pet.hull.position
	var delta := point-jaw
	var flat := delta.slide(UP)
	if not flat.is_zero_approx():
		pet.face = flat.normalized()
	if spec.form=="imbue" or (flat.length()<0.93 and delta.length()<=float(cfg.leap_m)):
		var old := pet.global_position
		pet.move_and_collide(delta.limit_length(dt*float(cfg.step_mps)*0.77))
		pet.path += pet.global_position.distance_to(old)
		return
	pet.walk(point,dt,float(cfg.step_mps))


func _rest(pet: Pet,dt: float) -> void:
	var foot := pet.floor_at(pet.global_position,2.54)
	if foot.is_finite() and pet.global_position.y-foot.y>0.13:
		pet.move_and_collide(-UP*minf(dt*5.0,pet.global_position.y-foot.y))
		return
	if spec.form=="wall":
		var id := pet.get_instance_id()
		var turn := float(patrol.get(id,1.0))
		var goal := center+across*float(cfg.half_m)*turn
		if pet.global_position.distance_to(goal)<0.31:
			patrol[id] = -turn
		pet.walk(goal,dt,float(cfg.step_mps)*0.43)
	elif spec.form=="raise" and flat_gap(source,pet.global_position)>1.64:
		pet.walk(source.torso.global_position,dt,float(cfg.step_mps)*0.68)
	elif spec.form=="beam" and target_point.is_finite():
		pet.walk(target_point,dt,float(cfg.step_mps))


func _loose(w: Weapon,f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not can_bite(f) or not is_instance_valid(w) or not court.is_ancestor_of(w):
		return false
	var wiz := Pin.wizard_of(self,f)
	return wiz!=null and wiz._wand==w and w.get_meta(&"ord_pick_owner",f.get_instance_id())==f.get_instance_id() and w.visible and not is_instance_valid(w.holder) and not w.freeze and w.stuck==null and not w.welded and not w.has_meta(&"pinch_transit") and not w.has_meta(&"ord_scavenged")


func _ferrous(pet: Pet,dt: float) -> bool:
	if not attracts.is_empty() and attracts.pet!=pet:
		return false
	var jaw := pet.global_position+pet.hull.position
	if attracts.is_empty() and age>=next_metal:
		next_metal = age+float(cfg.read_s)
		var best := float(cfg.glint_m)
		for wiz: Wizard in court.wizards:
			if not is_instance_valid(wiz) or not _loose(wiz._wand,wiz.f) or wiz._wand.has_meta(LOOSE):
				continue
			var gap := jaw.distance_to(wiz._wand.global_position)
			if gap<best and pet.clear_line(jaw,wiz._wand.global_position+UP*0.08):
				attracts = {"pet":pet,"f":wiz.f,"w":wiz._wand}
				best = gap
	if attracts.is_empty():
		return false
	if not is_instance_valid(attracts.w) or not is_instance_valid(attracts.f):
		attracts.clear()
		return false
	var w: Weapon = attracts.w
	if not _loose(w,attracts.f) or w.has_meta(LOOSE) or jaw.distance_to(w.global_position)>float(cfg.glint_m)+0.41 or not pet.clear_line(jaw,w.global_position+UP*0.08):
		attracts.clear()
		return false
	if jaw.distance_to(w.global_position)>float(cfg.bite_m):
		_to(pet,w.global_position+UP*0.08,dt)
		return true
	var q := attracts
	attracts = {}
	q["kg"] = Tuning.f("metal.lodge_mass")
	q["end"] = age+_span()
	q["id"] = pet.get_instance_id()
	w.set_meta(LOOSE,q.id)
	w.mass += float(q.kg)
	loads.append(q)
	pet.strikes += 1
	pet.ready_at = q.end
	note("ballast",w)
	return true


func advance(pet: Pet,dt: float) -> void:
	if pet.strikes>0:
		return
	if spec.form=="nova" and _ferrous(pet,dt):
		return
	var target := _target(pet)
	if target.is_empty():
		_rest(pet,dt)
		return
	if float(target.gap)>float(cfg.bite_m):
		_to(pet,target.at,dt)
		return
	if strike_pet(pet,target,true):
		wound[target.f.get_instance_id()] = true
		var row: Dictionary = receipts.back()
		row["plate"] = target.plate
		row["entry"] = row.p.to_local(row.h.point)
		pet.until = maxf(pet.until,age+0.37)


func _return_to_sender(pet: Pet,dt: float) -> void:
	if pet.prey!=0:
		advance(pet,dt)


func _span() -> float:
	return Tuning.f("metal.lodge_s")*Tuning.f("combo.payload_share")


func _claw(q: Dictionary) -> SolidPieces.Piece:
	var p: VoxelPart = q.p
	var h: HitEvent = q.h
	var pin := []
	for i in 6:
		var a := Vector3.BACK*(i-2.5)*0.024
		for s: float in [-1.0,1.0]:
			pin.append(VoxelShape.cube(a+Vector3.RIGHT*s*(0.011+0.007*i),0.037,Shell.STEEL if i!=4 else Shell.SPARK,0.39))
	var opt := {"mat":"metal_needle","school":"metal","form":spec.form,"cast":cast_id,"caster":source,"owner_id":get_instance_id(),
		"kind":"blunt","size_m":0.145,"thick_m":0.046,"mass_kg":0.124,"cubes":pin}
	var d := h.velocity.normalized()
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	var y := d.cross(x)
	var at: Vector3 = p.to_global(q.entry)
	for shift: Vector3 in [Vector3.ZERO,x*0.036,-x*0.036,y*0.038,-y*0.038]:
		var piece := court.solid.embed_spent(opt,p,at+shift,d)
		if piece!=null:
			piece.out_at = INF
			return piece
	return null


func landed(q: Dictionary) -> void:
	var f: Fighter = q.f
	var pet: Pet = q.pet
	var plate: Dictionary = q.plate
	var arm := _wrist(f)
	if f.has_meta(CLAMP) or not mobile(f) or (not plate.is_empty() and not Wear.live(plate)):
		return
	if not f is Creature and plate.is_empty() and (arm.is_empty() or arm.p!=q.p):
		return
	var piece: SolidPieces.Piece
	var link: Lodged
	if f is Creature:
		link = Lodged.new(f,q.p,q.p.to_global(q.entry),q.h.normal)
		if not link.holds() or link.at().distance_to(q.h.point)>0.48:
			return
		q.p = link.part
	else:
		piece = _claw(q)
		if piece==null:
			note("slipped",q.p)
			return
	var span := control(f,_span())
	if span<=0.0:
		if piece!=null:
			court.solid._fall_out(piece,true)
		return
	var side := String(arm.side) if not arm.is_empty() and arm.p==q.p else ""
	var clamp_row := {"id":pet.get_instance_id(),"pet":pet,"f":f,"p":q.p,"piece":piece,"link":link,"side":side,
		"kg":Tuning.f("metal.lodge_mass"),"end":age+span,"reach":float(cfg.reach_k),"sag":float(cfg.sag_y),"plate":plate}
	f.set_meta(CLAMP,clamp_row)
	q.p.mass += float(clamp_row.kg)
	loads.append(clamp_row)
	pet.ready_at = age+span
	pet.until = maxf(pet.until,pet.ready_at+0.11)
	note("clamped",q.p)
	cue("brand_clang",q.p.global_position)


func _socket(q: Dictionary) -> Vector3:
	if not is_instance_valid(q.f) or not q.f.alive or age>=float(q.end) or not is_instance_valid(q.pet) or q.pet.dead:
		return Vector3.INF
	if q.has("w"):
		if is_instance_valid(q.w) and _loose(q.w,q.f) and q.w.get_meta(LOOSE,0)==q.id:
			return q.w.global_position+UP*0.135
		return Vector3.INF
	if not is_same(q.f.get_meta(CLAMP,{}),q) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.severed or q.p.missing:
		return Vector3.INF
	if q.link!=null:
		return q.link.at()+q.link.out()*0.116 if q.link.holds() else Vector3.INF
	if q.side!="" and _wrist(q.f).get("p")!=q.p:
		return Vector3.INF
	if not q.plate.is_empty() and not Wear.live(q.plate):
		return Vector3.INF
	var piece: SolidPieces.Piece = q.piece
	if piece.state!=SolidPieces.LODGED or piece.part!=q.p or piece.fighter!=q.f or piece.owner_id!=get_instance_id() or not piece in court.solid.pieces:
		return Vector3.INF
	var xf := court.solid.world_xform(piece)
	return xf.origin+xf.basis.z*0.122


func _unhook(q: Dictionary) -> void:
	if not loads.has(q):
		return
	loads.erase(q)
	if q.has("w"):
		if is_instance_valid(q.w) and q.w.get_meta(LOOSE,0)==q.id:
			q.w.remove_meta(LOOSE)
			q.w.mass = maxf(0.001,float(q.w.mass)-float(q.kg))
	else:
		if is_instance_valid(q.f) and is_same(q.f.get_meta(CLAMP,{}),q):
			q.f.remove_meta(CLAMP)
		if is_instance_valid(q.p):
			q.p.mass = maxf(0.001,float(q.p.mass)-float(q.kg))
		if q.link!=null:
			q.link.gone = true
		elif q.piece.state==SolidPieces.LODGED and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
			court.solid._fall_out(q.piece,true)
	if is_instance_valid(q.pet):
		q.pet.retire("unclamped")
	note("released",q.id)


func _check() -> void:
	for q: Dictionary in loads.duplicate():
		var to := _socket(q)
		if not to.is_finite():
			_unhook(q)
			continue
		var pet: Pet = q.pet
		var delta := to-pet.global_position-pet.hull.position
		if delta.length()>1.46 or pet.move_and_collide(delta)!=null:
			_unhook(q)
			continue
		if q.get("link")!=null:
			pet.face = -q.link.out()


func maintain(_dt: float) -> void:
	if not attracts.is_empty() and (not is_instance_valid(attracts.pet) or attracts.pet.dead):
		attracts.clear()
	_check()
	for pet: Pet in pets.duplicate():
		if pet.strikes>0 and age>=pet.ready_at:
			pet.retire("spent")


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	super(school,at,r,energy,from_)
	if school=="lightning":
		for pet: Pet in pets.duplicate():
			if is_instance_valid(pet) and (pet.global_position+pet.hull.position).distance_to(at)<r+0.26:
				pet.retire("demagnetised")
	_check()


func leave() -> void:
	for q: Dictionary in loads.duplicate():
		_unhook(q)
	attracts.clear()


func extra() -> bool:
	return not loads.is_empty()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var a := pet.global_position+pet.hull.position
		var d := pet.face
		var normal := UP
		var grip := false
		for q: Dictionary in loads:
			if q.pet!=pet:
				continue
			grip = true
			if not q.has("w") and is_instance_valid(q.p):
				d = -q.p.global_basis.y
				normal = q.link.out() if q.link!=null else court.solid.world_xform(q.piece).basis.z
			break
		Shell.insect(out,a,d,normal,0.81 if grip else 0.95,t+(0.0 if quiet else pet.path*0.48),false,grip)
		if not trap.is_empty():
			var base: Vector3 = trap.at
			Ink.line(out,base,base+UP*1.19,0.109,Shell.NIGHT)
			for s: float in [-1.0,1.0]:
				var arm := base+UP*1.14+across*s*0.389
				Ink.line(out,base+UP*1.14,arm,0.143,Shell.COBALT)
				Ink.line(out,arm,arm-UP*0.392,0.116,Shell.STEEL)
				for j in 4:
					Ink.line(out,base+UP*(0.71+j*0.113),base+UP*(0.71+j*0.113)+across*s*(0.18+j*0.038),0.102,Shell.COBALT if j%2 else Shell.STEEL)
			out.append(VoxelShape.cube(base+UP*1.326,0.279,Shell.NIGHT,0.0))
			Ink.line(out,base+UP*1.351+flat_aim()*0.14-across*0.096,base+UP*1.351+flat_aim()*0.14+across*0.096,0.048,Shell.SPARK,1.16)
