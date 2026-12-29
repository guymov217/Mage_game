extends "res://scripts/duel/pairs/tone_face.gd"
## The moving front has no solid mass. A bolt survives crossing with a new
## physical size. A coat reply tags only the attacker's next outbound cast.
var wave := {}
var watch: SolidPieces
var marked := {}
var touched := {}
var tick := 0.0


func start() -> void:
	watch=court.solid
	if is_instance_valid(watch):
		watch.blade_walls.append(self)
	super()


func stop_all() -> void:
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)
	wave.clear()
	marked.clear()


func step_k() -> float:
	return Tuning.f("size.payload_step_up" if reverse else "size.payload_step_down")


func bolt() -> void:
	wave={"a":ev.tip,"b":ev.tip,"d":ev.aim_dir.normalized(),"reach":float(cfg.beam_m)}
	note("launched")
	ring_note(ev.tip,1.0)


func burst() -> void:
	bolt()
	wave.reach=minf(float(cfg.burst_m),maxf(1.21,ev.tip.distance_to(ev.lock_point)))


func _stage(q: Dictionary) -> void:
	super(q)
	if spec.form in ["burst","nova"]:
		q.r=float(q.peak)*lerpf(0.27,1.0,clampf((age-float(q.t))/0.24,0.0,1.0))
		q.radius=q.r


func setup_site(q: Dictionary) -> void:
	if q.single==0:
		brittle(q.at+UP*0.52,float(q.r),1.0)


func rider(f: Fighter, p: VoxelPart, face: Vector3, _d: Vector3, _k: float) -> void:
	var k := measure(f,p)
	if not is_equal_approx(k,1.0):
		f.stagger=maxf(f.stagger,float(cfg.limp_s))
		ring_note(face,k)
	if spec.form=="imbue" and is_instance_valid(watch):
		marked={"owner":f,"end":age+1.34,"after":watch._next}
		note("marked",f.get_instance_id())


func _bends(a: Vector3, target: Vector3, d: Vector3) -> float:
	if sees(a,target):
		return 1.0
	var shoulder := d.cross(UP).normalized()*float(cfg.bend_m)
	for side in [-1.0,1.0]:
		var turn: Vector3=a+side*shoulder
		if sees(a,turn) and sees(turn,target):
			return 0.5
	return 0.0


# The front can touch a knee or an exposed shoulder while the trunk
# is behind a wall. Choose the closest reachable face within the disc.
func _front_contact(f: Fighter, a: Vector3, b: Vector3, d: Vector3, motion: float, radius: float) -> Dictionary:
	var best := {}
	var nearest := INF
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.missing or part.severed or part.freeze:
			continue
		var at := part.to_global(part.to_local(b).clamp(-part.half_ext,part.half_ext))
		var side := at-b
		var dist := side.length_squared()
		if dist>=nearest or absf(side.dot(d))>motion+0.23 or side.slide(d).length()>radius:
			continue
		var power := _bends(a,at,d)
		if power>0.0:
			nearest = dist
			best = {"part":part,"at":at,"power":power}
	return best


func _advance_front(dt: float) -> void:
	var d: Vector3=wave.d
	var a: Vector3=wave.b
	var motion := minf(float(wave.reach),dt*float(cfg.speed_mps))
	var b := a+d*motion
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	if not h.is_empty():
		b=h.position-d*0.019
	wave.a=a
	wave.b=b
	wave.reach=float(wave.reach)-motion
	var stop := not h.is_empty() or float(wave.reach)<=0.0
	var radius := float(cfg.front_m)
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var front := _front_contact(f,a,b,d,motion,radius)
		if front.is_empty():
			continue
		var p: VoxelPart = front.part
		var at: Vector3 = front.at
		var k: float = front.power
		if spec.form=="burst":
			if warded(f,d,at,"sound"):
				wave.clear()
				return
			stop=true
			break
		_impact(f,p,at,d,k,false)
		if k<1.0 and struck.has(f.get_instance_id()):
			note("bent",f)
	if age>=tick or stop:
		tick=age+0.052
		brittle(b,radius,1.0)
	if stop:
		if spec.form=="burst":
			_point(ground(b),float(cfg.arc_m),0.87)
		wave.clear()


func upkeep(dt: float) -> void:
	if not wave.is_empty():
		_advance_front(dt)
	if not marked.is_empty() and (age>=float(marked.end) or not is_instance_valid(marked.owner) or not marked.owner.alive):
		marked.clear()


func extra() -> bool:
	return not wave.is_empty() or not marked.is_empty()


func _within(a: Vector3, b: Vector3, from: Vector3, to: Vector3, r: float) -> Vector3:
	var near := Geometry3D.get_closest_points_between_segments(a,b,from,to)
	if near[0].distance_to(near[1])<=r and sees(near[0],near[1]):
		return near[1]
	return Vector3.INF


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or p.state!=SolidPieces.FLY or not is_instance_valid(p.caster) or p.caster==source or friend(p.caster) or motion.is_zero_approx() or touched.has(p.id):
		return {}
	var a := p.pos
	var b := a+motion
	var hit := Vector3.INF
	if not marked.is_empty() and p.caster==marked.owner and p.id>=int(marked.after):
		hit=a
	elif not wave.is_empty():
		hit=_within(wave.a,wave.b,a,b,float(cfg.front_m)+p.radius)
	elif not jet.is_empty():
		hit=_within(jet.from,jet.to,a,b,float(cfg.beam_width)+p.radius)
	for q: Dictionary in fields:
		if q.single!=0 or hit.is_finite():
			continue
		hit=_within(q.at+UP*0.09,q.at+UP*(2.82 if spec.form=="raise" else 1.77),a,b,float(q.r)+p.radius)
	if not hit.is_finite():
		return {}
	return {"at":hit,"curtain":self,"fraction":a.distance_to(hit)/motion.length()}


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or p.state!=SolidPieces.FLY or touched.has(p.id) or p.caster==source:
		return false
	touched[p.id]=true
	if not marked.is_empty() and p.caster==marked.owner:
		marked.clear()
	var before := int(p.get_meta(&"size_tier",1))
	var tier := clampi(before+(1 if reverse else -1),0,2)
	if tier==before:
		return false
	var sizes := Tuning.arr("spell.size_radius")
	var masses := Tuning.arr("spell.size_mass")
	var rates := Tuning.arr("spell.size_speed")
	var k := float(sizes[tier])/float(sizes[before])
	var native := float(p.get_meta(&"lens_native",1.0))
	var actual := clampf(native*float(p.get_meta(&"lens_factor",1.0)),Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	var total := clampf(actual*k,Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	k=total/actual
	p.set_meta(&"size_tier",tier)
	p.set_meta(&"lens_factor",total/native)
	p.pos=cut.at
	p.vel*=float(rates[tier])/float(rates[before])
	p.mass_kg*=float(masses[tier])/float(masses[before])
	p.radius*=k
	p.clash_r*=k
	p.half*=k
	p.size_m*=k
	if p.has_meta(&"measure_visual"):
		p.set_meta(&"measure_k",total)
		var display: Dictionary=p.get_meta(&"measure_visual")
		display.r=float(display.r)*k
	elif p.has_meta(&"lens_native"):
		for tag: StringName in [&"marrow_size",&"waxing_lens",&"lens_icicle"]:
			if p.has_meta(tag):
				var display: Dictionary=p.get_meta(tag)
				display["k"]=total
	else:
		p.draw_s*=k
	flare(p.pos,k)
	ring_note(p.pos,k)
	note("retuned",p.id)
	return true


func gust(at: Vector3, r: float) -> void:
	if not wave.is_empty() and at.distance_to(wave.b)<=r+float(cfg.front_m):
		wave.clear()
		note("broken")
	super(at,r)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="size" and not marked.is_empty() and is_instance_valid(marked.owner) and is_instance_valid(marked.owner.torso) and marked.owner.torso.global_position.distance_to(at)<=r+0.84:
		marked.clear()


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not wave.is_empty():
		_fan(out,wave.b,wave.d,float(cfg.front_m),t)
	if not marked.is_empty() and is_instance_valid(marked.owner) and is_instance_valid(marked.owner.torso):
		_fan(out,marked.owner.torso.global_position+UP*0.71,flat_aim(),0.34,t)
