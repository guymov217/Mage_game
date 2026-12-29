extends "res://scripts/duel/pairs/amber_pack.gd"
## Teeth soften only the cells they touched. The covered limb is now
## slick, and the single affected plate no longer takes a magnetic pull.
const Scale := preload("res://scripts/duel/pairs/slick_fold.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const SKIN := &"ord_fish_skin"
const LOOSE := &"ord_fish_scrap"
var hides := []
var scraps := []
var panels := []
var slaked := false
var last_read := 0.0
var threshold := Vector3.INF
var snag: Breakable


func initial(pet: Pet) -> float:
	return 0.78 if pet.small else 1.0


func burst() -> void:
	for sign_: int in [0,-1,1]:
		var d := flat_aim().rotated(UP,sign_*float(cfg.fan_rad))
		introduce(start_at+d*0.94+across*0.61*sign_,d,float(cfg.pet_s)*0.64,true)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.23):
		introduce(at,flat_aim(),INF)


func nova() -> void:
	var pet := introduce(start_at+flat_aim()*0.84,flat_aim(),float(cfg.pet_s))
	if pet==null:
		return
	var a := start_at+UP*0.25
	for piece: SolidPieces.Piece in court.solid.live():
		if piece.energy or piece.state not in [SolidPieces.REST,SolidPieces.LOOSE] or piece.cls in ["fish","bone"]:
			continue
		if piece.has_meta(LOOSE) or piece.has_meta(&"ord_scavenged") or piece.has_meta(&"water_globe") or piece.has_meta(&"ord_calcified"):
			continue
		if a.distance_to(piece.pos)>float(cfg.nova_m) or not sees(a,piece.pos+UP*0.048):
			continue
		scraps.append({"p":piece,"cls":piece.cls,"mat":piece.mat,"kg":piece.mass_kg,"cubes":piece.cubes,"until":age+float(cfg.wear_s)})
		piece.set_meta(LOOSE,get_instance_id())
		piece.cls = "fish"
		piece.mat = "fish"
		piece.mass_kg = clampf(float(Data.material("fish").mass)*pow(piece.size_m/0.055,2.0),0.016,0.74)
		piece.charge = 0.0
		piece.state = SolidPieces.LOOSE
		piece.vel = (a.direction_to(piece.pos).slide(UP)+UP)*float(cfg.nudge_mps)*0.46
		piece.cubes = []
		Scale.skin(piece.cubes,Vector3.ZERO,Vector3.FORWARD,piece.size_m*0.74,0.0)
		SolidPieces.fit(piece)
		note("flipped",piece.id)


func _unflip(q: Dictionary) -> void:
	scraps.erase(q)
	var p: SolidPieces.Piece = q.p
	if p.get_meta(LOOSE,0)!=get_instance_id():
		return
	p.remove_meta(LOOSE)
	if p.state!=SolidPieces.GONE and p.cls=="fish":
		p.cls = q.cls
		p.mat = q.mat
		p.mass_kg = q.kg
		p.cubes = q.cubes
		SolidPieces.fit(p)


func _obstacle() -> Breakable:
	var toward := ev.lock_point
	if not toward.is_finite() or toward.distance_to(ev.tip)<0.1:
		return null
	var ray := PhysicsRayQueryParameters3D.create(ev.tip,toward+ev.tip.direction_to(toward)*0.18,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if not Scale.safe(b):
		return null
	threshold = hit.position
	return b


func bolt() -> void:
	snag = _obstacle()
	super()


func wall() -> void:
	snag = _obstacle()
	if not is_instance_valid(snag):
		super()
		return
	var foot := ground(threshold-flat_aim()*0.73)
	if foot.is_finite():
		center = foot
		var pet := introduce(foot,flat_aim(),float(cfg.pet_s))
		if pet!=null:
			pet.ready_at = age+float(cfg.arm_s)


func _flop(pet: Pet,dt: float) -> bool:
	if not Scale.safe(snag):
		snag = null
		return false
	var a := pet.global_position+pet.hull.position
	var box := Growth.box_of(snag)
	var near_ := a.clamp(box.position,box.end)
	if not pet.clear_line(a,near_.lerp(a,0.051)):
		snag = null
		return false
	if near_.distance_to(a)>float(cfg.bite_m):
		pet.walk(near_,dt,float(cfg.step_mps))
		return true
	var q := Scale.hide_piece(self,snag)
	snag = null
	if q.is_empty():
		return false
	q["born"] = age
	q["end"] = age+float(cfg.flop_s)
	panels.append(q)
	pet.snap = age
	pet.ready_at = age+float(cfg.rest_s)
	note("flop",q.b)
	cue("flat_slap",near_)
	return true


func rune() -> void:
	super()
	if not trap.is_empty():
		threshold = trap.at


func imbue() -> void:
	super()
	if coat<=0.0:
		return
	for part: VoxelPart in source.parts:
		if not is_instance_valid(part) or part.fighter!=source or part.missing or part.severed:
			continue
		var item := Forge.pick(source,part,part.global_position,part.half_ext.length()*1.3,false)
		if not item.is_empty():
			_stamp(source,part,item.lp,item,true)
	if hides.is_empty():
		_stamp(source,source.torso,Vector3.ZERO,{},true)


func _metal(pet: Pet) -> Dictionary:
	var a := pet.global_position+pet.hull.position
	var choice := {}
	var dist := float(cfg.seek_m)
	for f: Fighter in others():
		if not can_bite(f) or f is Creature:
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed or not p.has_meta(&"armor") or p.global_position.distance_to(a)>dist+0.55:
				continue
			var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
			var gear := Forge.pick(f,p,pt,float(cfg.plate_m)*f.S)
			if gear.is_empty():
				continue
			pt = p.to_global(gear.lp)
			if a.distance_to(pt)<dist and pet.clear_line(a,pt):
				dist = a.distance_to(pt)
				choice = {"p":p,"f":f,"at":pt,"gap":dist,"open":true}
	return choice


func advance(pet: Pet,dt: float) -> void:
	if is_instance_valid(snag) and _flop(pet,dt):
		return
	if spec.form=="raise" and age<last_read:
		return
	var q := _metal(pet) if spec.form=="raise" else {}
	if q.is_empty():
		q = pet.choose(float(cfg.seek_m),false)
	if q.is_empty():
		last_read = age+0.12
		if spec.form=="wall":
			pet.walk(center+across*float(cfg.half_m),dt,float(cfg.step_mps)*0.53)
		return
	if spec.form=="beam" and target_point.is_finite() and target_point.distance_to(q.at)>float(cfg.half_m):
		pet.walk(target_point,dt,float(cfg.step_mps))
		return
	if float(q.gap)<=float(cfg.bite_m)*sqrt(pet.amount):
		strike_pet(pet,q)
		return
	var hand: Vector3 = pet.global_position+pet.hull.position
	if (hand-q.at).slide(UP).length()<0.48 and spec.form=="raise":
		pet.move_and_collide((q.at-hand).limit_length(dt*float(cfg.step_mps)))
	else:
		pet.walk(q.at,dt,float(cfg.step_mps))


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	var item := Forge.pick(q.f,q.p,q.at,float(cfg.plate_m)*q.f.S,false)
	if not super(pet,q,squeeze):
		return false
	receipts.back()["item"] = item
	receipts.back()["lp"] = q.p.to_local(q.at)
	return true


func landed(q: Dictionary) -> void:
	if slaked:
		return
	var item: Dictionary = q.item
	if not is_instance_valid(q.pet) or q.pet.dead or q.pet.pair!=self or q.pet not in pets:
		return
	if not item.is_empty():
		if not Forge.attached(item):
			return
		if not item.ad.on[item.ci]:
			var left := Forge.pick(q.f,q.p,q.p.to_global(q.lp),float(cfg.plate_m)*q.f.S,false)
			if left.is_empty() or not is_same(left.ad,item.ad):
				return
			item = left
	slaked = _stamp(q.f,q.p,q.lp,item,false)


func _stamp(f: Fighter,p: VoxelPart,lp: Vector3,item: Dictionary,own: bool) -> bool:
	if p.has_meta(SKIN) or not f.alive or p.fighter!=f or p.severed or p.missing:
		return false
	var cells := {}
	var old := ""
	var delta := 0.0
	if not item.is_empty():
		if item.p!=p or item.ad.mat=="fish" or not Forge.take(self,item,true):
			return false
		lp = item.lp
		var reach := float(cfg.plate_m)*f.S*Tuning.f("combo.payload_share")
		for i: int in item.ad.on.size():
			if item.ad.on[i] and (own or lp.distance_to(item.ad.pts[i])<=reach):
				cells[i] = true
		old = item.ad.mat
		item.ad["fish_cells"] = cells
		item.ad["fish_base"] = old
		item.ad.mat = "fish"
		if not p.freeze:
			var difference := float(Data.material("fish").mass)-float(Data.material(old).get("mass",0.016))
			delta = clampf(difference*cells.size(),-p.mass*0.14,p.mass*0.14)
			p.mass += delta
	p.set_meta(SKIN,get_instance_id())
	hides.append({"p":p,"f":f,"item":item,"lp":lp,"cells":cells,"mat":old,"kg":delta,"own":own,
		"end":age+(coat if own else float(cfg.wear_s))})
	Scale.hide_grip(self,f,p,Tuning.f("combo.fish.grip_mult"))
	note("own_scales" if own else "fish",p)
	cue("flat_slap",p.to_global(lp))
	return true


func _undo(q: Dictionary) -> void:
	hides.erase(q)
	if is_instance_valid(q.p) and q.p.get_meta(SKIN,0)==get_instance_id():
		q.p.remove_meta(SKIN)
		if q.kg!=0.0:
			q.p.mass = maxf(0.001,float(q.p.mass)-float(q.kg))
	if q.item.is_empty() or q.item.ad.get("forge_owner",0)!=get_instance_id():
		return
	if q.item.ad.mat=="fish":
		q.item.ad.mat = q.mat
	q.item.ad.erase("fish_cells")
	q.item.ad.erase("fish_base")
	Forge.release(self,q.item)


func maintain(_dt: float) -> void:
	if spec.form=="rune" and threshold.is_finite() and told.has("sprung"):
		make_ice(float(cfg.patch_s)).pour(threshold,float(cfg.rune_m))
		note("slab",threshold)
		threshold = Vector3.INF
	for q: Dictionary in hides.duplicate():
		if (q.own and (coat<=0.0 or pets.is_empty())) or age>=float(q.end) or not is_instance_valid(q.p) or not is_instance_valid(q.f) or not q.f.alive or q.p.severed or q.p.missing or q.p.fighter!=q.f or (not q.item.is_empty() and not Forge.live(self,q.item)):
			_undo(q)
	for q: Dictionary in scraps.duplicate():
		if q.p.state==SolidPieces.GONE or q.p.cls!="fish" or age>=float(q.until):
			_unflip(q)
	for q: Dictionary in panels.duplicate():
		if age>=float(q.end) or not Scale.held(self,q):
			panels.erase(q)
			Scale.put_back(self,q,true)


func unmake(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in hides.duplicate():
		if is_instance_valid(q.p) and at.distance_to(q.p.to_global(q.lp))<=r+0.18:
			_undo(q)
			note("restored",at)
	for q: Dictionary in scraps.duplicate():
		if at.distance_to(q.p.pos)<=r+0.22:
			_unflip(q)
	for q: Dictionary in panels.duplicate():
		if at.distance_to(at.clamp(q.box.position,q.box.end))<=r+0.14:
			panels.erase(q)
			Scale.put_back(self,q,true)
	if ice!=null:
		ice.melt(at,r)
		if ice.cells.is_empty():
			ice.pours.clear()
			ice.let_go()


func extra() -> bool:
	return not hides.is_empty() or not scraps.is_empty() or not panels.is_empty()


func leave() -> void:
	for q: Dictionary in hides.duplicate():
		_undo(q)
	for q: Dictionary in scraps.duplicate():
		_unflip(q)
	for q: Dictionary in panels:
		Scale.put_back(self,q,true)
	panels.clear()
	if ice!=null:
		ice.let_go()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for pet: Pet in pets:
		Scale.paint(out,self,pet,true)
	for q: Dictionary in hides:
		if is_instance_valid(q.p):
			var d: Vector3 = q.p.global_basis.z
			Scale.skin(out,q.p.to_global(q.lp)+d*0.041,d,float(cfg.facet_m),t)
	for q: Dictionary in panels:
		var box: AABB = q.box
		var base := box.get_center()-UP*box.size.y*0.5+UP*0.06
		var k := 1.0 if quiet else clampf((age-float(q.born))*3.7,0.0,1.0)
		var tail := base+UP*box.size.y*(1.0-k)+flat_aim()*k*box.size.y*0.56
		Ink.line(out,base,tail,0.16,Scale.GREEN)
		for j in 4:
			Scale.skin(out,base.lerp(tail,j/3.0)+UP*0.047,flat_aim(),clampf(box.size.x*0.54,0.18,0.56),t+j)
	if ice!=null:
		var count := 0
		for k: Vector2i in ice.cells:
			if count%5==0:
				Scale.skin(out,ice.place(k)+UP*0.054,flat_aim(),0.143,t)
			count += 1
