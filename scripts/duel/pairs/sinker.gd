extends "res://scripts/duel/pairs/buried_iron.gd"
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ferrous := preload("res://scripts/duel/pairs/ferrous_load.gd")
var wells := []
var draws := {}
var dust := {}
var next_probe := 0.0


const InlayTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _inlay_edges := []


func _inlay_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	InlayTrace.inlay_contact(h,f,p,res,self,_inlay_edges)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_inlay_strike)
	accents = Color("dcabff")
	outer = Color("592b8c")
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _sink(a: Vector3) -> void:
	if not a.is_finite():
		return
	for q: Dictionary in wells:
		if q.at.distance_to(a)<0.41:
			return
	if wells.size()>=int(cfg.damage_n):
		return
	wells.append({"at":a,"end":age+float(cfg.zone_s),"born":age})
	note("well",a)
	cue("charge_hum_rise",a)


func on_surface(hit: Dictionary,_k: float) -> void:
	if is_instance_valid(hit.get("collider")):
		_sink(hit.at+hit.normal*0.09)


func seated(q: Dictionary) -> void:
	_sink(q.at)


func armoured(gear: Dictionary,at: Vector3,_dir: Vector3) -> void:
	if Forge.attached(gear):
		_sink(at)


func setup_site(q: Dictionary) -> void:
	super(q)
	_sink(q.at+UP*0.69)


func load_ratio(f: Fighter) -> float:
	var kg := Ferrous.mass(f)
	for q: Dictionary in changes.values():
		if q.f==f and _attached(q):
			kg += float(q.weight)
	var scale := clampf(kg/float(cfg.dense_kg),0.0,1.0)
	return lerpf(float(cfg.bare_k),1.0,pow(scale,Tuning.f("combo.sinker.density_exp")))


func _best(a: Vector3) -> Dictionary:
	var best := {}
	var distance := float(cfg.well_m)
	for q: Dictionary in wells:
		var gap := a.distance_to(q.at)
		if gap>=distance or age>=float(q.end) or not sees(a,q.at):
			continue
		distance = gap
		best = q
	return best


func _draw(f: Fighter,dt: float) -> void:
	if not eligible(f) or not mobile(f) or f.holding!=null or f.torso.freeze or RuneTrap.has_status(f,"rooted") or f.has_meta(&"floor_door_cast"):
		return
	var a := f.torso.global_position
	var q := _best(a)
	if q.is_empty():
		return
	var delta: Vector3 = (q.at-a).slide(UP)
	if delta.length()<0.18:
		return
	var id := f.get_instance_id()
	var iron := load_ratio(f)
	if not draws.has(id):
		var span := control(f,float(cfg.draw_s))
		if span<=0.0:
			return
		draws[id] = {"end":age+span,"gave":0.0,"f":f}
	var action: Dictionary = draws[id]
	if age>=float(action.end):
		return
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var dir := delta.normalized()
	var pull := minf(iron*float(cfg.accel_mps2)*dt*sqrt(spec.power*Tuning.f("combo.payload_share")),cap-float(action.gave))
	var gain := minf(pull,iron*float(cfg.draw_mps)-f.torso.linear_velocity.dot(dir))
	if gain<=0.0 or not sees(a,a+dir*0.37):
		return
	Ferrous.move(self,f,dir*gain)
	action.gave += gain
	action["at"] = q.at
	note("drag",id)


func _probe() -> void:
	dust.clear()
	for p: SolidPieces.Piece in court.solid.pieces:
		if dust.size()>=int(cfg.scrap_n):
			return
		if not Ferrous.loose(p):
			continue
		var q := _best(p.pos)
		if not q.is_empty():
			dust[p.id] = {"p":p,"well":q}


func _scrap(q: Dictionary,dt: float) -> void:
	var p: SolidPieces.Piece = q.p
	if not Ferrous.loose(p) or p not in court.solid.pieces or q.well not in wells or not sees(p.pos,q.well.at):
		dust.erase(p.id)
		return
	var at: Vector3 = q.well.at
	var gap := p.pos.distance_to(at)
	if gap<0.22:
		p.vel *= 0.24
		dust.erase(p.id)
		return
	if gap>float(cfg.well_m):
		dust.erase(p.id)
		return
	p.state = SolidPieces.LOOSE
	p.ground = false
	var desired := p.pos.direction_to(at)*minf(4.29,5.1*gap)
	p.vel = p.vel.move_toward(desired,dt*23.4)
	note("scrap",p.id)


func upkeep(dt: float) -> void:
	super(dt)
	wells = wells.filter(func(q):return age<float(q.end))
	if wells.is_empty():
		dust.clear()
		return
	if spec.form=="beam" and not jet.is_empty() and not jet.hit.is_empty() and sees(wells[0].at,jet.to):
		wells[0].at = jet.to
	elif spec.form=="raise" and not fields.is_empty():
		wells[0].at = fields[0].at+UP*0.69
	for f: Fighter in others():
		_draw(f,dt)
	if age>=next_probe:
		next_probe = age+float(cfg.scrap_s)
		_probe()
	for q: Dictionary in dust.values():
		_scrap(q,dt)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="lightning":
		spark(at,r)
	elif school=="levitation":
		for q: Dictionary in wells.duplicate():
			if at.distance_to(q.at)<=r+0.57 and sees(at,q.at):
				wells.erase(q)
				note("lifted_well",q.at)
		for action: Dictionary in draws.values():
			if is_instance_valid(action.f) and is_instance_valid(action.f.torso) and at.distance_to(action.f.torso.global_position)<r+0.87 and sees(at,action.f.torso.global_position):
				action.end = age
				note("freed",action.f.get_instance_id())


func extra() -> bool:
	return super() or not wells.is_empty()


func stop_all() -> void:
	wells.clear()
	dust.clear()
	draws.clear()
	super()


func details(out: Array) -> void:
	var inlay_path: Dictionary = jet if held>=0.0 else {}
	InlayTrace.filigree(self,out,_inlay_edges,inlay_path,Color("647bc9"),Color("eefaff"),8)
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in wells:
		var a: Vector3 = q.at
		_stud(out,a,0.74,t)
		for j in 5:
			var d := Vector3.RIGHT.rotated(UP,TAU*j/5.0+t*1.5)
			var end := a+d*0.185
			var b := a+d*0.52+UP*0.17*sin(j*4.6+t)
			Ink.line(out,b,end,0.073,outer,0.57)
			Ink.line(out,end,end+d.cross(UP)*0.143,0.073,accents,1.26)
			for i in 3:
				var u := fposmod(i*0.333+t*1.58,1.0)
				out.append(VoxelShape.cube(b+d*(1.0-u)*0.82,0.074+u*0.04,STEEL,1.04))
	for action: Dictionary in draws.values():
		if age<float(action.end) and action.has("at") and is_instance_valid(action.f) and is_instance_valid(action.f.torso):
			var a: Vector3 = action.f.torso.global_position
			if sees(a,action.at):
				Ink.line(out,a,action.at,0.042,accents,1.08)
