extends "res://scripts/duel/pairs/hanging_lens.gd"
## The visible tentacle is a line from a colliding bell to one limb.
## Its single paid sting unloads just that limb, never the whole body.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Brow := preload("res://scripts/duel/pairs/psychic_sight.gd")
const KEY := &"ord_jelly_thread"
const LILAC := Color("e6d8ff")
const AUBURN := Color("ae563a")
const CREAM := Color("ffdb94")
const PLUM := Color("573969")
var bells := []
var tagged := {}
var unborn := []
var wounds := []
var stings := []
var reach := 0.0


class Bell extends CharacterBody3D:
	var owner_cast: Node
	var prey: Fighter
	var size_k := 1.0
	var until := 0.0
	var ready_at := 0.0
	var hit := false
	var joint: VoxelPart
	var hp := 2.0
	var done := false

	func _exit_tree() -> void:
		if not done and is_instance_valid(owner_cast) and not owner_cast.is_queued_for_deletion():
			done = true
			owner_cast.unthread(self)

	func retire() -> void:
		if done:
			return
		done = true
		if is_instance_valid(owner_cast):
			owner_cast.unthread(self)
		collision_layer = 0
		collision_mask = 0
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


func _trial_section(h: HitEvent,f: Fighter) -> VoxelPart:
	var stamp: Dictionary = h.get_meta(&"forge_arrival",{})
	if trial_id<=0 or stamp.get("trial")!=trial_id or stamp.get("target")!=f.get_instance_id() or int(stamp.get("status",0))<=0:
		return null
	var limb := stamp.get("receiver") as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing or not Arrival.other_side(self,f):
		return null
	return limb


func start() -> void:
	reach = Tuning.f("combo.paper_jelly.reach_m")
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	watch = null
	court.solid.contacted.connect(_struck_bell)
	court.hits.landed.connect(_landed)


func release_look() -> Dictionary:
	return {"chunks":[AUBURN,CREAM,PLUM],"sparks":[LILAC,CREAM],"light":LILAC,"n":12}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func burst() -> void:
	for side: float in [0.0,-1.0,1.0]:
		var d := ev.aim_dir.rotated(UP,side*0.29)
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.79)


func _open(q: Dictionary) -> void:
	if spec.form=="rune":
		var a: Vector3 = q.at+UP*0.83
		if sees(q.at+UP*0.16,a):
			_gate(a,a,flat_aim(),float(q.r),"park",q.k)
			note("landed",q.at)
	else:
		super(q)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard:
		_reply = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _alive(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and eligible(f)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,_frozen: bool) -> bool:
	if not _alive(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,at,"levitation"):
		return false
	var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*k),"levitation")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*k),0.57,1.0))
	var axis := d.slide(UP).normalized()
	var speed := float(cfg.push_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,axis if not axis.is_zero_approx() else flat_aim(),speed,Prism.pay(),"levitation")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_flash(at,d,1.0)
	if tagged.is_empty() or spec.form in ["wall","nova","burst"]:
		var id := f.get_instance_id()
		tagged[id] = true
		unborn.append({"f":f,"at":at-d*0.23,"end":age+float(cfg.wait_s)})
	return true


func _hatch(q: Dictionary) -> void:
	if not _alive(q.f) or age>=float(q.end):
		unborn.erase(q)
		return
	if not Slots.enough(self):
		note("full")
		return
	unborn.erase(q)
	var f: Fighter = q.f
	var brow := Brow.brow(f)
	if not is_instance_valid(brow):
		return
	var k := 1.29 if spec.form=="raise" else (0.76 if spec.form in ["burst","nova"] else 1.0)
	var shell := SphereShape3D.new()
	shell.radius = 0.184*k
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shell
	query.collision_mask = MASK|VoxelPart.LAYER_BODY
	var at := Vector3.INF
	var side := flat_aim().cross(UP)
	for delta: Vector3 in [-flat_aim()*0.58,side*0.61,-side*0.61,UP*0.41]:
		var place := brow.global_position+delta+UP*0.225
		if not sees(q.at,place):
			continue
		query.transform = Transform3D(Basis.IDENTITY,place)
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			at = place
			break
	if not at.is_finite():
		note("no_room")
		return
	var bell := Bell.new()
	var hull := CollisionShape3D.new()
	hull.shape = shell
	bell.add_child(hull)
	bell.owner_cast = self
	bell.collision_layer = VoxelPart.LAYER_WORLD
	bell.collision_mask = MASK
	bell.prey = f
	bell.hp = float(cfg.hp)*k
	bell.size_k = k
	bell.until = age+Tuning.f("levitation.hang_s")*k
	bell.ready_at = age+float(cfg.tell_s)
	bell.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(bell)
	bell.global_position = at
	if duel==null:
		home.room.d.projectiles.register_summon(bell)
	bells.append(bell)
	cue("rune_carve",at)
	note("bell",bell.get_instance_id())


func _struck_bell(p: SolidPieces.Piece,h: Dictionary) -> void:
	var bell := h.get("collider") as Bell
	if retired or not h.get("first",false) or p.caster==source or p.ward_hit or bell==null or bell not in bells:
		return
	bell.hp -= p.mass_kg*float(h.get("speed",0.0))
	if p.school in ["blades","gravity","psychic"] or p.kind=="cut" or bell.hp<=0.0:
		bell.retire()
		note("swatted")


func _thread_clear(bell: Bell,point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(bell.global_position,point,MASK,[bell.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _limb(bell: Bell) -> VoxelPart:
	var f := bell.prey
	if f is Creature:
		return brushes(f,bell.global_position,reach*bell.size_k)
	var hand := "L" if f.weapons.get("R")==null and f.weapons.get("L")!=null else "R"
	var list := ["forearm"+hand,"forearmL","forearmR","shinL","shinR"]
	if spec.form in ["nova","rune"]:
		list = ["shinL","shinR","forearm"+hand,"forearmL","forearmR"]
	for key: String in list:
		var p: VoxelPart = f.by_name.get(key)
		if is_instance_valid(p) and p.fighter==f and not p.severed and not p.missing and not p.freeze and _thread_clear(bell,p.global_position):
			if bell.global_position.distance_to(p.global_position)<=reach*bell.size_k:
				return p
	return null


func _sting(bell: Bell) -> void:
	var f := bell.prey
	var p := _limb(bell)
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var a := bell.global_position
	var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
	if a.distance_to(at)>reach*bell.size_k or not _thread_clear(bell,at):
		return
	var d := a.direction_to(at)
	if warded(f,d,at,"beasts"):
		bell.retire()
		return
	var k := Tuning.f("combo.payload_share")*bell.size_k
	var h := blow(f,p,at,d,budget*k*float(cfg.sting_k),"levitation","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(k*clampf(spec.power,0.57,1.35)))
	bell.hit = true
	bell.joint = p
	if f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
		Arrival.ticket(self,h,f,p)
	wounds.append({"f":f,"p":p,"h":h,"bell":bell,"end":age+0.27,"paid":false})
	cue("vine_snap",at)
	note("sting",p)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for q: Dictionary in wounds:
		if q.h==h and p==q.p and q.f==f:
			q.paid = float(res.get("dmg",0.0))>0.0 and not res.get("blocked",false) and not res.get("clot",false) and not res.get("cocoon",false)


func _resolve() -> void:
	for q: Dictionary in wounds.duplicate():
		if not is_instance_valid(q.bell) or q.bell.done or q.bell not in bells or not _alive(q.f) or not is_instance_valid(q.p) or q.p.severed or q.p.missing or q.p.fighter!=q.f or age>=float(q.end):
			wounds.erase(q)
			continue
		if q.f is Creature:
			var limb := _trial_section(q.h,q.f)
			if limb==null:
				continue
			q.p = limb
			q.bell.joint = limb
			q.paid = true
		if not q.paid:
			continue
		wounds.erase(q)
		var f: Fighter = q.f
		if f.has_meta(KEY) or Tuning.i("combo.summon_control_hits")<1:
			continue
		var span := control(f,Tuning.f("combo.paper_jelly.float_s"))
		if span<=0.0:
			continue
		q.end = age+span
		q.born = age
		q.bell.until = q.end
		q.boot = String(q.p.part_name).begins_with("shin")
		f.set_meta(KEY,weakref(self))
		stings.append(q)
		note("floated",q.p)


func _valid(q: Dictionary) -> bool:
	return age<float(q.end) and _alive(q.f) and is_instance_valid(q.p) and not q.p.severed and not q.p.missing and q.p.fighter==q.f and not q.p.freeze \
		and is_instance_valid(q.bell) and not q.bell.done and q.f.has_meta(KEY) and q.f.get_meta(KEY).get_ref()==self


func unsteady(f: Fighter) -> bool:
	for q: Dictionary in stings:
		if q.f==f and q.boot and _valid(q):
			return true
	return false


func tilt(f: Fighter,axis: Vector3,hand: String) -> Vector3:
	for q: Dictionary in stings:
		if not _valid(q) or q.f!=f or q.boot or (not hand.is_empty() and q.p.part_name!="forearm"+hand):
			continue
		var right := axis.cross(UP).normalized()
		if right.is_zero_approx():
			return axis
		var room := maxf(0.0,acos(clampf(axis.normalized().dot(UP),-1.0,1.0))-0.01)
		var angle := deg_to_rad(Tuning.f("combo.paper_jelly.aim_drift_deg"))*(age-float(q.born))
		return axis.rotated(right,minf(room,angle))
	return axis


func unthread(bell: Bell) -> void:
	bells.erase(bell)
	for wound: Dictionary in wounds.duplicate():
		if wound.bell==bell:
			wounds.erase(wound)
	for q: Dictionary in stings.duplicate():
		if q.bell!=bell:
			continue
		stings.erase(q)
		if is_instance_valid(q.f) and q.f.has_meta(KEY) and q.f.get_meta(KEY).get_ref()==self:
			q.f.remove_meta(KEY)
		note("let_go")


func _follow(bell: Bell,dt: float) -> void:
	var f := bell.prey
	if age>=bell.until or not _alive(f):
		bell.retire()
		return
	var brow := Brow.brow(f)
	if not is_instance_valid(brow):
		bell.retire()
		return
	var sway := 0.0 if quiet else sin(age*6.4)*0.056
	var target := brow.global_position-flat_aim()*0.43+UP*(0.153+sway)
	if spec.form=="beam" and not jet.is_empty():
		target = target.lerp(jet.to,0.39)
	bell.move_and_collide((target-bell.global_position).limit_length(dt*Tuning.f("combo.paper_jelly.follow_speed")))
	if not bell.hit and age>=bell.ready_at:
		_sting(bell)
		return
	if bell.hit and (not is_instance_valid(bell.joint) or bell.joint.missing or bell.joint.severed or bell.joint.fighter!=f or not _thread_clear(bell,bell.joint.global_position) or bell.global_position.distance_to(bell.joint.global_position)>reach*bell.size_k+0.09):
		bell.retire()
		note("snapped")


func upkeep(dt: float) -> void:
	super(dt)
	for q: Dictionary in unborn.duplicate():
		_hatch(q)
	for bell: Bell in bells.duplicate():
		if is_instance_valid(bell):
			_follow(bell,dt)
	_resolve()
	for q: Dictionary in stings.duplicate():
		if not _valid(q):
			if is_instance_valid(q.bell):
				q.bell.retire()
			else:
				stings.erase(q)
			continue
		var p: VoxelPart = q.p
		var f: Fighter = q.f
		var lift := f.gravity*p.gravity_scale*dt+maxf(0.0,float(cfg.rise_mps)-p.linear_velocity.y)*minf(1.0,dt*8.1)
		p.apply_central_impulse(UP*p.mass*lift)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for bell: Bell in bells.duplicate():
		var at := bell.global_position
		var toe := bell.joint.global_position if is_instance_valid(bell.joint) else at-UP*0.48
		var gap := Geometry3D.get_closest_point_to_segment(a,at,toe).distance_to(a)
		if a.distance_squared_to(b)>0.000001:
			var points := Geometry3D.get_closest_points_between_segments(a,b,at,toe)
			gap = points[0].distance_to(points[1])
		if gap<=r+0.11:
			bell.retire()
			note("snipped")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		super(school,at,r,energy,from)
	if school not in ["gravity","psychic","blades"]:
		return
	for bell: Bell in bells.duplicate():
		var b := bell.global_position
		var tip := bell.joint.global_position if is_instance_valid(bell.joint) else b-UP*0.41
		if Geometry3D.get_closest_point_to_segment(at,b,tip).distance_to(at)<=r+0.17:
			bell.retire()
			note("snipped" if school=="blades" else "scared")


func extra() -> bool:
	return super() or not bells.is_empty() or not unborn.is_empty() or not wounds.is_empty()


func stop_all() -> void:
	for bell: Bell in bells.duplicate():
		if is_instance_valid(bell):
			bell.retire()
	unborn.clear()
	wounds.clear()
	super()


func _bell(out: Array,at: Vector3,k: float,t: float) -> void:
	var pulse := 1.0+0.103*sin(t*8.29)
	for i in 12:
		var d := Vector3.RIGHT.rotated(UP,i*TAU/12.0)
		var rim := at+d*0.299*k*pulse
		var crown := at+(d*0.156+UP*0.161)*k
		Ink.line(out,at+UP*0.193*k,crown,0.084*k,AUBURN)
		Ink.line(out,crown,rim,0.077*k,CREAM if i%2 else AUBURN)
		out.append(VoxelShape.cube(rim,0.086*k,LILAC,1.23))
		if i%3==0:
			var mid := rim+(-UP*0.26+d*sin(t*5.7+i)*0.077)*k
			Ink.line(out,rim,mid,0.038*k,PLUM)
			Ink.line(out,mid,mid-(UP*0.29+d*0.12)*k,0.035*k,LILAC,0.97)
	out.append(VoxelShape.cube(at,0.22*k,LILAC,1.12))


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if held>=0.0 and not jet.is_empty():
		# Short tendrils ripple beneath the feed to the live contact.
		var span: Vector3 = jet.to-jet.from
		for j: int in 8:
			var knot: Vector3 = jet.from+span*(j/8.0)
			Ink.line(out,knot,knot+span/8.0,0.093,LILAC,1.16)
			var fringe: Vector3 = knot+span*(0.5/8.0)
			Ink.line(out,fringe,fringe-UP*(0.146+0.044*sin(t*7.0-j)),0.05,CREAM,1.07)
	for gate: Dictionary in gates:
		var a: Vector3 = gate.at
		for i in 3:
			var x := flat_aim().rotated(UP,PI*i/3.0)
			for j in 15:
				var theta := j*TAU/15.0
				out.append(VoxelShape.cube(a+(x*cos(theta)+UP*sin(theta))*0.246,0.093,LILAC,0.84))
		out.append(VoxelShape.cube(a,0.191,AUBURN,0.0))
	if coat>0.0:
		for key: String in ["forearmL","forearmR"]:
			var arm: VoxelPart = source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed and not arm.missing:
				_bell(out,arm.global_position,0.41,t)
	for q: Dictionary in marks+([] if trap.is_empty() else [trap]):
		_bell(out,q.at+UP*0.26,0.54,t)
	for bell: Bell in bells:
		if is_instance_valid(bell):
			var at := bell.global_position
			_bell(out,at,bell.size_k,t)
			if bell.hit and is_instance_valid(bell.joint):
				var b := bell.joint.global_position
				Ink.line(out,at,b,0.046,LILAC,1.19)
				for i in 5:
					var d := Vector3.RIGHT.rotated(UP,t*3.17+i*TAU/5.0)
					out.append(VoxelShape.cube(b+d*0.121+UP*0.093*sin(t*4.6+i),0.069,CREAM,1.12))


func glows() -> Array:
	if quiet or bells.is_empty():
		return []
	return [{"at":bells[0].global_position,"c":LILAC,"e":0.71,"r":1.39}]
