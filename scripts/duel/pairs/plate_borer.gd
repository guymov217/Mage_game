extends "res://scripts/duel/pairs/iron_rod.gd"
## Remove only real plate cells at the accepted strike immediately
## before the normal armour test. There is no general bypass flag.
const WHITE := Color("fffbfc")
var seams := []
var receipts := {}


func start() -> void:
	grounded = true
	super()


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return true


func release_look() -> Dictionary:
	return {"chunks":[STEEL,WHITE],"light":WHITE,"sparks":[WHITE,IRIS],"n":14}


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	if not f is Creature and not p.missing and not p.severed:
		h.set_meta(&"ord_plate_bore",weakref(self))
		receipts[h.get_instance_id()] = {"f":f,"p":p,"expires":age+0.22}
	super(f,p,h,d,k)


func bore_contact(f: Fighter,p: VoxelPart,event: HitEvent,hit: Dictionary) -> void:
	var id := event.get_instance_id()
	var receipt: Dictionary = receipts.get(id,{})
	receipts.erase(id)
	if retired or receipt.is_empty() or receipt.p!=p or receipt.f!=f or not eligible(f) or f is Creature or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	if event.caster_id!=source.slot or event.get_meta(&"measured_cast",0)!=get_instance_id() or float(hit.get("impulse",0.0))<=0.0:
		return
	var at: Vector3 = hit.point
	var axis := event.velocity.normalized()
	var local := p.to_local(at)
	var radius := Tuning.f("combo.piercing_slug.hole_m")*f.S
	var cells := f._armor_near(p,local,radius)
	var opened := 0
	var debris := []
	f._tuck_hold += 1
	for row: Array in cells:
		if opened>=int(cfg.limit_n):
			break
		var ad: Dictionary = row[0]
		var i := int(row[1])
		if not ClashSound.is_metal(ad.mat) or Fighter._cosmetic(ad.id) or ad.on[i]==0:
			continue
		f._knock_plate(p,ad,i,-axis,float(hit.impulse),true,debris)
		opened += 1
	f._tuck_end()
	if opened==0:
		note("bare",p.part_name)
		return
	if not debris.is_empty():
		Chunk.spawn(p,debris,(-axis+UP*0.41).normalized()*1.47)
	f.armor_changed()
	var q := {"part":p,"local":local,"axis":p.global_basis.inverse()*axis,"born":age,"count":opened}
	seams.append(q)
	note("pierced",p.part_name)
	note("opening",opened)
	cue("brand_clang",at)
	splash(at,-axis,12,2.95,0.047,[WHITE,STEEL])


func _ream(q: Dictionary) -> void:
	var f: Fighter = q.part.fighter
	var p: VoxelPart = q.part
	if not eligible(f) or p.missing or p.severed or jet.is_empty() or jet.hit.get("part")!=p:
		return
	var center := p.to_global(q.local)
	if center.distance_to(jet.to)>float(cfg.ream_m) or not sees(jet.from,center):
		return
	var cells := f._armor_near(p,q.local,float(cfg.ream_m)*f.S)
	for row: Array in cells:
		var ad: Dictionary = row[0]
		var i := int(row[1])
		if ad.on[i]!=0 and ClashSound.is_metal(ad.mat) and not Fighter._cosmetic(ad.id):
			f._knock_plate(p,ad,i,-jet.dir,6.0)
			f.armor_changed()
			q.count += 1
			note("widened",q.count)
			return


func upkeep(dt: float) -> void:
	super(dt)
	for id: int in receipts.keys():
		if age>=float(receipts[id].expires):
			receipts.erase(id)
	for q: Dictionary in seams.duplicate():
		if age-float(q.born)>float(cfg.live_s) or not is_instance_valid(q.part) or not is_instance_valid(q.part.fighter) or q.part.missing or q.part.severed:
			seams.erase(q)
			continue
		if spec.form=="beam" and q.count<int(cfg.beam_n) and age>=float(q.get("next",q.born+0.15)):
			q["next"] = age+0.17
			_ream(q)


func felt(school: String,at: Vector3,r: float,_power: float,_origin: Vector3) -> void:
	if retired or school!="space":
		return
	for p: SolidPieces.Piece in thrown:
		if p.caster==source and p.in_flight() and _near(at,at,p.pos,r+p.radius):
			p.state = SolidPieces.GONE
			note("swallowed",p.id)
	for q: Dictionary in fields.duplicate():
		if _near(at,at,q.at+UP*0.21,r+float(q.r)):
			finish(q)
	for q: Dictionary in marks.duplicate():
		if _near(at,at,q.at+UP*0.21,r+0.32):
			marks.erase(q)
	if not jet.is_empty() and _near(jet.from,jet.to,at,r+float(cfg.beam_width)):
		held = -1.0
		jet.clear()
	if not trap.is_empty() and _near(at,at,trap.at+UP*0.15,r+0.28):
		trap.clear()
	if coat>0.0 and _near(at,at,source.torso.global_position,r+0.55):
		coat = 0.0


func stop_all() -> void:
	seams.clear()
	receipts.clear()
	super()


func extra() -> bool:
	return super() or not seams.is_empty() or not receipts.is_empty()


func details(out: Array) -> void:
	for q: Dictionary in seams:
		if not is_instance_valid(q.part):
			continue
		var at: Vector3 = q.part.to_global(q.local)
		var d: Vector3 = q.part.global_basis*q.axis
		var n := d.cross(UP if absf(d.y)<0.87 else Vector3.RIGHT).normalized()
		var t := clampf((age-float(q.born))/float(cfg.live_s),0.0,1.0)
		for i in 6:
			var radial := n.rotated(d,i*TAU/6.0+t*2.39)
			var a := at+radial*0.11
			Ink.line(out,a,a-d*0.105+radial*0.073,0.053,WHITE,1.31-t)
			Ink.line(out,a-d*0.105+radial*0.073,a-d*0.09+radial*0.194,0.038,STEEL,0.91)
