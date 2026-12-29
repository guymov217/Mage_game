extends "res://scripts/duel/pairs/living_scale.gd"
## Time pays for one delayed, larger footprint. Record the place, never
## an enemy reference. Leaving it, cover, Ward and Chaos each work.
const INK := [Color("56516b"),Color("9ba7b6"),Color("e2e9ed"),Color("ffbc45")]
var pending := []
var flashes := []
var answered := {}
var lane_done := false


func palette() -> Array:
	return INK


func _save(a: Vector3,b: Vector3,k: float,d: Vector3,power: float,owner := 0) -> void:
	if not a.is_finite() or not b.is_finite() or pending.size()>=int(cfg.cap_n):
		return
	var wait := Tuning.f("combo.time.replay_s")
	var delta := (Tuning.f("size.max_scale")-Tuning.f("size.min_scale"))*float(cfg.speed_mps)*wait/Tuning.f("size.grow_range_m")
	var larger := clampf(k+delta*(-1 if reverse else 1),Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	var r := float(cfg.replay_m)*larger*0.67
	var q := {"a":a,"b":b,"k":k,"echo":larger,"r":r,"d":d,"power":power,"born":age,"due":age+wait,"owner":owner}
	pending.append(q)
	note("recorded",a)
	note("future",larger)


func received(f: Fighter,_p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if spec.form in ["bolt","burst"]:
		_save(at,at,k,d,1.0 if spec.form=="bolt" else 0.61)
	elif spec.form=="imbue" and not ev.has_meta(&"ord_previous_place"):
		_save(at,at,k,d,0.71,f.get_instance_id())


func on_surface(hit: Dictionary,k: float) -> void:
	var a: Vector3 = hit.at+hit.normal*0.081
	_save(a,a,k,hit.dir,0.88)


func _lane(dt: float) -> void:
	super(dt)
	if lane_done or jet.is_empty():
		return
	lane_done = true
	var a: Vector3 = jet.from+jet.dir*0.29
	var m := a.distance_to(jet.to)
	var n := clampi(ceili(m/3.0),1,5)
	for i in n:
		var start := a.lerp(jet.to,float(i)/n)
		var end := a.lerp(jet.to,(i+1.0)/n)
		_save(start,end,at_range(a.distance_to(start)),jet.dir,0.72)


func setup_site(q: Dictionary) -> void:
	if spec.form=="imbue":
		return
	var a: Vector3 = q.at+UP*0.66
	var b := a
	if spec.form=="raise":
		b = a+UP*1.81
	elif spec.form=="wall":
		b = a+UP*1.17
	_save(a,b,q.measure,flat_aim(),q.k)


func imbue() -> void:
	super()
	if ev.has_meta(&"ord_previous_place"):
		var prev: Dictionary = ev.get_meta(&"ord_previous_place")
		var lock: Vector3 = prev.point
		# Match the release clock recorded by Caster._go_out. A charged
		# stroke may have finished earlier while its player was aiming.
		var elapsed := ev.fired_at-float(prev.time)
		if elapsed>float(cfg.recall_s) or elapsed<0.0 or not sees(ev.tip,lock.move_toward(ev.tip,0.035)):
			return
		var tip := ev.tip
		var foot := ground(lock)
		if foot.is_finite() and sees(tip,foot+UP*0.36):
			_save(foot+UP*0.52,foot+UP*0.52,at_range(tip.distance_to(foot)),tip.direction_to(lock),0.68)
			note("recall",foot)


func _near(q: Dictionary,a: Vector3) -> Vector3:
	return q.a if q.a==q.b else Geometry3D.get_closest_point_to_segment(a,q.a,q.b)


func _repeat(q: Dictionary) -> void:
	q.born = age
	flashes.append(q)
	note("rang",q.a)
	cue("impact_floor",q.a)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if answered.has(id) or not eligible(f,q.owner) or Knockback.guarded(f):
			continue
		var centre := _near(q,f.torso.global_position)
		if f.torso.global_position.distance_to(centre)>float(q.r)+1.8:
			continue
		var p := brushes(f,centre,float(q.r)+0.18)
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var point := p.to_global(p.to_local(centre).clamp(-p.half_ext,p.half_ext))
		var origin := _near(q,point)
		if point.distance_to(origin)>float(q.r) or not sees(origin,point):
			continue
		var d := origin.direction_to(point) if point.distance_to(origin)>0.14 else (q.d as Vector3).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		answered[id] = true
		if DuelWard.covers(f,d):
			note("screened",id)
			continue
		var scale_ := float(q.power)*load_k(q.echo)*Tuning.f("combo.payload_share")
		var cells: int = (f as Creature).visual.cell_count() if trial_id <= 0 and f is Creature else 0
		var h := blow(f,p,point,d,budget*float(cfg.impact)*scale_,"size")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"time_echo",true)
		eats(h,float(cfg.pit_m)*sqrt(scale_))
		_watch_section(h, f, p, cells, {"replay_dir": d, "strength": scale_})


# The first hit and its echo are separate payments from one damage budget.
# A blocked replay cannot add momentum to a successful first hit.
func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		var f: Fighter = q.f
		if section == null or f.untouchable or not BodyStep.hostile(self, f):
			continue
		if not q.has("replay_dir"):
			_seed_contact(f, section, q.at, q.flat, q.k, q.push)
			continue
		var id := f.get_instance_id()
		var d: Vector3 = q.replay_dir
		var scale_: float = q.strength
		var dv := d.slide(UP).normalized()*minf(0.86,float(cfg.push_mps)*scale_)*clampf(float(home.room.yields(f)),0,1)
		if f.has_meta(&"hour_grip"):
			dv *= float(f.get_meta(&"hour_grip").speed(f))
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and not limb.missing and not limb.severed and not limb.freeze:
				limb.apply_central_impulse(dv*limb.mass)
		note("replay",id)


func upkeep(_dt: float) -> void:
	for q: Dictionary in pending.duplicate():
		if age>=float(q.due):
			pending.erase(q)
			_repeat(q)
	while not flashes.is_empty() and age>=float(flashes[0].born)+float(cfg.pulse_s):
		flashes.pop_front()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school not in ["chaos","size"]:
		return
	for q: Dictionary in pending.duplicate():
		var point := _near(q,at)
		if point.distance_to(at)>r+float(q.r) or not sees(at,point):
			continue
		if school=="chaos":
			pending.erase(q)
			note("scrambled")
		else:
			q.echo = Tuning.f("size.min_scale")
			q.r = float(cfg.replay_m)*float(q.echo)*0.67
			note("narrowed")


func extra() -> bool:
	return not pending.is_empty() or not flashes.is_empty()


func stop_all() -> void:
	pending.clear()
	flashes.clear()


# The first wall and its echo occupy the same places. Each paid site
# raises a silver hourglass, then the saved pulse runs down its centre.
# Geometry reads the actual marks, fields and replay receipts only.
func paint(out: Array) -> void:
	if spec.form != "wall":
		super(out)
		return
	var front := flat_aim()
	var across := front.cross(UP)
	for site: Dictionary in marks:
		var span := maxf(0.001,float(site.due)-float(site.born))
		var rise := smoothstep(0.0,1.0,(age-float(site.born))/span)
		_glass(out,site,across,front,1.0 if quiet else rise,false)
	for site: Dictionary in fields:
		_glass(out,site,across,front,1.0,true)
	for saved: Dictionary in pending:
		_countdown(out,saved,across,front,false)
	for saved: Dictionary in flashes:
		_countdown(out,saved,across,front,true)


func _glass(out: Array, site: Dictionary, across: Vector3, front: Vector3, rise: float, open: bool) -> void:
	var foot: Vector3 = site.at+UP*0.105
	var height := lerpf(0.48,1.725,rise)
	var crown := foot+UP*height
	var width := minf(0.39,float(site.r)*0.29)
	var waist := foot.lerp(crown,0.5)
	var rim := INK[3] if open else INK[1]
	# Two bronze lintels and four faceted silver stays. Their dark returns
	# give the tall, narrow waist thickness when crossing the line sideways.
	for end: Vector3 in [foot,crown]:
		Stencil.Line.line(out,end-across*width,end+across*width,0.136,INK[0],0.26)
		for hand: int in [-1,1]:
			var cap := end+across*width*hand
			out.append(VoxelShape.cube(cap,0.168,rim,0.71,0.73,0.41))
			var neck := waist+front*(0.064*hand)
			var shoulder := cap.lerp(neck,0.34)+across*(0.055*hand)
			Stencil.Line.line(out,cap,shoulder,0.111,INK[1],0.41)
			Stencil.Line.line(out,shoulder,neck,0.097,INK[2],0.68)
			out.append(VoxelShape.cube(cap+front*0.135,0.122,INK[0],0.32))
			out.append(VoxelShape.cube(cap-front*0.135,0.122,INK[0],0.32))
	out.append(VoxelShape.cube(waist,0.205,rim,0.95,0.59,0.72))
	out.append(VoxelShape.cube(crown+UP*0.14,0.125,INK[2],0.87,0.66))
	# The front and back cuts stay on the real hazard edge, even during warning.
	for hand: int in [-1,1]:
		var tip := foot+front*(float(site.r)*hand)
		out.append(VoxelShape.cube(tip,0.116,rim,0.84))
		for wing: int in [-1,1]:
			out.append(VoxelShape.cube(tip-front*(0.105*hand)+across*(0.104*wing),0.079,INK[1],0.49))


func _countdown(out: Array, saved: Dictionary, across: Vector3, front: Vector3, struck_now: bool) -> void:
	var elapsed := age-float(saved.born)
	var stage := clampf(elapsed/maxf(0.01,float(saved.due)-float(saved.born)),0.0,1.0)
	var fade := clampf(elapsed/maxf(0.01,float(cfg.pulse_s)),0.0,1.0) if struck_now else 0.0
	var high: Vector3 = saved.b
	var low: Vector3 = saved.a
	var glow := 1.0-fade
	# Sand falls into the original footprint. Chaos removes the countdown
	# immediately. Size changes the bracket span on the next draw.
	for i in 7:
		var u := i/6.0
		var full := struck_now or u <= stage
		var point := high.lerp(low,u)
		out.append(VoxelShape.cube(point,(0.126 if full else 0.068)*glow,INK[3] if full else INK[0],1.09 if full else 0.32))
	var radius := float(saved.r)
	for side: Vector3 in [across,-across,front,-front]:
		var reach := radius*(0.52+0.48*sqrt(fade)) if struck_now and not quiet else radius
		var edge := low+side*reach
		var tracer := high.lerp(low,1.0 if struck_now else stage)
		out.append(VoxelShape.cube(edge,0.101*glow,INK[3],0.83))
		out.append(VoxelShape.cube(tracer+side*reach,0.137*glow,INK[2],1.12))
		if struck_now:
			var trail := side.cross(UP)*0.11
			for hand: int in [-1,1]:
				out.append(VoxelShape.cube(edge-side*0.14+trail*hand,0.107*glow,INK[3],0.98))


func details(out: Array) -> void:
	for q: Dictionary in pending+flashes:
		var active := age>=float(q.due)
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.due)-float(q.born)),0.0,1.0)
		var radius := float(q.r)
		var axis: Vector3 = q.b-q.a
		for i in 23:
			var theta := TAU*i/23.0
			var dir := Vector3.RIGHT.rotated(UP,theta)
			var edge: Vector3 = q.a+axis*(i%2)+dir*radius
			var color := INK[3] if active or float(i)<23.0*u else INK[1]
			out.append(VoxelShape.cube(edge,0.116 if active else 0.072,color,0.64))
			if i%3==0:
				out.append(VoxelShape.cube(edge-dir*0.121+UP*0.068,0.066,INK[2],0.79))
		if axis.length()>0.23:
			Stencil.Line.line(out,q.a,q.b,0.077,INK[3] if active else INK[2],0.67)
		if not active:
			Stencil.Line.line(out,q.a,q.a+Vector3.RIGHT.rotated(UP,u*TAU)*radius,0.057,INK[3],0.67)
