extends "res://scripts/duel/pairs/cast_lens.gd"
## The first physical touch takes a chip. Pressure accumulates along a
## moving surface with one bounded drive per body per step, never a blast.
var skins := []
var displaced := {}
var drift := {}
var started_lane := false
# Absent for a direct Bolt. A swept contact is false until confirmed,
# then true for that receiver only. A rejected reservation stays false.
var pressed := {}


func _sphere(a: Vector3, b: Vector3, r: float, k: float, single := 0, sleeve := false, contact: VoxelPart = null, local_hit := Vector3.ZERO) -> void:
	if not a.is_finite() or not b.is_finite() or skins.size()>=int(cfg.damage_n):
		return
	var span := Tuning.f("combo.inflate.grow_s")
	var q := {"a":a,"b":b,"born":age,"end":age+span,"r":r,"k":k,"single":single,"coat":sleeve,
		"reach":r*(1.0 if reverse else 0.16),"due":age,"stones":[]}
	if contact!=null:
		q.contact = contact
		q.local_hit = local_hit
	skins.append(q)
	cue("charge_hum_rise",a)
	note("sphere",a)


func burst() -> void:
	var at := source.torso.global_position
	_sphere(at,at,float(cfg.burst_m),0.78)


func nova() -> void:
	var at := feet_point()+UP*0.52
	_sphere(at,at,float(cfg.nova_m),0.81)


func imbue() -> void:
	super()
	var at := source.torso.global_position
	_sphere(at,at,float(cfg.coat_m),0.44,0,true)


func _lane(dt: float) -> void:
	super(dt)
	if not started_lane and not jet.is_empty():
		started_lane = true
		_sphere(jet.from,jet.to,float(cfg.rim_m)*1.32,0.67)


func rider(f: Fighter, p: VoxelPart, face: Vector3, d: Vector3, k: float) -> void:
	var id := f.get_instance_id()
	var direct := not pressed.has(id)
	pressed[id] = true
	if direct and spec.form=="bolt":
		# The paid surface is already touching the struck limb. Start the
		# bubble there instead of waiting for it to reach the torso.
		var local_hit := p.to_local(face).clamp(-p.half_ext,p.half_ext)
		var hit := p.to_global(local_hit)
		var radius := float(cfg.rim_m)*k
		var at := hit-d*(0.44 if reverse else radius*0.15)
		if not sees(hit,at):
			at=hit
		_sphere(at,at,radius,load_k(k),0,false,p,local_hit)


func on_surface(hit: Dictionary, k: float) -> void:
	if spec.form=="bolt":
		var at: Vector3 = hit.at+hit.normal*0.09
		_sphere(at,at,float(cfg.rim_m)*k,load_k(k))


func _open(q: Dictionary) -> void:
	var floor_at: Vector3 = q.at
	var at := floor_at+UP*(0.21 if spec.form=="rune" else 0.74)
	var top := at
	if spec.form=="raise":
		top = at+UP*1.73
		if not sees(at,top):
			top=at
	_sphere(at,top,float(q.r),float(q.k),int(q.single))


func _closest(q: Dictionary, point: Vector3) -> Vector3:
	return q.a if q.a.is_equal_approx(q.b) else Geometry3D.get_closest_point_to_segment(point,q.a,q.b)


func _point_of(f: Fighter, q: Dictionary) -> Vector3:
	var point := f.torso.global_position
	if f is Creature:
		var p := brushes(f,_closest(q,point),float(q.r)+0.62)
		if p!=null:
			return p.to_global(p.to_local(q.a).clamp(-p.half_ext,p.half_ext))
	return point


func _push(q: Dictionary, f: Fighter, dt: float, moved: Dictionary) -> void:
	if not eligible(f,q.single) or f.untouchable or not mobile(f) or (not f is Creature and f.in_air()):
		return
	var id := f.get_instance_id()
	if moved.has(id):
		return
	var at := _point_of(f,q)
	var margin := 0.33
	if is_instance_valid(q.get("contact")):
		var part := q.contact as VoxelPart
		if part.fighter==f and not part.missing and not part.severed:
			var touch := part.to_global(q.local_hit)
			if touch.distance_to(q.a)<=float(q.reach):
				at = touch
				margin = 0.0
	var centre := _closest(q,at)
	var dist := at.distance_to(centre)
	if dist>float(q.reach)+margin or not sees(centre,at):
		return
	var d := (at-centre).slide(UP).normalized()
	if d.is_zero_approx():
		d=flat_aim()
	if q.coat and f.torso.linear_velocity.dot(d)>-0.19:
		return
	if not q.coat and not struck.has(id):
		var p := brushes(f,at,0.71) if f is Creature else f.torso
		pressed[id] = false
		level = clampf(float(q.reach)/float(cfg.rim_m),Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
		var ok := _impact(f,p,at,d,float(q.k)*0.72,false)
		if not ok:
			return
	elif q.coat and DuelWard.covers(f,d):
		return
	# An Imbue can deflect a rush without drawing blood. A damaging
	# surface can only move someone whose own blow actually landed.
	if not q.coat and not pressed.get(id,false):
		return
	moved[id] = true
	if reverse:
		d = -d
	if not sees(at,at+d*0.51) or (not f is Creature and not thing_ahead(f,d,0.38).is_empty()):
		note("braced",id)
		return
	var allowance := float(cfg.shove_max_m)*(0.39 if reverse else 1.0)
	var room := allowance-float(displaced.get(id,0.0))
	if room<=0.0:
		return
	var power := clampf(spec.power*Tuning.f("combo.payload_share")*Tuning.f("spell.arcane_payload_power"),0.0,1.0)
	var speed := minf(float(cfg.rate_mps)*power*(0.45 if reverse else 1.0),room/maxf(dt,0.001))
	var current := f.torso.linear_velocity.slide(UP)
	var toward := current.dot(d)
	if toward>=speed or speed<=0.0:
		return
	var desired := current+d*(speed-toward)
	if carry(f,desired,float(cfg.dv_mps2)*power,dt):
		displaced[id] = float(displaced.get(id,0.0))+speed*dt
		if not told.has("drawn_in" if reverse else "eased"):
			note("drawn_in" if reverse else "eased",id)


func _prop(q: Dictionary, dt: float, moved: Dictionary) -> void:
	if age>=float(q.due):
		q.due = age+0.128
		q.stones = []
		for node: Variant in Breakable.pieces:
			if not is_instance_valid(node) or not node is Breakable.Piece or not Loose.available(self,node) or node.has_meta(&"cover"):
				continue
			if node.global_position.distance_to(_closest(q,node.global_position))<=float(q.r)+0.25:
				q.stones.append(node)
				if q.stones.size()>=int(cfg.loose_n):
					break
	for node: Variant in q.stones:
		if not is_instance_valid(node) or not Loose.available(self,node) or node not in Breakable.pieces:
			continue
		var p := node as Breakable.Piece
		var id := p.get_instance_id()
		if moved.has(id) or float(drift.get(id,0.0))>=float(cfg.shove_max_m):
			continue
		var a := _closest(q,p.global_position)
		var vec := p.global_position-a
		if vec.length()>float(q.reach)+0.14:
			continue
		var d := vec.slide(UP).normalized()
		if reverse:
			d = -d
		if d.is_zero_approx():
			continue
		var ray := PhysicsRayQueryParameters3D.create(a,p.global_position+d*0.11,MASK)
		ray.exclude = [p.get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		if p.freeze:
			if not Debris.room():
				continue
			p.freeze=false
			p.age=0.0
			p.still=0.0
			p.set_physics_process(true)
			if is_instance_valid(Debris.current) and p not in Debris.current.live:
				Debris.current.live.append(p)
		var used := float(drift.get(id,0.0))
		var room := float(cfg.shove_max_m)-used
		var cap := minf(float(cfg.rate_mps)*(0.48 if reverse else 1.0),room/maxf(dt,0.001))
		var kick := clampf(cap-p.linear_velocity.dot(d),0.0,float(cfg.dv_mps2)*dt)
		if kick<=0.0:
			continue
		# The gentle lateral drive alone loses to static friction. Let the
		# bubble bear part of a supported stone's weight during a push.
		# Never cancel gravity, alter the material or lift a flying stone.
		var support := 0.0
		var floor_ray := PhysicsRayQueryParameters3D.create(p.global_position,p.global_position-UP*0.24,MASK)
		floor_ray.exclude = [p.get_rid()]
		var under := get_world_3d().direct_space_state.intersect_ray(floor_ray)
		if not under.is_empty() and under.normal.dot(UP)>0.65:
			var g := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
			support = g*maxf(0.0,p.gravity_scale)*dt*0.78
		p.sleeping=false
		p.apply_central_impulse((d*kick+UP*support)*p.mass)
		drift[id] = minf(float(cfg.shove_max_m),used+cap*dt)
		moved[id] = true
		if not told.has("debris"):
			note("debris",id)


func upkeep(dt: float) -> void:
	var moved := {}
	for q: Dictionary in skins.duplicate():
		if age>=float(q.end) or (q.coat and coat<=0.0):
			skins.erase(q)
			flare(q.a,0.91)
			note("pop")
			continue
		if q.coat:
			q.a = source.torso.global_position
			q.b = q.a
		var u := clampf((age-float(q.born))/Tuning.f("combo.inflate.grow_s"),0.0,1.0)
		q.reach = float(q.r)*lerpf(0.16,1.0,1.0-u if reverse else u)
		for f: Fighter in others():
			_push(q,f,dt,moved)
		_prop(q,dt,moved)


func _clear_shell(at: Vector3, r: float) -> void:
	for q: Dictionary in skins.duplicate():
		if at.distance_to(_closest(q,at))<=r+float(q.reach):
			skins.erase(q)
			note("vented")


func felt(school: String, at: Vector3, r: float, energy: float, from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if not retired and school=="space":
		_clear_shell(at,r)
		disperse(at,r)


func reverse_at(at: Vector3, r: float) -> void:
	super(at,r)
	_clear_shell(at,r)


func extra() -> bool:
	return not skins.is_empty()


func stop_all() -> void:
	skins.clear()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in skins:
		var nearest := _closest(q,at)
		if nearest.distance_to(at)<=float(q.r):
			return nearest
	return super(at)


func details(out: Array) -> void:
	for q: Dictionary in skins:
		var k := float(q.reach)
		var lane := not bool(q.a.is_equal_approx(q.b))
		var axis: Vector3 = q.a.direction_to(q.b) if lane else UP
		var x := axis.cross(UP).normalized()
		if x.is_zero_approx():
			x=Vector3.RIGHT
		var n := 4 if lane else 1
		for j in n:
			var a: Vector3 = q.a.lerp(q.b,j/float(maxi(1,n-1)))
			for i in 24:
				var v := x.rotated(axis,TAU*i/24.0)
				out.append(VoxelShape.cube(a+v*k,0.057,Lens.AMBER if i%3 else Lens.PEARL,1.09))
				if not lane:
					for rot in [0.0,PI/2.0]:
						var meridian := x.rotated(UP,float(rot)).rotated(x.cross(UP).rotated(UP,float(rot)),TAU*i/24.0)
						var p := a+meridian*k
						if p.y>float(q.a.y)-0.74:
							out.append(VoxelShape.cube(p,0.068,Lens.ULTRA,0.97))
				elif j>0 and i%6==0:
					var prev: Vector3 = q.a.lerp(q.b,(j-1)/float(n-1))
					Lens.Ink.line(out,prev+v*k,a+v*k,0.047,Lens.ULTRA,0.85)
