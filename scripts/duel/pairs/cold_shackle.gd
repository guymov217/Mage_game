extends "res://scripts/duel/pairs/chord_hand.gd"
## A cold stab can land on an empty floor. Only a real, visible piece
## of stock can join that hit, and only while it owns a summon slot.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const RIM := Color("b7fbff")
const CLEAR := Color("328ed7")
const OAK := Color("a26339")


class Lease extends Node:
	var parent_cast: Node
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		if is_instance_valid(parent_cast):
			parent_cast.expire(self)
		queue_free()


var clamps := []
var made := 0


func start() -> void:
	super()
	if not court.hits.landed.is_connected(_blunt):
		court.hits.landed.connect(_blunt)


func release_look() -> Dictionary:
	return {"chunks":[CLEAR,OAK,RIM],"sparks":[RIM,CYAN],"light":RIM,"n":13}


func _shard(d: Vector3,k: float) -> void:
	var p := throw_body("ice",budget*k,_arrive.bind(k),_prism,ev.tip,d,float(cfg.speed_mps))
	if p==null:
		return
	p.kind = "stab"
	p.can_sever = false
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)
	p.half = Vector3.ZERO
	cue("ice_crack",ev.tip)


func bolt() -> void:
	_shard(ev.aim_dir,1.0)


func burst() -> void:
	for i in range(-1,2):
		_shard(ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))),0.36)


func nova() -> void:
	var a := source.torso.global_position
	for q: Array in near(a,float(cfg.ring_m)):
		offer(q[0],a,q[2].global_position,0.79,true)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
	elif p.caster==source and is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		var limb_: VoxelPart = hit.part
		if valid(f) and is_instance_valid(limb_) and not warded(f,hit.dir,hit.at,"ice"):
			deliver(f,limb_,ev.tip,k)
	splash(hit.at,hit.normal,10,2.17,0.054,[RIM,CLEAR],0.86)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var who := f.get_instance_id()
	if struck.has(who) and spec.form!="burst":
		return
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	var at := p.global_position-d*p.half_ext.x
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*k,"ice","stab",-1.0)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	pay_off(f,d,float(cfg.recoil_mps)*k,{"kind":"plaster","colors":[CLEAR,RIM],"size":0.071,"fill":0.19,"top":0.82,"burn_s":0.19,"climb_s":0.14,"linger_s":0.38},"ice")
	note("pressure",who)
	note("pierced",p)
	if spec.form=="imbue":
		note("returned",who)
	if not Slots.enough(self) or Knockback.guarded(f) or controlled.has(who):
		return
	var prop := Stock.nearest(court,p.global_position,false)
	if prop.is_empty():
		note("empty",at)
		return
	var span := float(cfg.latch_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.17 or not RuneTrap.claim_control(f,span) or not Stock.take(prop):
		return
	controlled[who] = true
	_attach(f,p,prop,d,span)


func _attach(f: Fighter,p: VoxelPart,prop: Dictionary,d: Vector3,span: float) -> void:
	var lease := Lease.new()
	lease.parent_cast = self
	lease.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(lease)
	var k := float(prop.k)
	var size := 0.21+0.105*k
	var fit := BoxShape3D.new()
	fit.size = Vector3(size,size*1.09,size)
	var local := p.to_local(p.global_position-d*(p.half_ext.x+size*0.57))
	var here := p.to_global(local)
	var body := Breakable.make(self,"","ice",to_local(here),0.0,fit,Vector3.ZERO,[],{},false,float(cfg.hp_k)*(2.0 if spec.form=="beam" else 1.0))
	body.pid = 129000000+posmod(cast_id,1000000)*16+made
	made += 1
	body.has_chunk_model = false
	body.set_meta(&"ice_latch",true)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part):
			body.add_collision_exception_with(part)
	var mass := minf(float(prop.kg),float(p.mass)*float(cfg.mass_cap))*clampf(home.room.yields(f),0.0,1.0)
	p.mass += mass
	var latch := {"p":p,"f":f,"body":body,"slot":lease,"prop":prop,"local":local,"k":k,"mass":mass,"pt":here,
		"end":age+span,"next":age+float(Tuning.value("combo.animation").charge_interval),"hits":2 if spec.form=="beam" else 1,"touch":false}
	clamps.append(latch)
	cue("hand_close",here)
	note("latched",prop.id)


func expire(slot: Lease) -> void:
	for q: Dictionary in clamps.duplicate():
		if q.slot==slot:
			_release(q,"expired")


func _release(q: Dictionary,why: String) -> void:
	if not clamps.has(q):
		return
	clamps.erase(q)
	if is_instance_valid(q.p):
		q.p.mass = maxf(0.01,float(q.p.mass)-float(q.mass))
	q.mass = 0.0
	if is_instance_valid(q.body):
		if is_instance_valid(Matter.current):
			Matter.current.props.erase(q.body.pid)
		if not q.body.broken and q.body.is_inside_tree():
			q.body.away()
	if is_instance_valid(q.slot):
		q.slot.parent_cast = null
		if q.slot.has_meta(&"raised_by"):
			q.slot.retire()
	if is_inside_tree() and why!="retired":
		cue("ice_crack",q.pt)
		splash(q.pt,UP,14,1.78,0.059,[OAK,RIM,CLEAR],0.76)
	note(why,q.pt)


func _knock(q: Dictionary) -> void:
	q.hits -= 1
	if q.hits<=0:
		_release(q,"smashed")
	else:
		note("chipped",q.pt)


func _blunt(h: HitEvent,f: Fighter,p: VoxelPart,_res: Dictionary) -> void:
	if retired or h.kind!="blunt" or h.get_meta(&"pair","")=="ice+animation":
		return
	for q: Dictionary in clamps.duplicate():
		if q.f==f and q.p==p and h.point.distance_to(q.pt)<0.53:
			_knock(q)


func advance(_dt: float) -> void:
	for q: Dictionary in clamps.duplicate():
		if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.body) or q.body.broken or not is_instance_valid(q.p) or q.p.missing or q.p.severed or age>=float(q.end):
			_release(q,"released")
			continue
		var p: VoxelPart = q.p
		var here := p.to_global(q.local)
		var ray := PhysicsRayQueryParameters3D.create(p.global_position,here+p.global_position.direction_to(here)*0.17,MASK,[q.body.get_rid()])
		var touching := not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if touching and not q.touch:
			_knock(q)
			if not clamps.has(q):
				continue
		q.touch = touching
		q.pt = here
		q.body.global_transform = Transform3D(p.global_basis,here)
		if age>=float(q.next) and not p.freeze:
			q.next = age+float(Tuning.value("combo.animation").charge_interval)
			var d := Vector3.RIGHT.rotated(UP,rng.randf()*TAU)+UP*rng.randf_range(-0.14,0.89)
			var speed := minf(float(cfg.jerk_mps)*float(q.k),float(home.room.limits().dv_mps))
			p.apply_central_impulse(d.normalized()*p.mass*speed*clampf(home.room.yields(q.f),0.0,1.0))
			note("jerked",p)


func moving() -> bool:
	return not clamps.is_empty()


func release_all() -> void:
	for q: Dictionary in clamps.duplicate():
		_release(q,"retired")


func flame(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("melted",at)
	for q: Dictionary in clamps.duplicate():
		if at.distance_to(q.pt)<=r+0.27:
			_release(q,"thawed")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="necromancy":
		for q: Dictionary in clamps.duplicate():
			if at.distance_to(q.pt)<=r+0.27:
				_release(q,"seized")


func _prism(t: float,_speed: float) -> Array:
	var out := []
	for i in 3:
		var spoke := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/3.0+(0.0 if quiet else t*6.14))
		Ink.line(out,spoke*0.13+Vector3.BACK*0.15,Vector3.FORWARD*0.33,0.069,CLEAR if i else RIM,1.14)
	return out


func paint(out: Array) -> void:
	if retired:
		return
	for q: Dictionary in clamps:
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.pt
		var x: Vector3 = q.p.global_basis.x*0.119
		var y: Vector3 = q.p.global_basis.y*0.099
		var z: Vector3 = q.p.global_basis.z*0.091
		for i: float in [-1.0,1.0]:
			for j: float in [-1.0,1.0]:
				var foot := a+x*i+z*j
				Ink.line(out,foot-y,foot+y*0.26,0.062,OAK)
				Ink.line(out,foot,foot-z*j*2.0,0.069,CLEAR)
			Ink.line(out,a+x*i-z,a+x*i-z+y*1.72,0.066,OAK)
			out.append(VoxelShape.cube(a+x*i-z+y*1.31,0.067,RIM,1.39))
			Ink.line(out,a-x+y*i,a+x+y*i,0.051,RIM,1.13)
		Ink.line(out,a,q.p.global_position,0.095,CLEAR)
	for foot: Vector3 in posts:
		for i in 4:
			Ink.line(out,foot+UP*i*0.29,foot+UP*(i+1)*0.29+flat_aim()*0.09,0.21,CLEAR if i%2 else RIM)
	if not trap.is_empty():
		for j in 5:
			var d := flat_aim().rotated(UP,j*TAU/5.0)
			Ink.line(out,trap.at+UP*0.095,trap.at+d*0.49+UP*0.26,0.086,RIM)
	if coat>0.0 and is_instance_valid(casting_arm()):
		out.append(VoxelShape.cube(casting_arm().global_position+UP*0.14,0.29,CLEAR,0.74))
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			Ink.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.13,RIM,1.18)
