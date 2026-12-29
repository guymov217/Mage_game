extends "res://scripts/duel/pairs/mass_front.gd"
## Internal Torrent card. Doubles are outside the pair table. This
## actor takes the same one-cast budget and never calls the caster again.
const BLUE := Color("267de8")
const FOAM := Color("b8fbff")
var bent := {}
var spill := false


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("water",budget*part,_arrive,_drop_look,ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.kind = "blunt"
	p.can_sever = false
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO


func _drop_look(t: float,_speed: float) -> Array:
	var out := []
	for i in 8:
		var d := UP.rotated(Vector3.FORWARD,TAU*i/8.0+(0.0 if quiet else t*4.39))
		out.append(VoxelShape.cube(d*0.102,0.135,BLUE if i%3 else FOAM,0.69))
		out.append(VoxelShape.cube(d*0.091+Vector3.BACK*0.15,0.08,FOAM,0.81))
	return out


func _size(_p: SolidPieces.Piece) -> void: pass


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _pool(at: Vector3) -> void:
	if spill or not at.is_finite():
		return
	var pt := ground(at)
	if pt.is_finite() and sees(at+UP*0.12,pt+UP*0.13):
		var patch: Dictionary = home.water_floor.lay_flood(pt,float(cfg.pool_m),float(cfg.pool_s))
		if not patch.is_empty():
			spill = true
			note("flood",patch)


func on_surface(hit: Dictionary,_k: float) -> void:
	_pool(hit.at+hit.normal*0.15)


func setup_site(q: Dictionary) -> void:
	_pool(q.at)


func _reserve_front(_f: Fighter, _p: VoxelPart, h: HitEvent) -> void:
	h.wet = 0.97


func rider(f: Fighter,p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	soak(f,p,face,true)
	_pool(f.torso.global_position)
	if not mobile(f) or (not f is Creature and not f.on_ground):
		return
	var span := float(cfg.fall_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.09 and RuneTrap.claim_control(f,span):
		if f is Creature:
			f.stagger = maxf(f.stagger,span)
		else:
			f.fall(span)
		note("washed",f.get_instance_id())


func cold(at: Vector3,r: float) -> void:
	var receipt: String = get_meta(&"rolled_receipt","")
	if retired or receipt.begins_with("chaos+"):
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not bent.has(p.id) and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			p.vel = p.vel.rotated(UP,0.98)
			bent[p.id] = true
			note("bent",p.id)


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not jet.is_empty():
		Emblem.Ink.line(out,jet.from,jet.to,0.154,BLUE)
	var places := marks+fields
	if not trap.is_empty():
		places.append(trap)
	for q: Dictionary in places:
		var r := float(q.r)
		for i in 12:
			var d := flat_aim().rotated(UP,TAU*i/12.0)
			var base: Vector3 = q.at+d*r*0.62+UP*0.076
			var crest := base+UP*((1.15 if spec.form in ["wall","raise"] else 0.36)+0.17*sin(i+4.1*t))
			Emblem.Ink.line(out,base,crest,0.132,BLUE)
			Emblem.Ink.line(out,crest,crest+d*0.19-UP*0.11,0.077,FOAM,1.1)
	if coat>0.0 and is_instance_valid(source):
		for i in 8:
			var d := flat_aim().rotated(UP,TAU*i/8.0+t)
			out.append(VoxelShape.cube(source.torso.global_position+d*0.42+UP*sin(t*4.13+i)*0.18,0.13,FOAM,0.82))
