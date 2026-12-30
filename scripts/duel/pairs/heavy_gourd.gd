extends "res://scripts/duel/pairs/rescue_seed.gd"
## One ripe pod per victim. Leave all aim and pose targets alone.
## The rigid body carries the fruit so the joint must lift its real weight.
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const POD := &"ord_heavy_gourd"
const MELON := Color("256139")
const LIME := Color("b5ef65")
const PLUM := Color("d579ff")
var proof := Proof.new()
var fruit := {}
var broken_plank := false
var pinned := {}


func start() -> void:
	court.hits.landed.connect(proof.confirm)
	super()


func palette() -> Array:
	return [MELON,LIME,PLUM,Color("58ae49")]


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.fighter!=f:
		return false
	if seat.is_finite() and not f is Creature and spec.form in ["nova","wall"]:
		var near_side := seat+UP*(1.39 if spec.form=="wall" else 0.87)
		var limb := brushes(f,near_side,float(cfg.nova_m)+0.32)
		if is_instance_valid(limb) and limb.fighter==f and limb!=f.head and sees(near_side,limb.global_position):
			p = limb
			at = p.global_position
	return super(f,p,at,d,k,frozen)


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	proof.record(self,h,f,p,before,{})
	return h


func _bud(f: Fighter,p: VoxelPart,_site: Dictionary) -> void:
	if f.has_meta(POD) or p.mass<=0.0 or f.state!="stand" or RuneTrap.has_status(f,"rooted"):
		return
	var span := control(f,float(cfg.ripe_s))
	if span<=0.0:
		return
	var id := f.get_instance_id()
	f.set_meta(POD,self)
	fruit[id] = {"f":f,"p":p,"end":age+span,"base":p.mass,"extra":0.0,"cap":minf(float(cfg.limit_kg),p.mass*float(cfg.limit_k)),
		"leg":bool(p.def.get("leg",false)) or p in RuneTrap.shins_of(f),"wood_at":age+0.19,"direction":flat_aim().cross(UP)}
	cue("rune_carve",p.global_position)
	note("gourd",id)


func _attached(q: Dictionary) -> bool:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	return age<float(q.end) and is_instance_valid(p) and eligible(f) and mobile(f) and f.state=="stand" and f.has_meta(POD) and f.get_meta(POD)==self and not p.freeze and not p.stone and not p.severed and not p.missing and p.fighter==f


func _shed_fruit(id: int,why: String) -> void:
	var q: Dictionary = fruit[id]
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	fruit.erase(id)
	if is_instance_valid(p) and p.fighter==f:
		p.mass = maxf(0.01,p.mass-float(q.extra))
	if is_instance_valid(f) and f.has_meta(POD) and f.get_meta(POD)==self:
		f.remove_meta(POD)
	if why!="expired" and is_instance_valid(p) and p.is_inside_tree():
		splash(_stem(q),UP,13,1.67,0.048,palette(),0.37)
	note(why,id)


func _board(q: Dictionary) -> void:
	if broken_plank or q.f.in_air() or age<float(q.wood_at) or float(q.extra)<float(cfg.crack_kg):
		return
	q.wood_at = age+0.12
	var a: Vector3 = q.f.torso.global_position
	var space := get_world_3d().direct_space_state
	var surface := space.intersect_ray(PhysicsRayQueryParameters3D.create(a,a-UP*1.84,MASK))
	if surface.is_empty() or surface.normal.y<0.8 or not surface.collider is Breakable:
		return
	var b := surface.collider as Breakable
	if b.kind!="wood" or not b.get_meta(&"through",false) or b.broken or b.is_queued_for_deletion():
		return
	var spot: Vector3 = surface.position
	var lower := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot+UP*0.017,spot-UP*float(cfg.safe_m),VoxelPart.LAYER_WORLD,[b.get_rid()]))
	if lower.is_empty() or lower.normal.y<0.81 or lower.position.y>spot.y-0.24:
		return
	broken_plank = true
	b.collapse(spot,-UP,minf(budget*Tuning.f("combo.payload_share"),float(cfg.crack_cap)))
	note("plank",spot)


func _ripen(q: Dictionary,dt: float) -> void:
	var p: VoxelPart = q.p
	var f: Fighter = q.f
	var rate := Tuning.f("combo.life_gravity.mass_per_s")*Tuning.f("combo.payload_share")
	if held>=0.0 and not jet.is_empty() and jet.hit.get("fighter")==f:
		rate *= float(cfg.lash_k)
	var gain := minf(float(q.cap)-float(q.extra),rate*dt)
	q.extra += gain
	p.mass += gain
	var ratio_ := float(q.extra)/float(q.base)
	if q.leg and f.slow_timer<=0.035:
		f.slow(0.072,maxf(float(cfg.pace_floor),1.0/sqrt(1.0+ratio_)))
	elif not q.leg and not p.freeze:
		p.apply_central_impulse(-UP*float(q.extra)*float(cfg.sag_mps2)*dt)
	_board(q)


func update_site(q: Dictionary,dt: float) -> void:
	if spec.form!="raise" or not roots.any(func(s):return s.at==q.at):
		return
	if pinned.is_empty() and not q.get("tried",false) and age>=float(q.t)+float(cfg.grow_s):
		q["tried"] = true
		for body: Node in get_tree().get_nodes_in_group("ammo"):
			if not body is RigidBody3D or body.freeze or body.get_world_3d()!=get_world_3d() or (body.collision_layer & Breakable.LAYER_RUBBLE)==0:
				continue
			if body.global_position.distance_to(q.at)<1.14 and sees(q.at+UP*1.5,body.global_position.lerp(q.at+UP*1.5,0.16)):
				pinned = {"body":body,"until":age+0.67}
				note("debris")
				break
	var debris: RigidBody3D = pinned.get("body")
	if is_instance_valid(debris) and not debris.freeze and age<float(pinned.until) and debris.global_position.distance_to(q.at)<1.27:
		debris.apply_central_impulse(-UP*debris.mass*dt*12.0)


func upkeep(dt: float) -> void:
	super(dt)
	proof.step(self,_bud)
	for id: int in fruit.keys():
		if _attached(fruit[id]):
			_ripen(fruit[id],dt)
		else:
			_shed_fruit(id,"expired")


func _stem(q: Dictionary) -> Vector3:
	var p: VoxelPart = q.p
	return p.global_position+q.direction*minf(0.29,p.half_ext.length()+0.04)-UP*0.05


func _prune(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for id: int in fruit.keys():
		var q: Dictionary = fruit[id]
		if not _attached(q):
			continue
		var at := _stem(q)
		var point := Geometry3D.get_closest_point_to_segment(at,a,b) if a!=b else a
		if point.distance_to(at)<=r+0.18 and sees(point,at):
			_shed_fruit(id,why)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	super(a,b,r)
	_prune(a,b,r,"sliced")


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	_prune(at,at,r,"scorched")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="levitation" and energy>0.0:
		_prune(at,at,r,"lightened")


func extra() -> bool:
	return super() or not fruit.is_empty() or not proof.pending.is_empty()


func stop_all() -> void:
	for id: int in fruit.keys():
		_shed_fruit(id,"expired")
	pinned.clear()
	proof.pending.clear()
	super()


func _melon(out: Array,base: Vector3,at: Vector3,u: float) -> void:
	var k := 0.4+0.69*sqrt(clampf(u,0.0,1.0))
	var belly := at-UP*(0.16*k)
	Ink.line(out,base,at,0.038,LIME,0.66)
	Ink.line(out,at,belly,0.087,MELON,0.04)
	var bend := flat_aim().cross(UP)
	for n in 6:
		var side := bend.rotated(UP,TAU*n/6.0)
		var lobe := belly+side*0.103*k
		out.append(VoxelShape.cube(lobe,0.155*k,MELON if n%2 else Color("43854a"),0.16))
		Ink.line(out,at-UP*0.024*k,lobe+side*0.08*k,0.026*k,PLUM,1.04)
		Ink.line(out,lobe+side*0.08*k,belly-UP*0.144*k,0.025*k,PLUM,0.81)
	out.append(VoxelShape.cube(belly-UP*0.089*k,0.142*k,MELON,0.22))


func details(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		var ray_head: Vector3 = jet.from
		var ray_tail: Vector3 = jet.to
		var steps := clampi(ceili(ray_head.distance_to(ray_tail)/0.067),1,264)
		var phase := 0.0 if quiet else age*3.21
		for bead: int in steps:
			var along := (bead+0.5)/steps
			var lit := fposmod(along*4.0-phase,1.0)<0.21
			var point := ray_head.lerp(ray_tail,along)
			out.append(VoxelShape.cube(point,0.082+(0.019 if lit else 0.0),PLUM if lit else LIME,1.27 if lit else 0.89))
	for q: Dictionary in fruit.values():
		if _attached(q):
			_melon(out,q.p.global_position,_stem(q),float(q.extra)/float(q.cap))
	for q: Dictionary in roots:
		var top: Vector3 = q.at+UP*Hedge.height(self,q)
		_melon(out,top,top+flat_aim()*0.21,0.47)
	if coat>0.0 and is_instance_valid(ev.caster) and is_instance_valid(source.torso):
		var fist: Vector3 = ev.caster.tip()-flat_aim()*0.29
		_melon(out,fist,fist+flat_aim().cross(UP)*0.16,0.75)
	var stone: RigidBody3D = pinned.get("body")
	if is_instance_valid(stone) and age<float(pinned.until):
		_melon(out,stone.global_position+UP*0.32,stone.global_position+UP*0.19,0.61)
