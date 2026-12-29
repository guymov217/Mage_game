extends "res://scripts/duel/pairs/resonant_ember.gd"
## Air strips the flame from its fuel before the newly struck body
## catches. It does not wet surfaces or cure an acid wound.
var swept := {}
var protected := {}


func bolt() -> void:
	var p := throw_body("fire",budget,_land,Coal.flight.bind(quiet),ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.can_sever = false
	cue("fire_wave",ev.tip)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var at: Vector3 = hit.at+hit.normal*0.088
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not eligible(f) or warded(f,hit.dir,hit.at,"fire"):
			return
		_burst_at(at,float(cfg.clap_m),false,f.get_instance_id())
		_light(f,hit.part,hit.at,hit.dir,1.0)
	else:
		_burst_at(at,float(cfg.clap_m))


func _covered(origin: Vector3,point: Vector3,r: float,fan: bool) -> bool:
	if origin.distance_to(point)>r:
		return false
	var flat := (point-origin).slide(UP)
	return not fan or flat.length()<0.39 or flat.normalized().dot(flat_aim())>=cos(deg_to_rad(float(cfg.fan_deg)))


func _bare(p: VoxelPart) -> void:
	var cloth := ClothLayer.surface(p,false)
	if cloth!=null and not cloth.fronts.is_empty():
		ClothLayer.douse(p)
		note("out_cloth",p)
	var before := p.spots.size()
	p.spots = p.spots.filter(func(s):return s.kind!="fire")
	if p.spots.size()!=before:
		p.set_flames(false)
		if is_instance_valid(p.flames):
			p.flames.visible = false
		if p.spots.is_empty():
			Fire.cool(p)
		note("out_skin",p)


func _snuff(a: Vector3,r: float,fan := false) -> void:
	if muted:
		return
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.get_world_3d()!=get_world_3d():
			continue
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed or protected.has(p.get_instance_id()):
				continue
			if _covered(a,p.global_position,r,fan) and sees(a,p.global_position):
				_bare(p)
	if is_instance_valid(court.matter):
		var surface := court.matter.surface
		for q: Dictionary in surface.fires.values():
			var b: Breakable = q.body if is_instance_valid(q.body) else null
			if b!=null and not b.broken and _covered(a,q.at,r,fan) and _visible_prop(a,q.at,b):
				surface.contact(court.matter,b,q.at,-1.0,0.0)
				note("out_prop",b.pid)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if is_instance_valid(spells):
		for list: Array in spells._walls.values():
			for entry: Variant in list:
				if not is_instance_valid(entry):
					continue
				var wall := entry as SpellFx
				if wall==null or wall.done or wall.school!="fire" or not _covered(a,wall.to,r,fan) or not sees(a,wall.to+UP*0.21):
					continue
				if not wall._wall_med.is_empty():
					wall._wall_med["until"] = -INF
				if wall.wall!=null and wall.wall.break_f<0:
					wall.wall.start_break(false,Vector3.ZERO)
				else:
					SpellPresenter.drop(wall)
				note("out_wall",wall.to)
	for other: Node in home._alive():
		# A dealt Thunderclap is a child of the paid Wall. Its own
		# parent is not another fire wall for the clap to extinguish.
		if other==self or other==get_parent() or other.retired or other.spec.form!="wall" or other.spec.subject!="fire":
			continue
		var point: Vector3 = other.ev.lock_point
		if _covered(a,point,r,fan) and sees(a,point+UP*0.34):
			other.retire()
			note("out_wall",point)


func _light(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if _thump(f,p,at,d,k,true):
		protected[p.get_instance_id()] = true


func _burst_at(a: Vector3,r: float,fan := false,ignore := 0,retort := false) -> void:
	if muted:
		return
	_snuff(a,r,fan)
	_brittle(a,r)
	_booming(a,r)
	if retort:
		return
	for row_: Array in near(a,r):
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2]
		if not eligible(f) or f.get_instance_id()==ignore or not _covered(a,p.global_position,r+0.17,fan):
			continue
		var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		_thump(f,p,pt,a.direction_to(pt),0.79,false,true)


func _first(a: Vector3,r: float,fan: bool,k: float,single := 0,aim := Vector3.ZERO) -> void:
	var rows := near(a,r)
	rows.sort_custom(func(x,y):return x[1]<y[1])
	for row_: Array in rows:
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2]
		if not eligible(f,single) or struck.has(f.get_instance_id()) or not _covered(a,p.global_position,r+0.25,fan):
			continue
		var pt := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var d := a.direction_to(pt) if aim.is_zero_approx() else aim
		if warded(f,d,pt,"fire"):
			return
		_burst_at(a,r,fan,f.get_instance_id(),spec.form=="imbue")
		_light(f,p,pt,d,k)
		return
	if single==0:
		_burst_at(a,r,fan)


func burst() -> void:
	_first(source.torso.global_position,float(cfg.burst_m),true,0.88)


func nova() -> void:
	_first(source.torso.global_position,float(cfg.nova_m),false,0.91)


func place(at: Vector3,radius: float,k: float,single := 0,along := Vector3.ZERO) -> void:
	if spec.form in ["raise","wall"]:
		_new_site(at,radius,k)
	else:
		_first(at+UP*0.74,maxf(radius,1.52),false,k,single,along)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or _sprayed:
		return
	_sprayed = true
	var f: Fighter = jet.hit.get("fighter")
	if is_instance_valid(f) and (not eligible(f) or warded(f,jet.dir,jet.to,"fire")):
		return
	var count := clampi(ceili(jet.from.distance_to(jet.to)/1.16),1,15)
	for i: int in count:
		var pt: Vector3 = jet.from.lerp(jet.to,float(i+1)/count)
		_snuff(pt,0.86)
		_brittle(pt,0.86)
	_burst_at(jet.to,1.39,false,f.get_instance_id() if is_instance_valid(f) else 0)
	if is_instance_valid(f) and is_instance_valid(jet.hit.get("part")):
		_light(f,jet.hit.part,jet.to,jet.dir,0.89)


func _ring(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.74
	if spec.form=="raise":
		_first(a,float(q.r),false,float(q.k))
		return
	for row_: Array in near(a,float(q.r)):
		var f: Fighter = row_[0]
		if eligible(f) and not struck.has(f.get_instance_id()):
			_first(a,float(q.r),false,float(q.k))
			return


func _advance_waves(_dt: float,_read: bool) -> void:
	if muted or sites.is_empty() or spec.form!="wall":
		return
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.caster==source or p.ward_hit or swept.has(p.id):
			continue
		for q: Dictionary in sites:
			var a: Vector3 = q.at+UP*0.82
			var pt := Geometry3D.get_closest_point_to_segment(a,p.pos,p.pos+p.vel*get_physics_process_delta_time())
			if pt.distance_to(a)>p.radius+0.77 or not sees(a,pt):
				continue
			swept[p.id] = true
			if p.school=="fire":
				p.state = SolidPieces.GONE
				note("snuffed_shot",p.id)
			_burst_at(pt,float(cfg.clap_m))
			break
