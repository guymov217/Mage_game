extends "res://scripts/duel/pairs/seedstone.gd"
## The collision point owns the whole cast. A real slab has one
## Breakable, one wall claim and its own shadow-casting stone mesh.
const Echo := preload("res://scripts/duel/pairs/cast_echo.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Slate := Color("5a5464")
const Vein := Color("8d7980")
const Glint := Color("c495f6")
const Chalk := Color("eadad0")
const Umber := Color("513b44")
var heavy := false
var exposed := false
var echoes := {}
var slab: Breakable
var claim: SpellFx
var face_at := Vector3.INF
var dims := Vector3.ZERO
var cap_at := 0.0
var origins := []
var flights := []
var gear := []
var warning := Vector3.INF
var hop_end := 0.0
var awake := false
var expiry := INF
var quiet := false


func start() -> void:
	# Keep the visual tether until release. Seedstone still spends one contact.
	sustain_lash = true
	heavy = spec.subject=="earth"
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[Slate,Vein,Umber],"sparks":[Chalk,Glint],"light":Glint,"n":11}


func eligible(f: Fighter) -> bool:
	return super(f) and not (f is Creature and int(f.memory.get("summoner",-1))==source.slot)


func _mass() -> float:
	return float(Grammar.element("earth").mass)*(1.0 if heavy else Tuning.f("combo.payload_share"))


func _ball(t: float,_speed: float) -> Array:
	var out := []
	var d := Vector3.RIGHT.rotated(Vector3.FORWARD,0.4 if quiet else t*6.37)
	for i in 6:
		var edge := d.rotated(Vector3.FORWARD,TAU*i/6.0)
		out.append(VoxelShape.cube(edge*0.101,0.153,Slate if i%2 else Vein,0.0))
		out.append(VoxelShape.cube(edge*0.079+Vector3.FORWARD*0.079,0.092,Chalk if i%3 else Glint,0.46))
	out.append(VoxelShape.cube(Vector3.BACK*0.08,0.162,Umber,0.0))
	return out


func _side(i: int) -> Vector3:
	return flat_aim().cross(UP).rotated(UP,i*TAU/3.0)


func bolt() -> void:
	var p := throw_body("earth",budget,_land,_ball,ev.tip,ev.aim_dir,float(cfg.bolt_mps))
	if p==null:
		return
	p.mass_kg = _mass()
	p.g = 0.0
	p.hits = p.bounces+1
	p.kind = "blunt"
	p.can_sever = false
	note("mass",p.mass_kg)
	if not heavy:
		for i in 3:
			flights.append((ev.aim_dir+_side(i)*0.109).normalized())
		note("fronts",4)
	cue("stone_whistle",ev.tip)


func flame(_at: Vector3,_r: float) -> void:
	pass


func gust(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"ord_image_bent") or p.pos.distance_to(at)>r+p.radius or not sees(at,p.pos):
			continue
		p.set_meta(&"ord_image_bent",true)
		var angle := deg_to_rad(float(cfg.drift_deg))
		p.vel = p.vel.rotated(UP,angle if p.vel.cross(p.pos-at).y>=0.0 else -angle)
		p.basis = SolidPieces.basis_fwd(p.vel)
		note("diverted",p.id)


func knock(f: Fighter,part: VoxelPart,at: Vector3,way: Vector3,k := 1.0) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed:
		return false
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,at,"earth"):
		return false
	var j := budget*float(cfg.hit_k)*k*(0.54 if part==f.head else 1.0)
	if not heavy:
		j = maxf(j,Tuning.f("combo.min_body_impact"))
	j = minf(j,left_for(f))
	var h := blow(f,part,at,d,j,"earth")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.mass_kg = _mass()
	h.velocity = d*j/h.mass_kg
	eats(h,float(cfg.bite_m)*sqrt(k))
	var dir := d.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	var lift := 0.38 if spec.form in ["rune","raise"] else 0.071
	var v := float(cfg.push_mps)*clampf(k*spec.power,0.71,1.11)
	var dust := {"kind":"plaster","colors":[Slate,Vein,Chalk],"emit":0.27,"fill":0.16,"climb_s":0.16,"burn_s":0.18,"linger_s":0.43}
	pay_off(f,(dir+UP*lift).normalized(),v/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"earth")
	cue("impact_earth",at)
	splash(at,UP-d*0.51,12,2.64,0.068,[Slate,Vein,Umber],0.14)
	note("pressure",f.get_instance_id())
	note("mass",h.mass_kg)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	on_thump(f)
	return true


func on_thump(_f: Fighter) -> void: pass
func features(_dt: float) -> void: pass
func traces(_out: Array) -> void: pass


func meet(hit: Dictionary,dir: Vector3,k: float) -> void:
	var at: Vector3 = hit.at
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if not knock(f,hit.part,at,dir,k):
			return
		at = f.torso.global_position
	elif hit.has("normal"):
		at += hit.normal*0.12
	flights.clear()
	if not heavy and spec.form!="imbue":
		var foot := ground(at)
		if foot.is_finite() and sees(at,foot+UP*0.21):
			_build(foot)


func _scatter(fan: bool) -> void:
	var a := source.torso.global_position
	for row_: Array in near(a,float(cfg.burst_m if fan else cfg.ring_m)):
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2]
		var d := a.direction_to(p.global_position)
		if fan and flat_aim().dot(d.slide(UP).normalized())<cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		var point := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		knock(f,p,point,d,0.83)
	flash(feet_point(),flat_aim(),float(cfg.burst_m if fan else cfg.ring_m),fan)
	if not heavy:
		var foot := ground(a+flat_aim()*(1.65 if fan else 1.33))
		if foot.is_finite() and sees(a,foot+UP*0.36):
			_build(foot)


func burst() -> void:
	_scatter(true)


func nova() -> void:
	_scatter(false)


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.39):
		_build(at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.4):
		warning = at
		expiry = age+spec.duration_s
		note("fault",at)


func _fit_panel(at: Vector3,yaw: float) -> Vector3:
	var shape := BoxShape3D.new()
	shape.size = dims
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.collision_mask = MASK|VoxelPart.LAYER_BODY
	var space := get_world_3d().direct_space_state
	for gap: float in [0.0,-0.87,0.87,-1.31,1.31]:
		var pos := ground(at+flat_aim()*gap+UP*0.11)
		if not pos.is_finite() or absf(pos.y-at.y)>0.22 or not sees(at+UP*0.34,pos+UP*0.34):
			continue
		pos += UP*0.036
		check.transform = Transform3D(Basis(UP,yaw),pos+UP*dims.y*0.5)
		if space.intersect_shape(check,1).is_empty():
			return pos
	return Vector3.INF


func _build(at: Vector3) -> void:
	if retired or awake or not at.is_finite():
		return
	awake = true
	var d := flat_aim()
	var yaw := atan2(d.x,d.z)
	dims = Vector3(float(cfg.slab_m),1.22,0.32)
	match spec.form:
		"wall": dims = Vector3(float(cfg.wall_half_m)*2.0,1.57,0.37)
		"raise": dims = Vector3(0.91,float(cfg.post_m),0.77)
		"nova","rune": dims.y = 0.88
	var spot := _fit_panel(at,yaw)
	if not spot.is_finite():
		note("tight")
		return
	claim = SpellFx.new()
	claim.name = "QuarryCover"
	add_child(claim)
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if is_instance_valid(spells):
		spells._track_wall(ev.slot,claim)
	else:
		# Rooms without DuelSpells still share a finite stock of cover.
		var existing := []
		for other: Node in home._alive():
			if other!=self and not other.retired and other.source==source and other.has_method("_lose_cover") and is_instance_valid(other.slab):
				existing.append(other)
		while existing.size()>=maxi(1,Tuning.i("duel.max_walls")):
			existing.pop_front()._lose_cover()
	if claim.done or claim.is_queued_for_deletion():
		return
	var box := BoxShape3D.new()
	box.size = dims
	slab = Breakable.make(self,"","stone",to_local(spot),yaw,box,UP*dims.y*0.5,[],{},false,float(cfg.wall_hp))
	slab.masonry = true
	slab.has_chunk_model = false
	slab.pid = 284000000+posmod(cast_id,1000000)
	slab.set_meta(&"awake_wall",true)
	face_at = spot
	cap_at = minf(expiry,age+maxf(0.74,spec.duration_s)) if heavy else age+Tuning.f("combo.illusion_earth.s")
	if DisplayServer.get_name()!="headless":
		var mesh := VoxelShape.new()
		slab.add_child(mesh)
		slab.visual = mesh
		var stone := []
		_face(stone,Vector3.ZERO,Vector3.RIGHT,true)
		mesh.set_cubes(stone)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if not heavy and not exposed:
		for i in 3:
			var axis := _side(i)
			if spec.form=="wall":
				axis = d*[-1.0,1.0,2.0][i]
			var point := ground(spot+axis*float(cfg.split_m)+UP*0.26)
			if point.is_finite() and absf(point.y-spot.y)<0.69:
				origins.append(point)
		note("phantoms",origins.size())
	note("solid",slab.pid)
	cue("chunk_rise",spot)


func _lose_cover() -> void:
	if is_instance_valid(slab) and not slab.broken:
		slab.away()
	if is_instance_valid(claim):
		claim.done = true
		claim.queue_free()
	slab = null
	claim = null
	face_at = Vector3.INF
	origins.clear()


func _watch_floor() -> void:
	if warning.is_finite() and age>=float(cfg.windup_s):
		var at := warning
		warning = Vector3.INF
		for row_: Array in near(at+UP*0.74,float(cfg.raise_m)):
			var f: Fighter = row_[0]
			if eligible(f):
				crossing(f,at,false)
		_build(at)
	if not trap.is_empty():
		var stepper := sprung(true)
		if eligible(stepper) and sees(trap.at+UP*0.16,skin_at(stepper,trap.at)):
			var foot: Vector3 = trap.at
			trap.clear()
			crossing(stepper,foot,true)
			if not heavy:
				_build(foot)
	if not face_at.is_finite():
		return
	if not is_instance_valid(slab) or slab.broken or age>=cap_at or not is_instance_valid(claim) or claim.done:
		_lose_cover()
		return
	if spec.form not in ["wall","raise"] or age<_gate_check or age<float(cfg.windup_s):
		return
	_gate_check = age+0.047
	var side := flat_aim().cross(UP)
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var at := face_at+side*clampf((f.torso.global_position-face_at).dot(side),-0.5*dims.x,0.5*dims.x)
		if flat_gap(f,at)>float(cfg.gate_m):
			continue
		var to := skin_at(f,at)
		var reach := PhysicsRayQueryParameters3D.create(at+UP*0.66,to,MASK,[slab.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(reach).is_empty():
			crossing(f,at,false)


func crossing(f: Fighter,foot: Vector3,rune_: bool) -> void:
	var part := brushes(f,foot+UP*0.68,float(cfg.raise_m))
	if part==null:
		return
	var d := (f.torso.global_position-foot).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	if knock(f,part,part.global_position,(d+UP*0.16).normalized(),0.92):
		note("stepper" if rune_ else "gate",f.get_instance_id())


func reflection(f: Fighter,origin: Vector3) -> Vector3:
	return Echo.draw_aim(self,f,origin)


func _disclose() -> void:
	exposed = true
	origins.clear()
	flights.clear()
	for clone: Node3D in gear:
		if is_instance_valid(clone):
			clone.hide()
			clone.queue_free()
	gear.clear()
	if not retired and not is_queued_for_deletion():
		note("shown")


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	Echo.shine(self,a,b,width,skin)
	if exposed:
		return
	var views := origins.duplicate()
	if face_at.is_finite():
		views.append(face_at)
	if warning.is_finite():
		views.append(warning)
	if not trap.is_empty():
		views.append(trap.at)
		for i in 3:
			views.append(trap.at+_side(i)*float(cfg.split_m))
	for clone: Node3D in gear:
		if is_instance_valid(clone):
			views.append(clone.global_position-UP*0.59)
	for d: Vector3 in flights:
		views.append(ev.tip+d*age*float(cfg.bolt_mps)-UP*0.6)
	if is_instance_valid(source) and is_instance_valid(source.torso):
		views.append(source.torso.global_position-UP*0.59)
	for point: Vector3 in views:
		var center := point+UP*0.61
		var from := Geometry3D.get_closest_point_to_segment(center,a,b)
		if from.distance_to(center)<width+0.88 and sees(from,center):
			_disclose()
			return


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="light" and not retired:
		lit_segment(at,at+UP*0.71,r,null)


func work(dt: float) -> void:
	if retired:
		return
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	super(dt)
	if retired:
		return
	if not exposed and Reveal.marked(source):
		_disclose()
	if age>=float(cfg.flight_s):
		flights.clear()
	features(dt)


func busy() -> bool:
	return super() or warning.is_finite() or face_at.is_finite() or not echoes.is_empty() or not flights.is_empty() or age<hop_end


func hazard(at: Vector3) -> Vector3:
	if face_at.is_finite() and near_flat(face_at,at,dims.x*0.5+float(cfg.gate_m)):
		return face_at
	if warning.is_finite() and near_flat(warning,at,float(cfg.raise_m)):
		return warning
	return super(at)


func retire() -> void:
	if retired:
		return
	super()
	for q: Dictionary in echoes.values():
		Echo.strip(self,q)
	_lose_cover()
	_disclose()
	warning = Vector3.INF
	hop_end = 0.0


func _exit_tree() -> void:
	retire()
	super()


func _face(out: Array,a: Vector3,axis: Vector3,solid: bool) -> void:
	var n := ceili(dims.x/0.26)
	var rows := ceili(dims.y/0.26)
	var deep := ceili(dims.z/0.26)
	var normal := axis.cross(UP)
	var w := maxf(dims.y/rows,maxf(dims.z/deep,dims.x/n))
	for i: int in n:
		var x := ((i+0.5)/n-0.5)*dims.x
		for j: int in rows:
			var at := a+axis*x+UP*(j+0.5)*dims.y/rows
			for k: int in deep:
				var z := ((k+0.5)/deep-0.5)*dims.z
				var tint := Slate if (i+j*2+k)%3 else Vein
				if j==rows-1 or i==0 or i==n-1:
					tint = Umber if j%2==0 else Vein
				out.append(VoxelShape.cube(at+normal*z,w*0.997,tint,0.0))
			if i==(j+n/2)%n or j==rows-1:
				for sign_: int in [-1,1]:
					var glyph := at+normal*sign_*(dims.z*0.5+0.028)
					out.append(VoxelShape.cube(glyph,0.089,Chalk if solid else Glint,0.61))


func _rune(out: Array,at: Vector3,solid: bool) -> void:
	var side := flat_aim().cross(UP)
	for i in 5:
		var point := at+side*(i-2)*0.21+flat_aim()*absf(i-2)*0.21
		for j in 3:
			out.append(VoxelShape.cube(point+UP*(j*0.126+0.061),0.17,Vein if j<2 else (Chalk if solid else Glint),0.38))


func _mantle(out: Array,at: Vector3,solid: bool) -> void:
	var s := flat_aim().cross(UP)
	for j: int in [-1,1]:
		for i in 4:
			var tip := at+s*j*(0.28+i*0.064)+UP*(0.21-i*i*0.014)
			out.append(VoxelShape.cube(tip,0.161,Vein if i%2 else Slate,0.0))
			out.append(VoxelShape.cube(tip+UP*0.084,0.066,Chalk if solid else Glint,0.53))


func paint(out: Array) -> void:
	if retired:
		return
	for at: Vector3 in origins:
		_face(out,at,flat_aim().cross(UP),false)
	for d: Vector3 in flights:
		var a := ev.tip+d*float(cfg.bolt_mps)*age
		for i in 6:
			out.append(VoxelShape.cube(a-d*i*0.087,0.24-i*0.024,Vein if i<2 else Glint,0.35))
	if not lash.is_empty() and held>=0.0:
		for i: int in (1 if heavy or exposed else 4):
			var dest: Vector3 = lash.to+(_side(i-1)*float(cfg.split_m) if i else Vector3.ZERO)
			# The duplicate stones share a pulse, separate from the
			# solid continuous path. All three plates keep their own end.
			var chips := clampi(ceili((lash.from as Vector3).distance_to(dest)/0.105),12,176) if i==0 else 6
			for j in chips:
				var shift := 0.0 if i==0 or quiet else fposmod(age*1.9,1.0)
				var tip: Vector3 = lash.from.lerp(dest,(j+shift)/float(chips))
				out.append(VoxelShape.cube(tip,0.119,Chalk if i==0 else Glint,1.07 if i==0 else 0.71))
	if warning.is_finite() or not trap.is_empty():
		var at: Vector3 = warning if warning.is_finite() else trap.at
		_rune(out,at,true)
		if not heavy and not exposed:
			for i in 3:
				_rune(out,at+_side(i)*float(cfg.split_m),false)
	if coat>0.0 and is_instance_valid(source):
		_mantle(out,source.torso.global_position,true)
	for clone: Node3D in gear:
		if is_instance_valid(clone) and clone.visible:
			_mantle(out,clone.global_position,false)
	for mark: Dictionary in pulse:
		var u := clampf((age-float(mark.born))/0.48,0.0,1.0)
		for i in 15:
			var angle := lerpf(-0.82,0.82,i/14.0) if mark.fan else i*TAU/15.0
			var axis: Vector3 = mark.way.rotated(UP,angle)
			var point: Vector3 = mark.at+axis*u*float(mark.span)+UP*0.35*sin(u*PI)
			out.append(VoxelShape.cube(point,0.154-u*0.09,Glint if i%3==0 else Vein,0.43))
	traces(out)
