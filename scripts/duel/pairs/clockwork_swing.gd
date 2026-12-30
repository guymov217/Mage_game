extends "res://scripts/duel/pairs/amber_window.gd"
## The hinge never follows its victim. Only a moving seat inside a live
## bubble can strike, once per beat. The same seat then falls as rubble.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Quota := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Wake := preload("res://scripts/duel/pairs/shadow_bound.gd")
const OAK := Color("985134")
const GRAIN := Color("e8ae64")
var seats := []
var tried := {}
var taps := {}
var period := 0.0


func start() -> void:
	accent = GRAIN
	paint_edge = OAK
	period = Tuning.f("combo.time_animation.period_s")
	super()


func _chair(item: Dictionary) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.mass = clampf(float(item.kg),0.34,float(cfg.fall_kg))
	b.collision_layer = 0
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.freeze = true
	b.set_meta(&"kind",item.kind)
	b.set_meta(&"ord_woken_prop",self)
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.44,0.54,0.37)
	hull.shape = box
	b.add_child(hull)
	var model := VoxelShape.new()
	b.add_child(model)
	var cubes := []
	var wood := Color("7399ad") if item.kind in ["bronze","iron"] else OAK
	for i in range(-2,3):
		for j in range(-1,2):
			cubes.append(VoxelShape.cube(Vector3(i*0.085,0.0,j*0.101),0.111,GRAIN if j==0 else wood,0.42))
		cubes.append(VoxelShape.cube(Vector3(i*0.082,0.29,0.124),0.093,wood,0.38))
	for sign_: int in [-1,1]:
		for j in range(-3,4):
			cubes.append(VoxelShape.cube(Vector3(sign_*0.165,0.084*j,0.12),0.09,wood if j!=-3 else Art.HONEY,0.52))
			if j<0:
				cubes.append(VoxelShape.cube(Vector3(sign_*0.165,0.084*j,-0.12),0.091,wood if j!=-3 else Art.HONEY,0.52))
		cubes.append(VoxelShape.cube(Vector3(sign_*0.087,0.207,0.109),0.078,Art.HONEY,1.34))
	model.set_cubes(cubes)
	court.add_child(b)
	b.set_physics_process(false)
	return b


func _wind(zone: Dictionary,at: Vector3,axis: Vector3) -> void:
	tried[zone.id] = true
	for row: Dictionary in seats:
		if row.at.distance_to(at)<float(cfg.swing_m)*1.48:
			return
	if not Quota.enough(self):
		note("full")
		return
	var item := Stock.nearest(court,at,false)
	if not Stock.take(item):
		note("bare")
		return
	var d := axis.cross(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim().cross(UP)
	var slot := Wake.Token.new()
	slot.owner_cast = self
	slot.set_meta(&"raised_by",source.get_instance_id())
	court.add_child(slot)
	var b := _chair(item)
	b.global_position = item.at
	var q := {"zone":zone,"at":at,"start":item.at,"born":age+0.15+0.073*seats.size(),"slot":slot,"b":b,
		"side":d,"k":float(item.k),"tick":-1}
	seats.append(q)
	if duel==null:
		home.room.d.projectiles.register_summon(slot)
	cue("hand_out",item.at)
	note("wound",item.id)


func prepare(_f: Fighter,_p: VoxelPart,_h: HitEvent,axis: Vector3,_k: float,q: Dictionary) -> void:
	_wind(q,q.a,axis)


func _drop(q: Dictionary,why: String) -> void:
	if not seats.has(q):
		return
	seats.erase(q)
	var slot: Node = q.slot
	if is_instance_valid(slot) and not slot.is_queued_for_deletion():
		slot.owner_cast = null
		slot.retire()
	if not is_instance_valid(q.b):
		return
	var b: Breakable.Piece = q.b
	if why in ["seized","cleared","broken"] or not b.is_inside_tree():
		b.queue_free()
	else:
		b.remove_meta(&"ord_woken_prop")
		b.freeze = false
		b.collision_layer = Breakable.LAYER_RUBBLE
		b.set_physics_process(true)
		b.linear_velocity = -UP*0.34
		b.angular_velocity = q.side*1.47
		b.add_to_group(&"ammo")
		Debris.count(b)
	note(why,q.at)


func evicted(slot: Node) -> void:
	for q: Dictionary in seats.duplicate():
		if q.slot==slot:
			_drop(q,"evicted")


func _strike_seat(q: Dictionary,d: Vector3) -> void:
	var a: Vector3 = q.b.global_position
	for f: Fighter in others():
		if not _allowed(f) or not occupied(f,q.zone):
			continue
		var id := f.get_instance_id()
		if age<float(taps.get(id,-1.0)):
			continue
		var p := brushes(f,a,float(cfg.brush_m))
		if not _live(p) or not sees(a,p.global_position) or warded(f,d,a,"animation"):
			continue
		var j := budget*Tuning.f("combo.payload_share")*float(q.k)/ceilf(float(cfg.window_s)/period)
		var h := blow(f,p,a,d,j,"animation")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.gouge_m)*0.51)
		pay_off(f,d,float(cfg.swing_mps)*sqrt(float(q.k)),Art.pay(false),"animation")
		taps[id] = age+period*0.91
		note("swats",int(told.get("swats",0))+1)
		note("across",d)


func _swing(q: Dictionary) -> void:
	if not is_instance_valid(q.b) or q.zone not in pockets:
		_drop(q,"fell")
		return
	var b: Breakable.Piece = q.b
	var t := (age-float(q.born))/period
	var tick := floori(t)
	var u := clampf((t-tick-0.26)*2.27,0.0,1.0) if t>=0.0 else 0.0
	var d: Vector3 = q.side*(1.0 if tick%2==0 or t<0.0 else -1.0)
	var theta := lerpf(-1.11,1.11,u)
	var a: Vector3 = q.at+(d*sin(theta)+UP*(1.0-cos(theta)))*float(cfg.swing_m)
	var next_at: Vector3 = q.start.lerp(a,clampf(1.0+(age-float(q.born))/0.15,0.0,1.0))
	if not sees(q.at,a) or not sees(b.global_position,next_at):
		_drop(q,"obstructed")
		return
	b.global_position = next_at
	b.global_basis = Basis(d.cross(UP),theta*0.48)
	if t<0.0:
		return
	if tick!=q.tick:
		q.tick = tick
		cue("rock_knock",a)
		note("ticks",int(told.get("ticks",0))+1)
	if u>0.0 and u<1.0:
		_strike_seat(q,d)


func advance(dt: float) -> void:
	super(dt)
	for zone: Dictionary in pockets:
		if not tried.has(zone.id):
			_wind(zone,zone.a.lerp(zone.b,0.5),flat_aim())
	for q: Dictionary in seats.duplicate():
		_swing(q)


func finish(zone: Dictionary) -> void:
	for q: Dictionary in seats.duplicate():
		if is_same(q.zone,zone):
			_drop(q,"fell")


func felt(school: String,at: Vector3,r: float,power: float,from: Vector3) -> void:
	super(school,at,r,power,from)
	for q: Dictionary in seats.duplicate():
		if school=="chaos" and q.zone not in pockets:
			_drop(q,"fell")
		elif school=="necromancy" and is_instance_valid(q.b) and q.b.global_position.distance_to(at)<=r+0.32 and sees(at,q.b.global_position):
			_drop(q,"seized")


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in seats.duplicate():
		if not is_instance_valid(q.b):
			continue
		var p: Vector3 = q.b.global_position
		var near_: Vector3 = Geometry3D.get_closest_point_to_segment(p,a,b)
		if near_.distance_to(p)<=r+0.27 and sees(near_,p):
			splash(p,UP,10,2.16,0.078,[OAK,GRAIN],0.76)
			_drop(q,"broken")


func clear_objects() -> void:
	for q: Dictionary in seats.duplicate():
		_drop(q,"cleared")


func picture(out: Array,t: float) -> void:
	if spec.form=="wall" and not retired and not sites.is_empty():
		var across := flat_aim().cross(UP)
		# A wooden pendulum and brass weight show the future sweep.
		for i: int in sites.size():
			var pivot: Vector3 = sites[i].at+UP*2.47
			var swing := 0.36*sin(t*4.9+i*0.65)
			var bob := pivot+across*sin(swing)*1.56-UP*cos(swing)*1.56
			Ink.line(out,pivot-across*0.41,pivot+across*0.41,0.125,OAK,0.54)
			Ink.line(out,pivot,bob,0.114,GRAIN,0.66)
			out.append(VoxelShape.cube(pivot,0.189,Art.HONEY,1.02))
			for n in 12:
				var dir := across.rotated(flat_aim(),n*TAU/12.0)
				out.append(VoxelShape.cube(bob+dir*0.207,0.139,GRAIN,0.82))
			out.append(VoxelShape.cube(bob,0.191,Art.HONEY,0.99))
	for q: Dictionary in seats:
		if not is_instance_valid(q.b):
			continue
		var hinge: Vector3 = q.at+UP*float(cfg.swing_m)
		var d: Vector3 = q.side
		var a: Vector3 = q.b.global_position
		Ink.line(out,hinge-d*0.3,hinge+d*0.3,0.083,OAK,0.37)
		for i in 9:
			var radial := UP.rotated(d.cross(UP),t*1.82+TAU*i/9.0)
			Ink.line(out,hinge+radial*0.18,hinge+radial*(0.226 if i%2==0 else 0.279),0.065,Art.HONEY,1.06)
		for j: int in [-1,1]:
			Ink.line(out,hinge+d*j*0.16,a+d*j*0.16,0.042,Art.HONEY,0.96)
