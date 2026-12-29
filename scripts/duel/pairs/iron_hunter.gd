extends "res://scripts/duel/pairs/marrow_cast.gd"
## The guide is the precise local receipt, never a sighted enemy.
## A sprung slug takes the needle and the hunter with it.
var awaiting := []
var targets := []
var magnets := []
var read_iron := 0.0
var weights := {}
var settle_at := INF


func _send(dir: Vector3, part: float) -> void:
	var p := throw_body("metal", budget * part, _arrive, _picture.bind({"k":1.0}), ev.tip, dir, float(cfg.speed_mps))
	if p == null:
		return
	p.hits = p.bounces + 1
	p.kind = "blunt"
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)
	p.clash_r = p.radius + 0.018
	p.size_m = float(cfg.slug_m)
	p.half = Vector3.ZERO
	note("launched", p.id)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not retired and p in thrown and p.in_flight():
		p.state = SolidPieces.GONE
		flare(at,1.0)
		note("caught_iron", p.id)
		cue("brand_clang",at)


func spark(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"lightning_bent") and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"lightning_bent", true)
			p.vel = p.vel.rotated(UP,1.23)*0.63
			note("bent",p.id)
	for row: Dictionary in awaiting:
		if touches(row,at,r):
			row["released"] = true
	for q: Dictionary in weights.values():
		if touches(q,at,r):
			shrink_back(q)
			note("knocked_free",q.id)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at) <= r + float(q.r):
			finish(q)


func _attached(q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter != q.f:
		return false
	return q.cell.holds() if q.piece == null else (q.piece.state == SolidPieces.LODGED and q.piece.part == q.p)


func _travel_iron(dt: float) -> void:
	if not thrown.is_empty() and age >= read_iron:
		read_iron = age + float(cfg.read_s)
		targets = Iron.targets(self)
		magnets = Field.active(self)
	for p: SolidPieces.Piece in thrown:
		if p.state == SolidPieces.FLY and not Field.field(self,p,magnets,dt):
			if Iron.steer(self,p,targets,dt,float(cfg.turn_deg_s)):
				note("homed")
	for row: Dictionary in awaiting.duplicate():
		_receipt(row)


func _reserve_front(f: Fighter, p: VoxelPart, h: HitEvent) -> void:
	if f is Creature:
		return
	if p.severed or p.missing:
		return
	for row: Array in f._armor_near(p,p.to_local(h.point),0.069):
		if ClashSound.is_metal(row[0].mat) and not Fighter._cosmetic(row[0].id):
			note("plate",f.get_instance_id())
			return
	var caps: Dictionary = SolidPieces.r("lodge.proud_max_m")
	var length := minf(0.24,0.035 + float(caps.get(SolidPieces.part_group(String(p.part_name)),0.12)))
	var cubes := []
	Emblem.stud(cubes,Vector3.ZERO,length / 0.308)
	court.solid.after_strike(h, p, {"mat":"metal_needle", "school":"metal", "form":spec.form,
		"cast":cast_id, "caster":source, "owner_id":get_instance_id(), "kind":"blunt",
		"size_m":length, "thick_m":length*0.81, "mass_kg":minf(h.mass_kg,0.45), "cubes":cubes})
	awaiting.append({"p":p,"f":f,"until":age+0.3,"released":false,"approved":false})


func _receipt(row: Dictionary) -> void:
	if not is_instance_valid(row.f) or not row.f.alive or not is_instance_valid(row.p) or row.p.missing or row.p.severed:
		awaiting.erase(row)
		return
	if not row.approved:
		if age >= float(row.until):
			awaiting.erase(row)
		return
	for piece: SolidPieces.Piece in court.solid.lodged_on(row.f):
		if piece.owner_id != get_instance_id() or piece.cast != cast_id or piece.part != row.p:
			continue
		awaiting.erase(row)
		if row.released or not eligible(row.f):
			court.solid._fall_out(piece,true)
		else:
			_weight(row.f,row.p,piece,null)
		return
	if age >= float(row.until):
		awaiting.erase(row)
		note("glance",row.f.get_instance_id())


func rider(f: Fighter, p: VoxelPart, face: Vector3, d: Vector3, _k: float) -> void:
	note("iron_hit",f.get_instance_id())
	# A creature has no physical armour stud. Keep the exact cell on
	# the surviving receiver and release the mass if that cell breaks.
	if f is Creature:
		var beast := f as Creature
		var key := beast._nearest(face)
		if key.x >= 0 and beast.body_for(beast._section(key)) == p and face.distance_to(beast.cell_world(key)) < 0.35:
			var link := Lodged.of_cell(beast, key, -d)
			if link.holds():
				_weight(f, p, null, link)
	else:
		for row: Dictionary in awaiting:
			if row.f == f and row.p == p:
				row.approved = true


func _weight(f: Fighter,limb: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := f.get_instance_id()
	if weights.has(id):
		return
	var kg := Tuning.f("metal.lodge_mass")
	var amount := piece.mass_kg if piece!=null else minf(0.45,float(_given.get(id,0.0))/float(cfg.strike_mps))
	var pt: Vector3 = court.solid.world_xform(piece).origin if piece!=null else cell.at()
	var q := {"f":f,"p":limb,"piece":piece,"cell":cell,"id":id,"end":age+Tuning.f("metal.lodge_s"),
		"weight":kg,"mass":amount,"here":pt,"lost":false,"assigned":false}
	limb.mass += kg
	weights[id] = q
	settle_at = minf(settle_at,age+(0.092 if spec.form=="burst" else 0.0))
	note("weight",id)
	cue("brand_clang",pt)


func on_size(q: Dictionary,_dt: float) -> void:
	if not _attached(q):
		shrink_back(q)
		return
	q.here = court.solid.world_xform(q.piece).origin if q.piece!=null else q.cell.at()


func shrink_back(q: Dictionary) -> void:
	if not weights.has(q.id):
		return
	weights.erase(q.id)
	q.lost = true
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree():
		if q.piece!=null and q.piece.state==SolidPieces.LODGED:
			court.solid._fall_out(q.piece,true)
		elif q.piece==null and not retired:
			# The creature's living cell was the socket. On release the
			# visible stud becomes an ordinary loose, unarmed metal chip.
			var cubes := []
			Emblem.stud(cubes,Vector3.ZERO,0.62)
			var scrap: SolidPieces.Piece = court.solid.spawn({"mat":"metal_needle","school":"metal","cast":cast_id,
				"form":spec.form,"kind":"blunt","pos":q.here,"vel":UP*0.52,"mass_kg":q.mass,"size_m":0.18,
				"can_sever":false,"cubes":cubes,"caster":source,"owner_id":get_instance_id()})
			scrap.state = SolidPieces.LOOSE
			q.piece = scrap
	for body: Guard in guards:
		if is_same(body.lead,q):
			if is_instance_valid(body.chain):
				body.chain.release("shed")
			body.quarry = null
			body.curl = 0.0
			body.release_at = age+1.12
			note("misled",q.id)
	note("released",q.id)


func _guide(body: Guard,q: Dictionary) -> void:
	body.lead = q
	body.grip_part = q.p
	body.quarry = q.f
	q.assigned = true
	note("compass",q.id)


func upkeep(dt: float) -> void:
	_travel_iron(dt)
	for row: Dictionary in weights.values():
		if age >= float(row.end) or not is_instance_valid(row.f) or not BodyStep.hostile(self, row.f):
			shrink_back(row)
		else:
			on_size(row, dt)
	super(dt)


func extra() -> bool:
	return not awaiting.is_empty() or not weights.is_empty() or super()


func stop_all() -> void:
	awaiting.clear()
	for row: Dictionary in weights.values():
		shrink_back(row)
	super()


func _after_guard(_dt: float) -> void:
	if age<settle_at:
		return
	settle_at = INF
	var pins := weights.values()
	pins.sort_custom(func(a,b):return float(a.mass)>float(b.mass))
	for q: Dictionary in pins:
		if q.assigned or q.lost or not _attached(q):
			continue
		var body: Guard
		for g: Guard in guards:
			if g.lead.is_empty():
				body = g
				break
		if body==null:
			body = rouse(q.here,q.f)
		if body!=null:
			_guide(body,q)


func _toss(body: Guard) -> void:
	var f := choose(body)
	if f==null:
		return
	var pt := collar(body,f)
	if not pt.is_finite() or not body.clear_to(pt):
		return
	var face := (pt-body.global_position).slide(UP).normalized()
	if not face.is_zero_approx():
		body.face = face
	var a := body.global_position+UP*1.13+body.face*0.6
	if not body.clear_to(a) or not sees(a,pt):
		return
	var d := a.direction_to(pt)
	var p := throw_body("metal",budget,_arrive,_picture.bind({}),a,d,float(cfg.speed_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.kind = "blunt"
	p.can_sever = false
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)
	p.clash_r = p.radius+0.018
	p.size_m = float(cfg.slug_m)
	p.half = Vector3.ZERO
	body.shot = true
	body.fist = 1.0
	body.curl = 0.0
	body.release_at = age+1.64
	cue("brand_clang",a)
	note("tossed",p.id)


func _beat_guard(body: Guard,dt: float) -> void:
	if spec.form=="raise" and not body.shot:
		body.curl = 0.79
		if age-body.born>=float(cfg.rise_s)+0.21:
			_toss(body)
		return
	var q := body.lead
	if q.is_empty():
		if age>=body.release_at:
			body.retire()
		return
	if q.lost:
		if age>=body.release_at:
			body.retire()
			return
		if q.piece!=null and q.piece.state in [SolidPieces.REST,SolidPieces.LOOSE,SolidPieces.FLY]:
			q.here = q.piece.pos
		body.pursue(q.here,dt,float(cfg.step_mps),0.64)
		return
	if not _attached(q) or not _live_foe(q.f):
		shrink_back(q)
		return
	if body.used_hand:
		if not is_instance_valid(body.chain) or body.chain.done or body.gap(q.here)>float(cfg.tear_m) or not body.clear_to(q.here):
			body.retire()
		return
	if not body.pursue(q.here,dt,float(cfg.step_mps),float(cfg.claw_m)):
		return
	var f: Fighter = q.f
	body.used_hand = true
	if not mobile(f) or not rake(body,f,q.here):
		body.retire()
		return
	var span := float(cfg.cling_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span>0.055 and not used.has(q.id) and Tuning.i("combo.zone_control_hits")>=1:
		body.chain = hold(f,q.here,span,{"colors":[STEEL,SOUL,Fingers.IVORY],"limbs":[q.p],"slow":0.35,"width_m":0.043,"turns":1.23})
	if is_instance_valid(body.chain):
		used[q.id] = true
		body.curl = 1.0
		note("clamped",q.p)
	else:
		body.retire()


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	if hands.size()<2:
		return
	if body.lead.is_empty():
		if spec.form=="raise" and not body.shot:
			Emblem.stud(out,hands[0].lerp(hands[1],0.5),0.85*body.growth)
		return
	var pt: Vector3 = body.lead.here
	for hand: Vector3 in hands:
		var way := hand.direction_to(pt)
		var side := way.cross(UP).normalized()
		for i in 5:
			var a := hand+side*(i-2)*0.047
			Anatomy.bone(out,a,a+way*(0.17+0.035*(i%2)),0.044,STEEL)
		if body.curl>0.9:
			Anatomy.bone(out,hand,pt,0.041,STEEL)
			Fingers.hand(out,pt-way*0.11,way,UP,0.42,0.95)


func _extras(out: Array) -> void:
	for q: Dictionary in weights.values():
		if not _attached(q):
			continue
		if q.cell!=null:
			var bits_ := []
			Emblem.stud(bits_,Vector3.ZERO,0.62)
			var xf: Transform3D = q.cell.frame()
			for v: Array in bits_:
				v[0] = xf*v[0]
				out.append(v)
		var pt: Vector3 = q.here
		for i in 7:
			var d: Vector3 = q.p.global_basis*Vector3.RIGHT.rotated(UP,i*TAU/7.0)
			out.append(VoxelShape.cube(pt+d*0.157,0.038,SOUL,0.44))


func _wall_art(out: Array,at: Vector3,across: Vector3,_t: float,primed: bool) -> void:
	var center := at+UP*(0.14 if primed else 0.87)
	for s: float in [-1.0,1.0]:
		Anatomy.bone(out,at+across*s*0.34,center+across*s*0.16,0.091,STEEL)
		Fingers.hand(out,center+across*s*0.16,UP,-s*across,0.67,0.58,s)
	Emblem.stud(out,center+UP*0.21,1.18)
