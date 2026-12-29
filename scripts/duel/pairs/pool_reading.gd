extends "res://scripts/duel/pairs/wet_deck.gd"
## The airborne trace and launch have no outcome colour. Only actual
## reflective support under the line receives this live second image.
var reflections := []
var _mud_contact := {}


func start() -> void:
	super()
	if not retired and truth=="earth" and spec.form=="bolt" and is_instance_valid(actor):
		court.solid.contacted.connect(_clod_contact)


func _landed(f: Fighter) -> void:
	# Mud Cast applies recoil on the clod callback. Its actual wound is
	# delivered separately by SolidPieces, after that callback returns.
	if truth=="earth" and spec.form=="bolt" and not struck.has(f.get_instance_id()):
		return
	super(f)


func _clod_contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not is_instance_valid(actor) or not is_instance_valid(source) or not _mud_contact.is_empty() or told.has("clod_hit"):
		return
	if p.cast!=cast_id or p.caster!=source or p.ward_hit or not p.get_meta(&"school_trial",false) or not p.has_meta(&"unique_pair") or p.get_meta(&"unique_pair")!=actor:
		return
	if not hit.get("first",false) or not hit.get("body",false) or hit.get("curtain",false) or hit.get("J",0.0)<=0.0:
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not is_instance_valid(f) or not is_instance_valid(part) or part.fighter!=f or f==source or _allied_summon(f) or (not f is Creature and friend(f)):
		return
	if actor.get_meta(&"rolled_receipt","")!="chaos+water" or actor.cast_id!=cast_id or actor.source!=source or actor.ev!=ev or ev.get_meta(&"unique_pair",-1)!=cast_id:
		return
	if blocked.has(f.get_instance_id()) or struck.has(f.get_instance_id()) or told.get("paid_off")!=f or not home.room.spent(ev):
		return
	_mud_contact = {"f":f,"part":part,"at":hit.at,"school":p.school,"form":p.form}
	court.hits.landed.connect(_clod_landed)


func _clod_landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if _mud_contact.is_empty() or result.is_empty() or retired or not is_instance_valid(source) or not is_instance_valid(actor):
		return
	if h.caster_id!=source.slot or h.get_meta(&"pair","")!="chaos+water" or not h.get_meta(&"school_trial",false):
		return
	if h.get_meta(&"rolled_native",-1)!=actor.get_instance_id() or h.get_meta(&"rolled_cast_id",-1)!=cast_id or h.get_meta(&"rolled_trial",-1)!=trial_id:
		return
	if f!=_mud_contact.f or p!=_mud_contact.part or not h.point.is_equal_approx(_mud_contact.at) or h.school!=_mud_contact.school or h.spell_name!=_mud_contact.form:
		return
	if h.momentum()<=0.0 or h.momentum()>budget+0.001 or blocked.has(f.get_instance_id()) or struck.has(f.get_instance_id()):
		return
	court.hits.landed.disconnect(_clod_landed)
	_mud_contact.clear()
	struck[f.get_instance_id()] = true
	note("clod_hit",{"part":p,"at":h.point,"hit":h})
	super._landed(f)


func _surface(pt: Vector3) -> Vector3:
	if not pt.is_finite():
		return Vector3.INF
	var ray := PhysicsRayQueryParameters3D.create(pt+UP*0.21,pt-UP*3.92,MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.59:
		return Vector3.INF
	var at: Vector3 = hit.position
	if home.water_floor.wet_at(at):
		return at
	var prop := SolidPieces.breakable_of(hit.collider)
	if prop!=null and not prop.broken and prop.kind in ["ice","glass","crystal","iron","steel","metal"]:
		return at
	if hit.collider is Node and str(hit.collider.get_meta(&"surface","")) in ["wet","ice","glass","polished","steel","metal"]:
		return at
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for a: Vector3 in c.ice_points():
			if a.distance_to(at)<0.37:
				return at
	return Vector3.INF


func _project(point: Vector3) -> void:
	if reflections.size()>=29 or not point.is_finite():
		return
	var mirror := _surface(point)
	if not mirror.is_finite():
		return
	for old: Vector3 in reflections:
		if old.distance_to(mirror)<0.253:
			return
	reflections.append(mirror)
	note("reflection",truth)


func scan() -> void:
	reflections.clear()
	if retired or truth.is_empty() or not is_instance_valid(source):
		return
	var end := ev.tip+ev.aim_dir*minf(float(cfg.trail_m),ev.tip.distance_to(ev.lock_point))
	if spec.form=="nova":
		end = source.torso.global_position
		_project(end)
		for i in 12:
			_project(end+flat_aim().rotated(UP,i*TAU/12.0)*minf(1.21,age*3.52))
	elif spec.form=="wall":
		var across := flat_aim().cross(UP)
		for i in range(-6,7):
			var point := end+across*0.331*i+UP*0.29
			if sees(ev.tip,point):
				_project(point)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			_project(p.pos)
	if not trap.is_empty():
		_project(trap.at+UP*0.31)
	for patch: Dictionary in patches:
		_project(patch.at+UP*0.46)
	var span := ev.tip.distance_to(end)
	var samples := clampi(ceili(span/0.414),1,28)
	var prev := ev.tip
	for i: int in samples+1:
		var point := ev.tip.lerp(end,float(i)/samples)
		if not sees(prev,point):
			break
		_project(point)
		prev = point


func _forward(method: StringName,args: Array) -> void:
	# Preserve the wet payload's on-contact counters. The Chaos body
	# itself cannot be bent by the counter of the school drawn.
	var movement := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.cast==cast_id and p.caster==source:
			movement.append({"p":p,"v":p.vel,"basis":p.basis})
	super(method,args)
	for row_: Dictionary in movement:
		if row_.p.in_flight() and row_.p.caster==source:
			row_.p.vel = row_.v
			row_.p.basis = row_.basis


func _marks(out: Array) -> void:
	if retired or truth.is_empty():
		return
	var tint := Die.color(truth)
	var t := 0.0 if quiet else age
	var d := flat_aim()
	var side := d.cross(UP)
	for i: int in reflections.size():
		var at: Vector3 = reflections[i]+UP*0.044
		var k := 0.084+0.027*sin(7.58*t+i*1.35)
		Etch.line(out,at-side*k,at+side*k,0.059,tint,1.27)
		Etch.line(out,at-d*k,at+d*k,0.039,tint,1.36)
		out.append(VoxelShape.cube(at+UP*0.044,0.041,GLINT,1.38))
	if age<float(cfg.mark_s):
		_jet(out,ev.tip+ev.aim_dir*minf(1.13,age*4.6),ev.aim_dir,PINK)


func retire() -> void:
	reflections.clear()
	super()
