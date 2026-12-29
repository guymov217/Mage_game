extends "res://scripts/duel/pairs/false_iron.gd"
## Weight belongs to one surviving pin, never the next limb under it.
## The matching cladding contact is sampled before the queued blow.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Plate := preload("res://scripts/duel/pairs/loose_plate.gd")
var accents := Color("82dfa2")
var outer := Color("1b605a")
var repeats := {}
var receipts := {}


func start() -> void:
	court.hits.landed.connect(_struck)
	super()


func release_look() -> Dictionary:
	return {"chunks":[outer,STEEL],"sparks":[accents,Emblem.GOLD],"light":accents,"n":12}


func _stud(out: Array,a: Vector3,k: float,t: float) -> void:
	Emblem.stud(out,a,k)
	for i in 4:
		var v := UP.rotated(Vector3.BACK,i*PI/2.0+t*2.4)
		var tip := a+v*0.191*k
		Ink.line(out,tip,tip+Vector3.BACK*0.23*k-v*0.095*k,k*0.051,accents,0.93)
		out.append(VoxelShape.cube(tip,0.072*k,STEEL,0.64))


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source:
		super(p,hit)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not eligible(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	if not struck.has(f.get_instance_id()):
		return super(f,p,at,d,k,frozen)
	if f is Creature or spec.form not in ["beam","burst"]:
		return false
	var id := f.get_instance_id()
	var count := int(repeats.get(id,0))
	if count>=2 or warded(f,d,at,"metal"):
		return false
	var h := blow(f,p,at,d,budget*0.118,"metal")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.52)
	repeats[id] = count+1
	_pin_contact(f,p,h,d,k)
	return true


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	var a := Forge.pick(f,p,h.point,float(cfg.plate_m)*f.S)
	if not a.is_empty():
		receipts[h.get_instance_id()] = {"gear":a,"at":h.point,"dir":d,"until":age+0.23}
	if not changes.has(p.get_instance_id()) and not awaiting.any(func(row):return row.p==p):
		super(f,p,h,d,k)


func _struck(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if retired or not receipts.has(id):
		return
	var q: Dictionary = receipts[id]
	receipts.erase(id)
	if not eligible(f) or q.gear.f!=f or q.gear.p!=p or not Forge.attached(q.gear) or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("cocoon",false):
		return
	armoured(q.gear,q.at,q.dir)


func _weight(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := p.get_instance_id()
	if changes.has(id):
		if piece!=null:
			court.solid._fall_out(piece,true)
		return
	if piece!=null:
		piece.out_at = INF
	var kg := Tuning.f("metal.lodge_mass") if mobile(f) else 0.0
	if spec.form in ["burst","beam"]:
		kg /= 3.0
	var at := court.solid.world_xform(piece).origin if piece!=null else cell.at() as Vector3
	var q := {"id":id,"f":f,"p":p,"piece":piece,"cell":cell,"weight":kg,"at":at,"end":age+Tuning.f("metal.lodge_s")}
	changes[id] = q
	p.mass += kg
	note("pin",id)
	cue("brand_clang",at)
	seated(q)


func on_size(q: Dictionary,dt: float) -> void:
	if not _attached(q) or not eligible(q.f) or (q.piece!=null and (q.piece.owner_id!=get_instance_id() or q.piece not in court.solid.pieces)):
		shrink_back(q)
		return
	q.at = court.solid.world_xform(q.piece).origin if q.piece!=null else q.cell.at()
	tick_pin(q,dt)


func shrink_back(q: Dictionary) -> void:
	if not changes.has(q.id):
		return
	changes.erase(q.id)
	unseat(q)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
		court.solid._fall_out(q.piece,true)
	if q.cell!=null:
		q.cell.gone = true
	note("released",q.id)


func _keep_owned() -> void:
	# Catcher owns the moving object even before the return changes its
	# caster. Pinweight must neither guide it nor retire it in this window.
	for p: SolidPieces.Piece in thrown.duplicate():
		if p.caster!=source or p.has_meta(&"catcher_hold") or p.has_meta(&"catcher_return"):
			thrown.erase(p)


func retire() -> void:
	_keep_owned()
	super()


func upkeep(dt: float) -> void:
	_keep_owned()
	super(dt)
	for id: int in receipts.keys():
		if age>=float(receipts[id].until):
			receipts.erase(id)


func extra() -> bool:
	return super() or not receipts.is_empty()


func stop_all() -> void:
	super()
	receipts.clear()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in changes.values():
		if _attached(q) and q.cell!=null:
			Emblem.stud(out,q.at,0.59)
	for q: Dictionary in fields:
		var a: Vector3 = q.at+UP*0.11
		var x := flat_aim().cross(UP)
		var height := 1.94 if spec.form=="raise" else 1.34
		Ink.line(out,a,a+UP*height,0.124,outer)
		for j in 3:
			var tip := a+UP*height*(j+1)/3.0
			var d := x*(1.0 if j%2 else -1.0)
			Ink.line(out,tip,tip+d*0.387+UP*0.165,0.095,STEEL)
			_stud(out,tip+d*0.387+UP*0.165,0.67,t)
	if not trap.is_empty():
		_stud(out,trap.at+UP*0.129,0.91,t)
	if coat>0.0 and is_instance_valid(source):
		for i in 4:
			var n := flat_aim().rotated(UP,PI*i*0.5+t*1.3)
			_stud(out,source.torso.global_position+n*0.411,0.54,t)


func armoured(_gear: Dictionary,_at: Vector3,_dir: Vector3) -> void: pass
func seated(_q: Dictionary) -> void: pass
func unseat(_q: Dictionary) -> void: pass
func tick_pin(_q: Dictionary,_dt: float) -> void: pass
