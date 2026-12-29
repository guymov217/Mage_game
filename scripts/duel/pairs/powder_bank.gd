extends RefCounted
## Each contiguous pocket burns as a single front. Removing every
## touched pocket first prevents recursive ignition from a fire response.
const Mask := preload("res://scripts/duel/pairs/mist_glass.gd")
const Veil := preload("res://scripts/duel/pairs/veil.gd")
const Coal := preload("res://scripts/duel/pairs/charcoal_piece.gd")
const UP := Vector3.UP


static func overlap(c: Node,q: Dictionary,at: Vector3,r: float) -> bool:
	return not c.retired and c.age<float(q.end) and q.at.distance_to(at)<=float(q.r)+r and c.sees(at,q.at)


static func _inside(c: Node,f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	for q: Dictionary in c.clouds:
		if not q.clear and overlap(c,q,c.skin_at(f,q.at),0.0):
			return true
	return false


static func release(c: Node) -> void:
	for id: int in c.veils.keys():
		var q: Dictionary = c.veils[id]
		if c.age<float(q.end) and is_instance_valid(q.f) and _inside(c,q.f):
			continue
		if is_instance_valid(q.f) and q.f.get_meta(&"mist_owner",0)==c.get_instance_id():
			q.f.remove_meta(&"mist_owner")
			if q.f.get_meta(&"pair_blind",-1.0)==q.stamp:
				q.f.remove_meta(&"pair_blind")
		if is_instance_valid(q.veil):
			q.veil.hide()
			q.veil.queue_free()
		c.veils.erase(id)


static func _exposed(c: Node,f: Fighter) -> bool:
	if not c.home.can_hit(f) or DuelDodge.passing(f) or c.blocked.has(f.get_instance_id()):
		return false
	if f==c.source:
		return c.spec.form!="imbue"
	if c.spec.form=="imbue" and not c.struck.has(f.get_instance_id()):
		return false
	return c.eligible(f)


static func _dim(c: Node,f: Fighter) -> void:
	var id := f.get_instance_id()
	if c.veiled.has(id) or c.home.blinded(f) or Knockback.guarded(f) or (f is Creature and f.boss) or not _inside(c,f):
		return
	var span := float(c.cfg.blind_s)*Tuning.f("combo.payload_share")*clampf(c.spec.power,0.44,1.0)*clampf(c.home.room.dazes(f),0.0,1.0)
	if span<0.08 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,span):
		return
	c.home.blind(f,span)
	f.set_meta(&"mist_owner",c.get_instance_id())
	c.veiled[id] = true
	var q := {"f":f,"end":float(c.age)+span,"veil":null,"stamp":f.get_meta(&"pair_blind")}
	if not f is Creature and c.home.room.mine(f) and DisplayServer.get_name()!="headless":
		var v := Veil.over(c.home,c.home.room,f,Tuning.value("light.glare"),span,c.quiet)
		v.layers = MagisterCam.caster_layer(f.slot)
		(v.material_override as ShaderMaterial).set_shader_parameter("rime",Coal.COAL[0])
		q.veil = v
	c.veils[id] = q
	c.note("dim",id)


static func _burn(c: Node,q: Dictionary,f: Fighter) -> void:
	var id := f.get_instance_id()
	if c.blasted.has(id):
		return
	var p: VoxelPart = c.brushes(f,q.at,q.r)
	if not is_instance_valid(p):
		return
	var point := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
	if not overlap(c,q,point,0.0):
		return
	var d: Vector3 = (point-q.at).slide(UP).normalized()
	if d.is_zero_approx():
		d = c.flat_aim()
	if c.warded(f,d,point,"fire"):
		return
	var k := 0.61 if p==f.head else 1.0
	var h: HitEvent = c.blow(f,p,point,d,c.budget*float(c.cfg.blast_k)*k,"fire","burn",0.49)
	if h==null:
		return
	c.blasted[id] = true
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	c.eats(h,float(c.cfg.pit_m)*0.52)
	Fire.add_spot(p,"fire",0.21,point)
	var v := minf(float(c.cfg.blast_mps),float(c.home.room.limits().dv_mps))
	var mass := minf(Knockback.body_mass(f),Knockback.body_mass(c.source))
	Knockback.push_only(f,v*mass*clampf(c.home.room.yields(f),0.0,1.0)/maxf(0.2,Knockback.school_k("fire")),d,point,"fire")
	c.note("burned",id)


static func ignite(c: Node,at: Vector3,r: float) -> void:
	if c.retired or c.catching or c.clouds.is_empty() or not is_instance_valid(c.source) or not c.source.alive:
		return
	var front := []
	for q: Dictionary in c.clouds.duplicate():
		if overlap(c,q,at,r):
			front.append(q)
			c.clouds.erase(q)
	if front.is_empty():
		return
	c.catching = true
	var i := 0
	while i<front.size():
		var q: Dictionary = front[i]
		i+=1
		for other: Dictionary in c.clouds.duplicate():
			if overlap(c,other,q.at,q.r):
				front.append(other)
				c.clouds.erase(other)
		c.banks.append({"at":q.at,"r":q.r,"born":c.age})
	release(c)
	c.cue("stone_burst",front.front().at)
	c.note("ignited",front.size())
	for f: Fighter in c.others()+[c.source]:
		if not _exposed(c,f):
			continue
		for q: Dictionary in front:
			_burn(c,q,f)
	c.catching = false


static func tick(c: Node) -> void:
	for q: Dictionary in c.clouds.duplicate():
		if c.age>=float(q.end):
			c.clouds.erase(q)
	release(c)
	if c.clouds.is_empty():
		return
	# A travelling spark can cross a cloud without landing in it.
	for p: SolidPieces.Piece in c.court.solid.live():
		if not p.in_flight() or p.school not in ["fire","lightning"]:
			continue
		for q: Dictionary in c.clouds.duplicate():
			var point := p.pos if p.prev==p.pos else Geometry3D.get_closest_point_to_segment(q.at,p.prev,p.pos)
			if overlap(c,q,point,p.radius):
				ignite(c,point,p.radius)
	if c.clouds.is_empty() or c.age<c.next_read:
		return
	c.next_read = float(c.age)+0.052
	for f: Fighter in c.others()+[c.source]:
		if not _exposed(c,f):
			continue
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.severed or part.missing:
				continue
			for s: Dictionary in part.spots:
				if s.kind=="fire" and s.t>0.0:
					ignite(c,part.to_global(s.lp),0.045)
		if not c.clouds.is_empty():
			_dim(c,f)
