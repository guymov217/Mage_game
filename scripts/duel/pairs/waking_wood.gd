extends "res://scripts/duel/pairs/fire_front.gd"
## Three pressure crests can shake a real wooden surface awake. The
## knot needs fresh limb contact, even if sound already hit that rival.
const Foliage := preload("res://scripts/duel/pairs/grove_art.gd")
var beds := []
var grown := {}
var tied := false
var tether: Grip
var host: Breakable
var sender := 0
const Raised := preload("res://scripts/spells/duel_raise.gd")
var platform: Raised
var anchored := false


func raise() -> void:
	if ev.slot!=0 or not is_instance_valid(home.lab()):
		super()
		return
	# The Academy uses one real Raise for the relief, support and
	# summon cap. Its ordered field replaces the generic rider loop.
	var base := {"caster_fighter":source,"view":"caster","threat":false}
	var effect := Raised.play(court,ev,SpellPresenter.director(court),base)
	if not is_instance_valid(effect):
		return
	for node: Node in court.get_children():
		if node is Raised and node.fx==effect and node.spec==spec and node.caster==source:
			platform = node
			platform.ordered = self
			anchored = true
			place(platform.fx.at,float(cfg.raise_m),0.93)
			break


func _end_platform() -> void:
	anchored = false
	if is_instance_valid(platform) and platform.ordered==self:
		platform.ordered = null
		if not platform.retired and not platform.is_queued_for_deletion() and platform.is_inside_tree():
			platform.retire()
	platform = null


func tick_raise(_dt: float) -> void:
	if retired or sites.is_empty():
		_end_platform()


func advance(dt: float,read: bool) -> void:
	if anchored and (not is_instance_valid(platform) or platform.retired or platform.is_queued_for_deletion() or platform.ordered!=self):
		sites.clear()
		_end_platform()
	super(dt,read)


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":Foliage.BARK,"sparks":[MINT,SKY,Foliage.LEAVES[3]],"light":MINT,"n":13}


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	var paid := super(f,p,pt,d,k,false,side_blow)
	if paid and spec.form=="imbue":
		sender = f.get_instance_id()
		var a := source.torso.global_position
		var q := {"from":a,"dir":a.direction_to(pt),"ring":false,"at":pt,"r":float(cfg.front_m),"k":k}
		_feed(q,0.0,a.distance_to(pt))
	return paid


func _surface(q: Dictionary,a: Vector3,b: Vector3) -> bool:
	# Burst ends on the near face, even when the sound itself can bend.
	return bool(q.seed) and super(q,a,b)


func water(_at: Vector3,_r: float) -> void:
	pass


func _can_tie(f: Fighter) -> bool:
	if tied or not eligible(f) or not f.alive or f.in_air() or f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by):
		return false
	if spec.form=="imbue" and sender!=f.get_instance_id():
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	return true


func _intact(bed: Dictionary) -> bool:
	return age<float(bed.end) and is_instance_valid(bed.wood) and bed.wood.is_inside_tree() and not bed.wood.broken and not bed.wood.is_queued_for_deletion()


func _touch(p: VoxelPart,bed: Dictionary) -> Vector3:
	var wood: Breakable = bed.wood
	var at: Vector3 = bed.at
	if p.global_position.distance_squared_to(at)>3.6:
		return Vector3.INF
	var box := Growth.box_of(wood)
	var aim := p.global_position.clamp(box.position,box.end)
	var side := p.to_global(p.to_local(aim).clamp(-p.half_ext,p.half_ext))
	var delta := aim-side
	if delta.length()>float(cfg.touch_m) or aim.distance_to(at)>float(cfg.patch_m):
		return Vector3.INF
	var d := p.global_position.direction_to(aim)
	if d.is_zero_approx():
		d = p.global_position.direction_to(box.get_center())
	var ray := PhysicsRayQueryParameters3D.create(p.global_position,aim+d*float(cfg.touch_m),MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or SolidPieces.breakable_of(hit.collider)!=wood:
		return Vector3.INF
	var pt: Vector3 = hit.position
	if pt.distance_to(side)>float(cfg.touch_m) or pt.distance_to(at)>float(cfg.patch_m) or not sees(at,pt+hit.normal*0.026):
		return Vector3.INF
	return pt


func _tie(f: Fighter,bed: Dictionary) -> bool:
	if not _can_tie(f) or not _intact(bed) or not is_instance_valid(f.torso) or f.torso.global_position.distance_squared_to(bed.at)>7.84:
		return false
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		var pt := _touch(p,bed)
		if not pt.is_finite():
			continue
		if warded(f,pt.direction_to(p.global_position),pt,"nature"):
			return false
		var span := minf(float(bed.end)-age,float(cfg.hold_s)*Tuning.f("combo.payload_share")*float(bed.k)*clampf(home.room.dazes(f),0.0,1.0))
		if span<0.07:
			return false
		tether = hold(f,pt,span,{"colors":Foliage.BARK,"limbs":[p],"width_m":0.067,"turns":2.2,"emit":0.13})
		if is_instance_valid(tether):
			tied = true
			host = bed.wood
			controlled[f.get_instance_id()] = true
			note("tied",f.get_instance_id())
			return true
		return false
	return false


func _control(f: Fighter,k: float) -> void:
	for bed: Dictionary in beds:
		if _tie(f,bed):
			return
	super(f,k)


func _reached(q: Dictionary,old: float,now: float,pt: Vector3) -> bool:
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	var span := (pt-a).slide(UP).length() if q.ring else (pt-a).dot(d)
	var edge: Vector3 = a if q.ring else q.at
	if span<maxf(-0.056,old-1.06) or span>now+0.31 or absf(pt.y-edge.y)>float(cfg.front_m):
		return false
	return bool(q.ring) or (pt-edge).slide(d).slide(UP).length()<=float(q.r)


func _wake(tree: Growth,q: Dictionary,old: float,now: float) -> void:
	if not is_instance_valid(tree) or grown.has(tree.get_instance_id()):
		return
	for arm: Dictionary in tree.arms:
		var i := int(arm.node)
		if i<0 or i>=tree.pos.size() or tree.state[i]!=Growth.GREEN or float(arm.left)<=0.0:
			continue
		var pt: Vector3 = tree.pos[i]
		if _reached(q,old,now,pt) and sees(q.from,pt+UP*0.032):
			# Only the plant's own crawler may pick a new foothold.
			arm.carry = float(arm.carry)+float(tree.cfg.step_m)
			grown[tree.get_instance_id()] = true
			note("grew",pt)
			return


func _feed(q: Dictionary,old: float,now: float) -> void:
	if retired or muted:
		return
	for other: Node in home._alive():
		if other!=self:
			_wake(other.burning_roots(),q,old,now)
	if tied or charred.size()>=int(cfg.prop_n):
		return
	var a: Vector3 = q.from
	for wood: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(wood) or wood.broken or wood.is_queued_for_deletion() or wood.kind!="wood" or charred.has(wood.get_instance_id()) or not court.is_ancestor_of(wood):
			continue
		var box := Growth.box_of(wood)
		var where: Vector3 = q.at
		if q.ring:
			where = a+a.direction_to(box.get_center()).slide(UP).normalized()*now
		var pt := where.clamp(box.position,box.end)
		if not _reached(q,old,now,pt):
			continue
		var ray := PhysicsRayQueryParameters3D.create(a,pt+pt.direction_to(box.get_center())*0.13,MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or SolidPieces.breakable_of(hit.collider)!=wood or not _reached(q,old,now,hit.position):
			continue
		var spot: Vector3 = hit.position+hit.normal*0.051
		charred[wood.get_instance_id()] = true
		beds.append({"wood":wood,"at":spot,"normal":hit.normal,"born":age,"end":age+Tuning.f("combo.waking_wood.s"),"k":float(q.k)})
		note("sprouted",spot)
		if charred.size()>=int(cfg.prop_n):
			break


func _prune(bed: Dictionary,why: String) -> void:
	beds.erase(bed)
	if is_instance_valid(tether) and not tether.done and host==bed.wood:
		if why=="burnt":
			tether.burn()
		else:
			tether.release(why)
	note(why)


func _advance_waves(dt: float,read: bool) -> void:
	super(dt,read)
	if not read:
		return
	for bed: Dictionary in beds.duplicate():
		if not _intact(bed):
			_prune(bed,"ended")
		elif not tied:
			for f: Fighter in others():
				if _tie(f,bed):
					break


func _clip(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for bed: Dictionary in beds.duplicate():
		if not _intact(bed):
			continue
		var closest := Geometry3D.get_closest_point_to_segment(bed.at,a,b)
		if closest.distance_to(bed.at)<=r+0.29 and _visible_prop(closest,bed.at,bed.wood):
			_prune(bed,why)


func flame(at: Vector3,r: float) -> void:
	_clip(at,at+UP*0.02,r,"burnt")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	_clip(a,b,r,"cut")


func active() -> bool:
	return super() or not beds.is_empty() or (is_instance_valid(tether) and not tether.done)


func retire() -> void:
	_end_platform()
	if is_instance_valid(tether) and not tether.done:
		tether.release("retired")
	beds.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var side := flat_aim().cross(UP).rotated(UP,seed*1.93)
	var tip := at+UP*(k*0.69)+side*sin(t*3.52+seed)*0.091
	Ink.line(out,at,tip,0.065,Foliage.BARK[2])
	for i in 4:
		var d := side.rotated(UP,i*1.72)
		var joint := at.lerp(tip,0.26+i*0.18)
		var end := joint+(d*0.28+UP*0.18)*k
		Ink.line(out,joint,end,0.063,Foliage.LEAVES[i],0.23)
		out.append(VoxelShape.cube(end,0.105,Foliage.LEAVES[3-i],0.38))
	out.append(VoxelShape.cube(tip,0.103,MINT,1.07))


func _details(out: Array,t: float) -> void:
	super(out,t)
	for bed: Dictionary in beds:
		if not _intact(bed):
			continue
		var u := 1.0 if quiet else clampf((age-float(bed.born))/0.19,0.12,1.0)
		for j in 3:
			var d := flat_aim().rotated(UP,j*TAU/3.0)
			var a: Vector3 = bed.at+d*u*0.144
			Ink.line(out,bed.at,a,0.063,MINT,0.89)
			_flame(out,a,u*(0.68+0.09*j),t,j)


func glows() -> Array:
	var lamps := []
	for bed: Dictionary in beds:
		if _intact(bed):
			lamps.append({"at":bed.at+UP*0.31,"c":MINT,"e":1.23,"r":1.5})
			if lamps.size()>=2:
				return lamps
	for q: Dictionary in fronts:
		lamps.append({"at":q.at,"c":SKY,"e":0.77,"r":1.61})
		if lamps.size()>=2:
			break
	return lamps
