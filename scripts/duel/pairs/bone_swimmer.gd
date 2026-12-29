extends RigidBody3D
## A physical, weightless ribcage. The approach rises to a visible
## overhead waypoint. Low roofs deny a dive. A gust interrupts both
## steering and the reach, leaving the body to tumble under momentum.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const LILAC := Color("d3b4ff")
const GREEN := Color("76dfab")
var pair: Node3D
var single := 0
var tiny := false
var from_bone := Vector3.INF
var station := Vector3.INF
var age := 0.0
var left := 0.0
var hp := 0.0
var face := Vector3.FORWARD
var tumbling := 0.0
var roll := 0.0
var ready_at := 0.0
var aiming := 0
var crawl := 0.0
var dead := false
var shell: SphereShape3D
var wrist := Vector3.INF
var reach := 0.0


func set_up(c: Node3D,stock: Dictionary,centre: Vector3,only: int) -> bool:
	pair = c
	single = only
	tiny = c.spec.form=="burst"
	shell = SphereShape3D.new()
	shell.radius = 0.174 if tiny else 0.293
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shell
	query.collision_mask = MASK | VoxelPart.LAYER_BODY
	from_bone = Rib.Hands.position(stock)
	if not from_bone.is_finite():
		return false
	var near := from_bone+UP*(shell.radius+0.13)
	station = centre
	var start := Vector3.INF
	for dist: float in [0.0,0.31,0.58]:
		var at := near+UP*dist
		query.transform = Transform3D(Basis.IDENTITY,at)
		if c.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty() and c.sees(from_bone,at):
			start = at
			break
	if not start.is_finite() or Rib.Hands.buried(c, start) or not Rib.Hands.spend(stock):
		return false
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shell
	add_child(hitbox)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = MASK
	continuous_cd = true
	gravity_scale = 0.0
	mass = 0.42 if tiny else 1.49
	can_sleep = false
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.25
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 4.16
	left = float(c.cfg.raise_s if c.spec.form=="raise" else c.cfg.swim_s)
	hp = Tuning.f("necromancy.skeleton_J")*Tuning.f("combo.payload_share")*(0.45 if tiny else 1.0)
	set_meta(&"raised_by",c.source.get_instance_id())
	position = c.court.to_local(start)
	c.court.add_child(self)
	face = c.flat_aim()
	apply_central_impulse(UP*mass*1.1)
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(self)
	return true


func clear(a: Vector3,b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a,b,MASK,[get_rid()])
	return a.distance_to(b)<0.015 or get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func retire() -> void:
	if dead:
		return
	dead = true
	collision_mask = 0
	collision_layer = 0
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	queue_free()
	if is_instance_valid(pair):
		pair.swimmers.erase(self)


func buffet(way: Vector3) -> void:
	if dead:
		return
	var dv := float(pair.cfg.gust_mps)*Tuning.f("combo.air_skeleton.push_mult")
	apply_central_impulse(way.normalized()*mass*dv)
	apply_torque_impulse(face*mass*0.13)
	tumbling = 0.51
	aiming = 0
	reach = 0.0
	pair.note("gust",get_instance_id())


func _target() -> Dictionary:
	var best := {}
	var limit := 8.2
	for f: Fighter in pair.others():
		if not f.alive or not pair.eligible(f,single) or pair.clawed.has(f.get_instance_id()):
			continue
		var p: VoxelPart = pair.Brow.brow(f)
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var loc := p.global_position
		if pair.spec.form in ["wall","raise"] and loc.distance_to(station)>3.24:
			continue
		var gap := loc.distance_to(global_position)
		if gap<limit:
			best = {"p":p,"f":f,"at":loc}
			limit = gap
	return best


func _route(goal: Vector3) -> Vector3:
	var here := global_position
	if clear(here,goal):
		return goal
	# Seek the lowest visible bridge over an obstruction. Actual body
	# collision remains active at every step, even after a route opens.
	for h: float in [0.78,1.58,2.48]:
		var over := Vector3(here.x,maxf(goal.y,here.y)+h,here.z)
		var far := Vector3(goal.x,over.y,goal.z)
		if clear(here,over) and clear(over,far) and clear(far,goal):
			return over
	return here


func _toward(goal: Vector3,dt: float) -> void:
	var d := _route(goal)-global_position
	var speed := Tuning.f("combo.air_skeleton.speed")*(0.83+0.17*sin(crawl))
	var wanted := (d*3.61).limit_length(speed)
	var dv := (wanted-linear_velocity).limit_length(13.9*dt)
	apply_central_impulse(dv*mass)
	if d.slide(UP).length()>0.04:
		var dir := d.normalized()
		var turn := face.lerp(dir,minf(1.0,dt*6.1))
		face = turn.normalized() if not turn.is_zero_approx() else dir


func _strike(target: Dictionary,dt: float) -> void:
	var f: Fighter = target.f
	var at: Vector3 = target.at
	var here := global_position
	var gap := at.distance_to(here)
	var axis := here.direction_to(at)
	var limit := float(pair.cfg.dive_m) if not tiny else 0.55
	var room := clear(at,at+UP*float(pair.cfg.ceiling_m))
	if not room or not clear(here,at) or gap>limit or here.y-at.y<0.18:
		var above := at+UP*(limit*0.72)
		_toward(above if room else station,dt)
		aiming = 0
		reach = 0.0
		return
	_toward(here,dt)
	face = axis
	if aiming!=f.get_instance_id():
		aiming = f.get_instance_id()
		ready_at = age+float(pair.cfg.claw_s)
		pair.note("dive",aiming)
	reach = smoothstep(0.0,1.0,1.0-(ready_at-age)/float(pair.cfg.claw_s))
	wrist = here+axis*minf(0.686,gap*0.85)*reach
	if age<ready_at:
		return
	# Confirm the forearm, or the jaw of a small skull, can reach
	# this particular head at the end of the warning.
	var tip := here+axis*0.35 if tiny else wrist+axis*0.185
	var limb: VoxelPart = target.p
	var skin := limb.to_global(limb.to_local(tip).clamp(-limb.half_ext,limb.half_ext))
	if skin.distance_to(tip)<0.171 and clear(here,skin):
		pair.claw(f,limb,skin,axis,tiny)
		retire()
	else:
		aiming = 0
		reach = 0.0


func step(dt: float) -> void:
	if dead:
		return
	age += dt
	left -= dt
	crawl += dt*TAU*float(pair.cfg.stroke_hz)
	if left<=0.0 or hp<=0.0 or not is_instance_valid(pair) or pair.retired or global_position.y< -8.0 or not is_instance_valid(pair.source) or not pair.source.alive or not is_instance_valid(pair.source.torso):
		retire()
		return
	if tumbling>0.0:
		tumbling -= dt
		roll += dt*6.15
		return
	roll = move_toward(roll,0.0,dt*5.47)
	if age<0.24:
		_toward(station,dt)
		return
	if pair.spec.form=="beam" and pair.held>=0.0 and not pair.jet.is_empty():
		station = pair.jet.to+UP*1.09
	if pair.spec.form=="imbue":
		station = pair.source.torso.global_position+UP*1.12
	var target := _target()
	if target.is_empty():
		_toward(station,dt)
		aiming = 0
		reach = 0.0
	else:
		_strike(target,dt)


func paint(out: Array) -> void:
	if dead:
		return
	var calm: bool = pair.quiet
	var chest := global_position
	var scale_k := clampf(age/0.29,0.08,1.0)
	if scale_k<1.0:
		Rib.gather(out,from_bone,chest,scale_k,0.0 if calm else age)
	var across := face.cross(UP if absf(face.y)<0.97 else Vector3.RIGHT).normalized()
	var side := across.rotated(face,0.0 if calm else roll)
	var back := side.cross(face).normalized()
	var stroke := crawl*0.48 if calm else crawl
	if tiny:
		Skull.draw(out,chest,face,0.76*scale_k,0.47,reach,GREEN)
		return
	var pelvis := chest-face*0.392*scale_k+back*0.033*sin(stroke)
	var head := chest+(face*0.32+back*0.089)*scale_k
	Rib.bone(out,pelvis,head,0.082*scale_k,Rib.Hands.JOINT)
	Skull.draw(out,head,face,0.78*scale_k,0.58,reach,LILAC)
	Rib.bone(out,pelvis-side*0.103*scale_k,pelvis+side*0.103*scale_k,0.093*scale_k)
	for sign_: float in [-1.0,1.0]:
		var x := side*sign_
		var beat := sin(stroke)*sign_
		var hips := pelvis+x*0.089*scale_k
		var knee := hips+(-face*0.31+x*0.041+back*0.116*beat)*scale_k
		var heel := knee+(-face*0.293+back*(0.21*beat+0.11))*scale_k
		Rib.bone(out,hips,knee,0.078*scale_k)
		Rib.bone(out,knee,heel,0.069*scale_k,GREEN)
		Rib.bone(out,heel,heel-face*0.154*scale_k,0.079*scale_k)
		for row in 4:
			var rib := chest-face*row*0.073*scale_k
			for j in 7:
				var a := PI*j/6.0
				var at := rib+scale_k*(x*sin(a)*(0.198-0.009*row)+back*(0.146*cos(a)-0.109))
				out.append(VoxelShape.cube(at,0.077*scale_k,GREEN if j==2 else Rib.Hands.IVORY,0.016))
		var shoulder := chest+(x*0.224-face*0.017*beat)*scale_k
		var hand := shoulder+scale_k*(face*(0.17+0.39*beat)+x*0.139+back*(0.23*cos(stroke)*sign_-0.13))
		if sign_>0.0 and aiming!=0:
			hand = hand.lerp(wrist,reach)
		var elbow := shoulder.lerp(hand,0.46)+scale_k*(x*(0.139-0.11*reach)+back*0.076)
		Rib.bone(out,chest,shoulder,0.081*scale_k)
		Rib.bone(out,shoulder,elbow,0.079*scale_k)
		Rib.bone(out,elbow,hand,0.072*scale_k)
		Rib.Hands.hand(out,hand,face,-x,0.53*scale_k,0.31+0.44*reach,sign_)
