extends "res://scripts/duel/pairs/chord_hand.gd"
## One held shoot takes a single part. The wood grows on that part,
## and only its own accumulated mass is returned when the bond breaks.
const Timber := preload("res://scripts/duel/pairs/grove_wood.gd")
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
var stand: Timber
var shoots := []
var planted := 0


func start() -> void:
	stand = Timber.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.LEAVES,"sparks":[Hand.LILAC,Leaf.LEAVES[3]],"light":Hand.HOT,"n":15}


func _seed(d: Vector3,k: float) -> void:
	var p := throw_body("telekinesis",budget*k,_contact.bind(k),_palm,ev.tip,d,float(cfg.flight_mps))
	if p!=null:
		p.can_sever = false
		p.g = 0.0
		p.hits = 1


func bolt() -> void:
	_seed(ev.aim_dir,1.0)
	cue("hand_out",ev.tip)


func burst() -> void:
	for i in range(-1,2):
		_seed(ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))*0.39),0.46)
	cue("hand_out",ev.tip)


func nova() -> void:
	var a := feet_point()+UP*1.08
	for q: Array in near(a,minf(float(cfg.ring_m),Tuning.f("telekinesis.reach"))):
		offer(q[0],a,q[2].global_position,0.79)


func raise() -> void:
	var d := flat_aim()
	var a := ground(feet_point()+d*1.43+UP*0.4)
	if a.is_finite() and sees(ev.tip,a+UP*0.35):
		stand.seed(a,1.0)
		cue("orb_seat",a)


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif is_instance_valid(hit.get("fighter")):
		offer(hit.fighter,ev.tip,hit.at,k)


func limb(f: Fighter,point: Vector3,low: bool) -> VoxelPart:
	if f is Creature or low:
		return super(f,point,low)
	if spec.form=="imbue":
		for side: String in ["R","L"]:
			var arm: VoxelPart = f.arm[side].fore
			if is_instance_valid(arm) and not arm.missing and not arm.severed:
				return arm
	return f.torso


func _cell(p: VoxelPart,local: Vector3) -> Dictionary:
	if p.fighter is Creature:
		return {}
	var cloth := ClothLayer.surface(p)
	if cloth==null or not cloth.live():
		return {}
	var best := INF
	var index := -1
	for i: int in cloth.n:
		if not cloth.is_cloth(i) or cloth.opened(i) or cloth.has(i,ClothSurface.BURN):
			continue
		var gap := cloth.lay.pos[i].distance_squared_to(local)
		if gap<best:
			best = gap
			index = i
	return {"cloth":cloth,"i":index} if index>=0 else {}


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var count := 0
	for other: Dictionary in shoots:
		if other.f==f:
			count += 1
	if count>=int(cfg.span_n):
		return
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	var slot := [0.0,-0.82,0.82]
	var at := p.global_position+UP*p.half_ext.y*0.55+flat_aim().cross(UP)*p.half_ext.x*float(slot[count])
	# The first shoot must seat itself before the two lighter shoots.
	# Three held contacts still spend 0.87 of the scaled budget.
	var fraction := 0.65
	if spec.form=="beam":
		fraction = 0.20 if struck.has(f.get_instance_id()) else 0.47
	var h := blow(f,p,at,d,maxf(Tuning.f("combo.min_body_impact"),budget*fraction*k),"telekinesis","blunt")
	if h==null:
		return
	eats(h,float(cfg.bruise_m)*k)
	h.set_meta(&"bone_safe",true)
	var who := f.get_instance_id()
	if not told.has("pressure") or spec.form not in ["beam","burst"]:
		# Only the first shoot drives the wizard. Creatures retain
		# their own contact response and heavier body rules.
		var recoil := 1.12 if spec.form=="beam" and not f is Creature else 0.0
		pay_off(f,d,recoil,Hand.print_of(),"nature")
	note("pressure",who)
	note("shoulder",p)
	if spec.form=="imbue":
		note("returned",who)
	# Bind to the back of the garment, away from the incoming wound.
	var local := p.to_local(at+d*0.45).clamp(-p.half_ext,p.half_ext)
	var bond := _cell(p,local)
	if bond.is_empty() and not f is Creature:
		note("threadbare",who)
		return
	if not bond.is_empty():
		local = bond.cloth.lay.pos[bond.i]
	var base := p.to_global(local)
	var wood := CylinderShape3D.new()
	wood.height = 0.17
	wood.radius = 0.046
	var b := Breakable.make(self,"","wood",to_local(base),0.0,wood,UP*wood.height*0.5,[],{},false,float(cfg.wood_hp_k))
	b.pid = 90000000+posmod(cast_id,1000000)*64+planted
	b.has_chunk_model = false
	for part: VoxelPart in f.parts:
		if is_instance_valid(part):
			b.add_collision_exception_with(part)
	planted += 1
	var q := {"f":f,"p":p,"base":base,"top":base+UP*wood.height,"body":b,"born":age,"bond":bond,
		"local":local,"origin":f.torso.global_position,"since":age,"mass":0.0,"u":0.0,"root":Vector3.INF,
		"until":0.0,"arm":spec.form=="rune","end":age+float(cfg.plant_s),"weight":maxf(0.2,float(cfg.weight_kg)*k*Tuning.f("combo.payload_share")*minf(spec.power,1.42))}
	shoots.append(q)
	note("grafted",b.pid)
	cue("hand_close",base)


func _fell(q: Dictionary,why: String) -> void:
	if not shoots.has(q):
		return
	shoots.erase(q)
	if is_instance_valid(q.p) and float(q.mass)>0.0:
		q.p.mass = maxf(0.01,float(q.p.mass)-float(q.mass))
	q.mass = 0.0
	if is_instance_valid(q.body):
		var b: Breakable = q.body
		var m := Matter.current
		if is_instance_valid(m) and m.props.has(b.pid):
			if m.surface.fires.has(b.pid):
				m.surface._out(b.pid)
			m.props.erase(b.pid)
		if not b.broken and b.is_inside_tree():
			b.away()
	if why!="withered" and is_inside_tree():
		cue("root_snap",q.base)
		splash(q.base,UP,9,1.64,0.087,Leaf.FIRE if why=="burnt" else Leaf.LEAVES)
	note(why,q.base)


func _fire(q: Dictionary) -> void:
	if is_instance_valid(q.f) and not q.f is Creature and is_instance_valid(q.p):
		ClothLayer.ignite(q.f,q.p,q.base,0.79)
	_fell(q,"burnt")


func _attached(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
		return false
	if not is_instance_valid(q.body) or q.body.broken or not home.can_hit(q.f):
		return false
	if q.bond.is_empty():
		return q.f is Creature
	var s: ClothSurface = q.bond.cloth
	return s.live() and ClothLayer.surface(q.p,false)==s and not s.opened(q.bond.i)


func _roots(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	var at := f.torso.global_position
	var shift: Vector3 = (at-q.origin).slide(UP)
	if q.root.is_finite():
		if age>=float(q.until) or shift.length()>0.65 or f.in_air() or DuelDodge.passing(f):
			_fell(q,"released")
		elif f is Creature:
			f.stagger = maxf(f.stagger,dt*2.0)
		else:
			f.slow(dt*2.0,0.0)
		return
	if controlled.has(id):
		return
	if f.in_air() or shift.length()>Tuning.f("combo.graft.still_m"):
		q.origin = at
		q.since = age
		return
	var wait := Tuning.f("combo.graft.root_s")*(0.16 if q.arm else 1.0)
	if age-float(q.since)<wait:
		return
	var foot := ground(at)
	if not foot.is_finite() or not sees(at,foot+UP*0.094) or Knockback.guarded(f):
		return
	controlled[id] = true
	var span := float(cfg.hold_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.0 and not RuneTrap._roots.has(id) and RuneTrap.claim_control(f,span):
		q.root = foot
		q.until = minf(q.end,age+span)
		note("rooted",id)
		cue("orb_seat",foot)


func _grow(q: Dictionary,dt: float) -> void:
	if age>=float(q.end) or not _attached(q):
		_fell(q,"withered")
		return
	if (not q.bond.is_empty() and q.bond.cloth.has(q.bond.i,ClothSurface.BURN)) or (is_instance_valid(Matter.current) and Matter.current.prop_state(q.body).burning):
		_fire(q)
		return
	var p: VoxelPart = q.p
	var b: Breakable = q.body
	var wood := b.whole_shape.shape as CylinderShape3D
	var u := smoothstep(0.0,Tuning.f("combo.graft.grow_s"),age-float(q.born))
	q.u = u
	q.base = p.to_global(q.local)
	b.global_position = q.base
	wood.height = lerpf(0.17,float(cfg.stem_m),u)
	wood.radius = lerpf(0.046,float(cfg.stem_r),u)
	b.whole_shape.position = UP*wood.height*0.5
	q.top = q.base+UP*wood.height
	var load_ := float(q.weight)*(0.2+0.8*u)
	p.mass += load_-float(q.mass)
	q.mass = load_
	if not p.freeze and not q.f is Creature:
		p.angular_velocity.y *= maxf(0.0,1.0-u*dt*1.14)
		var v := p.linear_velocity.slide(UP)
		if v.length_squared()>0.34:
			var edge: Vector3 = q.base+UP*wood.height*0.67
			var query := PhysicsRayQueryParameters3D.create(edge,edge+v.normalized()*(wood.radius+0.13),VoxelPart.LAYER_WORLD,[b.get_rid()])
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				p.apply_central_impulse(-v*p.mass*minf(1.0,8.0*dt))
				note("snag",p)
	_roots(q,dt)


func advance(dt: float) -> void:
	if not stand.trees.is_empty():
		stand.step(dt)
	for q: Dictionary in shoots.duplicate():
		_grow(q,dt)


func moving() -> bool:
	return not shoots.is_empty() or (stand!=null and not stand.trees.is_empty())


func release_all() -> void:
	for q: Dictionary in shoots.duplicate():
		_fell(q,"withered")
	if stand!=null:
		if is_inside_tree() and not is_queued_for_deletion():
			stand.clear()
		else:
			stand.dispose()


func flame(at: Vector3,r: float) -> void:
	stand.fire(at,r)
	for q: Dictionary in shoots.duplicate():
		if Geometry3D.get_closest_point_to_segment(at,q.base,q.top).distance_to(at)<r+float(cfg.stem_r):
			_fire(q)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	stand.cut(a,b,r)
	for q: Dictionary in shoots.duplicate():
		var line := Geometry3D.get_closest_points_between_segments(a,b,q.base,q.top)
		if line[0].distance_to(line[1])<=r+float(cfg.stem_r):
			_fell(q,"felled")


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
			p.state = SolidPieces.GONE
			note("broken",at)


func _palm(t: float,_speed: float) -> Array:
	var out := []
	Hand.palm(out,Vector3.ZERO,Vector3.FORWARD,0.39,0.79)
	_sprout(out,Vector3.ZERO,0.24,0.82,t)
	return out


func _sprout(out: Array,base: Vector3,height: float,u: float,t: float) -> void:
	var top := base+UP*height
	Ink.line(out,base,top,0.064+0.054*u,Leaf.BARK[2])
	for i in 5:
		var d := Vector3.RIGHT.rotated(UP,i*2.37)
		var a := base.lerp(top,0.31+0.12*i)
		var fork := a+d*(0.081+u*0.18)+UP*(0.084+0.047*u)
		Ink.line(out,a,fork,0.041+0.025*u,Leaf.BARK[1])
		for side: float in [-1.0,1.0]:
			var edge := fork+d.cross(UP)*side*0.068+UP*(0.021 if quiet else sin(5.3*t+i)*0.036)
			Ink.line(out,edge,fork+d*(0.094+0.08*u)+UP*0.084,0.05+0.04*u,Leaf.LEAVES[i%4],0.42)


func paint(out: Array) -> void:
	super(out)
	if retired:
		return
	for tree: Dictionary in stand.trees:
		Leaf._willow(tree,out)
	for foot: Vector3 in posts:
		_sprout(out,foot+UP*0.56,0.69,0.83,age)
	if not trap.is_empty():
		_sprout(out,trap.at,0.32,0.47,age)
	for q: Dictionary in shoots:
		_sprout(out,q.base,q.base.distance_to(q.top),q.u,age)
		if age-float(q.born)<0.29:
			Hand.palm(out,q.base+UP*0.19,flat_aim(),0.41,0.77)
		var u := 1.0 if q.root.is_finite() else smoothstep(0.0,Tuning.f("combo.graft.root_s"),age-float(q.since))
		var ground_at: Vector3 = q.root if q.root.is_finite() else q.origin
		if not q.root.is_finite() and is_instance_valid(q.f):
			ground_at.y = q.f.ground_level
		for j in 3:
			var d := flat_aim().rotated(UP,TAU*j/3.0)
			var elbow: Vector3 = q.base.lerp(ground_at,0.51*u)+d*0.156
			Ink.line(out,q.base,elbow,0.046,Leaf.LEAVES[1])
			Ink.line(out,elbow,q.base.lerp(ground_at,u)+d*0.26,0.042,Leaf.BARK[2])
