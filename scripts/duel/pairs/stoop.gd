extends "res://scripts/duel/pairs/flight_cast.gd"
## A crane earns the overhead angle by climbing and crossing real space.
## The final dive is committed. A sidestep can use up one whole attempt.
var pending := []
var wave_end := 0.0
var row_at := Vector3.INF
var row_dir := Vector3.RIGHT


func _send(a: Vector3,d: Vector3,life: float,single := 0,tiny := false) -> Bird:
	if not a.is_finite() or not sees(ev.tip,a):
		return null
	var body := hatch(a,d,life,single,tiny)
	if body!=null:
		body.route = {"base":launch_at.y,"seek":float(cfg.seek_m),"mark":0}
	return body


func bolt() -> void:
	_send(ev.tip+flat_aim()*0.32,flat_aim(),Tuning.f("combo.beasts.bite_time"))


func burst() -> void:
	var bird := _send(ev.tip+flat_aim()*0.29,flat_aim(),float(cfg.near_s))
	if bird!=null:
		bird.route.seek = float(cfg.burst_m)


func open_beam() -> void:
	var d := (jet.dir as Vector3).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var body := _send(jet.from+d*0.31,d,float(cfg.flight_s))
	if body!=null and is_instance_valid(jet.hit.get("fighter")) and valid(jet.hit.fighter):
		body.prey = jet.hit.fighter.get_instance_id()


func raise() -> void:
	_send(ev.tip+flat_aim()*0.31,flat_aim(),INF)


func nova() -> void:
	for i: int in [0,-1,1]:
		var d := flat_aim().rotated(UP,TAU*i/3.0)
		pending.append({"a":launch_at+UP*1.34+d*0.75,"d":d})
	wave_end = age+float(cfg.fan_s)
	_fan()


func _fan() -> void:
	if age>=wave_end:
		pending.clear()
	while not pending.is_empty() and Bird.Slots.enough(self):
		var q: Dictionary = pending.pop_front()
		_send(q.a,q.d,float(cfg.fan_s),0,true)


func wall() -> void:
	row_at = spot_ahead()
	if not row_at.is_finite():
		return
	row_dir = flat_aim().cross(UP)
	for sign_: float in [-1.0,1.0]:
		var a := row_at+row_dir*float(cfg.half_m)*sign_+UP*1.52
		var body := _send(a,-row_dir*sign_,float(cfg.flight_s))
		if body!=null:
			body.ready_at = age+float(cfg.arm_s)


func rune() -> void:
	super()
	if trap.is_empty():
		return
	var perch: Vector3 = trap.at+UP*Tuning.f("combo.swoop.cruise_m")
	if not sees(trap.at+UP*0.18,perch):
		note("roof",trap.at)
		trap.clear()
		return
	var body := hatch(perch,flat_aim(),spec.duration_s)
	if body==null:
		trap.clear()
		return
	body.mode = "perched"
	body.route = {"base":float(trap.at.y),"seek":float(cfg.seek_m),"mark":0}


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="rune":
		if not birds.is_empty() and is_instance_valid(birds[0]):
			var watcher: Bird = birds[0]
			watcher.prey = f.get_instance_id()
			watcher.mode = "cruise"
			watcher.until = age+float(cfg.near_s)
		return
	var spot := at+UP*0.35
	if not sees(at+UP*0.12,spot):
		note("roof",at)
		return
	var d := at.direction_to(skin_at(f,at)).slide(UP).normalized()
	var body := hatch(spot,d,float(cfg.near_s),f.get_instance_id(),spec.form=="imbue")
	if body!=null:
		body.route = {"base":launch_at.y,"seek":float(cfg.seek_m),"mark":0}


func flock(_dt: float) -> void:
	if spec.form=="rune" and birds.is_empty():
		trap.clear()
	if not pending.is_empty():
		_fan()


func _level(body: Bird) -> float:
	return float(body.route.base)+Tuning.f("combo.swoop.cruise_m")


func _in_line(point: Vector3) -> bool:
	var offset := (point-row_at).slide(UP)
	return absf(offset.dot(row_dir))<float(cfg.half_m)+0.87 and absf(offset.dot(flat_aim()))<=float(cfg.wall_m)


func _choose(body: Bird) -> Dictionary:
	var best := float(body.route.seek)
	var result := {}
	for f: Fighter in others():
		if not valid(f,body.prey) or hits.has(f.get_instance_id()):
			continue
		var q := target_piece(body,f,true)
		if q.is_empty():
			continue
		var point: Vector3 = q.at
		var gap := (point-body.global_position).slide(UP).length()
		if gap>best or (spec.form=="wall" and not _in_line(point)):
			continue
		if spec.form=="raise" and flat_gap(f,feet_point())>float(cfg.guard_m):
			continue
		var above := Vector3(point.x,maxf(_level(body),point.y+0.78),point.z)
		if not body.clear(point+UP*0.045,above):
			note("roof",point)
			continue
		best = gap
		q["above"] = above
		result = q
	return result


func _climb(body: Bird,dt: float) -> void:
	var a := body.global_position
	var high := Vector3(a.x,_level(body),a.z)
	if body.small and body.attempts==0 and spec.form=="nova":
		high = body.origin+body.axis*0.91
		high.y = _level(body)
	if not body.clear(a,high):
		body.retire("roof")
		return
	var pace := float(cfg.climb_mps)*(0.42 if body.attempts>0 else 1.0)
	if not body.fly(high,pace,dt):
		body.retire("roof")
	elif body.global_position.distance_to(high)<0.061:
		body.mode = "cruise"
		note("aloft",body.global_position)


func _wait(body: Bird,dt: float) -> void:
	var target := body.origin
	match spec.form:
		"raise":
			target = feet_point()+body.axis.rotated(UP,age*2.68)*0.97
		"wall":
			target += body.axis*(1.09+0.92*cos(3.0*age))
		_:
			target = body.global_position+body.axis*0.47
	target.y = _level(body)
	if not body.fly(target,float(cfg.patrol_mps),dt):
		body.retire("blocked")


func _cruise(body: Bird,dt: float) -> void:
	var q := _choose(body)
	if q.is_empty():
		_wait(body,dt)
		return
	if not body.fly(q.above,float(cfg.cruise_mps),dt):
		body.retire("blocked")
		return
	if body.global_position.distance_to(q.above)>0.33:
		return
	if not body.clear(body.global_position,q.at):
		note("roof",q.at)
		return
	body.mode = "dive"
	body.attempts += 1
	body.destination = q.at
	body.route.mark = q.f.get_instance_id()
	body.route.dir = ((q.at as Vector3)-launch_at).slide(UP).normalized()
	if (body.route.dir as Vector3).is_zero_approx():
		body.route.dir = flat_aim()
	note("committed",body.destination)
	note("dives",body.attempts)
	cue("shard_out",body.global_position)


func _recover(body: Bird) -> void:
	note("missed",body.destination)
	if body.attempts>=Tuning.i("combo.swoop.dives") or spec.form=="imbue":
		body.retire("spent")
	else:
		body.mode = "climb"
		body.ready_at = age+float(cfg.rest_s)
		body.destination = Vector3.INF


func _contact(body: Bird,f: Fighter,q: Dictionary) -> void:
	var mass := float(cfg.beast_kg)*(0.67 if body.small else 1.0)
	var momentum := mass*float(cfg.dive_mps)
	var axis: Vector3 = body.route.dir
	var shove := (axis-UP*0.74).normalized()*(minf(momentum*0.013,float(cfg.push_mps))+Tuning.f("combo.payload_share"))
	var force := minf(momentum*0.137,budget*float(cfg.bite_k))
	if not hit_body(f,q.p,q.at,axis,force,shove,true):
		body.retire("repelled")
		return
	hits[f.get_instance_id()] = true
	note("downwind",shove)
	blast(q.at,float(cfg.gust_m))
	var floor_pt := body.floor_at(q.at)
	if floor_pt.is_finite():
		splash(floor_pt,UP,16,2.18,0.073,[Bird.WHITE,Bird.GREY,Bird.MINT],0.28)
	body.retire("spent")


func _dive(body: Bird,dt: float) -> void:
	if not body.fly(body.destination,float(cfg.dive_mps),dt):
		body.retire("roof")
		return
	for f: Fighter in others():
		if f.get_instance_id()!=int(body.route.mark) or not valid(f,body.prey) or hits.has(f.get_instance_id()):
			continue
		var q := target_piece(body,f,true)
		if not q.is_empty() and q.gap<=float(cfg.beak_m) and body.clear(body.global_position,q.at):
			_contact(body,f,q)
			return
	if body.global_position.distance_to(body.destination)<0.021:
		_recover(body)


func advance(body: Bird,dt: float) -> void:
	match body.mode:
		"climb": _climb(body,dt)
		"cruise": _cruise(body,dt)
		"dive": _dive(body,dt)


func busy() -> bool:
	return super() or not pending.is_empty()


func retire() -> void:
	pending.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for body: Bird in birds:
		if body.mode!="dive":
			continue
		var at := body.destination
		for i in 4:
			var d := body.axis.rotated(UP,PI*0.5*i)
			Line.line(out,at+d*0.471+UP*0.28,at+d*0.182,0.057,Bird.MINT,0.91)
	if spec.form=="wall" and row_at.is_finite() and not birds.is_empty():
		for i in range(-3,4):
			var a := row_at+row_dir*(float(i)/3.0)*float(cfg.half_m)
			Line.quill(out,a+UP*0.044,UP,row_dir,0.53)
