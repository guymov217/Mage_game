extends "res://scripts/duel/pairs/mass_front.gd"
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Field := preload("res://scripts/duel/pairs/iron_field.gd")
var awaiting := []
var targets := []
var magnets := []
var read_iron := 0.0

## A moving armour cell and a socket are two different receipts. Both
## must belong to the original shot. A replacement plate is never food.
const Shell := preload("res://scripts/duel/pairs/shell_art.gd")
const Bug := preload("res://scripts/duel/pairs/grinding_mite.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var queen: Bug
var laying := INF
var digest_until := -1.0
var next_taste := 0.0
var bitten := {}
var studs := {}
var next_hatch := 0.0
var traced := {}


func start() -> void:
	court.hits.landed.connect(_confirmed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Shell.STEEL,Shell.RED,Shell.RUST],"sparks":[Shell.CINDER],"light":Shell.CINDER,"n":11}


func _picture(t: float,_speed: float,_lens: Dictionary) -> Array:
	var out := []
	Emblem.stud(out,Vector3.ZERO,1.06)
	for j in 3:
		var d := UP.rotated(Vector3.FORWARD,j*TAU/3.0+(0.0 if quiet else t*4.1))
		Ink.line(out,d*0.143-Vector3.BACK*0.061,d*0.106+Vector3.BACK*0.129,0.049,Shell.RUST)
		out.append(VoxelShape.cube(d*0.106+Vector3.BACK*0.163,0.056,Shell.CINDER,1.03))
	return out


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
	p.mass_kg = float(cfg.mass_kg)*part
	p.half = Vector3.ZERO
	note("launched", p.id)


func _size(_p: SolidPieces.Piece) -> void:
	# The steel keeps its size. Only a lodged stud adds mass.
	pass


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
	for q: Dictionary in changes.values():
		if touches(q,at,r):
			shrink_back(q)
			note("knocked_free",q.id)
	for q: Dictionary in fields.duplicate():
		if q.at.distance_to(at) <= r + float(q.r):
			finish(q)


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


func extra() -> bool:
	return not awaiting.is_empty() or super()


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or not eligible(f):
		return false
	if not struck.has(f.get_instance_id()):
		return super(f,p,at,way,frac,frozen)
	# A sweep over another plate can spend the remaining metal, never
	# another full strike or another weight on the original victim.
	if spec.form not in ["beam","burst"] or f is Creature or traced.has(p.get_instance_id()) or traced.size()>=3 or not studs.has(f.get_instance_id()):
		return false
	var ad := _plate(f,p,at)
	if ad.is_empty() or not _worn(p,ad) or warded(f,way,at,"metal"):
		return false
	traced[p.get_instance_id()] = true
	var piece := _embed(p,at,way.normalized())
	if piece==null:
		return false
	_pin(f,p,piece,null,ad)
	return true


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)
	_digest()


func _digest() -> void:
	for slug: SolidPieces.Piece in court.solid.lodged_on(source):
		if slug.caster==source or not (slug.school=="metal" or slug.mat.begins_with("metal")):
			continue
		if not is_instance_valid(slug.part) or slug.part.fighter!=source or slug.part.severed or slug.part.missing:
			continue
		var at := court.solid.world_xform(slug).origin
		court.solid._fall_out(slug,true)
		splash(at,UP,5,0.89,0.036,[Shell.RUST,Shell.CINDER],0.55)
		note("eaten",slug.id)


func _shed(h: HitEvent,part: VoxelPart) -> void:
	if coat>0.0 and h.kind!="burn" and h.momentum()>0.0:
		# The solid hit queue embeds the incoming piece after landing.
		digest_until = age+0.2
	super(h,part)


func _plate(f: Fighter,p: VoxelPart,at: Vector3) -> Dictionary:
	if f is Creature:
		return {}
	for row: Array in f._armor_near(p,p.to_local(at),float(cfg.search_m)):
		var ad: Dictionary = row[0]
		if ClashSound.is_metal(ad.mat) and not Fighter._cosmetic(ad.id):
			return ad
	return {}


func _worn(p: VoxelPart,ad: Dictionary) -> bool:
	if ad.is_empty():
		return true
	for piece: Dictionary in p.get_meta(&"armor",[]):
		if is_same(ad,piece):
			return int(ad.alive)>0 and is_instance_valid(ad.node) and not ad.node.is_queued_for_deletion()
	return false


func _reserve_front(f: Fighter,p: VoxelPart,h: HitEvent) -> void:
	if p.missing or p.severed or p.fighter!=f:
		return
	var wear := _plate(f,p,h.point)
	awaiting.append({"p":p,"f":f,"ad":wear,"h":h,"paid":false,"released":false,"until":age+0.31,
		"accepted":false,"mark":p.to_local(h.point),
		"way":p.global_basis.inverse()*h.velocity.normalized()})


func rider(f: Fighter,p: VoxelPart,_face: Vector3,_d: Vector3,_k: float) -> void:
	# MassFront already validated the landed event or the story receiver.
	for row: Dictionary in awaiting:
		if row.f!=f or row.released or row.accepted:
			continue
		if f is Creature:
			row.p = p
			row.mark = p.to_local(row.h.point)
			row.way = p.global_basis.inverse()*row.h.velocity.normalized()
			row.paid = true
		elif row.p!=p:
			continue
		row.accepted = true
		return


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for row: Dictionary in awaiting:
		if row.h!=h or row.f!=f or row.p!=p:
			continue
		row.paid = not res.is_empty() and not res.get("blocked",false) and not res.get("clot",false) and not res.get("cocoon",false) and (not row.ad.is_empty() or float(res.get("dmg",0.0))>0.0)
		if not row.paid:
			awaiting.erase(row)
		return


func _embed(p: VoxelPart,at: Vector3,d: Vector3) -> SolidPieces.Piece:
	var cubes := []
	Emblem.stud(cubes,Vector3.ZERO,0.59)
	var opt := {"mat":"metal_needle","school":"metal","form":spec.form,"cast":cast_id,"caster":source,"owner_id":get_instance_id(),
		"kind":"blunt","size_m":0.182,"thick_m":0.099,"mass_kg":float(cfg.mass_kg)*(0.33 if spec.form=="burst" else 1.0),"cubes":cubes}
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	var y := d.cross(x)
	for shift: Vector3 in [Vector3.ZERO,x*0.042,-x*0.042,y*0.044,-y*0.044]:
		var piece := court.solid.embed_spent(opt,p,at+shift,d)
		if piece!=null:
			piece.out_at = INF
			return piece
	return null


func _receipt(row: Dictionary) -> void:
	if row.released or age>=float(row.until) or not is_instance_valid(row.f) or not row.f.alive or not eligible(row.f) or not is_instance_valid(row.p) or row.p.missing or row.p.severed or row.p.fighter!=row.f or not _worn(row.p,row.ad):
		awaiting.erase(row)
		return
	var f: Fighter = row.f
	var p: VoxelPart = row.p
	if not row.accepted or not row.paid:
		return
	awaiting.erase(row)
	var pt := p.to_global(row.mark)
	var d: Vector3 = p.global_basis*row.way
	if f is Creature:
		var link := Lodged.new(f,p,pt,-d)
		if link.holds() and link.at().distance_to(pt)<0.43:
			_pin(f,link.part,null,link,{})
		return
	var piece := _embed(p,pt,d)
	if piece!=null:
		_pin(f,p,piece,null,row.ad)
	else:
		note("glanced",p)


func _pin(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,cell: Lodged,ad: Dictionary) -> void:
	var id := p.get_instance_id()
	if changes.has(id):
		if piece!=null:
			court.solid._fall_out(piece,true)
		return
	var kg := Tuning.f("metal.lodge_mass") if not studs.has(f.get_instance_id()) and mobile(f) else 0.0
	studs[f.get_instance_id()] = true
	traced[id] = true
	var q := {"id":id,"f":f,"p":p,"piece":piece,"cell":cell,"ad":ad,"weight":kg,"end":age+Tuning.f("metal.lodge_s"),
		"born":age,"bug":null,"next":age+0.19,"fed":0,"at":Vector3.INF,"normal":UP,"shaken":false}
	changes[id] = q
	p.mass += kg
	_locate(q)
	q["centre"] = p.to_local(q.at)
	note("weight",p)
	_hatch(q)
	cue("brand_clang",q.at)
	if spec.form=="nova" and not f is Creature and kg>0.0:
		for other: VoxelPart in f.parts:
			if not is_instance_valid(other) or other==p or other.fighter!=f or other.missing or other.severed:
				continue
			var pt := other.global_position
			var metal := _plate(f,other,pt)
			var from := source.torso.global_position
			if metal.is_empty() or not _worn(other,metal) or from.distance_to(pt)>float(cfg.nova_m) or not sees(from,pt):
				continue
			var way := from.direction_to(pt)
			var slug := _embed(other,_comes_in(other,pt,way),way)
			if slug!=null:
				_pin(f,other,slug,null,metal)
				break


func _locate(q: Dictionary) -> void:
	if q.cell!=null:
		q.at = q.cell.at()
		q.normal = q.cell.out()
	else:
		var frame := court.solid.world_xform(q.piece)
		q.at = frame.origin
		q.normal = frame.basis.z


func _hatch(q: Dictionary) -> bool:
	if q.shaken or is_instance_valid(q.bug):
		return false
	var body := Bug.new()
	if not body.hatch(self,q.at+q.normal*0.104):
		body.free()
		return false
	q.bug = body
	q.next = age+0.181
	note("mite",q.p)
	return true


func _attached(q: Dictionary) -> bool:
	if not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f or not _worn(q.p,q.ad):
		return false
	if q.cell!=null:
		return q.cell.holds()
	if not is_instance_valid(q.piece) or q.piece.state!=SolidPieces.LODGED or q.piece.part!=q.p:
		return false
	return (q.piece in court.solid.pieces and q.piece.owner_id==get_instance_id() and q.piece.cast==cast_id and q.piece.fighter==q.f)


func _chew(q: Dictionary) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var ad: Dictionary = q.ad
	if ad.is_empty():
		if bitten.has(f.get_instance_id()) or q.fed>=2:
			_drive_off(q)
			return
		var power := budget*Tuning.f("combo.payload_share")*float(cfg.gnaw_k)
		var h := blow(f,p,q.at,-q.normal,power,"metal","cut")
		if h!=null:
			h.set_meta(&"bone_safe",true)
			h.set_meta(&"school_trial",true)
			eats(h,float(cfg.gnaw_m)*sqrt(clampf(spec.power,0.32,1.29)))
			q.fed += 1
			if q.fed>=2:
				bitten[f.get_instance_id()] = true
			note("nipped",p)
		return
	var nearest := INF
	var index := -1
	for i: int in ad.on.size():
		if not ad.on[i]:
			continue
		var distance := (ad.pts[i] as Vector3).distance_squared_to(q.centre)
		if distance<nearest:
			nearest = distance
			index = i
	if index<0:
		shrink_back(q)
		return
	var bite := p.to_global(ad.pts[index])
	f._knock_plate(p,ad,index,q.normal,32.0)
	q.fed += 1
	q["scar"] = p.to_local(bite)
	splash(bite,q.normal,3,0.87,0.029,[Shell.CINDER,Shell.RUST],0.65)
	note("chewed",q.fed)
	if int(ad.alive)<=0:
		shrink_back(q)


func _drive_off(q: Dictionary) -> void:
	q.shaken = true
	if is_instance_valid(q.bug):
		q.bug.retire()
	q.bug = null
	note("shaken",q.p)


# Mites ride their own lodged stud or creature socket. They never resize the host.
func _owns_change(q: Dictionary) -> bool:
	return _attached(q)


func on_size(q: Dictionary,_dt: float) -> void:
	if not _attached(q) or not eligible(q.f):
		shrink_back(q)
		return
	_locate(q)
	if q.shaken:
		return
	if not is_instance_valid(q.bug):
		if q.bug!=null:
			_drive_off(q)
		elif age>=next_hatch and not _hatch(q):
			next_hatch = age+0.111
		return
	if q.bug.dead:
		_drive_off(q)
		return
	q.bug.global_position = q.at+q.normal*0.104
	if age<float(q.next):
		return
	var rate := Tuning.f("combo.iron_mite.chew_rate")*Tuning.f("combo.payload_share")*clampf(spec.power,0.52,1.29)
	q.next = age+maxf(0.13,1.0/rate) if not q.ad.is_empty() else age+0.52
	_chew(q)


func shrink_back(q: Dictionary) -> void:
	if not changes.has(q.id) or not is_same(changes[q.id],q):
		return
	changes.erase(q.id)
	_drive_off(q)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
		court.solid._fall_out(q.piece,true)
	if q.cell!=null:
		q.cell.gone = true
		if not retired and is_instance_valid(court) and court.solid.is_inside_tree():
			var cubes := []
			Emblem.stud(cubes,Vector3.ZERO,0.59)
			var scrap := court.solid.spawn({"mat":"metal_needle","school":"metal","form":spec.form,"cast":cast_id,"caster":source,"owner_id":get_instance_id(),
				"pos":q.at,"vel":q.normal*0.76,"size_m":0.182,"mass_kg":float(cfg.mass_kg),"can_sever":false,"cubes":cubes})
			scrap.state = SolidPieces.LOOSE
			scrap.hits = 1
	note("released",q.id)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="psychic":
		return
	for row: Dictionary in awaiting:
		if touches(row,at,r):
			row.released = true
	for q: Dictionary in changes.values():
		if q.at.distance_to(at)<=r+0.21:
			_drive_off(q)
	if is_instance_valid(queen) and queen.global_position.distance_to(at)<=r+0.31:
		queen.retire()
		laying = INF
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.52:
		coat = 0.0


func _stepper() -> void:
	if age<float(trap.arm):
		return
	var chosen: Fighter
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.17,f.torso.global_position):
			continue
		if chosen==null:
			chosen = f
		var boot := leg(f)
		if is_instance_valid(boot) and not _plate(f,boot,boot.global_position).is_empty():
			chosen = f
			break
	if chosen!=null:
		_point(trap.at,float(trap.r),0.93,0.061,chosen.get_instance_id())
		trap.clear()
		note("sprung",chosen)


func _sweep(q: Dictionary) -> void:
	if spec.form!="raise":
		super(q)
		return
	if age<laying or not is_instance_valid(queen) or queen.dead:
		return
	var at := queen.global_position+UP*0.44
	var best := float(cfg.queen_m)
	var chosen := {}
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var limb := brushes(f,at,best) if f is Creature else Iron.armour(f)
		if limb==null:
			limb = f.torso
		if not is_instance_valid(limb) or limb.severed or limb.missing:
			continue
		var b := limb.to_global(limb.to_local(at).clamp(-limb.half_ext,limb.half_ext))
		var gap := at.distance_to(b)
		if gap<best and sees(at,b):
			best = gap
			chosen = {"p":limb,"f":f,"at":b}
	if chosen.is_empty():
		return
	laying = age+float(cfg.queen_s)
	var way := at.direction_to(chosen.at)
	if way.is_zero_approx():
		way = flat_aim()
	var slug := throw_body("metal",budget,_arrive,_picture.bind({}),at,way,float(cfg.speed_mps))
	if slug!=null:
		slug.g = 0.0
		slug.g_after = 0.0
		slug.kind = "blunt"
		slug.radius = float(cfg.radius_m)
		slug.mass_kg = float(cfg.mass_kg)
		slug.can_sever = false
		slug.hits = slug.bounces+1
		slug.half = Vector3.ZERO
		note("laid",slug.id)


func setup_site(q: Dictionary) -> void:
	if spec.form!="raise":
		return
	var body := Bug.new()
	if body.hatch(self,q.at+UP*0.268,true):
		queen = body
		laying = age+0.087
		note("queen",body.get_instance_id())
	else:
		body.free()
		note("full")


func update_site(_q: Dictionary,_dt: float) -> void:
	pass


func closed(_q: Dictionary) -> void:
	if is_instance_valid(queen):
		queen.retire()


func stop_all() -> void:
	awaiting.clear()
	if is_instance_valid(queen):
		queen.retire()


func upkeep(dt: float) -> void:
	super(dt)
	_travel_iron(dt)
	if (coat>0.0 or age<=digest_until) and age>=next_taste:
		_digest()
		next_taste = age+float(cfg.read_s)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	if is_instance_valid(queen) and not queen.dead:
		Shell.insect(out,queen.global_position,flat_aim(),UP,1.41,t,true,true)
		for s: float in [-1.0,1.0]:
			var a := queen.global_position+UP*0.167+flat_aim().cross(UP)*s*0.143
			Ink.line(out,a,a+UP*0.235-flat_aim()*0.126,0.069,Shell.CINDER,0.76)
	for q: Dictionary in changes.values():
		if not _attached(q):
			continue
		if q.cell!=null:
			Emblem.stud(out,q.at,0.59)
		if not is_instance_valid(q.bug) or q.bug.dead:
			continue
		var axis: Vector3 = q.p.global_basis.y.rotated(q.normal,t*0.71)
		Shell.insect(out,q.bug.global_position,axis,q.normal,0.63,t,true,true)
		if q.has("scar"):
			var rim: Vector3 = q.p.to_global(q.scar)
			for s: float in [-1.0,1.0]:
				var offset: Vector3 = q.p.global_basis.x*s*0.037
				Ink.line(out,rim+offset,rim+offset+axis*0.047,0.028,Shell.CINDER,0.88)
	if coat>0.0:
		Shell.insect(out,source.torso.global_position+UP*0.26+flat_aim()*0.219,UP,flat_aim(),0.66,t,true,true)
	for q: Dictionary in fields:
		if spec.form=="wall":
			var side := flat_aim().cross(UP)
			for y: float in [0.68,1.39]:
				var pivot: Vector3 = q.at+UP*y
				Ink.line(out,pivot-side*0.62,pivot+side*0.62,0.082,Shell.STEEL)
				Shell.insect(out,pivot+flat_aim()*0.119,UP,flat_aim(),0.68,t,true,false)
	if not trap.is_empty():
		Shell.insect(out,trap.at+UP*0.131,flat_aim(),UP,0.79,t,true,false)
