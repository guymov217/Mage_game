extends "res://scripts/duel/pairs/false_iron.gd"
## Every picture belongs to one existing pin. Only a physical pin has
## mass or a floor shadow, and only a paid hit can ring a false cap.
var sampled := {}
var turned := {}
var known := {}


func start() -> void:
	court.hits.landed.connect(_clank)
	super()


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,frozen: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	if not struck.has(f.get_instance_id()):
		return super(f,p,at,way,frac,frozen)
	if spec.form not in ["burst","beam"] or f is Creature or sampled.has(p.get_instance_id()):
		return false
	var id := f.get_instance_id()
	if int(turned.get(id,0))>=3 or warded(f,way,at,"metal"):
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	var h := blow(f,p,at,d,budget*0.13,"metal")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*0.59)
	_pin_contact(f,p,h,d,1.0)
	return true


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	sampled[p.get_instance_id()] = true
	var id := f.get_instance_id()
	turned[id] = int(turned.get(id,0))+1
	super(f,p,h,d,k)


func _weight(f: Fighter,p: VoxelPart,piece: SolidPieces.Piece,cell: RefCounted) -> void:
	var id := p.get_instance_id()
	if changes.has(id):
		if piece!=null:
			court.solid._fall_out(piece,true)
		return
	if piece!=null:
		piece.out_at = INF
	var load_kg := Tuning.f("metal.lodge_mass") if mobile(f) else 0.0
	if spec.form in ["burst","beam"]:
		load_kg /= 3.0
	var at := court.solid.world_xform(piece).origin if piece!=null else cell.at() as Vector3
	var toward := (at-f.torso.global_position).slide(UP)
	if toward.length()<0.06:
		toward = -flat_aim()
	var q := {"id":id,"f":f,"p":p,"piece":piece,"cell":cell,"weight":load_kg,"at":at,"local":p.global_basis.inverse()*toward.normalized(),
		"false_pins":[],"next":age+float(cfg.shift_s),"end":age+Tuning.f("metal.lodge_s"),"shown":false,"rank":0,"ring_due":age+float(cfg.beat_s)}
	changes[id] = q
	p.mass += load_kg
	for other: Dictionary in changes.values():
		if other.f==f:
			other.false_pins = other.false_pins.filter(func(mark):return mark.p!=p)
	q.shown = Reveal.marked(f) or known.has(f.get_instance_id())
	if not q.shown:
		_scatter(q,3)
	cue("brand_clang",at)
	note("pin",id)
	note("fakes",q.false_pins.size())


func _scatter(q: Dictionary,n: int) -> void:
	var options := []
	var f: Fighter = q.f
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.fighter!=f or limb.missing or limb.severed or changes.has(limb.get_instance_id()):
			continue
		if q.false_pins.any(func(mark):return mark.p==limb):
			continue
		options.append(limb)
	var stagger := int(q.rank)
	for i: int in mini(n,options.size()):
		var p: VoxelPart = options.pop_at((stagger+2*i)%options.size())
		var out := p.global_basis.inverse()*(-flat_aim()+UP*0.22)
		var scale := maxf(absf(out.x)/maxf(p.half_ext.x,0.01),maxf(absf(out.y)/maxf(p.half_ext.y,0.01),absf(out.z)/maxf(p.half_ext.z,0.01)))
		q.false_pins.append({"p":p,"at":out/scale+out.normalized()*0.033})
	q.rank += 1


func _clank(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or h.get_meta(&"measured_cast",0)==get_instance_id() or h.kind=="burn" or h.momentum()<=0.0 or res.is_empty() or res.get("blocked",false):
		return
	for q: Dictionary in changes.values():
		if q.f!=f or q.shown:
			continue
		for mark: Dictionary in q.false_pins:
			if mark.p==p:
				q.false_pins.erase(mark)
				var at := p.to_global(mark.at)
				cue("brand_clang",at)
				splash(at,UP,6,1.27,0.029,[IRIS,STEEL])
				note("empty",p)
				return


func _show(q: Dictionary) -> void:
	q.shown = true
	q.false_pins.clear()
	known[q.f.get_instance_id()] = true
	note("revealed",q.id)


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	if retired:
		return
	for q: Dictionary in changes.values():
		if not _attached(q) or not is_instance_valid(q.f) or known.has(q.f.get_instance_id()):
			continue
		if q.f==skin or _near(a,b,q.at,r+0.23) or q.false_pins.any(func(m):return is_instance_valid(m.p) and _near(a,b,m.p.to_global(m.at),r+0.21)):
			known[q.f.get_instance_id()] = true
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and not q.shown and known.has(q.f.get_instance_id()):
			_show(q)


func on_size(q: Dictionary,dt: float) -> void:
	if not _attached(q) or (q.piece!=null and (q.piece.owner_id!=get_instance_id() or q.piece not in court.solid.pieces)):
		shrink_back(q)
		return
	q.at = court.solid.world_xform(q.piece).origin if q.piece!=null else q.cell.at()
	if not q.shown and Reveal.marked(q.f):
		_show(q)
	q.false_pins = q.false_pins.filter(func(m):return is_instance_valid(m.p) and m.p.fighter==q.f and not m.p.missing and not m.p.severed)
	if not q.shown and spec.form=="raise" and age>=float(q.next) and not q.false_pins.is_empty():
		q.next = age+float(cfg.shift_s)
		q.false_pins.pop_front()
		_scatter(q,1)
	if not q.shown and spec.form=="beam" and not jet.is_empty() and jet.hit.get("fighter")==q.f and age>=float(q.ring_due) and q.false_pins.size()<6:
		q.ring_due = age+float(cfg.beat_s)
		_scatter(q,1)
	var p: VoxelPart = q.p
	if not mobile(q.f) or p.freeze or float(q.weight)<=0.0:
		return
	# A small asymmetric pull gives a readable tell even on trunk hits.
	var lean: Vector3 = (p.global_basis*q.local).slide(UP)
	var k := float(q.weight)/Tuning.f("metal.lodge_mass")
	var dv: Vector3 = (lean-UP*0.58)*float(cfg.lean_mps2)*k*dt
	if p.linear_velocity.dot(lean)<1.16 and p.linear_velocity.y> -1.27:
		p.apply_impulse(dv*p.mass,q.at-p.global_position)
		note("list",lean)


func shrink_back(q: Dictionary) -> void:
	if not changes.has(q.id):
		return
	changes.erase(q.id)
	q.false_pins.clear()
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.001,float(q.p.mass)-float(q.weight))
	if q.piece!=null and q.piece.state==SolidPieces.LODGED and q.piece.owner_id==get_instance_id() and is_instance_valid(court) and is_instance_valid(court.solid) and court.solid.is_inside_tree() and q.piece in court.solid.pieces:
		court.solid._fall_out(q.piece,true)
	if q.cell!=null:
		q.cell.gone = true
	note("released",q.id)


func _glint(out: Array,a: Vector3,t: float) -> void:
	for i in 3:
		var d := flat_aim().cross(UP).rotated(flat_aim(),t*2.87+i*TAU/3.0)
		Ink.line(out,a+d*0.12,a+d*0.159,0.033,IRIS,1.2)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in changes.values():
		if not _attached(q):
			continue
		if q.cell!=null:
			Emblem.stud(out,q.at,0.59)
		var under: Vector3 = q.at-UP*0.08
		Ink.line(out,under,under-UP*0.095,0.069,DEEP)
		if q.shown:
			Ink.line(out,q.at+UP*0.17,q.at+UP*0.25,0.044,Emblem.GOLD,1.1)
			continue
		_glint(out,q.at,t)
		for mark: Dictionary in q.false_pins:
			if is_instance_valid(mark.p):
				var at: Vector3 = mark.p.to_global(mark.at)
				Emblem.stud(out,at,0.59)
				_glint(out,at,t)
	if coat>0.0 and is_instance_valid(source):
		for p: SolidPieces.Piece in court.solid.lodged_on(source):
			if p.school=="metal" or p.mat.begins_with("metal"):
				_glint(out,court.solid.world_xform(p).origin,t)
		for i in 3:
			var offset := flat_aim().rotated(UP,i*TAU/3.0+t*0.92)
			_stud(out,source.torso.global_position+offset*0.409,0.53,t)
	for q: Dictionary in fields:
		var at: Vector3 = q.at+UP*0.26
		var side := flat_aim().cross(UP)
		if spec.form=="raise":
			var face := at+UP*0.25
			Emblem.stud(out,face,1.41)
			for s: float in [-1.0,1.0]:
				var ear := face+side*0.146*s
				Ink.line(out,ear,ear+UP*0.29+side*s*0.126,0.112,STEEL)
				var eye := face+flat_aim()*0.227+side*0.061*s
				out.append(VoxelShape.cube(eye,0.056,IRIS,1.39))
				var arm := ear+side*s*0.247+UP*sin(7.42*t+s)*0.14
				Ink.line(out,ear,arm,0.087,DEEP)
				_glint(out,arm,t)
		elif spec.form=="wall":
			for y: float in [0.33,0.93,1.43]:
				var beam := at+UP*y
				Ink.line(out,beam-side*0.51,beam+side*0.51,0.07,STEEL)
				_stud(out,beam,0.63,t)
	if not trap.is_empty():
		_stud(out,trap.at+UP*0.103,0.83,t)
