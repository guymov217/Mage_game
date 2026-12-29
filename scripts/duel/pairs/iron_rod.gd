extends "res://scripts/duel/pairs/false_iron.gd"
## Each rod is a real lodged receipt. A glancing hit never reserves a
## new conductor, and neither a moving prop nor a dead part can fire.
const Plate := preload("res://scripts/duel/pairs/plate_arc.gd")
const Earth := preload("res://scripts/duel/pairs/ground_arc.gd")
const Gold := Color("ffcc53")
var grounded := false
var wires := []


func release_look() -> Dictionary:
	return {"chunks":[DEEP,STEEL,Gold],"light":Gold,"sparks":[STEEL,Gold],"n":13}


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,_frozen: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or struck.has(f.get_instance_id()):
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f,way,at,"metal"):
		return false
	var gain := Tuning.f("combo.conduction.mult") if Plate.plate(f)!=null else 1.0
	var electric := 0.0 if grounded else float(cfg.current_k)*Tuning.f("combo.payload_share")*gain
	var amount := budget*clampf(k,0.13,1.0)*minf(0.81,float(cfg.impact)+electric)
	var h := blow(f,p,at,way,amount,"metal")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"measured_cast",get_instance_id())
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power*k,0.43,1.0)))
	var flat := way.slide(UP).normalized()
	var look := {"kind":"plaster","colors":[Gold,STEEL],"emit":0.46,"fill":0.157,"climb_s":0.15,"burn_s":0.14,"linger_s":0.38}
	var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(clampf(k,0.13,1.0)))
	pay_off(f,flat_aim() if flat.is_zero_approx() else flat,push/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"metal")
	if electric>0.0:
		h.charge_e = electric
		Plate.limp(self,f,k)
		note("charge",electric)
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	# Bind this exact blow to the inherited physical pin receipt. Only a
	# surviving struck part that holds the spent slug bears its weight.
	_reserve_front(f,p,h)
	flare(h.point,1.0)
	return true


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source:
		super(p,hit)


func _weight(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := p.get_instance_id()
	if changes.has(id):
		if piece!=null:
			court.solid._fall_out(piece,true)
		return
	if piece!=null:
		piece.out_at = INF
	var at := court.solid.world_xform(piece).origin if piece!=null else cell.at() as Vector3
	var load_kg := Tuning.f("metal.lodge_mass") if mobile(f) else 0.0
	var iron := Plate.plate(f)
	changes[id] = {"id":id,"p":p,"f":f,"piece":piece,"cell":cell,"at":at,"weight":load_kg,
		"plate":iron,"charged":not grounded,"end":age+Tuning.f("metal.lodge_s")}
	p.mass += load_kg
	note("rod",p.part_name)


func on_size(q: Dictionary,_dt: float) -> void:
	if not _attached(q) or (q.piece!=null and (q.piece.owner_id!=get_instance_id() or q.piece not in court.solid.pieces)):
		shrink_back(q)
		return
	if q.plate!=null and Plate.plate(q.f)!=q.plate:
		shrink_back(q)
		return
	q.at = court.solid.world_xform(q.piece).origin if q.piece!=null else q.cell.at()


func shrink_back(q: Dictionary) -> void:
	if not changes.has(q.id):
		return
	changes.erase(q.id)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
		court.solid._fall_out(q.piece,true)
	if q.cell!=null:
		q.cell.gone = true
	note("released",q.id)


func live_rod(q: Dictionary,at: Vector3,seat: int) -> bool:
	if retired or not q.charged or not _attached(q) or not eligible(q.f) or not q.f.alive or DuelDodge.passing(q.f) or age>=float(q.end):
		return false
	if not q.f is Creature and seat>=0 and (seat==q.f.slot or SpellHits.teammate(seat,q.f)):
		return false
	if q.plate!=null and Plate.plate(q.f)!=q.plate:
		return false
	return left_for(q.f)>0.05 and at.distance_to(q.at)<=Tuning.f("lightning.chain_range_m") and sees(at,q.at)


func discharge(q: Dictionary,at: Vector3) -> void:
	if not changes.has(q.id) or not q.charged:
		return
	var pt: Vector3 = q.at
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var dir := at.direction_to(pt) if not at.is_equal_approx(pt) else flat_aim()
	q.charged = false
	shrink_back(q)
	if Earth.stop(court,at,pt).is_finite() or warded(f,dir,pt,"lightning"):
		return
	var h := blow(f,p,pt,dir,budget*Tuning.f("combo.chain_link_share"),"lightning","burn")
	if h==null:
		return
	h.charge_e = float(cfg.current_k)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.63)
	wires.append({"from":at,"to":pt,"end":age+0.19})
	note("discharged",p.part_name)
	splash(pt,UP,15,3.1,0.053,[Gold,STEEL])
	cue("fuse_spit",pt)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if school!="earth" or retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _near(at,at,p.pos,r+p.radius):
			grounded = true
	for row: Dictionary in awaiting:
		if touches(row,at,r) and sees(at,row.p.global_position):
			grounded = true
	for q: Dictionary in changes.values():
		if touches(q,at,r) and sees(at,q.at):
			q.charged = false
			note("grounded",q.at)
	if grounded:
		note("grounded",at)


func upkeep(dt: float) -> void:
	super(dt)
	wires = wires.filter(func(q):return age<float(q.end))


func extra() -> bool:
	return super() or not wires.is_empty()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age*7.7
	for q: Dictionary in changes.values():
		if not _attached(q) or not q.charged:
			continue
		for i in 3:
			var side := Vector3.RIGHT.rotated(UP,t+i*TAU/3.0)
			var tip: Vector3 = q.at+side*0.121+UP*0.12
			Ink.line(out,q.at,tip,0.042,STEEL,0.82)
			Ink.line(out,tip,tip+UP*0.067-side*0.052,0.035,Gold,1.22)
	for q: Dictionary in wires:
		Ink.line(out,q.from,q.to,0.069,Gold,1.24)
