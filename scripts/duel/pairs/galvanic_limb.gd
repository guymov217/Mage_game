extends "res://scripts/duel/pairs/bone_crawler.gd"
## Both Galvanism orders move the original detached rigid body.
## Thrashing spends one contraction at a time, with no chase force
## between pulses. A dry opponent can leave metal between them.
const Network := preload("res://scripts/duel/pairs/arc_path.gd")
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const GOLD := Color("f5d359")
const MINT := Color("a0e098")
var next_s := 0.0
var pump := 0.0
var brisk := false
var recipient := 0
var prior := Vector3.INF
var hit_stock := 0


static func nodes(c: Node) -> Array:
	var out := []
	for actor: Node in c.limbs:
		if is_instance_valid(actor) and actor.alive() and c.court.is_ancestor_of(actor.part):
			out.append({"at":actor.part.global_position,"kind":"wet","remnant":actor.part})
	return out


static func awaken(c: Node,p: VoxelPart,single := 0) -> bool:
	if c.retired or c.raised_n>=2 or not cold(p) or not enough(c):
		return false
	var actor = c.Charge.new()
	if not actor.electrify(c,p,single):
		actor.free()
		return false
	c.raised_n += 1
	c.limbs.append(actor)
	return true


static func update(c: Node,dt: float) -> void:
	for actor: Node in c.limbs.duplicate():
		if is_instance_valid(actor) and not actor.done:
			actor.brisk = c.spec.subject=="lightning" and c.held>=0.0 and not c.jet.is_empty()
			actor.step(dt)
		if not is_instance_valid(actor) or actor.done:
			c.limbs.erase(actor)


static func clear(c: Node,at := Vector3.INF,r := 0.0,reason := "") -> void:
	for actor: Node in c.limbs.duplicate():
		if not is_instance_valid(actor):
			c.limbs.erase(actor)
			continue
		if at.is_finite():
			if not actor.alive() or actor.part.global_position.distance_to(at)>r+actor.part.half_ext.length() or not c.sees(at,actor.part.global_position):
				continue
			c.note(reason,actor.part.global_position)
		actor.retire()
		c.limbs.erase(actor)


static func meat(p: VoxelPart) -> bool:
	if not is_instance_valid(p) or p.missing or p.bone.size()!=p.alive.size():
		return false
	for i: int in p.alive.size():
		if p.alive[i] and not p.bone[i]:
			return true
	return false


static func stock(c: Node,at: Vector3,reach: float,ours := false) -> Array:
	var out := []
	for item: Dictionary in Plot.remains(c.court,at,reach):
		var p: VoxelPart = item.part
		if not cold(p) or not meat(p) or not c.court.is_ancestor_of(p) or p.has_meta(&"ord_charged_remnant"):
			continue
		if ours and (p.fighter!=c.source or not p.severed or not _own_arm(c.source,p)):
			continue
		if c.sees(at+UP*0.063,p.global_position):
			out.append({"at":p.global_position,"kind":"wet","remnant":p})
	return out


static func _own_arm(f: Fighter,p: VoxelPart) -> bool:
	for a: Dictionary in f.arm.values():
		if a.fore==p:
			return true
	return false


func electrify(c: Node3D,p: VoxelPart,single := 0) -> bool:
	if not is_instance_valid(p) or not c.court.is_ancestor_of(p) or not meat(p) or not wake(c,p):
		return false
	cfg = Tuning.value("combo.galvanism.limb")
	p.set_meta(&"ord_charged_remnant",get_instance_id())
	prior = p.global_position
	hit_stock = p.alive_count
	recipient = single
	next_s = 0.068
	p.sleeping = false
	# The initial startle gives the limb a visible hinge even without
	# a nearby conductor. It cannot travel until it finds a real path.
	p.apply_central_impulse(UP*p.mass*0.86)
	p.apply_torque_impulse(c.flat_aim().cross(UP)*p.mass*0.017)
	c.note("galvanised",p.get_instance_id())
	return true


func _release() -> void:
	if is_instance_valid(part) and part.get_meta(&"ord_charged_remnant",0)==get_instance_id():
		part.remove_meta(&"ord_charged_remnant")


func retire() -> void:
	_release()
	super()


func _exit_tree() -> void:
	_release()


func _allowed(f: Fighter) -> bool:
	var c := owner_cast
	if not is_instance_valid(f) or not f.alive or f==c.source or not c.home.can_hit(f) or DuelDodge.passing(f) or c.blocked.has(f.get_instance_id()):
		return false
	if recipient!=0 and recipient!=f.get_instance_id():
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=c.source.slot
	return not c.friend(f)


func _seek(here: Vector3) -> Dictionary:
	var c := owner_cast
	var options := []
	for q: Dictionary in Network.conductors(c,here):
		if q.has("remnant") or (q.has("f") and not _allowed(q.f)):
			continue
		options.append(q)
	return Network.nearest(c,options,here,float(cfg.seek_m))


func _hop(toward: Vector3) -> void:
	var c := owner_cast
	var delta := toward-part.global_position
	var flat := delta.slide(UP)
	if flat.length()<0.08:
		return
	dir = flat.normalized()
	var gap := flat.length()
	var up := float(cfg.up_mps)
	var rate := minf(float(cfg.leap_mps),gap*3.03)
	# Require a landing and a clear short step. No repeated mid-air
	# thrust, and a severed hand cannot jump an unsupported chasm.
	var here := part.global_position
	var bottom: Vector3 = c.ground(here,part.half_ext.length()+0.23)
	if not bottom.is_finite() or part.linear_velocity.y>0.58:
		return
	var dist := minf(gap,rate*minf(0.37,up*2.0/9.81))
	for i in 4:
		var sample := bottom+dir*dist*(i+1)/4.0
		var floor_: Vector3 = c.ground(sample+UP*0.12,0.39)
		if not floor_.is_finite() or absf(floor_.y-bottom.y)>0.24 or not c.sees(here,floor_+UP*0.19):
			return
	if Network.GroundArc.stop(c.court,here,here+dir*dist).is_finite():
		c.note("grounded",here)
		retire()
		return
	var dv := (dir*rate+UP*up-part.linear_velocity).limit_length(float(cfg.leap_mps)+0.44)
	part.apply_central_impulse(dv*part.mass)
	part.apply_torque_impulse(dir.cross(UP)*part.mass*0.034)
	pump = 1.0
	c.note("leap",here)


func _discharge(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var c := owner_cast
	var way := (p.global_position-at).slide(UP).normalized()
	if way.is_zero_approx():
		way = dir
	if c.warded(f,way,p.global_position,"lightning") or Network.GroundArc.stop(c.court,at,p.global_position).is_finite():
		retire()
		return
	var h: HitEvent = c.blow(f,p,p.global_position,way,float(c.budget)*float(cfg.swat_k),"lightning","burn")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.charge_e = Tuning.f("combo.payload_share")
		c.eats(h,float(cfg.pit_m))
		c.pay_off(f,way,1.17,Rib.print_of(),"lightning")
		c.note("discharge",f.get_instance_id())
		if c.spec.subject=="necromancy":
			stun(c,f,float(cfg.flinch_s))
	retire()


static func stun(c: Node,f: Fighter,span: float) -> void:
	if Tuning.i("combo.summon_control_hits")<1 or Knockback.guarded(f) or (f is Creature and (f.boss or f.reactor().guarded())):
		return
	if c.numb.has(f.get_instance_id()):
		return
	span = minf(Tuning.f("rune.control_max_s"),span*float(c.home.room.dazes(f))*Tuning.f("combo.payload_share"))
	if span<=0.04 or not RuneTrap.claim_control(f,span):
		return
	c.numb[f.get_instance_id()] = true
	if f is Creature:
		f.stagger = maxf(f.stagger,span)
	else:
		f.fall(span)
	c.note("limp",f.get_instance_id())


func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age>=float(cfg.life_s) or not c.court.is_ancestor_of(part) or part.get_meta(&"ord_charged_remnant",0)!=get_instance_id():
		retire()
		return
	if part.alive_count<hit_stock*0.63 or not meat(part):
		c.note("crushed")
		retire()
		return
	var at := part.global_position
	pump = maxf(0.0,pump-dt*3.2)
	for f: Fighter in c.others():
		if not _allowed(f) or not Network.Pulse.conductive(c,f) or f.has_meta(&"shiver_ice"):
			continue
		var pt := at
		if at.distance_to(prior)<0.76:
			pt = Geometry3D.get_closest_point_to_segment(f.torso.global_position,prior,at)
		var p: VoxelPart = c.brushes(f,pt,float(cfg.tap_m))
		if p!=null and c.sees(pt,p.global_position):
			_discharge(f,p,pt)
			return
	prior = at
	if age<next_s:
		return
	next_s = age+Tuning.f("combo.galvanism.jerk_s")*(0.66 if brisk else 1.0)
	var q := _seek(at)
	if not q.is_empty():
		_hop(q.at)


func paint(out: Array) -> void:
	if not alive():
		return
	var at := part.global_position
	var s := dir.cross(UP)
	var flex := 0.75 if is_instance_valid(owner_cast.court.hud) and owner_cast.court.hud.reduce_motion else pump
	# Everything is anchored to the actual tumbling part.
	for sign_: float in [-1.0,1.0]:
		var anchor := part.to_global(Vector3(sign_*part.half_ext.x,0.0,0.0))
		var elbow := at+s*(0.21+flex*0.04)*sign_+UP*(0.19-flex*0.06)
		var wrist := elbow+dir*0.14-UP*(0.12-flex*0.13)
		Rib.bone(out,anchor,elbow,0.063,MINT)
		Rib.bone(out,elbow,wrist,0.055)
		Hands.hand(out,wrist,dir,-UP,0.51,0.82-flex*0.45,sign_)
		for i in 6:
			var point := wrist.lerp(anchor,i/5.0)+UP*(0.059 if i%2 else 0.0)
			out.append(VoxelShape.cube(point,0.051,GOLD,0.35))
