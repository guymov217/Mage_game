extends "res://scripts/duel/pairs/transmute_cast.gd"
## One hollowing, one overhead aperture. The floor itself is never
## deleted. A fragile panel and a fragile plate both need actual hits.
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const KEY := &"ord_empty_case"
const SAND := Color("e8bb76")
var shells := []
var bead_contacts := []
var hatch := {}
var spent := false
var spent_fall := {}
var rubble := {}


func start() -> void:
	court.hits.landed.connect(_crack_case)
	super()


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	var cell := Plate.pick(f,p,at,float(cfg.plate_m)*f.S,false) if eligible(f) and is_instance_valid(p) else {}
	if not super(f,p,at,d,k,frozen):
		return false
	if not stamps.is_empty() and stamps.back().p==p:
		stamps.back().cell = cell
	return true


func _open_hatch(at: Vector3,kg: float,k: float,one: Fighter=null) -> void:
	if spent or kg<=0.015 or retired:
		return
	var best := float(cfg.search_m)
	var chosen := Vector3.INF
	for f: Fighter in others():
		if not eligible(f) or one!=null and f!=one:
			continue
		var a := f.torso.global_position
		if a.distance_to(at)>=best:
			continue
		var top := a+UP*float(cfg.drop_m)
		if not sees(a,top):
			continue
		best = a.distance_to(at)
		chosen = top
	if not chosen.is_finite() or int(Tuning.value("lab.snatch").pass_limit)<1:
		return
	spent = true
	hatch = {"from":at,"at":chosen,"due":age+Tuning.f("combo.space_exit_telegraph_s"),"kg":minf(kg,float(cfg.cap_kg)),"k":k}
	note("hatch",chosen)
	note("removed_kg",hatch.kg)
	cue("charge_hum_rise",chosen)


func _sliver(at: Vector3,k: float) -> void:
	# A bare-body bead uses a real floor disc at the contact instead
	# of assigning gear that the opponent never owned.
	if spent:
		return
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.052,at-UP*2.46,VoxelPart.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.71:
		return
	var b := SolidPieces.breakable_of(hit.collider)
	var kind: String = b.kind if is_instance_valid(b) else "stone"
	var info: Dictionary = Breakable.KINDS.get(kind,Breakable.KINDS.stone)
	var kg := float(info.density)*pow(float(cfg.shell_m),3.0)*1000.0*float(cfg.chips)
	_open_hatch(hit.position,kg,k)
	if not hatch.is_empty():
		note("disc",hit.position)


func present(q: Dictionary) -> void:
	if not spent and q.get("single",0)==0:
		_sliver(q.at,q.k)


func obstacle(b: Breakable,a: Vector3,_n: Vector3,_d: Vector3) -> void:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.has_meta(KEY) or not court.is_ancestor_of(b) or b.has_meta(&"stone_span"):
		return
	if b.family=="tile" or b.get_meta(&"tag","")=="floor":
		_sliver(a,0.82)
		return
	# SolidPieces applies the bead's original impact at the end of its sweep.
	# Only a surviving panel can lend material and receive the weak shell.
	if spec.form in ["bolt","burst"]:
		bead_contacts.append({"body":weakref(b),"at":a})
		return
	_hollow_panel(b,a)


func _hollow_panel(b: Breakable,a: Vector3) -> void:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.has_meta(KEY) or not court.is_ancestor_of(b) or b.has_meta(&"stone_span"):
		return
	var box := Growth.box_of(b)
	var outer := box.size.min(Vector3.ONE*2.0*Tuning.f("alchemy.disc_m"))
	var inner := outer-Vector3.ONE*2.0*float(cfg.shell_m)*Tuning.i("combo.alch_space.shell_vox")
	if inner[inner.min_axis_index()]<=0.0:
		return
	var density := float(Breakable.KINDS.get(b.kind,Breakable.KINDS.stone).density)
	var litres := minf(inner.x*inner.y*inner.z*1000.0,float(cfg.cap_kg)/density)
	if b.litres_total>0.0:
		litres = minf(litres,b.litres_total*0.64)
	var q := {"b":b,"at":a,"hp":b.hp,"removed":minf(litres,b.litres_total),"end":age+float(cfg.wear_s)}
	b.set_meta(KEY,self)
	b.litres_total -= float(q.removed)
	b.hp = minf(b.hp,Breakable.DAMAGE_K*pow(float(cfg.break_J),2.0))
	q["limit"] = b.hp
	shells.append(q)
	note("hollow",b.get_instance_id())
	_open_hatch(a,litres*density,1.0)


func dress(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var at := p.to_global(q.lp)
	var cell: Dictionary = q.cell
	if cell.is_empty():
		_sliver(at,q.k)
		return
	if not Plate.take(self,cell,true):
		return
	var live := {}
	for i: int in cell.ad.on.size():
		if cell.ad.on[i]:
			live[i] = true
	var kg := minf(p.mass*0.16,minf(float(cfg.cap_kg),float(live.size())*0.054))
	cell.ad["hollow_cells"] = live
	p.mass -= kg
	shells.append({"gear":cell,"at":at,"kg":kg,"end":age+float(cfg.wear_s)})
	note("hollow",p.get_instance_id())
	_open_hatch(at,kg,q.k,f)


func _crack_case(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not res.get("hollow_hit",false) or h.get_meta(&"transmute_owner",0)==get_instance_id() or h.get_meta(&"hollow_fall",0)==get_instance_id() or h.momentum()<float(cfg.break_J):
		return
	for q: Dictionary in shells.duplicate():
		if q.has("gear") and q.gear.f==f and q.gear.p==p and Plate.live(self,q.gear):
			var gear: Dictionary = q.gear
			for i: int in gear.ad.hollow_cells:
				if gear.ad.on[i]:
					f._knock_plate(p,gear.ad,i,h.velocity.normalized(),h.momentum(),false)
			note("caved",f.get_instance_id())
			_release_case(q)


func _release_case(q: Dictionary) -> void:
	shells.erase(q)
	if q.has("gear"):
		var cell: Dictionary = q.gear
		if cell.ad.get("forge_owner",0)==get_instance_id():
			cell.ad.erase("hollow_cells")
			Plate.release(self,cell)
		if is_instance_valid(cell.p) and cell.p.fighter==cell.f:
			cell.p.mass += float(q.kg)
	elif is_instance_valid(q.b) and q.b.has_meta(KEY) and q.b.get_meta(KEY)==self:
		q.b.remove_meta(KEY)
		if not q.b.broken:
			q.b.hp = maxf(0.0,float(q.hp)-maxf(0.0,float(q.limit)-q.b.hp))
			q.b.litres_total += float(q.removed)


func _chips(_t: float,_speed: float) -> Array:
	return [VoxelShape.cube(Vector3.ZERO,0.165,SAND,0.45),VoxelShape.cube(UP*0.084,0.104,Lip.JADE,1.04),VoxelShape.cube(Vector3.RIGHT*0.076,0.091,Color("725966"),0.51)]


func _release_drop() -> void:
	var at: Vector3 = hatch.at
	var speed := float(cfg.fall_mps)
	var kg := float(hatch.kg)/3.0
	var k := float(hatch.k)
	hatch.clear()
	for i in 3:
		var a := at+flat_aim().cross(UP)*(i-1)*0.236
		if not sees(at,a):
			continue
		var piece := throw_body("earth",kg*speed,_land.bind(k),_chips,a,-UP,speed)
		if piece==null:
			continue
		piece.g = 9.8
		piece.g_after = 0.0
		piece.drag = 0.0
		piece.hits = piece.bounces+1
		piece.can_sever = false
		piece.kind = "blunt"
		piece.radius = 0.115
		piece.half = Vector3.ZERO
		rubble[piece.id] = piece
	note("dropped",rubble.size())


func _land(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or p.caster!=source or p.has_meta(&"catcher_hold") or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		return
	var f: Fighter = hit.get("fighter")
	if not is_instance_valid(f) or not eligible(f) or DuelDodge.passing(f) or spent_fall.has(f.get_instance_id()):
		return
	var part: VoxelPart = hit.part
	if not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed:
		return
	var j := minf(p.mass_kg*float(hit.speed),budget*float(cfg.cargo_k)*Tuning.f("combo.payload_share")*k)
	var h := blow(f,part,hit.at,-UP,j,"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"hollow_fall",get_instance_id())
	eats(h,float(cfg.pit_m)*sqrt(k)*0.56)
	spent_fall[f.get_instance_id()] = true
	pay_off(f,(flat_aim()-UP*0.34).normalized(),float(cfg.drop_push)*sqrt(k),Etch.pay(false),"space")
	note("crushed",f.get_instance_id())


func travel(_dt: float) -> void:
	if not bead_contacts.is_empty():
		for bead_hit: Dictionary in bead_contacts:
			var panel := bead_hit.body.get_ref() as Breakable
			_hollow_panel(panel,bead_hit.at)
		bead_contacts.clear()
	for q: Dictionary in shells.duplicate():
		if age>=float(q.end) or (q.has("gear") and not Plate.live(self,q.gear)) or (q.has("b") and (not is_instance_valid(q.b) or q.b.broken)):
			_release_case(q)
		elif q.has("gear"):
			q.at = q.gear.p.to_global(q.gear.lp)
	if not hatch.is_empty() and age>=float(hatch.due):
		_release_drop()


func fold_mouths() -> Array:
	return [] if hatch.is_empty() else [hatch.at,hatch.from]


func arcane(at: Vector3,r: float) -> void:
	if not hatch.is_empty() and (at.distance_to(hatch.at)<=r+0.57 or at.distance_to(hatch.from)<=r+0.33):
		hatch.clear()
		note("sealed",at)


func counter(at: Vector3,r: float) -> void:
	for q: Dictionary in shells.duplicate():
		if q.at.distance_to(at)<=r+0.39:
			_release_case(q)
			note("restored",at)
	arcane(at,r)


func extra() -> bool:
	return not bead_contacts.is_empty() or not shells.is_empty() or not hatch.is_empty()


func clear_all() -> void:
	bead_contacts.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_crack_case):
		court.hits.landed.disconnect(_crack_case)
	for q: Dictionary in shells.duplicate():
		_release_case(q)
	for p: SolidPieces.Piece in rubble.values():
		if p.in_flight() and p.caster==source and not p.has_meta(&"catcher_hold"):
			p.state = SolidPieces.GONE
	rubble.clear()
	hatch.clear()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("ffdfa4"),1.02)
	super(out)
	var t := 0.0 if quiet else age
	if not hatch.is_empty():
		Lip.lip(out,hatch.at,-UP,0.59,t,0.97)
		for j in 8:
			var d := flat_aim().rotated(UP,TAU*j/8.0+t)
			var a: Vector3 = hatch.at+d*0.38-UP*fposmod(t*1.39+j/8.0,1.0)*0.39
			out.append(VoxelShape.cube(a,0.103,SAND if j%2 else Lip.JADE,1.07))
	for q: Dictionary in shells:
		for i in 6:
			var d := UP.rotated(flat_aim(),i*TAU/6.0)
			var a: Vector3 = q.at+d*0.14
			var b := a+d*0.13+flat_aim().cross(d)*0.066
			Etch.line(out,a,b,0.044,Lip.JADE,1.09)
			Etch.line(out,b,b+d*0.14,0.043,SAND,0.97)
